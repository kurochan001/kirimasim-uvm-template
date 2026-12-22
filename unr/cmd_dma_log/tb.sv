// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The testbench of the error log for kirimasim-unr. Without a plusarg it is idle after the reset, so that every way to a
// point comes from the checkers. With +events it logs errors at random. dv.py unr compares the conditions of
// toggles.toml with what the simulator counts in both runs.

module tb;
  logic clk = 1'b0, rst_n = 1'b0;
  logic valid = 1'b0, valid_clear = 1'b0;
  logic fetch_error = 1'b0, rd_error = 1'b0, wr_error = 1'b0, entry_error = 1'b0;
  logic [1:0] sq = 2'd0, fetch_sq = 2'd0, fetch_resp = 2'd0, rd_resp = 2'd0, bresp = 2'd0;
  logic [31:0] fetch_addr = 32'd0, rd_addr = 32'd0, wr_addr = 32'd0, entry_addr = 32'd0;
  logic valid_set, overflow_set;
  logic [1:0] place, resp, log_sq;
  logic [31:0] addr;

  cmd_dma_log dut (.*);

  always #5 clk = !clk;

  // The bit VALID of the registers: a set wins over a clear
  always_ff @(posedge clk) valid <= rst_n && (valid_set || (valid && !valid_clear));

  // At most one read and one write end with an error in a cycle
  task automatic events();
    int unsigned read = $urandom_range(5), write = $urandom_range(5);
    valid_clear = $urandom_range(2) == 0;
    fetch_error = read == 0;
    rd_error    = read == 1;
    wr_error    = write == 0;
    entry_error = write == 1;
    sq          = 2'($urandom);
    fetch_sq    = 2'($urandom);
    fetch_resp  = 2'($urandom);
    rd_resp     = 2'($urandom);
    bresp       = 2'($urandom);
    fetch_addr  = $urandom;
    rd_addr     = $urandom;
    wr_addr     = $urandom;
    entry_addr  = $urandom;
  endtask

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    if ($test$plusargs("events")) begin
      repeat (400) begin
        @(negedge clk);
        events();
      end
    end else begin
      repeat (4) @(negedge clk);
    end
    $finish;
  end
endmodule
