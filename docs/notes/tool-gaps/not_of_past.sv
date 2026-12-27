// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G7: the negation of $past inside a concurrent assertion. $past(b) == 1'b0 works.
// b changes between two edges, so the negation of its last value is its present one.
module tb;
  bit clk, b;
  bit a = 1;
  always #5 clk = !clk;
  always @(negedge clk) b = !b;
  ap_toggles: assert property (@(posedge clk) a |=> !$past(b) == b);
  initial begin
    #50 $display("done");
    $finish;
  end
endmodule
