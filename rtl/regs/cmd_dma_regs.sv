// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Generated from rtl/regs/cmd_dma_regs.toml by scripts/gen_regs.py. Do not edit.
//
// An APB4 completer without wait states. A write takes effect at the rising edge that ends the
// access phase. A refused access gives PSLVERR and changes nothing.

module cmd_dma_regs #(
  parameter int unsigned NUM_SQ = 2
) (
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic [11:0]             paddr,
  input  logic                    psel,
  input  logic                    penable,
  input  logic                    pwrite,
  input  logic [31:0]             pwdata,
  input  logic [3:0]              pstrb,
  output logic                    pready,
  output logic [31:0]             prdata,
  output logic                    pslverr,
  output logic                    ctrl_enable_o,
  output logic                    ctrl_enable_rise_o,
  input  logic                    status_busy_i,
  input  logic                    status_cq_full_i,
  input  logic                    status_halted_i,
  output logic                    arb_mode_o,
  input  logic                    int_status_cpl_set_i,
  output logic                    int_status_cpl_o,
  output logic                    int_status_cpl_clear_o,
  input  logic                    int_status_cmd_err_set_i,
  output logic                    int_status_cmd_err_o,
  output logic                    int_status_cmd_err_clear_o,
  input  logic                    int_status_fetch_err_set_i,
  output logic                    int_status_fetch_err_o,
  output logic                    int_status_fetch_err_clear_o,
  input  logic                    int_status_cq_err_set_i,
  output logic                    int_status_cq_err_o,
  output logic                    int_status_cq_err_clear_o,
  output logic                    int_enable_cpl_o,
  output logic                    int_enable_cmd_err_o,
  output logic                    int_enable_fetch_err_o,
  output logic                    int_enable_cq_err_o,
  output logic [7:0]              int_coalesce_count_o,
  output logic [15:0]             int_coalesce_timeout_o,
  input  logic                    err_info_valid_set_i,
  output logic                    err_info_valid_o,
  output logic                    err_info_valid_clear_o,
  input  logic                    err_info_overflow_set_i,
  output logic                    err_info_overflow_o,
  output logic                    err_info_overflow_clear_o,
  input  logic [1:0]              err_info_place_i,
  input  logic [1:0]              err_info_resp_i,
  input  logic [1:0]              err_info_sq_i,
  input  logic [31:0]             err_addr_addr_i,
  input  logic [31:0]             stat_cpl_count_i,
  input  logic [31:0]             stat_bytes_count_i,
  input  logic [31:0]             stat_cycles_count_i,
  output logic                    stat_clear_clear_o,
  output logic                    stat_clear_clear_we_o,
  output logic [27:0]             cq_base_addr_o,
  output logic [8:0]              cq_size_entries_o,
  output logic [7:0]              cq_head_index_o,
  output logic                    cq_head_index_we_o,
  input  logic [7:0]              cq_tail_index_i,
  output logic [NUM_SQ-1:0][26:0] sq_base_addr_o,
  output logic [NUM_SQ-1:0][8:0]  sq_size_entries_o,
  output logic [NUM_SQ-1:0]       sq_ctrl_enable_o,
  output logic [NUM_SQ-1:0]       sq_ctrl_enable_rise_o,
  output logic [NUM_SQ-1:0][3:0]  sq_weight_weight_o,
  output logic [7:0]              sq_tail_index_o,
  output logic [NUM_SQ-1:0]       sq_tail_index_we_o,
  input  logic [NUM_SQ-1:0][7:0]  sq_head_index_i,
  input  logic [NUM_SQ-1:0]       sq_status_stopped_i
);

  logic access, known, refused, write;
  logic [31:0] rdata;
  logic sel_id;
  logic sel_ctrl;
  logic sel_status;
  logic sel_arb;
  logic sel_int_status;
  logic sel_int_enable;
  logic sel_int_coalesce;
  logic sel_err_info;
  logic sel_err_addr;
  logic sel_stat_cpl;
  logic sel_stat_bytes;
  logic sel_stat_cycles;
  logic sel_stat_clear;
  logic sel_cq_base;
  logic sel_cq_size;
  logic sel_cq_head;
  logic sel_cq_tail;
  logic [NUM_SQ-1:0] sel_sq_base;
  logic [NUM_SQ-1:0] sel_sq_size;
  logic [NUM_SQ-1:0] sel_sq_ctrl;
  logic [NUM_SQ-1:0] sel_sq_weight;
  logic [NUM_SQ-1:0] sel_sq_tail;
  logic [NUM_SQ-1:0] sel_sq_head;
  logic [NUM_SQ-1:0] sel_sq_status;
  logic ctrl_enable_q;
  logic arb_mode_q;
  logic int_status_cpl_q;
  logic int_status_cmd_err_q;
  logic int_status_fetch_err_q;
  logic int_status_cq_err_q;
  logic int_enable_cpl_q;
  logic int_enable_cmd_err_q;
  logic int_enable_fetch_err_q;
  logic int_enable_cq_err_q;
  logic [7:0] int_coalesce_count_q;
  logic [15:0] int_coalesce_timeout_q;
  logic err_info_valid_q;
  logic err_info_overflow_q;
  logic [27:0] cq_base_addr_q;
  logic [8:0] cq_size_entries_q;
  logic [NUM_SQ-1:0][26:0] sq_base_addr_q;
  logic [NUM_SQ-1:0][8:0] sq_size_entries_q;
  logic [NUM_SQ-1:0] sq_ctrl_enable_q;
  logic [NUM_SQ-1:0][3:0] sq_weight_weight_q;

  // while CTRL.ENABLE and STATUS.BUSY are 0
  wire cond_idle = ~(ctrl_enable_q | status_busy_i);

  // while CTRL.ENABLE is 1
  wire cond_enabled = ctrl_enable_q;

  // while CTRL.ENABLE or STATUS.BUSY is 1
  wire cond_active = ctrl_enable_q | status_busy_i;

  always_comb begin
    sel_id = paddr == 12'h000;
    sel_ctrl = paddr == 12'h004;
    sel_status = paddr == 12'h008;
    sel_arb = paddr == 12'h00c;
    sel_int_status = paddr == 12'h010;
    sel_int_enable = paddr == 12'h014;
    sel_int_coalesce = paddr == 12'h018;
    sel_err_info = paddr == 12'h020;
    sel_err_addr = paddr == 12'h024;
    sel_stat_cpl = paddr == 12'h030;
    sel_stat_bytes = paddr == 12'h034;
    sel_stat_cycles = paddr == 12'h038;
    sel_stat_clear = paddr == 12'h03c;
    sel_cq_base = paddr == 12'h040;
    sel_cq_size = paddr == 12'h044;
    sel_cq_head = paddr == 12'h048;
    sel_cq_tail = paddr == 12'h04c;
    for (int n = 0; n < NUM_SQ; n++) begin
      sel_sq_base[n] = paddr == 12'(256 + 32 * n);
      sel_sq_size[n] = paddr == 12'(260 + 32 * n);
      sel_sq_ctrl[n] = paddr == 12'(264 + 32 * n);
      sel_sq_weight[n] = paddr == 12'(268 + 32 * n);
      sel_sq_tail[n] = paddr == 12'(272 + 32 * n);
      sel_sq_head[n] = paddr == 12'(276 + 32 * n);
      sel_sq_status[n] = paddr == 12'(280 + 32 * n);
    end
  end

  assign access = psel & penable;
  assign known = sel_id
               | sel_ctrl
               | sel_status
               | sel_arb
               | sel_int_status
               | sel_int_enable
               | sel_int_coalesce
               | sel_err_info
               | sel_err_addr
               | sel_stat_cpl
               | sel_stat_bytes
               | sel_stat_cycles
               | sel_stat_clear
               | sel_cq_base
               | sel_cq_size
               | sel_cq_head
               | sel_cq_tail
               | (|sel_sq_base)
               | (|sel_sq_size)
               | (|sel_sq_ctrl)
               | (|sel_sq_weight)
               | (|sel_sq_tail)
               | (|sel_sq_head)
               | (|sel_sq_status);

  // Every byte of a register is written at once.
  always_comb begin
    refused = !known || (pwrite && pstrb != 4'hf);
    if (pwrite && sel_ctrl && ((pwdata[0] && !ctrl_enable_q && !cond_idle))) refused = 1'b1;
    if (pwrite && sel_arb && (!cond_idle)) refused = 1'b1;
    if (pwrite && sel_int_coalesce && (!cond_idle || 32'(pwdata[7:0]) < 32'd1)) refused = 1'b1;
    if (pwrite && sel_cq_base && (!cond_idle)) refused = 1'b1;
    if (pwrite && sel_cq_size && (!cond_idle || 32'(pwdata[8:0]) < 32'd2 || 32'(pwdata[8:0]) > 32'd256)) refused = 1'b1;
    if (pwrite && sel_cq_head && (!cond_active || 32'(pwdata[7:0]) >= 32'(cq_size_entries_q))) refused = 1'b1;
    for (int n = 0; n < NUM_SQ; n++) begin
      if (pwrite && sel_sq_base[n] && (!cond_idle)) refused = 1'b1;
      if (pwrite && sel_sq_size[n] && (!cond_idle || 32'(pwdata[8:0]) < 32'd2 || 32'(pwdata[8:0]) > 32'd256)) refused = 1'b1;
      if (pwrite && sel_sq_weight[n] && (!cond_idle || 32'(pwdata[3:0]) < 32'd1)) refused = 1'b1;
      if (pwrite && sel_sq_tail[n] && (!cond_enabled || 32'(pwdata[7:0]) >= 32'(sq_size_entries_q[n]))) refused = 1'b1;
    end
  end

  assign write   = access & pwrite & ~refused;
  assign pready  = 1'b1;
  assign pslverr = access & refused;
  assign prdata  = (access & ~pwrite & known) ? rdata : 32'h0;

  // Reserved bits and WO fields read as 0.
  always_comb begin
    rdata = 32'h0;
    if (sel_id) rdata[31:16] = 16'hcda0;
    if (sel_id) rdata[15:8] = 8'h1;
    if (sel_id) rdata[7:0] = 8'h2;
    if (sel_ctrl) rdata[0] = ctrl_enable_q;
    if (sel_status) rdata[0] = status_busy_i;
    if (sel_status) rdata[1] = status_cq_full_i;
    if (sel_status) rdata[2] = status_halted_i;
    if (sel_arb) rdata[0] = arb_mode_q;
    if (sel_int_status) rdata[0] = int_status_cpl_q;
    if (sel_int_status) rdata[1] = int_status_cmd_err_q;
    if (sel_int_status) rdata[2] = int_status_fetch_err_q;
    if (sel_int_status) rdata[3] = int_status_cq_err_q;
    if (sel_int_enable) rdata[0] = int_enable_cpl_q;
    if (sel_int_enable) rdata[1] = int_enable_cmd_err_q;
    if (sel_int_enable) rdata[2] = int_enable_fetch_err_q;
    if (sel_int_enable) rdata[3] = int_enable_cq_err_q;
    if (sel_int_coalesce) rdata[7:0] = int_coalesce_count_q;
    if (sel_int_coalesce) rdata[31:16] = int_coalesce_timeout_q;
    if (sel_err_info) rdata[0] = err_info_valid_q;
    if (sel_err_info) rdata[1] = err_info_overflow_q;
    if (sel_err_info) rdata[5:4] = err_info_place_i;
    if (sel_err_info) rdata[9:8] = err_info_resp_i;
    if (sel_err_info) rdata[13:12] = err_info_sq_i;
    if (sel_err_addr) rdata[31:0] = err_addr_addr_i;
    if (sel_stat_cpl) rdata[31:0] = stat_cpl_count_i;
    if (sel_stat_bytes) rdata[31:0] = stat_bytes_count_i;
    if (sel_stat_cycles) rdata[31:0] = stat_cycles_count_i;
    if (sel_cq_base) rdata[31:4] = cq_base_addr_q;
    if (sel_cq_size) rdata[8:0] = cq_size_entries_q;
    if (sel_cq_tail) rdata[7:0] = cq_tail_index_i;
    for (int n = 0; n < NUM_SQ; n++) begin
      if (sel_sq_base[n]) rdata[31:5] = sq_base_addr_q[n];
      if (sel_sq_size[n]) rdata[8:0] = sq_size_entries_q[n];
      if (sel_sq_ctrl[n]) rdata[0] = sq_ctrl_enable_q[n];
      if (sel_sq_weight[n]) rdata[3:0] = sq_weight_weight_q[n];
      if (sel_sq_head[n]) rdata[7:0] = sq_head_index_i[n];
      if (sel_sq_status[n]) rdata[0] = sq_status_stopped_i[n];
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      ctrl_enable_q <= 1'h0;
      arb_mode_q <= 1'h0;
      int_status_cpl_q <= 1'h0;
      int_status_cmd_err_q <= 1'h0;
      int_status_fetch_err_q <= 1'h0;
      int_status_cq_err_q <= 1'h0;
      int_enable_cpl_q <= 1'h0;
      int_enable_cmd_err_q <= 1'h0;
      int_enable_fetch_err_q <= 1'h0;
      int_enable_cq_err_q <= 1'h0;
      int_coalesce_count_q <= 8'h1;
      int_coalesce_timeout_q <= 16'h0;
      err_info_valid_q <= 1'h0;
      err_info_overflow_q <= 1'h0;
      cq_base_addr_q <= 28'h0;
      cq_size_entries_q <= 9'h2;
      for (int n = 0; n < NUM_SQ; n++) begin
        sq_base_addr_q[n] <= 27'h0;
        sq_size_entries_q[n] <= 9'h2;
        sq_ctrl_enable_q[n] <= 1'h0;
        sq_weight_weight_q[n] <= 4'h1;
      end
    end else begin
      if (write && sel_ctrl) ctrl_enable_q <= pwdata[0];
      if (write && sel_arb) arb_mode_q <= pwdata[0];
      if (int_status_cpl_set_i) int_status_cpl_q <= 1'b1;
      else if (write && sel_int_status && pwdata[0]) int_status_cpl_q <= 1'b0;
      if (int_status_cmd_err_set_i) int_status_cmd_err_q <= 1'b1;
      else if (write && sel_int_status && pwdata[1]) int_status_cmd_err_q <= 1'b0;
      if (int_status_fetch_err_set_i) int_status_fetch_err_q <= 1'b1;
      else if (write && sel_int_status && pwdata[2]) int_status_fetch_err_q <= 1'b0;
      if (int_status_cq_err_set_i) int_status_cq_err_q <= 1'b1;
      else if (write && sel_int_status && pwdata[3]) int_status_cq_err_q <= 1'b0;
      if (write && sel_int_enable) int_enable_cpl_q <= pwdata[0];
      if (write && sel_int_enable) int_enable_cmd_err_q <= pwdata[1];
      if (write && sel_int_enable) int_enable_fetch_err_q <= pwdata[2];
      if (write && sel_int_enable) int_enable_cq_err_q <= pwdata[3];
      if (write && sel_int_coalesce) int_coalesce_count_q <= pwdata[7:0];
      if (write && sel_int_coalesce) int_coalesce_timeout_q <= pwdata[31:16];
      if (err_info_valid_set_i) err_info_valid_q <= 1'b1;
      else if (write && sel_err_info && pwdata[0]) err_info_valid_q <= 1'b0;
      if (err_info_overflow_set_i) err_info_overflow_q <= 1'b1;
      else if (write && sel_err_info && pwdata[1]) err_info_overflow_q <= 1'b0;
      if (write && sel_cq_base) cq_base_addr_q <= pwdata[31:4];
      if (write && sel_cq_size) cq_size_entries_q <= pwdata[8:0];
      for (int n = 0; n < NUM_SQ; n++) begin
        if (write && sel_sq_base[n]) sq_base_addr_q[n] <= pwdata[31:5];
        if (write && sel_sq_size[n]) sq_size_entries_q[n] <= pwdata[8:0];
        if (write && sel_sq_ctrl[n]) sq_ctrl_enable_q[n] <= pwdata[0];
        if (write && sel_sq_weight[n]) sq_weight_weight_q[n] <= pwdata[3:0];
      end
    end
  end

  assign ctrl_enable_o = ctrl_enable_q;
  assign ctrl_enable_rise_o = write & sel_ctrl & pwdata[0] & ~ctrl_enable_q;
  assign arb_mode_o = arb_mode_q;
  assign int_status_cpl_o = int_status_cpl_q;
  assign int_status_cpl_clear_o = write & sel_int_status & pwdata[0];
  assign int_status_cmd_err_o = int_status_cmd_err_q;
  assign int_status_cmd_err_clear_o = write & sel_int_status & pwdata[1];
  assign int_status_fetch_err_o = int_status_fetch_err_q;
  assign int_status_fetch_err_clear_o = write & sel_int_status & pwdata[2];
  assign int_status_cq_err_o = int_status_cq_err_q;
  assign int_status_cq_err_clear_o = write & sel_int_status & pwdata[3];
  assign int_enable_cpl_o = int_enable_cpl_q;
  assign int_enable_cmd_err_o = int_enable_cmd_err_q;
  assign int_enable_fetch_err_o = int_enable_fetch_err_q;
  assign int_enable_cq_err_o = int_enable_cq_err_q;
  assign int_coalesce_count_o = int_coalesce_count_q;
  assign int_coalesce_timeout_o = int_coalesce_timeout_q;
  assign err_info_valid_o = err_info_valid_q;
  assign err_info_valid_clear_o = write & sel_err_info & pwdata[0];
  assign err_info_overflow_o = err_info_overflow_q;
  assign err_info_overflow_clear_o = write & sel_err_info & pwdata[1];
  assign stat_clear_clear_o = pwdata[0];
  assign stat_clear_clear_we_o = write & sel_stat_clear;
  assign cq_base_addr_o = cq_base_addr_q;
  assign cq_size_entries_o = cq_size_entries_q;
  assign cq_head_index_o = pwdata[7:0];
  assign cq_head_index_we_o = write & sel_cq_head;
  assign sq_base_addr_o = sq_base_addr_q;
  assign sq_size_entries_o = sq_size_entries_q;
  assign sq_ctrl_enable_o = sq_ctrl_enable_q;
  assign sq_ctrl_enable_rise_o = {NUM_SQ{write}} & sel_sq_ctrl & {NUM_SQ{pwdata[0]}} & ~sq_ctrl_enable_q;
  assign sq_weight_weight_o = sq_weight_weight_q;
  assign sq_tail_index_o = pwdata[7:0];
  assign sq_tail_index_we_o = {NUM_SQ{write}} & sel_sq_tail;

  // Properties -------------------------------------------------------------------------------------

  // The writes that take effect on the bits that a 1 clears. A set wins over a clear in the same cycle.
  logic to_int_status;
  assign to_int_status = psel && penable && pwrite && !pslverr && paddr == 12'h010;
  logic to_err_info;
  assign to_err_info = psel && penable && pwrite && !pslverr && paddr == 12'h020;

  ap_int_status_cpl_set: assert property (@(posedge clk) rst_n && int_status_cpl_set_i |=> !rst_n || int_status_cpl_o);
  ap_int_status_cpl_clear: assert property (@(posedge clk) rst_n && !int_status_cpl_set_i && to_int_status && pwdata[0] |=> !rst_n || !int_status_cpl_o);
  ap_int_status_cpl_kept: assert property (@(posedge clk) rst_n && !int_status_cpl_set_i && !(to_int_status && pwdata[0]) |=> !rst_n || int_status_cpl_o == $past(int_status_cpl_o));
  cp_int_status_cpl_both: cover property (@(posedge clk) rst_n && int_status_cpl_set_i && to_int_status && pwdata[0]);
  ap_int_status_cmd_err_set: assert property (@(posedge clk) rst_n && int_status_cmd_err_set_i |=> !rst_n || int_status_cmd_err_o);
  ap_int_status_cmd_err_clear: assert property (@(posedge clk) rst_n && !int_status_cmd_err_set_i && to_int_status && pwdata[1] |=> !rst_n || !int_status_cmd_err_o);
  ap_int_status_cmd_err_kept: assert property (@(posedge clk) rst_n && !int_status_cmd_err_set_i && !(to_int_status && pwdata[1]) |=> !rst_n || int_status_cmd_err_o == $past(int_status_cmd_err_o));
  cp_int_status_cmd_err_both: cover property (@(posedge clk) rst_n && int_status_cmd_err_set_i && to_int_status && pwdata[1]);
  ap_int_status_fetch_err_set: assert property (@(posedge clk) rst_n && int_status_fetch_err_set_i |=> !rst_n || int_status_fetch_err_o);
  ap_int_status_fetch_err_clear: assert property (@(posedge clk) rst_n && !int_status_fetch_err_set_i && to_int_status && pwdata[2] |=> !rst_n || !int_status_fetch_err_o);
  ap_int_status_fetch_err_kept: assert property (@(posedge clk) rst_n && !int_status_fetch_err_set_i && !(to_int_status && pwdata[2]) |=> !rst_n || int_status_fetch_err_o == $past(int_status_fetch_err_o));
  cp_int_status_fetch_err_both: cover property (@(posedge clk) rst_n && int_status_fetch_err_set_i && to_int_status && pwdata[2]);
  ap_int_status_cq_err_set: assert property (@(posedge clk) rst_n && int_status_cq_err_set_i |=> !rst_n || int_status_cq_err_o);
  ap_int_status_cq_err_clear: assert property (@(posedge clk) rst_n && !int_status_cq_err_set_i && to_int_status && pwdata[3] |=> !rst_n || !int_status_cq_err_o);
  ap_int_status_cq_err_kept: assert property (@(posedge clk) rst_n && !int_status_cq_err_set_i && !(to_int_status && pwdata[3]) |=> !rst_n || int_status_cq_err_o == $past(int_status_cq_err_o));
  cp_int_status_cq_err_both: cover property (@(posedge clk) rst_n && int_status_cq_err_set_i && to_int_status && pwdata[3]);

  ap_err_info_valid_set: assert property (@(posedge clk) rst_n && err_info_valid_set_i |=> !rst_n || err_info_valid_o);
  ap_err_info_valid_clear: assert property (@(posedge clk) rst_n && !err_info_valid_set_i && to_err_info && pwdata[0] |=> !rst_n || !err_info_valid_o);
  ap_err_info_valid_kept: assert property (@(posedge clk) rst_n && !err_info_valid_set_i && !(to_err_info && pwdata[0]) |=> !rst_n || err_info_valid_o == $past(err_info_valid_o));
  cp_err_info_valid_both: cover property (@(posedge clk) rst_n && err_info_valid_set_i && to_err_info && pwdata[0]);
  ap_err_info_overflow_set: assert property (@(posedge clk) rst_n && err_info_overflow_set_i |=> !rst_n || err_info_overflow_o);
  ap_err_info_overflow_clear: assert property (@(posedge clk) rst_n && !err_info_overflow_set_i && to_err_info && pwdata[1] |=> !rst_n || !err_info_overflow_o);
  ap_err_info_overflow_kept: assert property (@(posedge clk) rst_n && !err_info_overflow_set_i && !(to_err_info && pwdata[1]) |=> !rst_n || err_info_overflow_o == $past(err_info_overflow_o));
  cp_err_info_overflow_both: cover property (@(posedge clk) rst_n && err_info_overflow_set_i && to_err_info && pwdata[1]);

  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
