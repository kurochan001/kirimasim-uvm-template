// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The submission queues and the fetch of their commands (sections 5.2, 5.3 and 6.3 of the
// specification). One fetch is outstanding at most. The top level arbitrates and owns the read
// address channel.

module cmd_dma_fetch #(
  parameter int unsigned NUM_SQ = 2
) (
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic                    clear,        // CTRL.ENABLE changes from 0 to 1
  input  logic [NUM_SQ-1:0]       sq_enable,
  input  logic [NUM_SQ-1:0]       sq_rise,      // SQ_CTRL[n].ENABLE changes from 0 to 1
  input  logic [NUM_SQ-1:0][26:0] sq_base,
  input  logic [NUM_SQ-1:0][8:0]  sq_entries,
  input  logic [NUM_SQ-1:0]       tail_we,
  input  logic [7:0]              tail,
  output logic [NUM_SQ-1:0]       eligible,
  output logic [NUM_SQ-1:0][7:0]  head,
  output logic [NUM_SQ-1:0]       stopped,
  // The fetch: it begins in the cycle of take, and ends with the last beat
  input  logic                    take,
  input  logic [1:0]              take_sq,
  output logic [31:0]             take_addr,
  output logic                    active,
  input  logic                    rvalid,
  input  logic [63:0]             rdata,
  input  logic [1:0]              rresp,
  input  logic                    rlast,
  // The command, in the cycle of the last beat. With drop it is thrown away
  input  logic                    drop,
  output logic                    cmd_valid,
  output logic [1:0]              cmd_sq,
  output logic [7:0]              cmd_sq_head,
  output logic [7:0]              cmd_opcode,
  output logic [15:0]             cmd_cid,
  output logic [12:0]             cmd_len,
  output logic [31:0]             cmd_src,
  output logic [31:0]             cmd_dst,
  output logic [63:0]             cmd_pattern,
  output logic                    error,
  output logic [1:0]              error_resp,
  output logic [1:0]              error_sq,
  output logic [31:0]             error_addr
);

  logic [NUM_SQ-1:0][7:0] head_q, tail_q;
  logic [NUM_SQ-1:0] stopped_q;
  logic active_q, bad_q;
  logic [1:0] sq_q, resp_q, beat_q;
  logic [31:0] addr_q;
  logic [7:0] after;
  logic ends, bad;

  always_comb begin
    for (int n = 0; n < NUM_SQ; n++) eligible[n] = sq_enable[n] && !stopped_q[n] && head_q[n] != tail_q[n];
  end

  assign head      = head_q;
  assign stopped   = stopped_q;
  assign active    = active_q;
  assign take_addr = {sq_base[take_sq], 5'd0} + {19'd0, head_q[take_sq], 5'd0};
  assign after     = {1'b0, head_q[sq_q]} == sq_entries[sq_q] - 9'd1 ? 8'd0 : head_q[sq_q] + 8'd1;

  assign bad       = bad_q | rresp[1];
  assign ends      = active_q && rvalid && rlast;
  assign cmd_valid = ends && !bad && !drop;

  assign error      = ends && bad;
  assign error_resp = bad_q ? resp_q : rresp;
  assign error_sq   = sq_q;
  assign error_addr = addr_q;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      active_q <= 1'b0;
    end else if (take) begin
      active_q <= 1'b1;
      sq_q     <= take_sq;
      addr_q   <= take_addr;
      beat_q   <= 2'd0;
      bad_q    <= 1'b0;
    end else if (rvalid) begin
      beat_q <= beat_q + 2'd1;
      bad_q  <= bad;
      if (!bad_q) resp_q <= rresp;
      if (rlast) active_q <= 1'b0;
    end
  end

  // The first three beats wait here for the last one.
  always_ff @(posedge clk) begin
    if (rvalid && beat_q == 2'd0) begin
      cmd_opcode <= rdata[7:0];
      cmd_cid    <= rdata[31:16];
      cmd_len    <= rdata[44:32];
    end
    if (rvalid && beat_q == 2'd1) cmd_src <= rdata[31:0];
    if (rvalid && beat_q == 2'd2) cmd_dst <= rdata[31:0];
  end
  assign cmd_pattern = rdata;
  assign cmd_sq      = sq_q;
  assign cmd_sq_head = after;

  always_ff @(posedge clk) begin
    for (int n = 0; n < NUM_SQ; n++) begin
      if (!rst_n || clear) begin
        head_q[n]    <= 8'd0;
        tail_q[n]    <= 8'd0;
        stopped_q[n] <= 1'b0;
      end else begin
        if (tail_we[n]) tail_q[n] <= tail;
        if (cmd_valid && sq_q == 2'(n)) head_q[n] <= after;
        if (error && sq_q == 2'(n)) stopped_q[n] <= 1'b1;  // it wins over sq_rise
        else if (sq_rise[n]) stopped_q[n] <= 1'b0;
      end
    end
  end
endmodule
