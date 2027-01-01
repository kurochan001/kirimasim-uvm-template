// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Instantiate the interface without UVM to isolate incompatible pin choices.
module tb;
  logic clk = 0, rst_n = 0;
  apb_if bus (.clk, .rst_n);
  initial #10 $finish;
endmodule
