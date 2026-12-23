// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The data reads of one command, with their CRC (sections 5.5, 5.6 and 6.2 of the specification).
//
// A burst for a COPY is asked for only when the FIFO has room for all of its beats, so the read data
// channel never has to wait. The top level owns the read address channel.

module cmd_dma_rd (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        start,
  input  logic [31:0] start_addr,
  input  logic [12:0] len,
  input  logic        store,        // the data goes to the writes of a COPY
  input  logic        stop,         // no new burst: the command had an error
  output logic        idle,         // nothing is left to ask for, and nothing is outstanding
  output logic        req,
  output logic [31:0] req_addr,
  output logic [4:0]  req_beats,
  input  logic        take,
  input  logic        rvalid,
  input  logic [63:0] rdata,
  input  logic [1:0]  rresp,
  input  logic        rlast,
  output logic [31:0] crc,
  output logic        data_valid,
  output logic [63:0] data,
  input  logic        data_pop,
  output logic        error,        // in the cycle of the last beat of a burst with an error
  output logic [1:0]  error_resp,
  output logic [31:0] error_addr
);

  logic [9:0] start_beats;
  logic burst_valid, burst_last;
  logic [28:0] burst_addr;

  assign start_beats = len[12:3] + {9'd0, |len[2:0]};

  cmd_dma_burst u_burst (
    .clk, .rst_n, .start, .start_addr(start_addr[31:3]), .start_beats, .stop, .next(take),
    .valid(burst_valid), .addr(burst_addr), .beats(req_beats), .last(burst_last));

  // Requests ---------------------------------------------------------------------------------------

  logic store_q;
  logic [2:0] rest_q;        // the bytes of the last beat, 0 for all 8
  logic [6:0] reserved_q;    // the places of the FIFO that hold data or wait for it
  logic [2:0] bursts;        // outstanding

  assign req      = burst_valid && !stop && (!store_q || reserved_q + {2'd0, req_beats} <= 7'd64);
  assign req_addr = {burst_addr, 3'd0};
  assign idle     = !burst_valid && bursts == 3'd0;

  always_ff @(posedge clk) begin
    if (!rst_n || start) reserved_q <= 7'd0;
    else if (store_q) reserved_q <= reserved_q + (take ? {2'd0, req_beats} : 7'd0) - {6'd0, data_pop};
    if (!rst_n) store_q <= 1'b0;
    else if (start) store_q <= store;
    if (start) rest_q <= len[2:0];
  end

  logic no_address, addresses_full;   // nobody reads them: G26 in docs/notes/tool-gaps.md

  sync_fifo #(.WIDTH(32), .DEPTH(4)) u_addresses (
    .clk, .rst_n, .clear(1'b0), .push(take), .wdata(req_addr), .pop(rvalid && rlast),
    .rdata(error_addr), .count(bursts), .empty(no_address), .full(addresses_full));

  // Data -------------------------------------------------------------------------------------------

  logic [9:0] left_q;        // the beats of the transfer that have not come yet
  logic bad_q;
  logic [1:0] resp_q;
  logic empty;
  logic [6:0] stored;        // nobody reads it, nor data_full
  logic data_full;

  sync_fifo #(.WIDTH(64), .DEPTH(64)) u_data (
    .clk, .rst_n, .clear(start), .push(rvalid && store_q), .wdata(rdata), .pop(data_pop),
    .rdata(data), .count(stored), .empty, .full(data_full));

  assign data_valid = !empty;
  assign error      = rvalid && rlast && (bad_q || rresp[1]);
  assign error_resp = bad_q ? resp_q : rresp;

  always_ff @(posedge clk) begin
    if (start) left_q <= start_beats;
    else if (rvalid) left_q <= left_q - 10'd1;
    if (!rst_n) bad_q <= 1'b0;
    else if (rvalid) bad_q <= !rlast && (bad_q || rresp[1]);
    if (rvalid && !bad_q) resp_q <= rresp;
  end

  // CRC --------------------------------------------------------------------------------------------

  logic [31:0] crc_q, crc_next;
  logic [2:0] bytes;   // of this beat, 0 for 8

  assign bytes = left_q == 10'd1 ? rest_q : 3'd0;

  cmd_dma_crc u_crc (.register(crc_q), .data(rdata), .bytes(bytes), .result(crc_next));

  always_ff @(posedge clk) begin
    if (start) crc_q <= 32'hffff_ffff;
    else if (rvalid) crc_q <= crc_next;
  end
  assign crc = ~crc_q;

  // Properties -------------------------------------------------------------------------------------

  // The bursts that are outstanding, the oldest one first: their number, their beats, where they begin, and the number of
  // the next beat in the oldest one.
  logic [2:0] reads_q, reads_left;
  logic [4:0] size0_q, size1_q, size2_q, size3_q;
  logic [3:0] beat_q;
  logic [28:0] place0_q, place1_q, place2_q, place3_q;
  logic ends;
  // The transfer: where its next burst begins, the beats that nobody has asked for, and the bytes of the last beat.
  logic [28:0] next_q;
  logic [9:0] ask_q;
  logic [12:0] rounded;      // its bits from 3 on are the beats of len bytes
  logic [2:0] tail_q;        // 0 stands for all 8
  logic last_beat;           // the beat that comes is the last one of the transfer
  logic copy_q;
  logic [6:0] promised_q;    // the beats of a COPY that have been asked for, and that nobody has taken out
  logic [6:0] kept_q;        // those of them that have come
  logic failed_q;            // a beat of the oldest burst had an error, and what the first of them brought
  logic [1:0] failed_resp_q;
  logic begun_q, stopped_q;  // a transfer has begun since the reset; the transfer had an error
  assign rounded    = len + 13'd7;
  assign ends       = rvalid && rlast;
  assign reads_left = reads_q - {2'd0, ends};
  assign last_beat  = rlast && reads_q == 3'd1 && ask_q == 10'd0;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      reads_q       <= 3'd0;
      size0_q       <= 5'd0;
      size1_q       <= 5'd0;
      size2_q       <= 5'd0;
      size3_q       <= 5'd0;
      beat_q        <= 4'd0;
      place0_q      <= 29'd0;
      place1_q      <= 29'd0;
      place2_q      <= 29'd0;
      place3_q      <= 29'd0;
      next_q        <= 29'd0;
      ask_q         <= 10'd0;
      tail_q        <= 3'd0;
      copy_q        <= 1'b0;
      promised_q    <= 7'd0;
      kept_q        <= 7'd0;
      failed_q      <= 1'b0;
      failed_resp_q <= 2'd0;
      begun_q       <= 1'b0;
      stopped_q     <= 1'b0;
    end else begin
      reads_q <= reads_left + {2'd0, take};
      size0_q <= take && reads_left == 3'd0 ? req_beats : ends ? size1_q : size0_q;
      size1_q <= take && reads_left == 3'd1 ? req_beats : ends ? size2_q : size1_q;
      size2_q <= take && reads_left == 3'd2 ? req_beats : ends ? size3_q : size2_q;
      size3_q <= take && reads_left == 3'd3 ? req_beats : size3_q;
      place0_q <= take && reads_left == 3'd0 ? req_addr[31:3] : ends ? place1_q : place0_q;
      place1_q <= take && reads_left == 3'd1 ? req_addr[31:3] : ends ? place2_q : place1_q;
      place2_q <= take && reads_left == 3'd2 ? req_addr[31:3] : ends ? place3_q : place2_q;
      place3_q <= take && reads_left == 3'd3 ? req_addr[31:3] : place3_q;
      if (rvalid) begin
        beat_q   <= rlast ? 4'd0 : beat_q + 4'd1;
        failed_q <= !rlast && (failed_q || rresp[1]);
        if (!failed_q) failed_resp_q <= rresp;
      end
      if (start) begin
        next_q     <= start_addr[31:3];
        ask_q      <= start_beats;
        tail_q     <= len[2:0];
        copy_q     <= store;
        promised_q <= 7'd0;
        kept_q     <= 7'd0;
        begun_q    <= 1'b1;
        stopped_q  <= 1'b0;
      end else begin
        if (take) next_q <= next_q + {24'd0, req_beats};
        if (take) ask_q <= ask_q - {5'd0, req_beats};
        if (copy_q) promised_q <= promised_q + (take ? {2'd0, req_beats} : 7'd0) - {6'd0, data_pop};
        if (copy_q) kept_q <= kept_q + {6'd0, rvalid} - {6'd0, data_pop};
        if (stop) stopped_q <= 1'b1;
      end
    end
  end

  am_start: assume property (@(posedge clk) rst_n && start |-> idle && !stop && len != 13'd0 && len <= 13'd4096);
  // The top level grants a request, and has at most 4 reads outstanding.
  am_take: assume property (@(posedge clk) rst_n && take |-> req && reads_q != 3'd4);
  // The memory answers the bursts in their order, each with its beats.
  am_beat: assume property (@(posedge clk) rst_n && rvalid |-> reads_q != 3'd0 && rlast == ({1'b0, beat_q} + 5'd1 == size0_q));
  am_pop: assume property (@(posedge clk) rst_n && data_pop |-> data_valid);

  // Section 5.5: the place and the form of each burst, and all of them together
  ap_beats: assert property (@(posedge clk) rst_n && start |-> start_beats == rounded[12:3]);
  ap_place: assert property (@(posedge clk) rst_n && req |-> req_addr == {next_q, 3'd0});
  ap_form: assert property (@(posedge clk) rst_n && req |-> req_beats != 5'd0 && req_beats <= 5'd16 && {1'b0, req_addr[11:3]} + {5'd0, req_beats} <= 10'd512);
  ap_complete: assert property (@(posedge clk) rst_n && idle && !stopped_q |-> ask_q == 10'd0);
  ap_idle: assert property (@(posedge clk) rst_n && idle |-> !req && reads_q == 3'd0);
  // RREADY is always 1, so there has to be room for all beats of a COPY that have been asked for.
  ap_room: assert property (@(posedge clk) rst_n && req && copy_q |-> {1'b0, promised_q} + {3'd0, req_beats} <= 8'd64);
  // Nothing but this room holds a burst back.
  ap_asks: assert property (@(posedge clk) rst_n && ask_q != 10'd0 && !stop && !stopped_q && (!copy_q || promised_q + {2'd0, req_beats} <= 7'd64) |-> req);
  // The writes get the beats of this transfer alone: none that an earlier one has left.
  ap_kept: assert property (@(posedge clk) rst_n |-> data_valid == (kept_q != 7'd0));
  // Section 5.6: the CRC begins anew, moves with the beats alone, and leaves out the bytes after the end of the source.
  // cmd_dma_crc_bytes shows the step itself.
  ap_crc_start: assert property (@(posedge clk) rst_n && start |=> !rst_n || crc == 32'd0);
  ap_crc_waits: assert property (@(posedge clk) rst_n && begun_q && !start && !rvalid |=> !rst_n || crc == $past(crc));
  ap_crc_bytes: assert property (@(posedge clk) rst_n && rvalid |-> bytes == (last_beat ? tail_q : 3'd0));
  // Sections 6.2 and 6.5: no burst after an error, and what the error log gets
  ap_stop: assert property (@(posedge clk) rst_n && (stop || stopped_q) |-> !req);
  ap_error: assert property (@(posedge clk) rst_n |-> error == (ends && (failed_q || rresp[1])));
  ap_error_addr: assert property (@(posedge clk) rst_n && error |-> error_addr == {place0_q, 3'd0});
  ap_error_resp: assert property (@(posedge clk) rst_n && error |-> error_resp == (failed_q ? failed_resp_q : rresp));

  cp_four: cover property (@(posedge clk) rst_n && reads_q == 3'd4);
  cp_no_room: cover property (@(posedge clk) rst_n && copy_q && !req && !stop && !stopped_q && ask_q != 10'd0);
  cp_tail: cover property (@(posedge clk) rst_n && rvalid && last_beat && tail_q == 3'd7);
  cp_error_early: cover property (@(posedge clk) rst_n && error && !rresp[1]);
  cp_error_more: cover property (@(posedge clk) rst_n && stopped_q && error);
  cp_left: cover property (@(posedge clk) rst_n && start && data_valid);

  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
