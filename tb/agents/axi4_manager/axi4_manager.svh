// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The manager drives requests only. Use an axi4_mem_agent in passive
// mode on the same interface to obtain independent public observations.
class axi4_manager extends uvm_agent;
  `uvm_component_utils(axi4_manager)
  axi4_manager_cfg cfg;
  axi4_manager_sequencer sequencer;
  axi4_manager_driver driver;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    if (!uvm_config_db #(axi4_manager_cfg)::get(this, "", "cfg", cfg) || cfg == null)
      `uvm_fatal("AXI4_CONFIG", "axi4_manager needs an axi4_manager_cfg named cfg")
    if (cfg.vif == null || !cfg.max_outstanding)
      `uvm_fatal("AXI4_CONFIG", "a manager needs a port and a positive outstanding limit")
    if (cfg.vif.manager_bound) `uvm_fatal("AXI4_CONFIG", "an axi4_if can have only one manager")
    cfg.vif.manager_bound = 1;
    cfg.vif.checks_on = cfg.checks_on;
    sequencer = axi4_manager_sequencer::type_id::create("sequencer", this);
    driver = axi4_manager_driver::type_id::create("driver", this);
    driver.cfg = cfg;
  endfunction

  function void connect_phase(uvm_phase phase);
    driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    if (cfg.vif.checks_on != cfg.checks_on)
      `uvm_error("AXI4_CONFIG", "agents sharing an axi4_if must agree on checks_on")
  endfunction
endclass
