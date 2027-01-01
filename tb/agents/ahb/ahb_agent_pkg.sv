// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Compile ahb_if.sv before this package.
package ahb_agent_pkg;
  import uvm_pkg::*;
  import ahb_profile_pkg::*;
  `include "uvm_macros.svh"

  typedef enum {AHB_SUBORDINATE, AHB_MANAGER} ahb_role_e;
  `include "ahb_item.svh"
  `include "ahb_cfg.svh"
  `include "ahb_monitor.svh"
  `include "ahb_coverage.svh"
  `include "ahb_memory.svh"
  `include "ahb_responder.svh"
  `include "ahb_driver.svh"
  `include "ahb_sequences.svh"
  `include "ahb_reg_adapter.svh"
  `include "ahb_agent.svh"
endpackage
