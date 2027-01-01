// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
module tb;
  logic clk = 0, rst_n = 0;
  axi4_if bus (.clk, .rst_n);
  initial begin
    #1;
    $fatal(1, "invalid profile survived time zero");
  end
endmodule
