// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
class ahb_agent extends uvm_agent;
  `uvm_component_utils(ahb_agent)

  ahb_cfg cfg;
  ahb_monitor monitor;
  ahb_coverage coverage;
  ahb_responder responder;
  ahb_driver driver;
  ahb_sequencer sequencer;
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
    if (is_active == UVM_ACTIVE && cfg.role == AHB_MANAGER) begin
      if (!cfg.bus_view) `uvm_fatal("CFG", "an AHB manager needs the combined bus")
      if (cfg.vif.manager_bound) `uvm_fatal("CFG", "an ahb_if can have only one manager")
      cfg.vif.manager_bound = 1;
      sequencer = ahb_sequencer::type_id::create("sequencer", this);
      driver = ahb_driver::type_id::create("driver", this);
      driver.cfg = cfg;
    end else if (is_active == UVM_ACTIVE) begin
      if (cfg.bus_view) `uvm_fatal("CFG", "an AHB subordinate needs a local port")
      if (!cfg.valid_window()) `uvm_fatal("CFG", "AHB memory window is empty or exceeds the address space")
      if (cfg.vif.responder_bound) `uvm_fatal("CFG", "an ahb_if can have only one active subordinate")
      cfg.vif.responder_bound = 1;
      responder = ahb_responder::type_id::create("responder", this);
      responder.cfg = cfg;
    end
    cfg.vif.checks_on = cfg.checks_on;
    cfg.vif.bus_view = cfg.bus_view;
    cfg.vif.bursts = cfg.bursts;
    monitor = ahb_monitor::type_id::create("monitor", this);
    monitor.cfg = cfg;
    if (cfg.coverage_on) begin
      if (cfg.bursts) coverage = ahb_burst_coverage::type_id::create("coverage", this);
      else coverage = ahb_coverage::type_id::create("coverage", this);
    end
  endfunction

  function void connect_phase(uvm_phase phase);
    monitor.ap.connect(ap);
    if (coverage != null) monitor.ap.connect(coverage.analysis_export);
    if (driver != null) driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    if (cfg.vif.checks_on != cfg.checks_on || cfg.vif.bus_view != cfg.bus_view ||
        cfg.vif.bursts != cfg.bursts)
      `uvm_error("AHB_CONFIG", "agents on the same ahb_if must agree on checks_on, bus_view and bursts")
  endfunction
endclass
