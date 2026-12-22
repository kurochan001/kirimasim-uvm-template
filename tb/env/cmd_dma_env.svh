// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The environment of cmd_dma. Every test builds the same one, so that the coverage of two runs can be merged.
class cmd_dma_reg_predictor extends uvm_reg_predictor #(apb_item);
  `uvm_component_utils(cmd_dma_reg_predictor)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // UVM's predictor changes the mirror after a refused access too. Here the register kept its value
  virtual function void write(apb_item tr);
    if (tr.completed() && !tr.slverr) super.write(tr);
  endfunction
endclass

class cmd_dma_env extends uvm_env;
  `uvm_component_utils(cmd_dma_env)

  cmd_dma_env_cfg       cfg;
  apb_agent             apb;
  axi4_mem_agent        axi;
  irq_agent             irq;
  cmd_dma_reg_block     regs;
  apb_reg_adapter       adapter;
  cmd_dma_reg_predictor predictor;
  cmd_dma_host          host;
  cmd_dma_scoreboard    scoreboard;
  cmd_dma_coverage      coverage;
  cmd_dma_perf_monitor  perf;
  cmd_dma_vsequencer    vsequencer;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(cmd_dma_env_cfg)::get(this, "", "cfg", cfg)) `uvm_fatal("CFG", "cmd_dma_env has no cfg")
    uvm_config_db#(apb_cfg)::set(this, "apb", "cfg", cfg.apb);
    uvm_config_db#(axi4_mem_cfg)::set(this, "axi", "cfg", cfg.axi);
    uvm_config_db#(irq_cfg)::set(this, "irq", "cfg", cfg.irq);
    apb = apb_agent::type_id::create("apb", this);
    axi = axi4_mem_agent::type_id::create("axi", this);
    irq = irq_agent::type_id::create("irq", this);

    regs = cmd_dma_reg_block::type_id::create("regs");
    regs.num_sq = cfg.num_sq;
    regs.build();
    regs.exclude_from_bit_bash();
    adapter = apb_reg_adapter::type_id::create("adapter");
    adapter.supports_byte_enable = 1'b0;     // the registers of cmd_dma take whole words alone
    predictor = cmd_dma_reg_predictor::type_id::create("predictor", this);

    host = cmd_dma_host::type_id::create("host", this);
    scoreboard = cmd_dma_scoreboard::type_id::create("scoreboard", this);
    coverage = cmd_dma_coverage::type_id::create("coverage", this);
    perf = cmd_dma_perf_monitor::type_id::create("perf", this);
    vsequencer = cmd_dma_vsequencer::type_id::create("vsequencer", this);
    host.cfg = cfg; host.regs = regs;
    scoreboard.cfg = cfg;
    coverage.cfg = cfg; coverage.scoreboard = scoreboard;
    perf.cfg = cfg; perf.scoreboard = scoreboard;
    vsequencer.cfg = cfg; vsequencer.regs = regs; vsequencer.host = host; vsequencer.scoreboard = scoreboard;
    vsequencer.perf = perf;
    vsequencer.goals = tb_goals::type_id::create("goals");
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    // The mirror follows the bus, whoever drives it
    regs.default_map.set_sequencer(apb.sequencer, adapter);
    regs.default_map.set_auto_predict(0);
    predictor.map = regs.default_map;
    predictor.adapter = adapter;
    apb.ap.connect(predictor.bus_in);

    host.memory = axi.memory;
    vsequencer.apb = apb.sequencer;
    vsequencer.irq = irq.monitor;
    host.submitted.connect(scoreboard.submitted);
    apb.ap.connect(scoreboard.apb);
    axi.monitor.request_ap.connect(scoreboard.request);
    axi.monitor.ap.connect(scoreboard.burst);
    scoreboard.completed.connect(coverage.analysis_export);
    axi.monitor.ap.connect(coverage.burst);
    apb.ap.connect(coverage.apb);
    irq.monitor.ap.connect(coverage.irq);
    apb.ap.connect(perf.apb);
    axi.monitor.request_ap.connect(perf.request);
    axi.monitor.ap.connect(perf.burst);
    scoreboard.completed.connect(perf.completed);
  endfunction

  virtual function void report_phase(uvm_phase phase);
    host.ops.report();
    vsequencer.goals.report();
  endfunction
endclass
