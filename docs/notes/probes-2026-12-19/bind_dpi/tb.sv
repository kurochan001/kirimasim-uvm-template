// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
module tb;
  import "DPI-C" function int unsigned ref_crc32c(int unsigned crc, int unsigned b);
  logic clk = 0, rst_n = 0; logic [3:0] req, gnt;
  always #5 clk = ~clk;
  arb #(.N(4)) dut (.*);
  covergroup cg @(posedge clk); cp_req: coverpoint req; cp_gnt: coverpoint gnt { bins one[] = {1,2,4,8}; bins none = {0}; } endgroup
  cg cg_i = new;
  initial begin
    automatic int unsigned c = 32'hFFFFFFFF;
    c = ref_crc32c(c, "1"); c = ref_crc32c(c, "2"); c = ref_crc32c(c, "3"); c = ref_crc32c(c, "4"); c = ref_crc32c(c, "5");
    c = ref_crc32c(c, "6"); c = ref_crc32c(c, "7"); c = ref_crc32c(c, "8"); c = ref_crc32c(c, "9");
    $display("crc32c=%h", ~c);
    req = 0; repeat (2) @(posedge clk); rst_n = 1;
    repeat (50) begin @(negedge clk); req = $urandom; end
    $display("cov=%0.1f", cg_i.get_inst_coverage());
    $finish;
  end
endmodule
