// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
module tb;
  import "DPI-C" function int unsigned probe_crc32c_byte(input int unsigned crc, input byte unsigned data);

  logic clk = 1'b0, rst_n = 1'b0;
  logic [3:0] req, gnt;
  always #5 clk = ~clk;
  arb #(.N(4)) dut (.*);

  covergroup cg @(posedge clk);
    cp_gnt: coverpoint gnt { bins one[] = {1, 2, 4, 8}; bins none = {0}; }
  endgroup
  cg cg_i = new;

  initial begin
    automatic byte unsigned text[9] = '{"1", "2", "3", "4", "5", "6", "7", "8", "9"};
    automatic int unsigned crc = 32'hffffffff;
    foreach (text[i]) crc = probe_crc32c_byte(crc, text[i]);
    $display("crc=%h", ~crc);
    if (~crc !== 32'he3069283) $error("the CRC-32C check value of \"123456789\" is e3069283");

    req = '0;
    repeat (3) @(posedge clk);
    rst_n <= 1'b1;
    for (int i = 0; i < 48; i++) begin
      @(negedge clk);
      req = 4'(i % 15);  // every request except all four at once
    end
    $display("cov=%0.1f", cg_i.get_inst_coverage());
    $finish;
  end
endmodule
