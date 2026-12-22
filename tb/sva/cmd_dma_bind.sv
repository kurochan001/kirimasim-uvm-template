// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Attaches the checkers to the design. Their instances stand inside it, so scripts/cov_report.py counts their
// code apart from that of the design.
bind cmd_dma_top cmd_dma_port_checker u_port_checker (
  .*, .int_status({entry_err_bit, fetch_err_bit, cmd_err_bit, cpl_bit}), .int_enable({entry_err_on, fetch_err_on, cmd_err_on, cpl_on}));
bind cmd_dma_top cmd_dma_access_checker #(.NUM_SQ(NUM_SQ)) u_access_checker (.*);
bind cmd_dma_top cmd_dma_state_checker #(.NUM_SQ(NUM_SQ)) u_state_checker (
  .*, .log_overflow(u_regs.err_info_overflow_o), .int_status({entry_err_bit, fetch_err_bit, cmd_err_bit, cpl_bit}),
  .int_enable({entry_err_on, fetch_err_on, cmd_err_on, cpl_on}));
bind cmd_dma_top cmd_dma_port_widths u_port_widths (.clk);
bind cmd_dma_top cmd_dma_stat_setter u_stat_setter ();     // no checker: a test sets the counters with it
