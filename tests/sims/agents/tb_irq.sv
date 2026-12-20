// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The interrupt agent without a design. The test makes the edges and keeps its own record of them.
// "PART" lines say which labels and message IDs must be reported until the next one.
module tb;
  import uvm_pkg::*;
  import irq_agent_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;
  irq_if vif (.clk, .rst_n);
  int checks = 0;

  class t_irq extends uvm_test;
    `uvm_component_utils(t_irq)
    irq_agent agent;
    uvm_tlm_analysis_fifo #(irq_item) seen;
    int unsigned cycles[$];
    bit levels[$];

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      irq_cfg cfg = irq_cfg::type_id::create("cfg");
      cfg.vif = vif;
      uvm_config_db#(irq_cfg)::set(this, "agent", "cfg", cfg);
      agent = irq_agent::type_id::create("agent", this);
      seen = new("seen", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agent.monitor.ap.connect(seen.analysis_export);
    endfunction

    function void same(string what, longint got, longint expected);
      checks++;
      if (got !== expected) `uvm_error("CHECK", $sformatf("%s: got %0d, expected %0d", what, got, expected))
    endfunction

    // The new level is sampled first at the edge after the one at which it is driven
    task change(bit level, int after);
      repeat (after) @(posedge clk);
      vif.irq <= level;
      cycles.push_back(vif.cycle + 1); levels.push_back(level);
    endtask

    task run_phase(uvm_phase phase);
      irq_item t;
      int unsigned previous = 0;
      phase.raise_objection(this);
      repeat (3) @(posedge clk);                 // irq is X until here, in reset
      vif.irq <= 1'b0;
      @(posedge clk);
      rst_n <= 1'b1;
      for (int n = 0; n < 40; n++) change(!n[0], n < 4 ? 1 : $urandom_range(30, 1));
      change(1'b1, 5);
      repeat (4) @(posedge clk);
      rst_n <= 1'b0; vif.irq <= 1'b0;            // a reset ends the interrupt
      cycles.push_back(vif.cycle + 1); levels.push_back(1'b0);
      @(posedge clk);
      rst_n <= 1'b1;
      repeat (3) @(posedge clk);
      same("edges", seen.used(), cycles.size());
      foreach (cycles[n]) begin
        if (!seen.try_get(t)) break;
        same("cycle", t.cycle, cycles[n]);
        same("level", t.level, levels[n]);
        same("lasted", t.lasted, cycles[n] - previous);
        same("in reset", t.in_reset, n == int'(cycles.size()) - 1);
        previous = cycles[n];
      end
      same("coverage of the rising and falling edges", int'(agent.coverage.cg_edge.cp_level.get_inst_coverage()), 100);
      @(negedge clk) $display("PART unknown: ap_irq_known IRQ_UNKNOWN");
      vif.irq <= 1'bx;
      @(posedge clk);
      vif.irq <= 1'b0;
      @(negedge clk) $display("PART end:");
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      $display("CHECKS %0d", checks);
    endfunction
  endclass

  initial run_test();
endmodule
