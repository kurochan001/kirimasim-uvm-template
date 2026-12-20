// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Where the virtual sequences run. It has no items of its own: it holds what a sequence needs to reach.
class cmd_dma_vsequencer extends uvm_sequencer #(uvm_sequence_item);
  `uvm_component_utils(cmd_dma_vsequencer)

  cmd_dma_env_cfg    cfg;
  cmd_dma_reg_block  regs;
  cmd_dma_host       host;
  cmd_dma_scoreboard scoreboard;
  cmd_dma_perf_monitor perf;
  apb_sequencer      apb;        // for accesses that the register model would not make
  irq_monitor        irq;
  tb_goals           goals;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass
