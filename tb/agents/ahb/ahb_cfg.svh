// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
class ahb_cfg extends uvm_object;
  `uvm_object_utils(ahb_cfg)

  virtual ahb_if vif;
  uvm_active_passive_enum is_active = UVM_PASSIVE;
  bit checks_on = 1;
  bit bus_view = 0;

  function new(string name = "ahb_cfg");
    super.new(name);
  endfunction
endclass
