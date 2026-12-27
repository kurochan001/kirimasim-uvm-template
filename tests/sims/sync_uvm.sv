// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The same latency checks as the standalone test, under the normal UVM verdict.
module tb_sync_top;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  bit done;
  tb #(.STANDALONE(0)) u_tb (.done);

  class t_sync extends uvm_test;
    `uvm_component_utils(t_sync)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      wait (done);
      phase.drop_objection(this);
    endtask
  endclass

  initial run_test();
endmodule
