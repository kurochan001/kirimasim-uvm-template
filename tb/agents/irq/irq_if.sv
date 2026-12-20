// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One interrupt line. It may be a level or a pulse: nothing here says when it must change.
interface irq_if (input logic clk, input logic rst_n);
  logic irq;

  bit          checks_on = 1'b1;
  int unsigned cycle = 0;        // rising edges of clk since the start
  always @(posedge clk) cycle <= cycle + 1;

  clocking cb @(posedge clk);
    default input #1step;
    input rst_n, irq, cycle;
  endclocking

  // The disable condition looks at rst_n after the edge. At the last edge of a reset it is 1 again, while
  // the values that the rules see are still those of the reset. So the rules also wait for this bit.
  bit after_reset = 1'b1;        // the last edge of clk was in reset
  always @(posedge clk) after_reset <= rst_n !== 1'b1;

  default clocking cb;
  default disable iff (!rst_n || after_reset || !checks_on);

  ap_irq_known: assert property (!$isunknown(irq)) else $error("ap_irq_known: irq is X or Z");
endinterface
