// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The virtual sequences of cmd_dma. Each test of cmd_dma_test_pkg runs one of them.
package cmd_dma_seq_pkg;
  import uvm_pkg::*;
  import tb_util_pkg::*;
  import axi4_pkg::*;
  import apb_agent_pkg::*;
  import axi4_mem_agent_pkg::*;
  import irq_agent_pkg::*;
  import cmd_dma_reg_pkg::*;
  import cmd_dma_model_pkg::*;
  import cmd_dma_env_pkg::*;
  `include "uvm_macros.svh"

  `include "cmd_dma_base_vseq.svh"
  `include "cmd_dma_command_vseqs.svh"
  `include "cmd_dma_queue_vseqs.svh"
  `include "cmd_dma_irq_vseqs.svh"
  `include "cmd_dma_error_vseqs.svh"
  `include "cmd_dma_register_vseqs.svh"
  `include "cmd_dma_arb_vseqs.svh"
  `include "cmd_dma_race_vseqs.svh"
  `include "cmd_dma_perf_vseqs.svh"
  `include "cmd_dma_coverage_vseqs.svh"
  `include "cmd_dma_edge_vseqs.svh"
endpackage
