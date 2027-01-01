// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
class ahb_agent extends uvm_agent;
  `uvm_component_utils(ahb_agent)

  ahb_cfg cfg;
  ahb_monitor monitor;
  uvm_analysis_port #(ahb_item) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    if (!uvm_config_db #(ahb_cfg)::get(this, "", "cfg", cfg) || cfg == null)
      `uvm_fatal("CFG", "ahb_agent needs an ahb_cfg named cfg")
    if (cfg.vif == null) `uvm_fatal("CFG", "ahb_cfg has no interface")
    is_active = cfg.is_active;
    if (is_active != UVM_PASSIVE) `uvm_fatal("CFG", "only passive AHB observation is configured")
    cfg.vif.checks_on = cfg.checks_on;
    cfg.vif.bus_view = cfg.bus_view;
    monitor = ahb_monitor::type_id::create("monitor", this);
    monitor.cfg = cfg;
  endfunction

  function void connect_phase(uvm_phase phase);
    monitor.ap.connect(ap);
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    if (cfg.vif.checks_on != cfg.checks_on || cfg.vif.bus_view != cfg.bus_view)
      `uvm_error("AHB_CONFIG", "agents on the same ahb_if must agree on checks_on and bus_view")
  endfunction
endclass
