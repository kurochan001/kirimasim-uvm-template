// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
module arb_chk #(parameter int N = 4) (input logic clk, rst_n, input logic [N-1:0] req, gnt);
  default clocking @(posedge clk); endclocking
  default disable iff (!rst_n);
  a_onehot: assert property ($onehot0(gnt));
  a_only_req: assert property ((gnt & ~req) == '0);
  c_grant: cover property (|gnt);
  c_all_never: cover property (req == '1 ##1 req == '1);  // the testbench never makes it
endmodule
bind arb arb_chk #(.N(N)) u_chk (.*);
