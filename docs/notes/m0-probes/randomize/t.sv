// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The randomization trial of M0: counts per bin, the 4 impossible cross bins excluded, and the
// 5 possible ones reached with directed values. The length field has 13 bits, so that 4096 fits.
package cmd_pkg;
  typedef enum bit [1:0] {READ, WRITE, FLUSH} op_e;

  class cmd;
    rand op_e       op;
    rand bit [12:0] len;
    rand bit [31:0] addr;
    constraint c_len { op == FLUSH -> len == 0; op != FLUSH -> len inside {[1:4096]}; }
    constraint c_align { addr[2:0] == 0; (addr & 32'hFFF) + len <= 4096; }

    covergroup cg;
      cp_op: coverpoint op;
      cp_len: coverpoint len { bins zero = {0}; bins short_len = {[1:64]}; bins long_len = {[65:4096]}; }
      x: cross cp_op, cp_len {
        ignore_bins flush_with_data = binsof(cp_op) intersect {FLUSH} && !binsof(cp_len.zero);
        ignore_bins data_without_length = binsof(cp_op) intersect {READ, WRITE} && binsof(cp_len.zero);
      }
    endgroup
    function new(); cg = new; endfunction

    function bit legal();
      return (op inside {READ, WRITE, FLUSH}) && ((op == FLUSH) == (len == 0)) && len <= 4096
             && addr[2:0] == 0 && (addr & 32'hFFF) + len <= 4096;
    endfunction
  endclass
endpackage

module tb;
  import cmd_pkg::*;
  int count[3][3];  // by operation, then by length class: zero, short, long

  function automatic int length_class(bit [12:0] len);
    return (len == 0) ? 0 : (len <= 64) ? 1 : 2;
  endfunction

  function automatic void sample(cmd c, string phase_name);
    if (!c.legal()) $error("%s: op=%s len=%0d addr=%h breaks the constraints", phase_name, c.op.name(), c.len, c.addr);
    count[c.op][length_class(c.len)]++;
    c.cg.sample();
  endfunction

  function automatic void show(cmd c, string phase_name);
    for (int o = 0; o < 3; o++)
      $display("BINS %s op=%0d zero=%0d short=%0d long=%0d", phase_name, o, count[o][0], count[o][1], count[o][2]);
    $display("COVERAGE %s %0.1f", phase_name, c.cg.get_inst_coverage());
  endfunction

  function automatic void directed(cmd c, op_e op, bit [12:0] len);
    c.op = op; c.len = len; c.addr = 32'h0001_0000;
    sample(c, "directed");
  endfunction

  initial begin
    automatic cmd c = new;
    repeat (200) begin
      if (!c.randomize()) $fatal(1, "randomize() failed");
      sample(c, "random");
    end
    show(c, "random");
    directed(c, FLUSH, 0);
    directed(c, READ, 1);   directed(c, READ, 64);   directed(c, READ, 65);   directed(c, READ, 4096);
    directed(c, WRITE, 1);  directed(c, WRITE, 64);  directed(c, WRITE, 65);  directed(c, WRITE, 4096);
    show(c, "directed");
    $finish;
  end
endmodule
