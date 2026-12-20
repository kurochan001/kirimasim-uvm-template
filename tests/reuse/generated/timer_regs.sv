// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Generated from tests/reuse/timer_regs.toml by scripts/gen_regs.py. Do not edit.
//
// An APB4 completer without wait states. A write takes effect at the rising edge that ends the
// access phase. A refused access gives PSLVERR and changes nothing.

module timer_regs (
  input  logic        clk,
  input  logic        rst_n,
  input  logic [7:0]  paddr,
  input  logic        psel,
  input  logic        penable,
  input  logic        pwrite,
  input  logic [31:0] pwdata,
  input  logic [3:0]  pstrb,
  output logic        pready,
  output logic [31:0] prdata,
  output logic        pslverr,
  output logic        ctrl_enable_o,
  output logic [15:0] period_cycles_o,
  input  logic        status_expired_set_i,
  output logic        status_expired_o,
  output logic        status_expired_clear_o,
  input  logic [31:0] count_periods_i
);

  logic access, known, refused, write;
  logic [31:0] rdata;
  logic sel_id;
  logic sel_ctrl;
  logic sel_period;
  logic sel_status;
  logic sel_count;
  logic ctrl_enable_q;
  logic [15:0] period_cycles_q;
  logic status_expired_q;

  // while CTRL.ENABLE is 0
  wire cond_stopped = ~(ctrl_enable_q);

  always_comb begin
    sel_id = paddr == 8'h000;
    sel_ctrl = paddr == 8'h004;
    sel_period = paddr == 8'h008;
    sel_status = paddr == 8'h00c;
    sel_count = paddr == 8'h010;
  end

  assign access = psel & penable;
  assign known = sel_id
               | sel_ctrl
               | sel_period
               | sel_status
               | sel_count;

  // Every byte of a register is written at once.
  always_comb begin
    refused = !known || (pwrite && pstrb != 4'hf);
    if (pwrite && sel_period && (!cond_stopped || 32'(pwdata[15:0]) < 32'd1)) refused = 1'b1;
  end

  assign write   = access & pwrite & ~refused;
  assign pready  = 1'b1;
  assign pslverr = access & refused;
  assign prdata  = (access & ~pwrite & known) ? rdata : 32'h0;

  // Reserved bits and WO fields read as 0.
  always_comb begin
    rdata = 32'h0;
    if (sel_id) rdata[31:0] = 32'h71ae0001;
    if (sel_ctrl) rdata[0] = ctrl_enable_q;
    if (sel_period) rdata[15:0] = period_cycles_q;
    if (sel_status) rdata[0] = status_expired_q;
    if (sel_count) rdata[31:0] = count_periods_i;
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      ctrl_enable_q <= 1'h0;
      period_cycles_q <= 16'h64;
      status_expired_q <= 1'h0;
    end else begin
      if (write && sel_ctrl) ctrl_enable_q <= pwdata[0];
      if (write && sel_period) period_cycles_q <= pwdata[15:0];
      if (status_expired_set_i) status_expired_q <= 1'b1;
      else if (write && sel_status && pwdata[0]) status_expired_q <= 1'b0;
    end
  end

  assign ctrl_enable_o = ctrl_enable_q;
  assign period_cycles_o = period_cycles_q;
  assign status_expired_o = status_expired_q;
  assign status_expired_clear_o = write & sel_status & pwdata[0];

  // Properties -------------------------------------------------------------------------------------

  // The writes that take effect on the bits that a 1 clears. A set wins over a clear in the same cycle.
  logic to_status;
  assign to_status = psel && penable && pwrite && !pslverr && paddr == 8'h00c;

  ap_status_expired_set: assert property (@(posedge clk) rst_n && status_expired_set_i |=> !rst_n || status_expired_o);
  ap_status_expired_clear: assert property (@(posedge clk) rst_n && !status_expired_set_i && to_status && pwdata[0] |=> !rst_n || !status_expired_o);
  ap_status_expired_kept: assert property (@(posedge clk) rst_n && !status_expired_set_i && !(to_status && pwdata[0]) |=> !rst_n || status_expired_o == $past(status_expired_o));
  cp_status_expired_both: cover property (@(posedge clk) rst_n && status_expired_set_i && to_status && pwdata[0]);

  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
