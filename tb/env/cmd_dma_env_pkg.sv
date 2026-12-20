// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The environment of cmd_dma. Compile the agents, the register model and the reference model first.
package cmd_dma_env_pkg;
  import uvm_pkg::*;
  import tb_util_pkg::*;
  import axi4_pkg::*;
  import apb_agent_pkg::*;
  import axi4_mem_agent_pkg::*;
  import irq_agent_pkg::*;
  import cmd_dma_reg_pkg::*;
  import cmd_dma_model_pkg::*;
  `include "uvm_macros.svh"

  // The number of submission queues of this build. Without a value the design takes its own default, 2
`ifdef CMD_DMA_NUM_SQ
  localparam int NUM_SQ = `CMD_DMA_NUM_SQ;
`else
  localparam int NUM_SQ = 2;
`endif

  // Sections 5.4.2 and 5.7 of the specification
  localparam bit [7:0] NOP = 0, COPY = 1, FILL = 2, CRC = 3;
  localparam bit [7:0] OK = 0, INVALID_OPCODE = 1, INVALID_LENGTH = 2, INVALID_ADDRESS = 3, READ_ERROR = 4, WRITE_ERROR = 5;

  `uvm_analysis_imp_decl(_submitted)
  `uvm_analysis_imp_decl(_apb)
  `uvm_analysis_imp_decl(_request)
  `uvm_analysis_imp_decl(_burst)
  `uvm_analysis_imp_decl(_irq)

  `include "cmd_dma_item.svh"
  `include "cmd_dma_env_cfg.svh"
  `include "cmd_dma_scoreboard.svh"
  `include "cmd_dma_coverage.svh"
  `include "cmd_dma_perf_monitor.svh"
  `include "cmd_dma_host.svh"
  `include "cmd_dma_vsequencer.svh"
  `include "cmd_dma_env.svh"
endpackage
