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
  bit [31:0] sq_base[4] = '{32'h001e_0020, 32'h001e_4020, 32'h001e_8020, 32'h001e_c020};
  int        sq_entries[4] = '{16, 16, 16, 16};
  bit [3:0]  weight[4] = '{1, 1, 1, 1};
  bit [3:0]  sq_enable = '1;
  bit [31:0] cq_base = 32'h001f_0010;
  int        cq_entries = 16;
  bit        weighted = 1'b0;
  int        count = 1, timeout = 0;   // INT_COALESCE
  bit [3:0]  int_enable = '0;

  `uvm_object_utils(cmd_dma_setup)

  // Each queue is in an area of 2 MiB of its own, so that the upper bits of the addresses differ from run to run. Data
  // is in the lower part of an area, see cmd_dma_host::place. randomize() takes its numbers from the generator of this
  // object, so the areas do not change what else a sequence draws. The first area, the last one and that of
  // cmd_dma_base_vseq::BAD are left out, because some tests name addresses there
  localparam bit [10:0] NO_AREA = 11'h180;
  rand bit [10:0] area[5];
  constraint c_area { foreach (area[n]) { area[n] inside {[1:2046]}; area[n] != NO_AREA; } }

  function new(string name = "cmd_dma_setup");
    super.new(name);
    if (!randomize()) `uvm_fatal("RANDOMIZE", "no areas for the queues")
    foreach (sq_base[n]) sq_base[n][31:21] = area[n];
    cq_base[31:21] = area[4];
  endfunction
endclass
