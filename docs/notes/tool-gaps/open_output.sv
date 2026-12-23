// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// G26 in docs/notes/tool-gaps.md: an output of an instance that is left open.
module open_output_child (input logic clk, input logic a, output logic q, output logic spare);
  always_ff @(posedge clk) begin
    q     <= a;
    spare <= !a;
  end
endmodule

module open_output (input logic clk, input logic a, output logic q);
  open_output_child u_child (.clk(clk), .a(a), .q(q), .spare());
  ap_q: assert property (@(posedge clk) a |=> q);
endmodule
