// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// G24: kirimasim-formal-native refuses an assignment to a part of a vector in always_comb.
module part_assignment (input logic clk, input logic rst_n, input logic a, output logic [7:0] q);
  always_comb begin
    q    = 8'h00;
    q[0] = a;
  end
  ap_low: assert property (@(posedge clk) rst_n |-> q[0] == a);
endmodule
