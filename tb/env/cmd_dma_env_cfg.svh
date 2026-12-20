// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The settings of the environment, with those of its agents.
class cmd_dma_env_cfg extends uvm_object;
  virtual clk_rst_if clk_rst;
  apb_cfg            apb;
  axi4_mem_cfg       axi;
  irq_cfg            irq;

  int          num_sq = 2;             // NUM_SQ of the design
  bit          drops_allowed = 1'b0;   // a reset or an error may drop commands in this test
  // Cycles without a completion after which a test that waits for one gives up. The memory never waits longer
  // than 50 cycles before an answer, so a design that works is far below this limit
  int unsigned hang_limit = 20000;

  `uvm_object_utils(cmd_dma_env_cfg)

  function new(string name = "cmd_dma_env_cfg");
    super.new(name);
    apb = apb_cfg::type_id::create("apb");
    axi = axi4_mem_cfg::type_id::create("axi");
    irq = irq_cfg::type_id::create("irq");
  endfunction
endclass

// How software sets up the queues. The test changes what it needs and calls cmd_dma_host::start.
class cmd_dma_setup extends uvm_object;
  bit [31:0] sq_base[4] = '{32'h0020_0020, 32'h0021_0020, 32'h0022_0020, 32'h0023_0020};
  int        sq_entries[4] = '{16, 16, 16, 16};
  bit [3:0]  weight[4] = '{1, 1, 1, 1};
  bit [3:0]  sq_enable = '1;
  bit [31:0] cq_base = 32'h0010_0010;
  int        cq_entries = 16;
  bit        weighted = 1'b0;
  int        count = 1, timeout = 0;   // INT_COALESCE
  bit [3:0]  int_enable = '0;

  `uvm_object_utils(cmd_dma_setup)

  function new(string name = "cmd_dma_setup");
    super.new(name);
  endfunction
endclass
