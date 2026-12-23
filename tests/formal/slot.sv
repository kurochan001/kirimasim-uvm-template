// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Room for one word. It is the inner block of the small design in this directory.

module slot #(
  parameter int unsigned WIDTH = 8
) (
  input  logic             clk,
  input  logic             rst_n,
  input  logic             push,
  input  logic [WIDTH-1:0] wdata,
  input  logic             pop,
  input  logic             drop,    // empties the slot
  output logic [WIDTH-1:0] rdata,
  output logic             full
);

  always_ff @(posedge clk) begin
    if (!rst_n) full <= 1'b0;
    else full <= push || (full && !pop && !drop);
    if (push) rdata <= wdata;
  end

  // Properties -------------------------------------------------------------------------------------

  // The contract: what this block asks of the blocks around it. All ones is no word, so nobody pushes it.
  am_push: assume property (@(posedge clk) rst_n && push |-> !full || pop);
  am_word: assume property (@(posedge clk) rst_n && push |-> wdata != '1);
  am_pop: assume property (@(posedge clk) rst_n && pop |-> full);
  am_drop: assume property (@(posedge clk) rst_n && drop |->   // the three never meet
    !push && !pop);

  ap_kept: assert property (@(posedge clk) rst_n && full && !push && !pop && !drop |=> !rst_n || (full && rdata == $past(rdata)));

  cp_swap: cover property (@(posedge clk) rst_n && push && pop);
  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
