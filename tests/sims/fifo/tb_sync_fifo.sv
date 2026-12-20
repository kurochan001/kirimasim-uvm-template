// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// sync_fifo alone, with random inputs that keep to its assumptions. Its own properties check it, and
// its outputs are compared with a queue.
module tb;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  function automatic bit chance(int percent);
    return int'($urandom_range(99)) < percent;
  endfunction

  logic clear = 1'b0, push = 1'b0, pop = 1'b0, empty, full;
  logic [7:0] wdata = '0, rdata;
  logic [2:0] count;
  sync_fifo #(.WIDTH(8), .DEPTH(4)) u_fifo (.clk, .rst_n, .clear, .push, .wdata, .pop, .rdata, .count, .empty, .full);

  // The share of the cycles with a push changes now and then, so that the FIFO fills up and runs empty.
  int bias = 50;
  always @(negedge clk) begin
    if (chance(2)) bias = chance(50) ? 80 : 20;
    clear = chance(2);
    push  = !full && chance(bias);
    pop   = !empty && chance(100 - bias);
    wdata = 8'($urandom);
  end

  logic [7:0] expected[$];
  int checks = 0;
  always @(posedge clk) begin
    if (rst_n) begin
      checks++;
      if (count !== 3'(expected.size()) || empty !== (expected.size() == 0) || full !== (expected.size() == 4))
        $error("FIFO_COUNT: count %0d, empty %b, full %b, expected %0d words", count, empty, full, expected.size());
      if (expected.size() != 0 && rdata !== expected[0]) $error("FIFO_DATA: %h, expected %h", rdata, expected[0]);
    end
    if (!rst_n || clear) expected.delete();
    else begin
      if (pop) void'(expected.pop_front());
      if (push) expected.push_back(wdata);
    end
  end

  initial begin
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    repeat (20000) @(negedge clk);
    $display("CHECKS %0d", checks);
    $finish;
  end
endmodule
