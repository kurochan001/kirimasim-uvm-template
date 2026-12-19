// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
class cmd;
  typedef enum bit [1:0] {READ, WRITE, FLUSH} op_e;
  rand op_e op; rand bit [11:0] len; rand bit [31:0] addr;
  constraint c_len { op == FLUSH -> len == 0; op != FLUSH -> len inside {[1:4096]}; }
  constraint c_align { addr[2:0] == 0; (addr & 32'hFFF) + len <= 4096; }
  covergroup cg; cp_op: coverpoint op; cp_len: coverpoint len { bins zero = {0}; bins short_len = {[1:64]}; bins long_len = {[65:4095]}; }
    x: cross cp_op, cp_len; endgroup
  function new(); cg = new; endfunction
endclass
module tb;
  initial begin
    automatic cmd c = new; automatic int ok = 1;
    repeat (200) begin
      if (!c.randomize()) ok = 0;
      if ((c.op == cmd::FLUSH) != (c.len == 0) || c.addr[2:0] != 0 || (c.addr & 32'hFFF) + c.len > 4096) ok = 0;
      c.cg.sample();
    end
    $display("ok=%0d cov=%0.1f", ok, c.cg.get_inst_coverage());
  end
endmodule
