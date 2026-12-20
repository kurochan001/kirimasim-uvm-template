// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Writes the completion entries (sections 5.7 and 6.4 of the specification), one at a time.
//
// The fields of the entry stay the same while req is 1, until done or fail. The responses that come
// in are those of this block alone.

module cmd_dma_cq (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        clear,        // CTRL.ENABLE changes from 0 to 1
  input  logic [27:0] base,         // the address of the queue, in units of 16 bytes
  input  logic [8:0]  entries,      // 2 to 256
  input  logic        head_we,
  input  logic [7:0]  head,
  input  logic        req,          // an entry waits
  input  logic [1:0]  sq,
  input  logic [7:0]  sq_head,
  input  logic [15:0] cid,
  input  logic [7:0]  status,
  input  logic [31:0] crc,
  output logic        done,         // the entry is written, in the cycle of the response
  output logic        fail,         // the write ended with an error
  output logic        waits,        // the entry waits because the queue is full
  output logic        active,       // a burst is outstanding
  output logic        halted,
  output logic [7:0]  tail,
  output logic        awvalid,
  input  logic        awready,
  output logic [31:0] awaddr,
  output logic        wvalid,
  input  logic        wready,
  output logic [63:0] wdata,
  output logic        wlast,
  input  logic        bvalid,
  input  logic        berror
);

  logic [7:0] tail_q, head_q, after;
  logic phase_q, halted_q;
  logic aw_q, w_q, beat_q, b_q;   // what is left of the burst: address, data, response
  logic full, begin_burst, aw_done, w_done;

  assign after       = {1'b0, tail_q} == entries - 9'd1 ? 8'd0 : tail_q + 8'd1;
  assign full        = after == head_q;
  assign begin_burst = req && !b_q && !full;
  assign waits       = req && !b_q && full;
  assign active      = begin_burst | b_q;

  // The address goes out in the first cycle, and the data from the second on.
  assign awvalid = begin_burst | aw_q;
  assign awaddr  = {base, 4'd0} + {20'd0, tail_q, 4'd0};
  assign wvalid  = w_q;
  assign wlast   = beat_q;
  assign wdata   = beat_q ? {status, 7'd0, phase_q, cid, 14'd0, sq, 8'd0, sq_head} : {32'd0, crc};
  assign aw_done = awvalid && awready;
  assign w_done  = wvalid && wready && wlast;

  assign done   = b_q && bvalid && !berror;
  assign fail   = b_q && bvalid && berror;
  assign halted = halted_q;
  assign tail   = tail_q;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      aw_q   <= 1'b0;
      w_q    <= 1'b0;
      beat_q <= 1'b0;
      b_q    <= 1'b0;
    end else begin
      aw_q <= awvalid && !awready;
      if (begin_burst) begin
        w_q    <= 1'b1;
        beat_q <= 1'b0;
        b_q    <= 1'b1;
      end else begin
        if (wvalid && wready) beat_q <= !beat_q;
        if (w_done) w_q <= 1'b0;
        if (b_q && bvalid) b_q <= 1'b0;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n || clear) begin
      tail_q   <= 8'd0;
      head_q   <= 8'd0;
      phase_q  <= 1'b1;
      halted_q <= 1'b0;
    end else begin
      if (head_we) head_q <= head;
      if (fail) halted_q <= 1'b1;
      if (done) begin
        tail_q <= after;
        if (after == 8'd0) phase_q <= !phase_q;
      end
    end
  end

  // Properties -------------------------------------------------------------------------------------

  // The entries that software has not freed yet, counted from the events alone. Software finds an entry by its
  // phase bit, so it may free the entry of the outstanding burst before the response is here, as soon as the
  // last beat is written. The count is then -1 until the response.
  logic [8:0] used_q, freed;
  assign freed = {1'b0, head} >= {1'b0, head_q} ? {1'b0, head} - {1'b0, head_q} : {1'b0, head} + entries - {1'b0, head_q};
  always_ff @(posedge clk) begin
    if (!rst_n || clear) used_q <= 9'd0;
    else used_q <= used_q + (done ? 9'd1 : 9'd0) - (head_we ? freed : 9'd0);
  end
  logic [8:0] entries_q;
  logic [27:0] base_q;
  logic sent_q;   // the last beat of data has been taken
  always_ff @(posedge clk) begin
    if (!rst_n || clear) begin
      entries_q <= entries;
      base_q    <= base;
    end
    if (!rst_n || begin_burst) sent_q <= 1'b0;
    else if (w_done) sent_q <= 1'b1;
  end

  logic last_entry;      // CQ_TAIL is at the end of the queue
  assign last_entry = {1'b0, tail_q} + 9'd1 == entries;
  logic [8:0] visible;   // the entries that software can see
  logic ahead;           // software has freed the entry whose response is still to come
  assign visible = used_q + (b_q && sent_q ? 9'd1 : 9'd0);
  assign ahead   = b_q && used_q == 9'h1ff;

  am_entries: assume property (@(posedge clk) rst_n && (req || head_we) |-> entries >= 9'd2 && entries <= 9'd256);
  am_setting: assume property (@(posedge clk) rst_n && (req || head_we) |-> entries == entries_q && base == base_q);
  am_head: assume property (@(posedge clk) rst_n && head_we |-> {1'b0, head} < entries && freed <= visible);
  am_req: assume property (@(posedge clk) rst_n && b_q |-> req);
  am_response: assume property (@(posedge clk) rst_n && bvalid |-> b_q && !aw_q && sent_q);
  am_clear: assume property (@(posedge clk) rst_n && clear |-> !req);
  am_halted: assume property (@(posedge clk) rst_n && halted |-> !req);

  ap_tail: assert property (@(posedge clk) rst_n && req |-> {1'b0, tail_q} < entries);
  ap_used: assert property (@(posedge clk) rst_n && req |-> used_q < entries || ahead);
  ap_no_overwrite: assert property (@(posedge clk) rst_n && begin_burst |-> used_q <= entries - 9'd2);
  ap_full: assert property (@(posedge clk) rst_n && req && !ahead |-> full == (used_q == entries - 9'd1));
  ap_aw_held: assert property (@(posedge clk) rst_n && awvalid && !awready |=> !rst_n || awvalid);
  ap_w_after_aw: assert property (@(posedge clk) rst_n && wvalid |-> b_q);
  ap_error_kept: assert property (@(posedge clk) rst_n && fail |=> !rst_n || (halted_q && !b_q));
  // CQ_TAIL moves with a completed entry alone, by one, and from the last entry to 0.
  ap_tail_moves: assert property (@(posedge clk) rst_n && !clear && done && !last_entry |=> !rst_n || tail_q == $past(tail_q) + 8'd1);
  ap_tail_wraps: assert property (@(posedge clk) rst_n && !clear && done && last_entry |=> !rst_n || tail_q == 8'd0);
  ap_tail_kept: assert property (@(posedge clk) rst_n && !clear && !done |=> !rst_n || tail_q == $past(tail_q));
  // The phase bit is 1 in the first round, and changes when CQ_TAIL goes back to 0.
  ap_phase_first: assert property (@(posedge clk) !rst_n || clear |=> phase_q && tail_q == 8'd0);
  ap_phase_round: assert property (@(posedge clk) rst_n && !clear |=> !rst_n || (phase_q != $past(phase_q)) == (tail_q < $past(tail_q)));
  ap_waits: assert property (@(posedge clk) rst_n |-> waits == (req && !b_q && used_q == entries - 9'd1));

  cp_full: cover property (@(posedge clk) rst_n && waits);
  cp_wrap: cover property (@(posedge clk) rst_n && done && after == 8'd0);
  cp_fail: cover property (@(posedge clk) rst_n && fail);
  cp_clear_in_second_round: cover property (@(posedge clk) rst_n && clear && !phase_q);
  cp_freed_before_response: cover property (@(posedge clk) rst_n && ahead && bvalid);
  cp_freed_while_waiting: cover property (@(posedge clk) rst_n && waits && head_we);
  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
