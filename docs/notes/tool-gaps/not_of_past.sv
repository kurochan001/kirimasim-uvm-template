// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G7: the negation of $past inside a concurrent assertion. $past(b) == 1'b0 works.
module tb;
  bit clk, a, b;
  always #5 clk = !clk;
  always @(negedge clk) b = !b;
  ap_toggles: assert property (@(posedge clk) a |-> !$past(b));
  initial begin
    #50 $display("done");
    $finish;
  end
endmodule
