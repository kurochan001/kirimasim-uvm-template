// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A timer behind APB. STATUS.EXPIRED is set at the end of each period, and COUNT counts the periods.
module timer (
  input  logic        clk, rst_n,
  input  logic [7:0]  paddr,
  input  logic        psel, penable, pwrite,
  input  logic [31:0] pwdata,
  input  logic [3:0]  pstrb,
  output logic        pready,
  output logic [31:0] prdata,
  output logic        pslverr,
  output logic        irq
);
  logic        enable, ends;
  logic [15:0] period, cycles_q;
  logic [31:0] periods_q;

  timer_regs u_regs (
    .clk, .rst_n, .paddr, .psel, .penable, .pwrite, .pwdata, .pstrb, .pready, .prdata, .pslverr,
    .ctrl_enable_o(enable), .period_cycles_o(period),
    .status_expired_set_i(ends), .status_expired_o(irq), .status_expired_clear_o(), .count_periods_i(periods_q));

  assign ends = enable && cycles_q == period - 16'd1;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      cycles_q  <= 16'd0;
      periods_q <= 32'd0;
    end else begin
      cycles_q <= !enable || ends ? 16'd0 : cycles_q + 16'd1;
      if (ends) periods_q <= periods_q + 32'd1;
    end
  end
endmodule
