// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
class ahb_cfg extends uvm_object;
  `uvm_object_utils(ahb_cfg)

  virtual ahb_if vif;
  uvm_active_passive_enum is_active = UVM_PASSIVE;
  ahb_role_e role = AHB_SUBORDINATE;
  int unsigned max_stall_cycles = 0;   // manager watchdog, zero disables it
  bit bursts = 0;
  bit checks_on = 1;
  bit coverage_on = 1;
  bit bus_view = 0;

  // The active subordinate snapshots the response policy at address acceptance.
  bit [31:0] base_addr = 0;
  longint unsigned size_bytes = 1024;
  int unsigned wait_states = 0;
  bit force_error = 0;

  function bit valid_window();
    return size_bytes != 0 && size_bytes <= 64'h1_0000_0000 - base_addr;
  endfunction

  function bit mapped(bit [31:0] addr, bit [2:0] size);
    return valid_window() && size <= AHB_MAX_SIZE && addr >= base_addr &&
           (longint'(addr) + (64'd1 << size)) <= base_addr + size_bytes;
  endfunction

  function new(string name = "ahb_cfg");
    super.new(name);
  endfunction
endclass
