// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G8: $past with a third argument, which counts only the clock edges where it is true.
module tb;
  bit clk, gate, data, check_now;
  always #5 clk = !clk;
  // At the third edge the last gated sample is 1, but the immediately preceding sample is 0.
  ap_gate: assert property (@(posedge clk) check_now |-> $past(data, 1, gate) == 1'b1);
  cp_check: cover property (@(posedge clk) check_now);
  initial begin
    gate = 1; data = 1;
    @(negedge clk);
    gate = 0; data = 0;
    @(negedge clk);
    check_now = 1;
    @(negedge clk);
    $display("done");
    $finish;
  end
endmodule
