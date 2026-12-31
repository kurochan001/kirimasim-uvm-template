// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
module tb_inputs;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  logic [31:0] ram [0:0];

  class t_image extends uvm_test;
    `uvm_component_utils(t_image)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual task run_phase(uvm_phase phase);
      string image;
      phase.raise_objection(this);
      if (!$value$plusargs("image=%s", image)) `uvm_fatal("IMAGE", "missing +image")
      $readmemh(image, ram);
      $display("IMAGE %08h", ram[0]);
      phase.drop_objection(this);
    endtask
  endclass

  initial run_test();
endmodule
