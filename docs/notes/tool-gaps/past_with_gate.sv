// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G8: $past with a third argument, which counts only the clock edges where it is true.
module tb;
  bit clk, a, b;
  always #5 clk = !clk;
  always @(negedge clk) b = !b;
  ap_gate: assert property (@(posedge clk) a |-> $past(b, 1, a) == 1'b0);
  initial begin
    #50 $display("done");
    $finish;
  end
endmodule
