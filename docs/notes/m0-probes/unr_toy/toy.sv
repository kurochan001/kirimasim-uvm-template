// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A toy block for the input form of kirimasim-unr: one clock, covers of one sample in the block itself.
module toy (input logic clk, rst_n, start, output logic [1:0] state);
  always_ff @(posedge clk)
    if (!rst_n) state <= 2'd0;
    else case (state)
      2'd0:    if (start) state <= 2'd1;
      2'd1:    state <= 2'd2;
      default: state <= 2'd0;
    endcase
  c_idle: cover property (@(posedge clk) state == 2'd0);
  c_done: cover property (@(posedge clk) state == 2'd2);
  c_never: cover property (@(posedge clk) state == 2'd3);
  c_step: cover property (@(posedge clk) state == 2'd1 ##1 state == 2'd2);
endmodule
