// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The design alone, with a value of NUM_SQ that it has to refuse. The builds with the key `fails` in tb/sim.toml use
// this top, because the testbench itself has no place for such a value.
module num_sq_top;
  logic clk = 1'b0, rst_n = 1'b0;
  cmd_dma_top #(.NUM_SQ(`CMD_DMA_NUM_SQ)) u_dut (.clk, .rst_n);
endmodule
