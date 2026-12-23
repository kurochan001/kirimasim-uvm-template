// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// G27 in docs/notes/tool-gaps.md: an output of an instance that is connected to several signals.
module split_output_child (input logic clk, input logic [1:0] a, output logic [1:0] q);
  always_ff @(posedge clk) q <= a;
endmodule

module split_output (input logic clk, input logic [1:0] a, output logic high, output logic low);
  split_output_child u_child (.clk(clk), .a(a), .q({high, low}));
  ap_high: assert property (@(posedge clk) a[1] |=> high);
endmodule
