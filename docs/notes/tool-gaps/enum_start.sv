// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// G29 in docs/notes/tool-gaps.md: the start value of a register of an enumeration type in the replay of a counterexample.
module enum_start (input logic clk, input logic go, output logic busy);
  typedef enum logic [1:0] {IDLE, RUN, WAIT} state_t;
  state_t state_q;
  always_ff @(posedge clk) if (go) state_q <= RUN;
  assign busy = state_q == RUN;
  ap_go: assert property (@(posedge clk) go |=> !busy);   // wrong on purpose
endmodule
