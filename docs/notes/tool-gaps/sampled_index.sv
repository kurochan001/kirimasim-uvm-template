// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G4: a bit select with a variable index inside a concurrent assertion.
module tb;
  bit clk;
  bit [3:0] value = 4'hf;
  bit [1:0] index;
  always #5 clk = !clk;
  ap_bit: assert property (@(posedge clk) value[index]);
  initial begin
    #50 $display("done");
    $finish;
  end
endmodule
