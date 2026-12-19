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

  sync_fifo #(.WIDTH(32), .DEPTH(2)) u_addresses (
    .clk, .rst_n, .clear(1'b0), .push(go), .wdata({burst_addr, 3'd0}), .pop(bvalid),
    .rdata(error_addr), .count(bursts), .empty(), .full());

  assign error      = bvalid && bresp[1];
  assign error_resp = bresp;

  // Data -------------------------------------------------------------------------------------------

  logic none, send, ends, final_burst;
  logic [4:0] beats;
  logic [4:0] sent_q;        // the beats of the burst that are out
  logic [7:0] lanes;

  // A burst enters here together with its address, so its data starts one cycle after AWVALID.
  sync_fifo #(.WIDTH(6), .DEPTH(2)) u_bursts (
    .clk, .rst_n, .clear(1'b0), .push(go), .wdata({burst_last, burst_beats}), .pop(send && ends),
    .rdata({final_burst, beats}), .count(), .empty(none), .full());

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
endmodule
