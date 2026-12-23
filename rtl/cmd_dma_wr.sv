// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The data writes of one command (sections 5.5 and 6.2 of the specification).
//
// A burst of a COPY begins only when the reads of all of its beats have been asked for. Those reads
// run to their end also after an error, so the data of each burst always comes.

module cmd_dma_wr (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        start,
  input  logic [31:0] start_addr,
  input  logic [12:0] len,
  input  logic        fill,         // the data is the pattern, not what was read
  input  logic [63:0] pattern,
  input  logic        stop,         // no new burst: the command had an error
  output logic        idle,         // nothing is left to send, and nothing is outstanding
  output logic        active,       // a burst is outstanding
  input  logic        read_take,    // a burst of data reads has been asked for
  input  logic [4:0]  read_beats,
  input  logic        data_valid,
  input  logic [63:0] data,
  output logic        data_pop,
  output logic        awvalid,
  input  logic        awready,
  output logic [31:0] awaddr,
  output logic [7:0]  awlen,
  output logic        wvalid,
  input  logic        wready,
  output logic [63:0] wdata,
  output logic [7:0]  wstrb,
  output logic        wlast,
  input  logic        bvalid,
  input  logic [1:0]  bresp,
  output logic        error,        // in the cycle of the response
  output logic [1:0]  error_resp,
  output logic [31:0] error_addr
);

  logic [9:0] start_beats;
  logic burst_valid, burst_last, go;
  logic [28:0] burst_addr;
  logic [4:0] burst_beats;

  assign start_beats = len[12:3] + {9'd0, |len[2:0]};

  cmd_dma_burst u_burst (
    .clk, .rst_n, .start, .start_addr(start_addr[31:3]), .start_beats, .stop, .next(go),
    .valid(burst_valid), .addr(burst_addr), .beats(burst_beats), .last(burst_last));

  // Addresses --------------------------------------------------------------------------------------

  logic fill_q;
  logic [63:0] pattern_q;
  logic [2:0] rest_q;        // the bytes of the last beat, 0 for all 8
  logic [9:0] covered_q;     // the beats whose reads have been asked for, and that no burst has taken
  logic [1:0] bursts;        // outstanding

  assign go     = burst_valid && !stop && (!awvalid || awready) && bursts < 2'd2 && (fill_q || covered_q >= {5'd0, burst_beats});
  assign active = bursts != 2'd0;
  assign idle   = !burst_valid && !active;

  always_ff @(posedge clk) begin
    if (start) begin
      fill_q    <= fill;
      pattern_q <= pattern;
      rest_q    <= len[2:0];
    end
    if (!rst_n || start) covered_q <= 10'd0;
    else covered_q <= covered_q + (read_take ? {5'd0, read_beats} : 10'd0) - (go && !fill_q ? {5'd0, burst_beats} : 10'd0);
    if (!rst_n) awvalid <= 1'b0;
    else if (go) awvalid <= 1'b1;
    else if (awready) awvalid <= 1'b0;
    if (go) begin
      awaddr <= {burst_addr, 3'd0};
      awlen  <= {3'd0, burst_beats} - 8'd1;
    end
  end

  logic no_address, addresses_full;   // nobody reads them: G26 in docs/notes/tool-gaps.md

  sync_fifo #(.WIDTH(32), .DEPTH(2)) u_addresses (
    .clk, .rst_n, .clear(1'b0), .push(go), .wdata({burst_addr, 3'd0}), .pop(bvalid),
    .rdata(error_addr), .count(bursts), .empty(no_address), .full(addresses_full));

  assign error      = bvalid && bresp[1];
  assign error_resp = bresp;

  // Data -------------------------------------------------------------------------------------------

  logic none, send, ends, final_burst;
  logic [4:0] beats;
  logic [4:0] sent_q;        // the beats of the burst that are out
  logic [7:0] lanes;
  logic [5:0] entry;         // final_burst and beats: G27 in docs/notes/tool-gaps.md
  logic [1:0] to_send;       // nobody reads it, nor bursts_full
  logic bursts_full;

  // A burst enters here together with its address, so its data starts one cycle after AWVALID.
  sync_fifo #(.WIDTH(6), .DEPTH(2)) u_bursts (
    .clk, .rst_n, .clear(1'b0), .push(go), .wdata({burst_last, burst_beats}), .pop(send && ends),
    .rdata(entry), .count(to_send), .empty(none), .full(bursts_full));

  assign final_burst = entry[5];
  assign beats       = entry[4:0];

  assign send     = !none && (!wvalid || wready) && (fill_q || data_valid);
  assign ends     = sent_q + 5'd1 == beats;
  assign data_pop = send && !fill_q;

  always_comb begin
    case (rest_q)
      3'd1:    lanes = 8'h01;
      3'd2:    lanes = 8'h03;
      3'd3:    lanes = 8'h07;
      3'd4:    lanes = 8'h0f;
      3'd5:    lanes = 8'h1f;
      3'd6:    lanes = 8'h3f;
      3'd7:    lanes = 8'h7f;
      default: lanes = 8'hff;
    endcase
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      wvalid <= 1'b0;
      sent_q <= 5'd0;
    end else if (send) begin
      wvalid <= 1'b1;
      sent_q <= ends ? 5'd0 : sent_q + 5'd1;
    end else if (wready) begin
      wvalid <= 1'b0;
    end
    if (send) begin
      wdata <= fill_q ? pattern_q : data;
      wstrb <= ends && final_burst ? lanes : 8'hff;
      wlast <= ends;
    end
  end

  // Properties -------------------------------------------------------------------------------------

  // The bursts as the memory sees them. One is outstanding from the cycle in which its address is shown.
  logic held_q, fresh;                         // an address waited in the cycle before; a new one is shown
  logic [1:0] writes_q, writes_now, ended_q;   // the bursts, and those whose last beat has been taken
  logic [28:0] older_q, newer_q;               // where the bursts begin, in beats of 8 bytes
  // The data: the bursts whose last beat has not been taken, their beats, and the number of the beat in its burst.
  logic [1:0] open_q, open_now;
  logic [4:0] now_beats, first_q, first, second_q;
  logic [3:0] beat_q;
  // The transfer: where its next burst begins, the beats that no address has announced, and the bytes of the last beat.
  logic [28:0] next_q;
  logic [9:0] left_q;
  logic [9:0] ahead_q;                         // the beats that are read and that no address has announced
  logic [2:0] tail_q, lane;                    // 0 bytes stand for all 8. The number of the last lane
  logic [7:1] tail_lanes;                      // WSTRB of the last beat. Lane 0 is always in use
  logic cut_q;                                 // a beat with fewer than 8 bytes has been taken
  logic stopped_q;                             // the transfer had an error
  assign fresh      = awvalid && !held_q;
  assign writes_now = writes_q + {1'b0, fresh};
  assign now_beats  = awlen[4:0] + 5'd1;
  assign open_now   = open_q + {1'b0, fresh};
  assign first      = open_q == 2'd0 ? now_beats : first_q;
  assign lane       = tail_q - 3'd1;
  assign tail_lanes = {lane == 3'd7, lane >= 3'd6, lane >= 3'd5, lane >= 3'd4, lane >= 3'd3, lane >= 3'd2, lane >= 3'd1};

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      held_q    <= 1'b0;
      writes_q  <= 2'd0;
      ended_q   <= 2'd0;
      open_q    <= 2'd0;
      beat_q    <= 4'd0;
      left_q    <= 10'd0;
      tail_q    <= 3'd0;
      cut_q     <= 1'b0;
      ahead_q   <= 10'd0;
      stopped_q <= 1'b0;
    end else begin
      held_q   <= awvalid && !awready;
      writes_q <= writes_now - {1'b0, bvalid};
      ended_q  <= ended_q + {1'b0, wvalid && wready && wlast} - {1'b0, bvalid};
      open_q   <= open_now - {1'b0, wvalid && wready && wlast};
      if (wvalid && wready) beat_q <= wlast ? 4'd0 : beat_q + 4'd1;
      if (fresh) second_q <= now_beats;
      first_q  <= !(wvalid && wready && wlast) ? first : fresh ? now_beats : second_q;
      if (fresh && writes_q == {1'b0, bvalid}) older_q <= awaddr[31:3];
      else if (bvalid) older_q <= newer_q;
      if (fresh) newer_q <= awaddr[31:3];
      if (start) begin
        next_q    <= start_addr[31:3];
        left_q    <= start_beats;
        tail_q    <= len[2:0];
        cut_q     <= 1'b0;
        ahead_q   <= 10'd0;
        stopped_q <= 1'b0;
      end else begin
        if (fresh) next_q <= awaddr[31:3] + {24'd0, now_beats};
        if (fresh) left_q <= left_q - {5'd0, now_beats};
        if (wvalid && wready && wstrb != 8'hff) cut_q <= 1'b1;
        if (!fill_q) ahead_q <= ahead_q + (read_take ? {5'd0, read_beats} : 10'd0) - (fresh ? {5'd0, now_beats} : 10'd0);
        if (stop) stopped_q <= 1'b1;
      end
    end
  end

  am_start: assume property (@(posedge clk) rst_n && start |-> idle && !stop && len != 13'd0 && len <= 13'd4096);
  // The memory answers a burst after it has taken the address and the last beat.
  am_response: assume property (@(posedge clk) rst_n && bvalid |-> writes_q != {1'b0, held_q} && ended_q != 2'd0);

  // Section 5.5: the place and the form of each burst, and its last beat. A beat with fewer than 8 bytes is the last one
  // of the transfer: none comes after it, and it has been there when the transfer is complete.
  ap_place: assert property (@(posedge clk) rst_n && fresh |-> awaddr == {next_q, 3'd0});
  ap_form: assert property (@(posedge clk) rst_n && fresh |-> awlen <= 8'd15 && {1'b0, awaddr[11:3]} + {5'd0, now_beats} <= 10'd512);
  ap_last: assert property (@(posedge clk) rst_n && wvalid |-> wlast == ({1'b0, beat_q} + 5'd1 == first));
  ap_strobes: assert property (@(posedge clk) rst_n && wvalid |-> !cut_q && (wstrb == 8'hff || wlast && wstrb == {tail_lanes, 1'b1}));
  ap_complete: assert property (@(posedge clk) rst_n && idle && !stopped_q |-> left_q == 10'd0 && cut_q == (tail_q != 3'd0));
  // Section 2.3: the channels, their order and the bursts that are outstanding
  ap_aw_stays: assert property (@(posedge clk) rst_n && awvalid && !awready |=> !rst_n || awvalid && awaddr == $past(awaddr) && awlen == $past(awlen));
  ap_w_stays: assert property (@(posedge clk) rst_n && wvalid && !wready |=> !rst_n || wvalid && wdata == $past(wdata) && wstrb == $past(wstrb) && wlast == $past(wlast));
  ap_address_first: assert property (@(posedge clk) rst_n && wvalid |-> open_now != 2'd0);
  ap_two: assert property (@(posedge clk) rst_n |-> writes_now <= 2'd2);
  ap_idle: assert property (@(posedge clk) rst_n && idle |-> !awvalid && !wvalid && writes_q == 2'd0);
  // The data of a burst does not wait for AWREADY, and comes also after an error (section 6.2).
  ap_data: assert property (@(posedge clk) rst_n && !wvalid && open_now != 2'd0 && (fill_q || data_valid) |=> !rst_n || wvalid);
  // All beats of a burst of a COPY have been asked for before its address is shown, so that the burst can always end.
  ap_reads_first: assert property (@(posedge clk) rst_n && fresh && !fill_q |-> ahead_q >= {5'd0, now_beats});
  ap_stop: assert property (@(posedge clk) rst_n && stop |=> !rst_n || !fresh);
  ap_error: assert property (@(posedge clk) rst_n && error |-> error_addr == {older_q, 3'd0});

  cp_two: cover property (@(posedge clk) rst_n && writes_now == 2'd2);
  cp_cut: cover property (@(posedge clk) rst_n && fresh && now_beats != 5'd16 && {1'b0, awaddr[11:3]} + {5'd0, now_beats} == 10'd512 && left_q > {5'd0, now_beats});
  cp_tail: cover property (@(posedge clk) rst_n && wvalid && wstrb == 8'h7f);
  cp_stop: cover property (@(posedge clk) rst_n && stopped_q && wvalid);
  cp_error: cover property (@(posedge clk) rst_n && error && writes_now == 2'd2);
  cp_again: cover property (@(posedge clk) rst_n && start && stopped_q);

  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
