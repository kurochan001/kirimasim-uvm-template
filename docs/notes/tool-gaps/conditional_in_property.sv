// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G14: ?: inside a concurrent assertion, when --code-coverage=branch is given.
module tb;
  logic clk = 0, wide = 1;
  logic [3:0] count = 0;
  always #5 clk = !clk;
  always @(posedge clk) count <= count == 4'd5 ? 4'd0 : count + 4'd1;
  ap_limit: assert property (@(posedge clk) count <= (wide ? 4'd5 : 4'd3));
  initial begin
    #100 $display("done");
    $finish;
  end
endmodule
