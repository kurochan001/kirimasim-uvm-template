// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// cmd_dma: a DMA engine that takes commands from queues in host memory. docs/dut/cmd_dma_spec.docx
// defines it. This level connects the parts, executes the commands one at a time, shares the AXI
// channels, and keeps the error log and the statistics.

module cmd_dma_top #(
  parameter int unsigned NUM_SQ = 2
) (
  input  logic        clk,
  input  logic        rst_n,
  input  logic [11:0] paddr,
  input  logic        psel,
  input  logic        penable,
  input  logic        pwrite,
  input  logic [31:0] pwdata,
  input  logic [3:0]  pstrb,
  output logic        pready,
  output logic [31:0] prdata,
  output logic        pslverr,
  output logic        m_axi_arid,
  output logic [31:0] m_axi_araddr,
  output logic [7:0]  m_axi_arlen,
  output logic [2:0]  m_axi_arsize,
  output logic [1:0]  m_axi_arburst,
  output logic [3:0]  m_axi_arcache,
  output logic [2:0]  m_axi_arprot,
  output logic        m_axi_arvalid,
  input  logic        m_axi_arready,
  input  logic        m_axi_rid,
  input  logic [63:0] m_axi_rdata,
  input  logic [1:0]  m_axi_rresp,
  input  logic        m_axi_rlast,
  input  logic        m_axi_rvalid,
  output logic        m_axi_rready,
  output logic        m_axi_awid,
  output logic [31:0] m_axi_awaddr,
  output logic [7:0]  m_axi_awlen,
  output logic [2:0]  m_axi_awsize,
  output logic [1:0]  m_axi_awburst,
  output logic [3:0]  m_axi_awcache,
  output logic [2:0]  m_axi_awprot,
  output logic        m_axi_awvalid,
  input  logic        m_axi_awready,
  output logic [63:0] m_axi_wdata,
  output logic [7:0]  m_axi_wstrb,
  output logic        m_axi_wlast,
  output logic        m_axi_wvalid,
  input  logic        m_axi_wready,
  input  logic        m_axi_bid,
  input  logic [1:0]  m_axi_bresp,
  input  logic        m_axi_bvalid,
  output logic        m_axi_bready,
  output logic        irq
);

  if (NUM_SQ < 1 || NUM_SQ > 4) $error("cmd_dma_top: NUM_SQ is outside its range, 1 to 4");

  localparam logic ID_FETCH = 1'b0, ID_DATA = 1'b1;   // of reads
  localparam logic ID_ENTRY = 1'b0;                   // of writes; data has ID_DATA
  localparam logic [1:0] PLACE_FETCH = 2'd0, PLACE_READ = 2'd1, PLACE_WRITE = 2'd2, PLACE_ENTRY = 2'd3;
  localparam logic [7:0] NOP = 8'd0, COPY = 8'd1, FILL = 8'd2, CRC = 8'd3;
  localparam logic [7:0] OK = 8'd0, INVALID_OPCODE = 8'd1, INVALID_LENGTH = 8'd2, INVALID_ADDRESS = 8'd3,
                         READ_ERROR = 8'd4, WRITE_ERROR = 8'd5;

  // Registers --------------------------------------------------------------------------------------

  logic enable, enable_rise, busy, halted, entry_waits, wrr;
  logic cpl_set, cmd_err_set, cpl_bit, cmd_err_bit, fetch_err_bit, entry_err_bit;
  logic cpl_on, cmd_err_on, fetch_err_on, entry_err_on;
  logic [7:0] coalesce_count;
  logic [15:0] coalesce_timeout;
  logic log_valid, log_valid_clear, log_valid_set, log_overflow_set;
  logic [1:0] log_place_q, log_resp_q, log_sq_q;
  logic [31:0] log_addr_q, stat_cpl_q, stat_bytes_q, stat_cycles_q;
  logic stat_clear, stat_clear_we;
  logic [27:0] cq_base;
  logic [8:0] cq_entries;
  logic [7:0] cq_head, cq_tail, sq_tail;
  logic cq_head_we;
  logic [NUM_SQ-1:0][26:0] sq_base;
  logic [NUM_SQ-1:0][8:0] sq_entries;
  logic [NUM_SQ-1:0] sq_enable, sq_rise, sq_tail_we, sq_stopped, sq_eligible;
  logic [NUM_SQ-1:0][3:0] sq_weight;
  logic [NUM_SQ-1:0][7:0] sq_head;
  logic fetch_error, entry_fail;

  cmd_dma_regs #(.NUM_SQ(NUM_SQ)) u_regs (
    .clk, .rst_n, .paddr, .psel, .penable, .pwrite, .pwdata, .pstrb, .pready, .prdata, .pslverr,
    .ctrl_enable_o(enable), .ctrl_enable_rise_o(enable_rise),
    .status_busy_i(busy), .status_cq_full_i(entry_waits), .status_halted_i(halted), .arb_mode_o(wrr),
    .int_status_cpl_set_i(cpl_set), .int_status_cpl_o(cpl_bit), .int_status_cpl_clear_o(),
    .int_status_cmd_err_set_i(cmd_err_set), .int_status_cmd_err_o(cmd_err_bit), .int_status_cmd_err_clear_o(),
    .int_status_fetch_err_set_i(fetch_error), .int_status_fetch_err_o(fetch_err_bit), .int_status_fetch_err_clear_o(),
    .int_status_cq_err_set_i(entry_fail), .int_status_cq_err_o(entry_err_bit), .int_status_cq_err_clear_o(),
    .int_enable_cpl_o(cpl_on), .int_enable_cmd_err_o(cmd_err_on),
    .int_enable_fetch_err_o(fetch_err_on), .int_enable_cq_err_o(entry_err_on),
    .int_coalesce_count_o(coalesce_count), .int_coalesce_timeout_o(coalesce_timeout),
    .err_info_valid_set_i(log_valid_set), .err_info_valid_o(log_valid), .err_info_valid_clear_o(log_valid_clear),
    .err_info_overflow_set_i(log_overflow_set), .err_info_overflow_o(), .err_info_overflow_clear_o(),
    .err_info_place_i(log_place_q), .err_info_resp_i(log_resp_q), .err_info_sq_i(log_sq_q), .err_addr_addr_i(log_addr_q),
    .stat_cpl_count_i(stat_cpl_q), .stat_bytes_count_i(stat_bytes_q), .stat_cycles_count_i(stat_cycles_q),
    .stat_clear_clear_o(stat_clear), .stat_clear_clear_we_o(stat_clear_we),
    .cq_base_addr_o(cq_base), .cq_size_entries_o(cq_entries), .cq_head_index_o(cq_head), .cq_head_index_we_o(cq_head_we),
    .cq_tail_index_i(cq_tail),
    .sq_base_addr_o(sq_base), .sq_size_entries_o(sq_entries), .sq_ctrl_enable_o(sq_enable), .sq_ctrl_enable_rise_o(sq_rise),
    .sq_weight_weight_o(sq_weight), .sq_tail_index_o(sq_tail), .sq_tail_index_we_o(sq_tail_we),
    .sq_head_index_i(sq_head), .sq_status_stopped_i(sq_stopped));

  assign irq = (cpl_bit & cpl_on) | (cmd_err_bit & cmd_err_on) | (fetch_err_bit & fetch_err_on) | (entry_err_bit & entry_err_on);

  // Commands that the engine holds: the first one is executed, the second one waits ---------------

  logic fetch_active, cmd_push, cmd_pop, cmd_none;
  logic [1:0] held;
  logic [1:0] in_sq, sq;
  logic [7:0] in_sq_head, sq_head_after, in_opcode, opcode;
  logic [15:0] in_cid, cid;
  logic [12:0] in_len, len;
  logic [31:0] in_src, src, in_dst, dst;
  logic [63:0] in_pattern, pattern;

  sync_fifo #(.WIDTH(175), .DEPTH(2)) u_commands (
    .clk, .rst_n, .clear(entry_fail), .push(cmd_push),
    .wdata({in_sq, in_sq_head, in_opcode, in_cid, in_len, in_src, in_dst, in_pattern}), .pop(cmd_pop),
    .rdata({sq, sq_head_after, opcode, cid, len, src, dst, pattern}), .count(held), .empty(cmd_none), .full());

  // Arbitration and fetch --------------------------------------------------------------------------

  logic ar_free, fetch_go, data_go, data_req, any_eligible;
  logic [2:0] reads;         // outstanding, the fetch included
  logic [1:0] choice;
  logic [3:0] eligible4;
  logic [3:0][3:0] weight4;
  logic [31:0] fetch_addr, data_addr, fetch_error_addr;
  logic [4:0] data_beats;
  logic [1:0] fetch_error_resp, fetch_error_sq;

  always_comb begin
    for (int n = 0; n < 4; n++) begin
      eligible4[n] = 1'b0;
      weight4[n]   = 4'd1;
      if (n < NUM_SQ) begin
        eligible4[n] = sq_eligible[n];
        weight4[n]   = sq_weight[n];
      end
    end
  end

  cmd_dma_arb u_arb (
    .clk, .rst_n, .clear(enable_rise), .wrr, .weights(weight4), .eligible(eligible4), .choose(fetch_go),
    .valid(any_eligible), .choice);

  cmd_dma_fetch #(.NUM_SQ(NUM_SQ)) u_fetch (
    .clk, .rst_n, .clear(enable_rise), .sq_enable, .sq_rise, .sq_base, .sq_entries, .tail_we(sq_tail_we), .tail(sq_tail),
    .eligible(sq_eligible), .head(sq_head), .stopped(sq_stopped),
    .take(fetch_go), .take_sq(choice), .take_addr(fetch_addr), .active(fetch_active),
    .rvalid(m_axi_rvalid && m_axi_rid == ID_FETCH), .rdata(m_axi_rdata), .rresp(m_axi_rresp), .rlast(m_axi_rlast),
    .drop(halted || entry_fail), .cmd_valid(cmd_push), .cmd_sq(in_sq), .cmd_sq_head(in_sq_head), .cmd_opcode(in_opcode),
    .cmd_cid(in_cid), .cmd_len(in_len), .cmd_src(in_src), .cmd_dst(in_dst), .cmd_pattern(in_pattern),
    .error(fetch_error), .error_resp(fetch_error_resp), .error_sq(fetch_error_sq), .error_addr(fetch_error_addr));

  // The read address channel: a fetch goes before the data, so that it never waits for more than the
  // burst that is already there.
  assign ar_free  = !m_axi_arvalid || m_axi_arready;
  assign fetch_go = ar_free && reads < 3'd4 && enable && !halted && any_eligible && !fetch_active && held < 2'd2;
  assign data_go  = ar_free && reads < 3'd4 && data_req && !fetch_go;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      m_axi_arvalid <= 1'b0;
      reads         <= 3'd0;
    end else begin
      if (fetch_go || data_go) m_axi_arvalid <= 1'b1;
      else if (m_axi_arready) m_axi_arvalid <= 1'b0;
      reads <= reads + {2'd0, fetch_go || data_go} - {2'd0, m_axi_rvalid && m_axi_rlast};
    end
    if (fetch_go) begin
      m_axi_arid   <= ID_FETCH;
      m_axi_araddr <= fetch_addr;
      m_axi_arlen  <= 8'd3;
    end else if (data_go) begin
      m_axi_arid   <= ID_DATA;
      m_axi_araddr <= data_addr;
      m_axi_arlen  <= {3'd0, data_beats} - 8'd1;
    end
  end

  assign m_axi_arsize  = 3'd3;
  assign m_axi_arburst = 2'd1;
  assign m_axi_arcache = 4'd3;
  assign m_axi_arprot  = 3'd2;
  assign m_axi_rready  = 1'b1;

  // Execution --------------------------------------------------------------------------------------

  typedef enum logic [1:0] {IDLE, RUN, ENTRY} state_t;
  state_t state_q;
  logic [7:0] check, status_q;
  logic reads_data, writes_data, too_long, begin_cmd, begin_rd, begin_wr;
  logic rd_idle, wr_idle, rd_error, wr_error, rd_bad_q, wr_bad_q, entry_done;
  logic [32:0] src_end, dst_end;

  assign reads_data  = opcode == COPY || opcode == CRC;
  assign writes_data = opcode == COPY || opcode == FILL;
  assign src_end     = {1'b0, src} + {20'd0, len};
  assign dst_end     = {1'b0, dst} + {20'd0, len};
  assign too_long    = (reads_data && src_end > 33'h1_0000_0000) || (writes_data && dst_end > 33'h1_0000_0000);

  always_comb begin
    if (opcode > CRC)                                                  check = INVALID_OPCODE;
    else if (opcode == NOP)                                            check = OK;
    else if (len == 13'd0 || len > 13'd4096)                           check = INVALID_LENGTH;
    else if ((reads_data && src[2:0] != 3'd0) || (writes_data && dst[2:0] != 3'd0) || too_long) check = INVALID_ADDRESS;
    else                                                               check = OK;
  end

  assign begin_cmd = state_q == IDLE && !cmd_none;
  assign begin_rd  = begin_cmd && check == OK && reads_data;
  assign begin_wr  = begin_cmd && check == OK && writes_data;
  assign cmd_pop   = entry_done;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      state_q  <= IDLE;
      rd_bad_q <= 1'b0;
      wr_bad_q <= 1'b0;
    end else begin
      case (state_q)
        IDLE: if (begin_cmd) begin
          status_q <= check;
          state_q  <= begin_rd || begin_wr ? RUN : ENTRY;
        end
        RUN: begin
          if (rd_error) rd_bad_q <= 1'b1;
          if (wr_error) wr_bad_q <= 1'b1;
          if (rd_idle && wr_idle) begin
            status_q <= rd_bad_q ? READ_ERROR : wr_bad_q ? WRITE_ERROR : OK;
            state_q  <= ENTRY;
            rd_bad_q <= 1'b0;  // before the next command begins, as they stop its bursts
            wr_bad_q <= 1'b0;
          end
        end
        default: if (entry_done || entry_fail) state_q <= IDLE;
      endcase
    end
  end

  logic [31:0] crc;
  logic [63:0] data;
  logic data_valid, data_pop;
  logic wr_active, wr_awvalid, wr_wvalid, wr_wlast;
  logic [31:0] wr_awaddr, rd_error_addr, wr_error_addr;
  logic [7:0] wr_awlen, wr_wstrb;
  logic [63:0] wr_wdata;
  logic [1:0] rd_error_resp, wr_error_resp;

  cmd_dma_rd u_rd (
    .clk, .rst_n, .start(begin_rd), .start_addr(src), .len, .store(opcode == COPY), .stop(rd_bad_q || wr_bad_q), .idle(rd_idle),
    .req(data_req), .req_addr(data_addr), .req_beats(data_beats), .take(data_go),
    .rvalid(m_axi_rvalid && m_axi_rid == ID_DATA), .rdata(m_axi_rdata), .rresp(m_axi_rresp), .rlast(m_axi_rlast),
    .crc, .data_valid, .data, .data_pop, .error(rd_error), .error_resp(rd_error_resp), .error_addr(rd_error_addr));

  cmd_dma_wr u_wr (
    .clk, .rst_n, .start(begin_wr), .start_addr(dst), .len, .fill(opcode == FILL), .pattern, .stop(rd_bad_q || wr_bad_q),
    .idle(wr_idle), .active(wr_active), .read_take(data_go), .read_beats(data_beats), .data_valid, .data, .data_pop,
    .awvalid(wr_awvalid), .awready(m_axi_awready), .awaddr(wr_awaddr), .awlen(wr_awlen),
    .wvalid(wr_wvalid), .wready(m_axi_wready), .wdata(wr_wdata), .wstrb(wr_wstrb), .wlast(wr_wlast),
    .bvalid(m_axi_bvalid && m_axi_bid == ID_DATA), .bresp(m_axi_bresp),
    .error(wr_error), .error_resp(wr_error_resp), .error_addr(wr_error_addr));

  // Completion entries -----------------------------------------------------------------------------

  logic cq_active, cq_awvalid, cq_wvalid, cq_wlast;
  logic [31:0] cq_awaddr;
  logic [63:0] cq_wdata;

  cmd_dma_cq u_cq (
    .clk, .rst_n, .clear(enable_rise), .base(cq_base), .entries(cq_entries), .head_we(cq_head_we), .head(cq_head),
    .req(state_q == ENTRY), .sq, .sq_head(sq_head_after), .cid, .status(status_q), .crc(status_q == OK && reads_data ? crc : 32'd0),
    .done(entry_done), .fail(entry_fail), .waits(entry_waits), .active(cq_active), .halted, .tail(cq_tail),
    .awvalid(cq_awvalid), .awready(m_axi_awready), .awaddr(cq_awaddr),
    .wvalid(cq_wvalid), .wready(m_axi_wready), .wdata(cq_wdata), .wlast(cq_wlast),
    .bvalid(m_axi_bvalid && m_axi_bid == ID_ENTRY), .berror(m_axi_bresp[1]));

  // The write channels: an entry is written only after the data writes of its command have ended, so
  // the two never ask at the same time.
  assign m_axi_awvalid = wr_awvalid | cq_awvalid;
  assign m_axi_awid    = cq_awvalid ? ID_ENTRY : ID_DATA;
  assign m_axi_awaddr  = cq_awvalid ? cq_awaddr : wr_awaddr;
  assign m_axi_awlen   = cq_awvalid ? 8'd1 : wr_awlen;
  assign m_axi_awsize  = 3'd3;
  assign m_axi_awburst = 2'd1;
  assign m_axi_awcache = 4'd3;
  assign m_axi_awprot  = 3'd2;
  assign m_axi_wvalid  = wr_wvalid | cq_wvalid;
  assign m_axi_wdata   = cq_wvalid ? cq_wdata : wr_wdata;
  assign m_axi_wstrb   = cq_wvalid ? 8'hff : wr_wstrb;
  assign m_axi_wlast   = cq_wvalid ? cq_wlast : wr_wlast;
  assign m_axi_bready  = 1'b1;

  // Interrupt --------------------------------------------------------------------------------------

  cmd_dma_irq u_irq (
    .clk, .rst_n, .clear(enable_rise), .cpl(entry_done), .count(coalesce_count), .timeout(coalesce_timeout), .set(cpl_set), .pending());

  assign cmd_err_set = entry_done && status_q != OK;

  // Busy, error log and statistics -----------------------------------------------------------------

  assign busy = (enable && !halted && any_eligible) || held != 2'd0 || reads != 3'd0 || wr_active || cq_active;

  // At most one read and one write end with an error in a cycle, and the read goes first.
  logic read_error, write_error, log_open;
  assign read_error       = fetch_error || rd_error;
  assign write_error      = wr_error || entry_fail;
  assign log_open         = !log_valid || log_valid_clear;
  assign log_valid_set    = read_error || write_error;
  assign log_overflow_set = (log_valid_set && !log_open) || (read_error && write_error);

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      log_place_q <= 2'd0;
      log_resp_q  <= 2'd0;
      log_sq_q    <= 2'd0;
      log_addr_q  <= 32'd0;
    end else if (log_open && fetch_error) begin
      log_place_q <= PLACE_FETCH;
      log_resp_q  <= fetch_error_resp;
      log_sq_q    <= fetch_error_sq;
      log_addr_q  <= fetch_error_addr;
    end else if (log_open && rd_error) begin
      log_place_q <= PLACE_READ;
      log_resp_q  <= rd_error_resp;
      log_sq_q    <= sq;
      log_addr_q  <= rd_error_addr;
    end else if (log_open && write_error) begin
      log_place_q <= wr_error ? PLACE_WRITE : PLACE_ENTRY;
      log_resp_q  <= m_axi_bresp;
      log_sq_q    <= sq;
      log_addr_q  <= wr_error ? wr_error_addr : cq_awaddr;
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n || (stat_clear_we && stat_clear)) begin
      stat_cpl_q    <= 32'd0;
      stat_bytes_q  <= 32'd0;
      stat_cycles_q <= 32'd0;
    end else begin
      if (entry_done) stat_cpl_q <= stat_cpl_q + 32'd1;
      if (entry_done && status_q == OK && opcode != NOP) stat_bytes_q <= stat_bytes_q + {19'd0, len};
      if (busy) stat_cycles_q <= stat_cycles_q + 32'd1;
    end
  end
endmodule
