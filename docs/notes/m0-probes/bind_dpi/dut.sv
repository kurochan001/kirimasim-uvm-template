// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A small round-robin arbiter for the trial of bind, SVA, coverage and DPI-C.
module arb #(parameter int N = 4) (
  input  logic         clk, rst_n,
  input  logic [N-1:0] req,
  output logic [N-1:0] gnt
);
  logic [$clog2(N)-1:0] last;
  always_ff @(posedge clk)
    if (!rst_n) last <= '0;
    else for (int i = 0; i < N; i++) if (gnt[i]) last <= i[$clog2(N)-1:0];
  always_comb begin
    gnt = '0;
    for (int k = 1; k <= N; k++) begin
      automatic int idx = (int'(last) + k) % N;
      if (req[idx] && gnt == '0) gnt[idx] = 1'b1;
    end
  end
endmodule
