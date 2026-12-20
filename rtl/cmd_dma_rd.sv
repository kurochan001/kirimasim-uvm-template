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

  sync_fifo #(.WIDTH(32), .DEPTH(4)) u_addresses (
    .clk, .rst_n, .clear(1'b0), .push(take), .wdata(req_addr), .pop(rvalid && rlast),
    .rdata(error_addr), .count(bursts), .empty(), .full());

  // Data -------------------------------------------------------------------------------------------

  logic [9:0] left_q;        // the beats of the transfer that have not come yet
  logic bad_q;
  logic [1:0] resp_q;
  logic empty;

  sync_fifo #(.WIDTH(64), .DEPTH(64)) u_data (
    .clk, .rst_n, .clear(start), .push(rvalid && store_q), .wdata(rdata), .pop(data_pop),
    .rdata(data), .count(), .empty, .full());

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
endmodule
