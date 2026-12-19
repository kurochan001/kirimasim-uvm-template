// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A FIFO with one clock. rdata shows the oldest word while empty is 0.
//
// DEPTH is a power of 2. A push into a full FIFO and a pop from an empty one are ignored, and the
// assumptions below say that neither happens. clear empties the FIFO and wins over push and pop.

module sync_fifo #(
  parameter int unsigned WIDTH = 8,
  parameter int unsigned DEPTH = 4,
  localparam int unsigned AW = $clog2(DEPTH)
) (
  input  logic             clk,
  input  logic             rst_n,
  input  logic             clear,
  input  logic             push,
  input  logic [WIDTH-1:0] wdata,
  input  logic             pop,
  output logic [WIDTH-1:0] rdata,
  output logic [AW:0]      count,
  output logic             empty,
  output logic             full
);

  if (DEPTH < 2 || (1 << AW) != DEPTH) $error("sync_fifo: DEPTH is not a power of 2 from 2 on");

  logic [WIDTH-1:0] mem [DEPTH];
  logic [AW-1:0] rptr_q, wptr_q;
  logic [AW:0] count_q;
  logic do_push, do_pop;

  assign empty   = count_q == '0;
  assign full    = count_q[AW];
  assign do_push = push & ~full;
  assign do_pop  = pop & ~empty;
  assign rdata   = mem[rptr_q];
  assign count   = count_q;

  always_ff @(posedge clk) if (do_push) mem[wptr_q] <= wdata;

  always_ff @(posedge clk) begin
    if (!rst_n || clear) begin
      rptr_q  <= '0;
      wptr_q  <= '0;
      count_q <= '0;
    end else begin
      if (do_push) wptr_q <= wptr_q + 1'b1;
      if (do_pop) rptr_q <= rptr_q + 1'b1;
      if (do_push && !do_pop) count_q <= count_q + 1'b1;
      if (!do_push && do_pop) count_q <= count_q - 1'b1;
    end
  end

  // Properties -------------------------------------------------------------------------------------

  // One word is watched from its push to its pop: how many words stand before it, and its value.
  logic watch_q;
  logic [AW:0] before_q;
  logic [WIDTH-1:0] value_q;

  always_ff @(posedge clk) begin
    if (!rst_n || clear) begin
      watch_q <= 1'b0;
    end else if (!watch_q) begin
      watch_q  <= do_push;
      value_q  <= wdata;
      before_q <= do_pop ? count_q - 1'b1 : count_q;
    end else if (do_pop) begin
      watch_q  <= before_q != '0;
      before_q <= before_q - 1'b1;
    end
  end

  am_push: assume property (@(posedge clk) rst_n && !clear && push |-> !full);
  am_pop: assume property (@(posedge clk) rst_n && !clear && pop |-> !empty);

  ap_count: assert property (@(posedge clk) rst_n |-> !(full && empty));
  ap_pointers: assert property (@(posedge clk) rst_n |-> wptr_q == rptr_q + count_q[AW-1:0]);
  ap_order: assert property (@(posedge clk) rst_n && watch_q && before_q == '0 |-> !empty && rdata == value_q);

  cp_full: cover property (@(posedge clk) rst_n && full);
  cp_wrap: cover property (@(posedge clk) rst_n && !empty && wptr_q < rptr_q);
  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
