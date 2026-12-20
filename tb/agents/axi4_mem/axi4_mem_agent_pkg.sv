// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The AXI4 memory agent: a subordinate with a sparse memory, or a monitor alone.
package axi4_mem_agent_pkg;
  import uvm_pkg::*;
  import axi4_pkg::*;
  `include "uvm_macros.svh"
  `include "axi4_mem_item.svh"
  `include "axi4_memory.svh"
  `include "axi4_mem_cfg.svh"
  `include "axi4_mem_responder.svh"
  `include "axi4_mem_driver.svh"
  `include "axi4_mem_monitor.svh"
  `include "axi4_mem_coverage.svh"
  `include "axi4_mem_agent.svh"
endpackage
