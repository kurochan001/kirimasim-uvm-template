// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// UVM agent for an APB requester, completer or passive observer. Compile apb_if.sv and the UVM package first.
package apb_agent_pkg;

  import uvm_pkg::*;
  import apb_profile_pkg::*;
  `include "uvm_macros.svh"

  // What a completion says about the response of the completer.
  typedef enum {
    APB_ERR_UNEXPECTED,   // an error response is a UVM error
    APB_ERR_EXPECTED,     // a completion without an error response is a UVM error
    APB_ERR_TO_SEQ        // the agent says nothing: the sequence looks at the item
  } apb_err_mode_e;

  typedef enum {APB_REQUESTER, APB_COMPLETER} apb_role_e;
  `include "apb_memory.svh"
  `include "apb_cfg.svh"
  `include "apb_item.svh"
  `include "apb_sequencer.svh"
  `include "apb_driver.svh"
  `include "apb_monitor.svh"
  `include "apb_coverage.svh"
  `include "apb_completer.svh"
  `include "apb_agent.svh"
  `include "apb_base_seq.svh"
  `include "apb_write_seq.svh"
  `include "apb_read_seq.svh"
  `include "apb_random_seq.svh"
  `include "apb_reg_adapter.svh"
  `include "apb_reg_predictor.svh"

endpackage
