// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Needs a configuration named "cfg", with its virtual interface, from uvm_config_db.
class axi4_mem_agent extends uvm_agent;
  axi4_mem_cfg       cfg;
  axi4_mem_monitor   monitor;
  axi4_mem_driver    driver;        // these three only when active
  axi4_mem_responder responder;
  axi4_memory        memory;
  axi4_mem_coverage  coverage;      // only when coverage_on

  `uvm_component_utils(axi4_mem_agent)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(axi4_mem_cfg)::get(this, "", "cfg", cfg) || cfg == null) `uvm_fatal("CFG", "axi4_mem_agent has no cfg")
    if (cfg.vif == null) `uvm_fatal("CFG", "the cfg of axi4_mem_agent has no virtual interface")
    is_active = cfg.is_active;
    cfg.vif.checks_on = cfg.checks_on;
    monitor = axi4_mem_monitor::type_id::create("monitor", this);
    monitor.cfg = cfg;
    if (cfg.coverage_on) coverage = axi4_mem_coverage::type_id::create("coverage", this);
    if (is_active == UVM_ACTIVE) begin
      if (cfg.vif.memory_bound) `uvm_fatal("AXI4_CONFIG", "an axi4_if can have only one active memory")
      cfg.vif.memory_bound = 1;
      memory = axi4_memory::type_id::create("memory", this);
      responder = axi4_mem_responder::type_id::create("responder", this);
      responder.cfg = cfg; responder.memory = memory;
      driver = axi4_mem_driver::type_id::create("driver", this);
      driver.cfg = cfg; driver.responder = responder;
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    if (coverage != null) monitor.ap.connect(coverage.analysis_export);
  endfunction

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    if (cfg.vif.checks_on != cfg.checks_on)
      `uvm_error("AXI4_CONFIG", "agents sharing an axi4_if must agree on checks_on")
  endfunction
endclass
