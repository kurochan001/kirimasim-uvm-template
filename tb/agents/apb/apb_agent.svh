// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// An active agent drives one side of the bus. Every agent has the monitor and, if wanted, the coverage.
class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  apb_cfg                       cfg;
  apb_monitor                   monitor;
  apb_completer                completer;   // active completer only
  apb_sequencer                 sequencer;   // these two only for an active requester
  apb_driver                    driver;
  apb_coverage                  coverage;    // only when coverage_on
  uvm_analysis_port #(apb_item) ap;          // the transfers of the monitor

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    if (!uvm_config_db #(apb_cfg)::get(this, "", "cfg", cfg) || cfg == null) `uvm_fatal("CFG", "no apb_cfg with the name cfg")
    if (cfg.vif == null) `uvm_fatal("CFG", "the apb_cfg has no interface")
    is_active = cfg.is_active;
    cfg.vif.checks_on = cfg.checks_on;

    monitor = apb_monitor::type_id::create("monitor", this);
    monitor.cfg = cfg;
    if (cfg.coverage_on) coverage = apb_coverage::type_id::create("coverage", this);
    if (is_active == UVM_ACTIVE && cfg.role == APB_COMPLETER) begin
      if (cfg.vif.completer_bound) `uvm_fatal("CFG", "an apb_if can have only one active completer")
      if (!cfg.valid_window()) `uvm_fatal("CFG", "invalid APB address window or alignment")
      cfg.vif.completer_bound = 1;
      completer = apb_completer::type_id::create("completer", this);
      completer.cfg = cfg;
    end else if (is_active == UVM_ACTIVE) begin
      if (cfg.vif.requester_bound) `uvm_fatal("CFG", "an apb_if can have only one active requester")
      cfg.vif.requester_bound = 1;
      sequencer = apb_sequencer::type_id::create("sequencer", this);
      driver = apb_driver::type_id::create("driver", this);
      sequencer.cfg = cfg;
      driver.cfg = cfg;
    end
  endfunction

  function void connect_phase(uvm_phase phase);
    monitor.ap.connect(ap);
    if (coverage != null) monitor.ap.connect(coverage.analysis_export);
    if (driver != null) driver.seq_item_port.connect(sequencer.seq_item_export);
  endfunction

  // The last agent built on a shared bus wrote the assertion switch. Check every
  // agent's setting now, before the driver can suspend assertions for recovery.
  function void end_of_elaboration_phase(uvm_phase phase);
    if (cfg.vif.checks_on != cfg.checks_on)
      `uvm_error("APB_CHECKS", "all agents on the same apb_if must agree on checks_on")
  endfunction

endclass
