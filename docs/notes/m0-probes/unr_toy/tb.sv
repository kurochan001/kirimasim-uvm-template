// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Never raises start, so that c_done is missed although the block can reach it.
module tb;
  logic clk = 1'b0, rst_n = 1'b0, start = 1'b0;
  logic [1:0] state;
  always #5 clk = ~clk;
  toy dut (.*);
  initial begin
    repeat (3) @(posedge clk);
    rst_n <= 1'b1;
    repeat (20) @(posedge clk);
    $finish;
  end
endmodule
