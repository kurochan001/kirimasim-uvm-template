// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Follows the state of cmd_dma from its ports alone, and compares the design with it in every cycle: STATUS.BUSY,
// the start of a fetch, the order of data and completion entries, the end of a command after an error, and the edge
// at which a register changes. The rules are those of chapters 2, 4, 5 and 6 of the specification.
//
// The settings of the queues come from the registers, whose writes the register tests check. Everything else is
// worked out here, and no signal of the design goes into it. cmd_dma_bind.sv attaches this module. Arithmetic
// stands outside the properties, and so does each member of a structure (G6, G14 and G23 in docs/notes/tool-gaps.md).
module cmd_dma_state_checker #(
  parameter int unsigned NUM_SQ = 2
) (
  input logic        clk, rst_n,
  input logic [11:0] paddr,
  input logic        psel, penable, pwrite, pslverr,
  input logic [31:0] pwdata, prdata,
  input logic        m_axi_arid, m_axi_arvalid, m_axi_arready,
  input logic [31:0] m_axi_araddr,
  input logic [7:0]  m_axi_arlen,
  input logic        m_axi_rid, m_axi_rlast, m_axi_rvalid, m_axi_rready,
  input logic [63:0] m_axi_rdata,
  input logic [1:0]  m_axi_rresp,
  input logic        m_axi_awid, m_axi_awvalid, m_axi_awready,
  input logic [31:0] m_axi_awaddr,
  input logic [7:0]  m_axi_awlen,
  input logic [7:0]  m_axi_wstrb,
  input logic        m_axi_wlast, m_axi_wvalid, m_axi_wready,
  input logic        m_axi_bid, m_axi_bvalid, m_axi_bready,
  input logic [1:0]  m_axi_bresp,
  // The settings
  input logic [NUM_SQ-1:0][26:0] sq_base,
  input logic [NUM_SQ-1:0][8:0]  sq_entries,
  input logic [8:0]  cq_entries,
  input logic [7:0]  coalesce_count,
  input logic [15:0] coalesce_timeout,
  input logic        wrr,                                // ARB.MODE
  input logic [NUM_SQ-1:0][3:0]  sq_weight,
  input logic [3:0]  int_enable,                         // in the order of int_status
  // What is compared
  input logic        busy, halted, entry_waits,
  input logic [NUM_SQ-1:0][7:0]  sq_head,
  input logic [NUM_SQ-1:0]       sq_stopped,
  input logic [7:0]  cq_tail,
  input logic [31:0] stat_cpl, stat_bytes, log_addr,
  input logic        log_valid, log_overflow,
  input logic [1:0]  log_place, log_resp, log_sq,
  input logic [3:0]  int_status                          // CPL, CMD_ERR, FETCH_ERR, CQ_ERR from bit 0 on
);
  localparam logic [7:0] COPY = 8'd1, FILL = 8'd2, CRC = 8'd3;

  logic after_reset = 1'b1;                              // see cmd_dma_port_checker.sv
  always_ff @(posedge clk) after_reset <= !rst_n;

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n || after_reset);

  // What happens in this cycle ------------------------------------------------------------------------------------

  logic write, ar_new, aw_new, fetch_ends, read_ends, data_ends, entry_ends, w_taken;
  logic was_ar, was_aw;                                  // the address on the channel was there in the cycle before
  assign write      = psel && penable && pwrite && !pslverr;
  assign ar_new     = m_axi_arvalid && !was_ar;
  assign aw_new     = m_axi_awvalid && !was_aw;
  assign fetch_ends = m_axi_rvalid && m_axi_rready && m_axi_rlast && m_axi_rid == 1'b0;
  assign read_ends  = m_axi_rvalid && m_axi_rready && m_axi_rlast && m_axi_rid == 1'b1;
  assign data_ends  = m_axi_bvalid && m_axi_bready && m_axi_bid == 1'b1;
  assign entry_ends = m_axi_bvalid && m_axi_bready && m_axi_bid == 1'b0;
  assign w_taken    = m_axi_wvalid && m_axi_wready;

  // The first error of the read burst of each ID, with the beat of this cycle
  logic [1:0]      bad, bad_now;
  logic [1:0][1:0] resp, resp_now;
  always_comb begin
    for (int id = 0; id < 2; id++) begin
      bad_now[id]  = bad[id] || m_axi_rvalid && m_axi_rid == 1'(id) && m_axi_rresp[1];
      resp_now[id] = bad[id] ? resp[id] : m_axi_rresp;
    end
  end

  logic fetch_fails, read_fails, data_fails, entry_fails, completes, enable_rise;
  logic enable;
  assign fetch_fails = fetch_ends && bad_now[0];
  assign read_fails  = read_ends && bad_now[1];
  assign data_fails  = data_ends && m_axi_bresp[1];
  assign entry_fails = entry_ends && m_axi_bresp[1];
  assign completes   = entry_ends && !m_axi_bresp[1];
  assign enable_rise = write && paddr == 12'h004 && pwdata[0] && !enable;

  // The queues ----------------------------------------------------------------------------------------------------

  logic [3:0]      on, stopped, eligible;
  logic [3:0][7:0] head, tail;
  logic            m_halted;
  logic [7:0]      m_cq_head, m_cq_tail, cq_next;
  logic [1:0]      fetch_sq;
  logic [31:0]     fetch_at;
  logic            fetching;                             // a fetch is outstanding after its address appeared
  logic            fetch_now;                            // the same, with the first cycle of the address
  logic [3:0]      from;                                 // the queues whose next command is at ARADDR
  logic            cq_full;
  logic [3:0]      was_eligible;                         // the queues that were eligible in the cycle before
  logic            doorbell, queue_on;                   // a write of SQ_TAIL, and one that turns a queue on
  assign doorbell = write && paddr[11:7] == 5'b00010 && paddr[4:0] == 5'h10;
  assign queue_on = write && paddr[11:7] == 5'b00010 && paddr[4:0] == 5'h08 && pwdata[0];

  function automatic logic [7:0] after(logic [7:0] index, logic [8:0] entries);
    return {1'b0, index} == entries - 9'd1 ? 8'd0 : index + 8'd1;
  endfunction

  always_comb begin
    eligible = '0; from = '0;
    for (int n = 0; n < int'(NUM_SQ); n++) begin
      eligible[n] = on[n] && !stopped[n] && head[n] != tail[n];
      from[n]     = m_axi_araddr == {sq_base[n], 5'd0} + {19'd0, head[n], 5'd0};
    end
  end
  assign fetch_now = fetching || ar_new && m_axi_arid == 1'b0;
  assign cq_next   = after(m_cq_tail, cq_entries);
  assign cq_full   = cq_next == m_cq_head;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      enable <= 1'b0; on <= '0; stopped <= '0; head <= '0; tail <= '0; m_halted <= 1'b0; m_cq_head <= '0; m_cq_tail <= '0;
      fetching <= 1'b0; was_ar <= 1'b0; was_aw <= 1'b0; bad <= '0;
    end else begin
      was_ar <= m_axi_arvalid && !m_axi_arready;
      was_aw <= m_axi_awvalid && !m_axi_awready;
      if (m_axi_rvalid && m_axi_rready) begin
        bad[m_axi_rid]  <= bad_now[m_axi_rid] && !m_axi_rlast;
        resp[m_axi_rid] <= resp_now[m_axi_rid];
      end
      if (ar_new && m_axi_arid == 1'b0) begin
        fetching <= 1'b1; fetch_at <= m_axi_araddr;
        for (int n = int'(NUM_SQ) - 1; n >= 0; n--) if (from[n] && was_eligible[n]) fetch_sq <= 2'(n);
      end
      if (fetch_ends) begin
        fetching <= 1'b0;
        if (!fetch_fails && !m_halted && !entry_fails) for (int n = 0; n < int'(NUM_SQ); n++) if (fetch_sq == 2'(n)) head[n] <= after(head[n], sq_entries[n]);
      end
      if (completes) m_cq_tail <= cq_next;
      if (entry_fails) m_halted <= 1'b1;
      if (write) begin
        if (paddr == 12'h004) enable <= pwdata[0];
        if (paddr == 12'h048) m_cq_head <= pwdata[7:0];
        for (int n = 0; n < int'(NUM_SQ); n++) if (paddr[11:7] == 5'b00010 && paddr[6:5] == 2'(n)) begin
          if (paddr[4:0] == 5'h08) begin
            on[n] <= pwdata[0];
            if (pwdata[0] && !on[n]) stopped[n] <= 1'b0;
          end
          if (paddr[4:0] == 5'h10) tail[n] <= pwdata[7:0];
        end
      end
      if (enable_rise) begin head <= '0; tail <= '0; stopped <= '0; m_halted <= 1'b0; m_cq_head <= '0; m_cq_tail <= '0; end
      if (fetch_fails) stopped[fetch_sq] <= 1'b1;         // section 6.3: also when the queue is enabled in this cycle
    end
  end

  // The bursts that are outstanding: from the first cycle of the address to that of the last handshake ----------------

  logic [2:0] reads, writes, reads_now, writes_now;      // of data
  logic       entry, entry_now;                          // the burst of a completion entry
  assign reads_now  = reads + 3'(ar_new && m_axi_arid == 1'b1);
  assign writes_now = writes + 3'(aw_new && m_axi_awid == 1'b1);
  assign entry_now  = entry || aw_new && m_axi_awid == 1'b0;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      reads <= 3'd0; writes <= 3'd0; entry <= 1'b0;
    end else begin
      reads  <= reads_now - 3'(read_ends);
      writes <= writes_now - 3'(data_ends);
      entry  <= entry_now && !entry_ends;
    end
  end

  // The commands that the engine holds, the one that is executed in place 0 ------------------------------------------

  typedef struct packed {
    logic [1:0]  sq;
    logic [7:0]  opcode;
    logic [12:0] len;
    logic [31:0] src, dst;
  } command_t;
  command_t   commands[2], coming;                       // coming: the beats of the fetch, as they arrive
  logic [1:0] held, beat;
  logic       holds;
  logic [7:0] opcode;                                    // of the command that is executed
  logic       push;
  logic       passes, ok;                                // the checks found nothing, and so far no data burst had an error either
  logic       reads_data, writes_data;                   // the command passes the checks of section 5.4.3 and does this
  logic       src_ok, dst_ok, len_ok;
  logic [9:0] beats;                                     // of the whole transfer
  logic [9:0] asked_rd, asked_wr, sent;                  // beats: of the read and write addresses so far, and of the data
  logic       error, error_before;                       // a data burst had an error: from the first cycle after it on, and from the second
  assign holds       = held != 2'd0;
  assign opcode      = commands[0].opcode;
  assign push        = fetch_ends && !fetch_fails && !m_halted && !entry_fails;
  assign len_ok      = commands[0].len != 13'd0 && commands[0].len <= 13'd4096;
  assign src_ok      = commands[0].src[2:0] == 3'd0 && {1'b0, commands[0].src} + 33'(commands[0].len) <= 33'h1_0000_0000;
  assign dst_ok      = commands[0].dst[2:0] == 3'd0 && {1'b0, commands[0].dst} + 33'(commands[0].len) <= 33'h1_0000_0000;
  assign reads_data  = holds && len_ok && src_ok && (opcode == CRC || opcode == COPY && dst_ok);
  assign writes_data = holds && len_ok && dst_ok && (opcode == FILL || opcode == COPY && src_ok);
  assign passes      = reads_data || writes_data || holds && opcode == 8'd0;
  assign ok          = passes && !error;
  assign beats       = 10'((commands[0].len + 13'd7) >> 3);

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      held <= 2'd0; beat <= 2'd0; asked_rd <= '0; asked_wr <= '0; sent <= '0; error <= 1'b0; error_before <= 1'b0;
    end else begin
      if (m_axi_rvalid && m_axi_rready && m_axi_rid == 1'b0) begin
        beat <= m_axi_rlast ? 2'd0 : beat + 2'd1;
        case (beat)
          2'd0: begin coming.opcode <= m_axi_rdata[7:0]; coming.len <= m_axi_rdata[44:32]; end
          2'd1: coming.src <= m_axi_rdata[31:0];
          2'd2: coming.dst <= m_axi_rdata[31:0];
          default: ;
        endcase
      end
      if (entry_fails) held <= 2'd0;
      else held <= held + 2'(push) - 2'(completes);
      if (completes) commands[0] <= commands[1];
      if (push) commands[1'(held - 2'(completes))] <= '{fetch_sq, coming.opcode, coming.len, coming.src, coming.dst};
      if (read_fails || data_fails) error <= 1'b1;
      error_before <= error;
      if (ar_new && m_axi_arid == 1'b1) asked_rd <= asked_rd + 10'(m_axi_arlen) + 10'd1;
      if (aw_new && m_axi_awid == 1'b1) asked_wr <= asked_wr + 10'(m_axi_awlen) + 10'd1;
      if (w_taken && !entry_now) sent <= sent + 10'd1;
      if (completes || entry_fails) begin
        asked_rd <= '0; asked_wr <= '0; sent <= '0; error <= 1'b0; error_before <= 1'b0;
      end
    end
  end

  // EN-05: STATUS.BUSY --------------------------------------------------------------------------------------------

  logic work, bursts, m_busy;
  logic       was_busy;
  logic [3:0] rises, falls;
  assign work   = enable && !m_halted && eligible != 4'd0;
  assign bursts = fetch_now || reads_now != 3'd0 || writes_now != 3'd0 || entry_now;
  assign m_busy = work || holds || bursts;
  always_ff @(posedge clk) begin
    if (!rst_n) begin was_busy <= 1'b0; rises <= 4'd0; falls <= 4'd0; end
    else begin
      was_busy <= m_busy;
      rises    <= rises + 4'(m_busy && !was_busy && rises != 4'd15);
      falls    <= falls + 4'(!m_busy && was_busy && falls != 4'd15);
    end
  end

  ap_busy: assert property (busy == m_busy) else $error("ap_busy: STATUS.BUSY does not follow the three statements of section 5.1");
  cp_busy_by_queue: cover property (work && !holds && !bursts);
  cp_busy_by_command: cover property (!work && holds && !bursts);
  cp_busy_by_burst: cover property (!work && !holds && bursts);
  cp_busy_rises: cover property (rises == 4'd10);
  cp_busy_falls: cover property (falls == 4'd10);

  // ARB-05 and ARB-06: the start of a fetch -------------------------------------------------------------------------

  // The five statements of section 5.3. A burst counts in the cycle of its last handshake as well
  logic       runs, one_fetch, room, below_4, may_fetch, fetch_starts;
  logic       was_may_fetch;
  logic [2:0] waited;                                    // cycles since the statements became true, or since another burst left the channel
  logic [4:0][3:0] alone;                                // for each statement: the cycles in a row in which it was the only false one
  logic [4:0] statements;
  assign runs         = enable && !m_halted;
  assign one_fetch    = !fetch_now;
  assign room         = held < 2'd2;
  assign below_4      = reads_now < 3'd4;
  assign statements   = {below_4, room, one_fetch, eligible != 4'd0, runs};
  assign may_fetch    = statements == 5'h1f;
  assign fetch_starts = ar_new && m_axi_arid == 1'b0;

  always_ff @(posedge clk) begin
    was_eligible  <= rst_n ? eligible : 4'd0;
    was_may_fetch <= rst_n && may_fetch;
    if (!rst_n || !may_fetch) waited <= 3'd0;
    else if (m_axi_arvalid) waited <= 3'd1;
    else waited <= waited + 3'(waited != 3'd7);
    for (int k = 0; k < 5; k++) begin
      if (!rst_n || statements != (5'h1f ^ (5'd1 << k))) alone[k] <= 4'd0;
      else alone[k] <= alone[k] + 4'(alone[k] != 4'd15);
    end
  end

  ap_fetch_allowed: assert property (fetch_starts |-> was_may_fetch && (from & was_eligible) != 4'd0)
    else $error("ap_fetch_allowed: a fetch starts although the statements of section 5.3 were not true in the cycle before");
  cp_not_running: cover property (alone[0] == 4'd10);
  cp_none_eligible: cover property (alone[1] == 4'd10);
  cp_fetch_outstanding: cover property (alone[2] == 4'd10);
  cp_two_held: cover property (alone[3] == 4'd10);
  cp_four_reads: cover property (alone[4] == 4'd10);

  ap_fetch_in_time: assert property (may_fetch && !m_axi_arvalid |-> waited < 3'd4)
    else $error("ap_fetch_in_time: a fetch did not start within 4 cycles");
  cp_by_doorbell: cover property ($rose(may_fetch) && $past(doorbell));
  cp_by_queue_enable: cover property ($rose(may_fetch) && $past(queue_on));
  cp_by_fetch_end: cover property ($rose(may_fetch) && $past(fetch_ends));
  cp_by_completion: cover property ($rose(may_fetch) && $past(completes));         // a fetch cannot end in the same cycle
  cp_by_read_end: cover property ($rose(may_fetch) && $past(read_ends));
  cp_fetch_behind_burst: cover property (fetch_starts && $past(m_axi_arvalid));

  // CQ-03: an entry comes after all data of its command -------------------------------------------------------------

  logic       entry_starts, all_read, all_written;
  logic [4:0] quiet_rd, quiet_wr;                        // cycles without an event of the read data, and since the last beat of write data
  logic       late_rd, late_wr;                          // the last event of the data was a late one of this kind
  assign entry_starts = aw_new && m_axi_awid == 1'b0;
  assign all_read     = reads_now == 3'd0 && (error || !reads_data || asked_rd == beats);
  assign all_written  = writes_now == 3'd0 && (error || !writes_data || asked_wr == beats && sent == beats);

  always_ff @(posedge clk) begin
    if (!rst_n || m_axi_rvalid || m_axi_arvalid) quiet_rd <= 5'd0;
    else quiet_rd <= quiet_rd + 5'(quiet_rd != 5'd31);
    if (!rst_n || w_taken) quiet_wr <= 5'd0;
    else quiet_wr <= quiet_wr + 5'(quiet_wr != 5'd31);
    if (!rst_n || completes || entry_fails) begin late_rd <= 1'b0; late_wr <= 1'b0; end
    else if (read_ends || data_ends) begin late_rd <= read_ends && quiet_rd > 5'd10; late_wr <= data_ends && quiet_wr > 5'd10; end
  end

  ap_entry_after_data: assert property (entry_starts |-> holds && all_read && all_written)
    else $error("ap_entry_after_data: a completion entry starts before all data of its command");
  cp_entry_after_read: cover property (entry_starts && late_rd && opcode == CRC);
  cp_entry_after_copy: cover property (entry_starts && late_wr && opcode == COPY);
  cp_entry_after_fill: cover property (entry_starts && late_wr && opcode == FILL);

  // CQ-07: STATUS.CQ_FULL -------------------------------------------------------------------------------------------

  logic [6:0] full_for;                                  // the cycles before this one with STATUS.CQ_FULL 1
  always_ff @(posedge clk) begin
    if (!rst_n || !entry_waits) full_for <= 7'd0;
    else full_for <= full_for + 7'(full_for != 7'd127);
  end

  ap_waits_when_full: assert property (entry_waits |-> cq_full && holds && !entry_now)
    else $error("ap_waits_when_full: STATUS.CQ_FULL is 1 although no entry waits for room");
  ap_no_entry_when_full: assert property (entry_starts |-> !cq_full) else $error("ap_no_entry_when_full: an entry is written into a full completion queue");
  cp_waits_1: cover property (!entry_waits && full_for == 7'd1);
  cp_waits_100: cover property (full_for == 7'd101);
  cp_full_no_entry: cover property (cq_full && !entry_waits && !holds && enable);
  cp_waits_until_freed: cover property ($fell(entry_waits) && $past(write && paddr == 12'h048));

  // INT-03: a bit of INT_STATUS at most 2 cycles after its event ------------------------------------------------------

  // The count of the pending completions. The pins do not show the cycle in which the timer sets it to 0. After a
  // completion in the 3 cycles in which this can happen both counts are right, and `unsure` keeps this checker quiet
  // until the next enable
  logic [7:0]  pending;
  logic [17:0] age;                                      // cycles since the completion that started the timer
  logic        unsure, timer_window, by_count;
  assign timer_window = pending != 8'd0 && coalesce_timeout != 16'd0 && age >= {2'd0, coalesce_timeout};
  assign by_count     = completes && !unsure && !timer_window && pending + 8'd1 >= coalesce_count;
  always_ff @(posedge clk) begin
    if (!rst_n || enable_rise) begin
      pending <= 8'd0; unsure <= 1'b0; age <= 18'd0;
    end else begin
      age <= age + 18'd1;
      if (completes) begin
        if (timer_window) unsure <= 1'b1;
        if (by_count) pending <= 8'd0;
        else if (!unsure && !timer_window) pending <= pending + 8'd1;
        if (pending == 8'd0) age <= 18'd1;
      end else if (timer_window && age >= {2'd0, coalesce_timeout} + 18'd2) pending <= 8'd0;
    end
  end

  // An event has to show in the first or in the second cycle after it. When a write of 1 comes in the first one, the
  // bit may stay 0 (section 4.1)
  logic [3:0] events, clears, open_1, open_2;
  assign events = {entry_fails, fetch_fails, completes && !ok, by_count};
  assign clears = write && paddr == 12'h010 ? pwdata[3:0] : 4'd0;
  always_ff @(posedge clk) begin
    open_1 <= rst_n ? events : 4'd0;
    open_2 <= rst_n ? open_1 & ~(int_status | clears) : 4'd0;
  end

  ap_int_in_time: assert property ((open_2 & ~int_status) == 4'd0) else $error("ap_int_in_time: a bit of INT_STATUS is late");
  cp_cpl_event: cover property (by_count && !int_status[0]);
  cp_cmd_err_event: cover property (completes && !ok && !int_status[1]);
  cp_fetch_err_event: cover property (fetch_fails && !int_status[2]);
  cp_cq_err_event: cover property (entry_fails && !int_status[3]);

  // ERR-04: no new data burst after an error --------------------------------------------------------------------------

  logic data_starts, left_rd, left_wr;                   // left: a part of the transfer has no address yet
  assign data_starts = ar_new && m_axi_arid == 1'b1 || aw_new && m_axi_awid == 1'b1;
  assign left_rd     = reads_data && asked_rd + (ar_new && m_axi_arid ? 10'(m_axi_arlen) + 10'd1 : 10'd0) < beats;
  assign left_wr     = writes_data && asked_wr + (aw_new && m_axi_awid ? 10'(m_axi_awlen) + 10'd1 : 10'd0) < beats;

  ap_no_burst_after_error: assert property (data_starts |-> !error_before)
    else $error("ap_no_burst_after_error: a data burst starts after the first cycle behind an error");
  cp_error_read_left: cover property (read_fails && !error && left_rd);
  cp_error_write_left: cover property (data_fails && !error && left_wr);
  cp_burst_in_first_cycle: cover property (data_starts && error && !error_before);

  // DATA-03: the strobes and the place of every data write --------------------------------------------------------------

  logic [7:0]  strobes;                                  // of the next beat of data
  logic [31:0] write_at;                                 // where the next write burst has to be
  logic        last_beat;
  assign last_beat = sent + 10'd1 == beats;
  assign write_at  = commands[0].dst + {19'd0, asked_wr, 3'd0};
  always_comb begin
    strobes = 8'hff;
    if (last_beat && commands[0].len[2:0] != 3'd0) for (int k = 0; k < 8; k++) strobes[k] = 3'(k) < commands[0].len[2:0];
  end

  ap_data_strobes: assert property (m_axi_wvalid && !entry_now |-> writes_data && sent < beats && m_axi_wstrb == strobes)
    else $error("ap_data_strobes: a beat of a data write has the wrong strobes, or comes after the end of the range");
  ap_data_range: assert property (aw_new && m_axi_awid == 1'b1 |-> writes_data && m_axi_awaddr == write_at && asked_wr + 10'(m_axi_awlen) < beats)
    else $error("ap_data_range: a data write is not at the next place of the range of its command");
  for (genvar k = 1; k <= 8; k++) begin : last_strobes
    cp: cover property (w_taken && !entry_now && last_beat && m_axi_wstrb == 8'hff >> (8 - k));
  end

  // ACC-07: the registers in the first cycle after a handshake ----------------------------------------------------------

  logic [31:0] m_cpl, m_bytes, m_log_addr;
  logic        m_valid, m_overflow, valid_kept, overflow_kept;
  logic [1:0]  m_place, m_resp, m_log_sq;
  logic        rd_any, wr_any;                           // an error of a read burst and of a write burst in this cycle
  logic [31:0] rd_at[4], burst_at;                       // the data reads that have not ended, the oldest first
  logic [31:0] wr_at[2], entry_at;
  assign rd_any        = fetch_fails || read_fails;
  assign wr_any        = data_fails || entry_fails;
  assign valid_kept    = m_valid && !(write && paddr == 12'h020 && pwdata[0]);
  assign overflow_kept = m_overflow && !(write && paddr == 12'h020 && pwdata[1]);

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      m_cpl <= '0; m_bytes <= '0; m_valid <= 1'b0; m_overflow <= 1'b0; m_place <= '0; m_resp <= '0; m_log_sq <= '0; m_log_addr <= '0;
    end else begin
      if (read_ends) for (int k = 0; k < 3; k++) rd_at[k] <= rd_at[k+1];
      if (ar_new && m_axi_arid == 1'b1) rd_at[2'(reads - 3'(read_ends))] <= m_axi_araddr;
      if (data_ends) wr_at[0] <= wr_at[1];
      if (aw_new && m_axi_awid == 1'b1) wr_at[1'(writes - 3'(data_ends))] <= m_axi_awaddr;
      if (entry_starts) entry_at <= m_axi_awaddr;
      if (completes) begin
        m_cpl <= m_cpl + 32'd1;
        if (ok && opcode != 8'd0) m_bytes <= m_bytes + 32'(commands[0].len);
      end
      if (write && paddr == 12'h03c && pwdata[0]) begin m_cpl <= '0; m_bytes <= '0; end
      // Section 6.5: the clear, then the read, then the write
      m_valid    <= valid_kept || rd_any || wr_any;
      m_overflow <= overflow_kept || valid_kept && (rd_any || wr_any) || rd_any && wr_any;
      if (!valid_kept && rd_any) begin
        m_place <= fetch_fails ? 2'd0 : 2'd1; m_resp <= resp_now[m_axi_rid];
        m_log_sq <= fetch_fails ? fetch_sq : commands[0].sq; m_log_addr <= fetch_fails ? fetch_at : rd_at[0];
      end else if (!valid_kept && wr_any) begin
        m_place <= data_fails ? 2'd2 : 2'd3; m_resp <= m_axi_bresp;
        m_log_sq <= commands[0].sq; m_log_addr <= data_fails ? wr_at[0] : entry_at;
      end
    end
  end

  logic [NUM_SQ-1:0] heads_right;
  always_comb for (int n = 0; n < int'(NUM_SQ); n++) heads_right[n] = sq_head[n] == head[n] && sq_stopped[n] == stopped[n];

  ap_sq_at_edge: assert property (&heads_right) else $error("ap_sq_at_edge: SQ_HEAD or SQ_STATUS does not follow the end of the fetch");
  ap_cq_at_edge: assert property (cq_tail == m_cq_tail && halted == m_halted) else $error("ap_cq_at_edge: CQ_TAIL or STATUS.HALTED does not follow the response of the entry");
  ap_stat_at_edge: assert property (stat_cpl == m_cpl && stat_bytes == m_bytes) else $error("ap_stat_at_edge: STAT_CPL or STAT_BYTES does not follow the response of the entry");
  ap_log_at_edge: assert property (log_valid == m_valid && log_overflow == m_overflow && {log_place, log_resp, log_sq, log_addr} == {m_place, m_resp, m_log_sq, m_log_addr})
    else $error("ap_log_at_edge: ERR_INFO or ERR_ADDR does not follow the error");
  // The registers and the events in the cycle before
  logic [NUM_SQ-1:0][7:0] head_1;
  logic [NUM_SQ-1:0]      stopped_1;
  logic [7:0]             cq_tail_1;
  logic [31:0]            cpl_1, bytes_1, addr_1;
  logic                   fetched_1, completed_1, failed_1;
  always_ff @(posedge clk) begin
    head_1 <= sq_head; stopped_1 <= sq_stopped; cq_tail_1 <= cq_tail; cpl_1 <= stat_cpl; bytes_1 <= stat_bytes; addr_1 <= log_addr;
    fetched_1 <= rst_n && fetch_ends; completed_1 <= rst_n && completes; failed_1 <= rst_n && (rd_any || wr_any);
  end
  cp_edge_head: cover property (fetched_1 && sq_head != head_1);
  cp_edge_stopped: cover property (fetched_1 && sq_stopped != stopped_1);
  cp_edge_cq_tail: cover property (completed_1 && cq_tail != cq_tail_1);
  cp_edge_halted: cover property (failed_1 && $rose(halted));
  cp_edge_cpl: cover property (completed_1 && stat_cpl != cpl_1);
  cp_edge_bytes: cover property (completed_1 && stat_bytes != bytes_1);
  cp_edge_info: cover property (failed_1 && $rose(log_valid));
  cp_edge_addr: cover property (failed_1 && log_addr != addr_1);

  // APB-02: a read returns the value of its access phase ----------------------------------------------------------------

  logic        reads_state;                              // the register shows what the engine does
  logic [31:0] value, value_1;                           // of this register, now and in the cycle before
  always_comb begin
    reads_state = psel && !pwrite; value = '0;
    case (paddr)
      12'h008: value = {29'd0, m_halted, entry_waits, m_busy};
      12'h010: value = {28'd0, int_status};
      12'h030: value = m_cpl;
      12'h034: value = m_bytes;
      12'h04c: value = {24'd0, m_cq_tail};
      default: begin
        reads_state = 1'b0;
        for (int n = 0; n < int'(NUM_SQ); n++) if (paddr == 12'h114 + 12'(32 * n)) begin reads_state = psel && !pwrite; value = {24'd0, head[n]}; end
      end
    endcase
  end
  always_ff @(posedge clk) value_1 <= value;

  ap_read_in_access: assert property (penable && reads_state |-> prdata == value) else $error("ap_read_in_access: a read does not return the value of its access phase");
  cp_read_changed: cover property (penable && reads_state && value != value_1);         // since the setup phase

  // Covergroups that need the state of one certain cycle. Those that need whole bursts or commands are in
  // tb/env/cmd_dma_coverage.svh ---------------------------------------------------------------------------------------

  typedef enum int {BY_WEIGHT, EMPTY, OFF, STOPPED} turn_end_e;
  typedef enum int {AR, R, AW, W, B} channel_e;

  // ARB-08: at each fetch, the queues that could be chosen, and the queue chosen last
  covergroup cg_arbiter(int sets, int num_sq) with function sample(bit weighted, int set, int last);
    option.per_instance = 1;
    cp_weighted: coverpoint weighted { bins round_robin = {0}; bins weighted = {1}; }
    cp_set: coverpoint set { bins sets[] = {[1:15]}; ignore_bins absent = {[sets:16]}; }        // one bit for each eligible queue
    cp_last: coverpoint last { bins sq[] = {[0:3]}; ignore_bins absent = {[num_sq:4]}; }
    x_choice: cross cp_weighted, cp_set, cp_last;
  endgroup

  // ARB-08: why a turn of the weighted mode ended. One of the weight 1 is over with its first fetch
  covergroup cg_turn with function sample(int weight, turn_end_e ended);
    option.per_instance = 1;
    cp_weight: coverpoint weight { bins smallest = {1}; bins middle = {[2:14]}; bins largest = {15}; }
    cp_ended: coverpoint ended { bins by_weight = {BY_WEIGHT}; bins empty = {EMPTY}; bins off = {OFF}; bins stopped = {STOPPED}; }
    x_ended: cross cp_weight, cp_ended { ignore_bins over = binsof(cp_weight.smallest) && !binsof(cp_ended.by_weight); }
  endgroup

  // AXI-10: the cycles that a channel waited for the memory: for READY, and on R and B for VALID
  covergroup cg_waits with function sample(channel_e channel, int waits);
    option.per_instance = 1;
    cp_channel: coverpoint channel { bins ar = {AR}; bins r = {R}; bins aw = {AW}; bins w = {W}; bins b = {B}; }
    cp_waits: coverpoint waits { bins none = {0}; bins one = {1}; bins few = {[2:10]}; bins many = {[11:$]}; }
    x_waits: cross cp_channel, cp_waits;
  endgroup

  // AXI-10: the bursts that are outstanding with a new one
  covergroup cg_open with function sample(bit write, int count, bit with_fetch);
    option.per_instance = 1;
    cp_reads: coverpoint count iff (!write) { bins count[] = {[1:4]}; }
    cp_fetch: coverpoint with_fetch iff (!write) { bins data_only = {0}; bins with_a_fetch = {1}; }
    cp_writes: coverpoint count iff (write) { bins count[] = {[1:2]}; }
    x_reads: cross cp_reads, cp_fetch;
  endgroup

  // INT-09: each event that sets a bit of INT_STATUS
  covergroup cg_int_set with function sample(int place, bit old, bit on);
    option.per_instance = 1;
    cp_place: coverpoint place { bins cpl = {0}; bins cmd_err = {1}; bins fetch_err = {2}; bins cq_err = {3}; }
    cp_old: coverpoint old;
    cp_on: coverpoint on;
    x_set: cross cp_place, cp_old, cp_on;
  endgroup

  // INT-09: two of them in one cycle. A completion with an error can do this alone. A fetch ends on another channel
  covergroup cg_int_two with function sample(bit [3:0] set);
    option.per_instance = 1;
    cp_set: coverpoint set { bins cpl_cmd_err = {4'b0011}; bins cpl_fetch_err = {4'b0101}; bins cmd_err_fetch_err = {4'b0110}; bins fetch_err_cq_err = {4'b1100}; }
  endgroup

  cg_arbiter arbiter_cases = new(1 << NUM_SQ, NUM_SQ);
  cg_turn    turn_cases    = new();
  cg_waits   wait_cases    = new();
  cg_open    open_cases    = new();
  cg_int_set int_cases     = new();
  cg_int_two two_cases     = new();

  logic [3:0] was_on, was_stopped, turn, last_weight;    // turn: the fetches of the present turn, 0 after an enable
  logic [1:0] last_sq, next_sq;
  logic       turn_goes_on, timer_ends;
  logic [2:0] cpl_seen;                                  // INT_STATUS.CPL in the last three cycles
  int         waits[5], open_r, open_aw, open_w;         // the bursts that wait for R, and for B after their address and their data
  always_comb begin
    next_sq = 2'd0; last_weight = 4'd0;
    for (int n = int'(NUM_SQ) - 1; n >= 0; n--) begin
      if (from[n] && was_eligible[n]) next_sq = 2'(n);
      if (last_sq == 2'(n)) last_weight = sq_weight[n];
    end
  end
  assign turn_goes_on = turn < last_weight && was_eligible[last_sq];
  assign timer_ends   = timer_window && !unsure && !completes && age == {2'd0, coalesce_timeout} + 18'd2;

  always_ff @(posedge clk) begin
    was_on <= on; was_stopped <= stopped; cpl_seen <= {cpl_seen[1:0], int_status[0]};
    if (!rst_n) begin
      turn <= 4'd0; last_sq <= 2'd0; open_r <= 0; open_aw <= 0; open_w <= 0;
      for (int c = 0; c < 5; c++) waits[c] <= 0;
    end else begin
      if (fetch_starts) begin
        if (turn != 4'd0) begin
          arbiter_cases.sample(wrr, int'(was_eligible), int'(last_sq));
          if (wrr && !turn_goes_on) turn_cases.sample(int'(last_weight), turn == last_weight ? BY_WEIGHT : !was_on[last_sq] ? OFF : was_stopped[last_sq] ? STOPPED : EMPTY);
        end
        last_sq <= next_sq;
        turn    <= turn != 4'd0 && wrr && turn_goes_on ? turn + 4'd1 : 4'd1;
      end
      if (enable_rise) turn <= 4'd0;

      if (m_axi_arvalid) begin
        waits[AR] <= m_axi_arready ? 0 : waits[AR] + 1;
        if (m_axi_arready) wait_cases.sample(AR, waits[AR]);
      end
      if (m_axi_awvalid) begin
        waits[AW] <= m_axi_awready ? 0 : waits[AW] + 1;
        if (m_axi_awready) wait_cases.sample(AW, waits[AW]);
      end
      if (m_axi_wvalid) begin
        waits[W] <= m_axi_wready ? 0 : waits[W] + 1;
        if (m_axi_wready) wait_cases.sample(W, waits[W]);
      end
      if (m_axi_rvalid) begin waits[R] <= 0; wait_cases.sample(R, waits[R]); end
      else waits[R] <= open_r > 0 ? waits[R] + 1 : 0;
      if (m_axi_bvalid) begin waits[B] <= 0; wait_cases.sample(B, waits[B]); end
      else waits[B] <= open_aw > 0 && open_w > 0 ? waits[B] + 1 : 0;
      open_r  <= open_r + int'(m_axi_arvalid && m_axi_arready) - int'(m_axi_rvalid && m_axi_rready && m_axi_rlast);
      open_aw <= open_aw + int'(m_axi_awvalid && m_axi_awready) - int'(m_axi_bvalid && m_axi_bready);
      open_w  <= open_w + int'(w_taken && m_axi_wlast) - int'(m_axi_bvalid && m_axi_bready);

      if (ar_new) open_cases.sample(1'b0, int'(reads_now) + int'(fetch_now), fetch_now);
      if (aw_new && m_axi_awid == 1'b1) open_cases.sample(1'b1, int'(writes_now), 1'b0);

      for (int k = 0; k < 4; k++) if (events[k]) int_cases.sample(k, int_status[k], int_enable[k]);
      if (timer_ends) int_cases.sample(0, cpl_seen[2], int_enable[0]);
      two_cases.sample(events);
    end
  end
endmodule
