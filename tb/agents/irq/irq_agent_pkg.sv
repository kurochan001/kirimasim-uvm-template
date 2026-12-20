// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The interrupt agent: a monitor that publishes each edge of one line. It drives nothing, so it has no
// driver and no sequencer.
package irq_agent_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class irq_item extends uvm_sequence_item;
    bit          level;          // the new one
    int unsigned cycle;          // the first clock edge that samples the new level
    int unsigned lasted;         // cycles that the old level lasted
    bit          in_reset;       // the change came while rst_n was 0

    `uvm_object_utils(irq_item)

    function new(string name = "irq_item");
      super.new(name);
    endfunction

    virtual function string convert2string();
      return $sformatf("irq %0d at cycle %0d after %0d cycles%s", level, cycle, lasted, in_reset ? " in reset" : "");
    endfunction
  endclass

  class irq_cfg extends uvm_object;
    virtual irq_if vif;
    bit            coverage_on = 1'b1;
    bit            checks_on = 1'b1;

    `uvm_object_utils(irq_cfg)

    function new(string name = "irq_cfg");
      super.new(name);
    endfunction
  endclass

  class irq_monitor extends uvm_monitor;
    irq_cfg cfg;
    uvm_analysis_port #(irq_item) ap;
    bit level;                   // the last known level, 0 before the first reset

    `uvm_component_utils(irq_monitor)

    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
      int unsigned since = 0;
      irq_item t;
      forever begin
        @(cfg.vif.cb);
        if ($isunknown(cfg.vif.cb.irq)) begin
          // Before the first reset a design may give X. After it an unknown level is an error
          if (cfg.vif.cb.rst_n === 1'b1 && cfg.checks_on) `uvm_error("IRQ_UNKNOWN", "irq is X or Z")
        end else if (cfg.vif.cb.irq !== level) begin
          level = cfg.vif.cb.irq;
          t = irq_item::type_id::create("t");
          t.level = level; t.cycle = cfg.vif.cb.cycle; t.lasted = t.cycle - since; t.in_reset = cfg.vif.cb.rst_n !== 1'b1;
          since = t.cycle;
          `uvm_info("IRQ_SEEN", t.convert2string(), UVM_HIGH)
          ap.write(t);
        end
      end
    endtask
  endclass

  class irq_coverage extends uvm_subscriber #(irq_item);
    `uvm_component_utils(irq_coverage)

    covergroup cg_edge with function sample(bit level, int lasted);
      option.per_instance = 1;
      cp_level:  coverpoint level { bins falls = {0}; bins rises = {1}; }
      cp_lasted: coverpoint lasted { bins one = {1}; bins short = {[2:15]}; bins long = {[16:$]}; }
      x_edge:    cross cp_level, cp_lasted;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      cg_edge = new();
    endfunction

    virtual function void write(irq_item t);
      if (!t.in_reset) cg_edge.sample(t.level, int'(t.lasted));
    endfunction
  endclass

  // Needs a configuration named "cfg", with its virtual interface, from uvm_config_db
  class irq_agent extends uvm_agent;
    irq_cfg      cfg;
    irq_monitor  monitor;
    irq_coverage coverage;

    `uvm_component_utils(irq_agent)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(irq_cfg)::get(this, "", "cfg", cfg)) `uvm_fatal("CFG", "irq_agent has no cfg")
      if (cfg.vif == null) `uvm_fatal("CFG", "the cfg of irq_agent has no virtual interface")
      is_active = UVM_PASSIVE;
      cfg.vif.checks_on = cfg.checks_on;
      monitor = irq_monitor::type_id::create("monitor", this);
      monitor.cfg = cfg;
      if (cfg.coverage_on) coverage = irq_coverage::type_id::create("coverage", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      if (coverage != null) monitor.ap.connect(coverage.analysis_export);
    endfunction
  endclass
endpackage
