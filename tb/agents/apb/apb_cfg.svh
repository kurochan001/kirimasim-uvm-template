// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Settings of one agent. The environment fills them in and puts the object into the uvm_config_db as "cfg".
class apb_cfg extends uvm_object;
  `uvm_object_utils(apb_cfg)

  virtual apb_if vif;

  // Read once, in the build phase
  uvm_active_passive_enum is_active    = UVM_ACTIVE;
  bit                     coverage_on = 1'b1;
  // 0 turns off the assertions of the interface and every judgement of the monitor. The driver still reports
  // a transfer that it gives up. Two agents on one interface need the same value: the assertions are shared.
  bit                     checks_on   = 1'b1;

  // Read in each transfer, so that a test may change them between transfers
  int unsigned   max_wait_states = 64;   // one more wait state is an error
  apb_err_mode_e err_mode        = APB_ERR_UNEXPECTED;

  function new(string name = "apb_cfg");
    super.new(name);
  endfunction

endclass
