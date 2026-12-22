// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Keep SRC unaligned. +long_nop changes only LEN, from 0 to the first value above 4096.
module tb;
  logic clk = 0;
  logic valid = 1;
  logic [7:0] opcode = 0;
  logic [12:0] len;
  logic [31:0] src = 1, dst = '1;
  logic reads_data, writes_data;
  logic [7:0] status;

  cmd_dma_check dut (.*);

  initial begin
    len = $test$plusargs("long_nop") ? 13'd4097 : 13'd0;
    #5 clk = 1;
    #5 clk = 0;
    if (status !== 8'd0 || reads_data !== 1'b0 || writes_data !== 1'b0)
      $fatal(1, "NOP must return OK without reading or writing data");
    $finish;
  end
endmodule
