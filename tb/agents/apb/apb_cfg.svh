// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Settings of one agent. The environment fills them in and puts the object into the uvm_config_db as "cfg".
class apb_cfg extends uvm_object;
  `uvm_object_utils(apb_cfg)

  virtual apb_if vif;

  // Read once, in the build phase
  uvm_active_passive_enum is_active    = UVM_ACTIVE;
  apb_role_e              role        = APB_REQUESTER;
  bit                     coverage_on = 1'b1;
  // 0 turns off the assertions of the interface and every judgement of the monitor. The driver still reports
  // a transfer that it gives up. Two agents on one interface need the same value: the assertions are shared.
  bit                     checks_on   = 1'b1;

  // An active completer accepts naturally aligned words in this byte window.
  // A null memory gives this instance its own zero-filled memory.
  apb_memory memory;
  bit [31:0] base_addr = 0;
  longint unsigned size_bytes = 4096;

  // Sampled on the setup edge of each completer access.
  int unsigned wait_states = 0;
  bit force_error = 0;
  bit apply_on_error = 0;

  function bit valid_window();
    return base_addr <= APB_LAST && size_bytes != 0 &&
           size_bytes <= (64'd1 << APB_AW) - base_addr &&
           base_addr % APB_BYTES == 0 && size_bytes % APB_BYTES == 0;
  endfunction

  function bit mapped(bit [31:0] addr);
    return valid_window() && addr % APB_BYTES == 0 &&
           addr >= base_addr && addr < base_addr + size_bytes;
  endfunction

  // Read in each transfer, so that a test may change them between transfers
  int unsigned   max_wait_states = 64;   // one more wait state is an error
  apb_err_mode_e err_mode        = APB_ERR_UNEXPECTED;

  function new(string name = "apb_cfg");
    super.new(name);
  endfunction

endclass
