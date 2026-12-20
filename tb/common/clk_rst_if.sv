// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The clock and the reset of a testbench with one clock of 10 ns. The reset is active low.
interface clk_rst_if;
  logic clk = 1'b0, rst_n = 1'b0;
  int unsigned cycle = 0;        // rising edges of clk since the start, as in the interfaces of the agents

  always #5 clk = ~clk;
  always @(posedge clk) cycle <= cycle + 1;

  // Holds rst_n at 0 for this many rising edges. It returns at the last of them, with rst_n at 1 after it
  task automatic reset(int edges = 2);
    rst_n <= 1'b0;
    repeat (edges) @(posedge clk);
    rst_n <= 1'b1;
  endtask

  // A pulse of rst_n between two rising edges. A synchronous reset must not see it
  task automatic glitch();
    @(posedge clk);
    #2 rst_n = 1'b0;
    #4 rst_n = 1'b1;
    @(posedge clk);
  endtask

  task automatic wait_cycles(int count);
    repeat (count) @(posedge clk);
  endtask
endinterface
