// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Compile after axi4_pkg.sv and axi4_if.sv. No subordinate is required.
package axi4_manager_pkg;
  import uvm_pkg::*;
  import axi4_pkg::*;
  `include "uvm_macros.svh"

  class axi4_manager_cfg extends uvm_object;
    `uvm_object_utils(axi4_manager_cfg)
    virtual axi4_if vif;
    int unsigned max_outstanding = 8;
    bit checks_on = 1;
    bit pause_r, pause_b;

    function new(string name = "axi4_manager_cfg");
      super.new(name);
    endfunction
  endclass

  `include "axi4_manager_item.svh"
  `include "axi4_manager_sequences.svh"
  `include "axi4_manager_driver.svh"
  `include "axi4_manager.svh"
endpackage
