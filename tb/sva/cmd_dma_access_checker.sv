// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Which register accesses cmd_dma refuses, and when its error log changes. The rules are written from sections
// 4.1 to 4.3 and 6.2 of the specification and not from rtl/regs/cmd_dma_regs.toml, from which the register block
// is generated: an error in that file would otherwise be in both. cmd_dma_bind.sv attaches this module.
module cmd_dma_access_checker #(
  parameter int unsigned NUM_SQ = 2
) (
  input logic        clk, rst_n,
  input logic [11:0] paddr,
  input logic        psel, penable, pwrite, pslverr,
  input logic [31:0] pwdata,
  input logic [3:0]  pstrb,
  input logic        enable, busy,                       // CTRL.ENABLE and STATUS.BUSY
  input logic [8:0]  cq_entries,
  input logic [NUM_SQ-1:0][8:0] sq_entries,
  input logic        m_axi_rid, m_axi_rlast, m_axi_rvalid, m_axi_rready, m_axi_bvalid, m_axi_bready,
  input logic [1:0]  m_axi_rresp, m_axi_bresp,
  input logic        log_valid                           // ERR_INFO.VALID
);
  logic after_reset = 1'b1;                              // see cmd_dma_port_checker.sv
  always_ff @(posedge clk) after_reset <= !rst_n;

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n || after_reset);

  // APB-01: the refused accesses ----------------------------------------------------------------------------------

  logic       listed, in_limits, refused, idle;
  logic [1:0] queue;
  logic [8:0] entries;                                   // of the queue that the offset names
  assign idle  = !enable && !busy;
  assign queue = paddr[6:5];

  always_comb begin
    listed    = 1'b0;
    in_limits = 1'b1;
    entries   = 9'd0;
    for (int n = 0; n < int'(NUM_SQ); n++) if (int'(queue) == n) entries = sq_entries[n];
    case (paddr)
      12'h000, 12'h008, 12'h010, 12'h014, 12'h020, 12'h024, 12'h030, 12'h034, 12'h038, 12'h03c, 12'h04c: listed = 1'b1;
      12'h004: begin listed = 1'b1; in_limits = !pwdata[0] || enable || idle; end                                // CTRL
      12'h00c, 12'h040: begin listed = 1'b1; in_limits = idle; end                                               // ARB, CQ_BASE
      12'h018: begin listed = 1'b1; in_limits = idle && pwdata[7:0] != 8'd0; end                                 // INT_COALESCE
      12'h044: begin listed = 1'b1; in_limits = idle && pwdata[8:0] >= 9'd2 && pwdata[8:0] <= 9'd256; end        // CQ_SIZE
      12'h048: begin listed = 1'b1; in_limits = !idle && {1'b0, pwdata[7:0]} < cq_entries; end                   // CQ_HEAD
      default: if (paddr[11:7] == 5'b00010 && int'(queue) < int'(NUM_SQ)) case (paddr[4:0])
        5'h00: begin listed = 1'b1; in_limits = idle; end                                                        // SQ_BASE
        5'h04: begin listed = 1'b1; in_limits = idle && pwdata[8:0] >= 9'd2 && pwdata[8:0] <= 9'd256; end        // SQ_SIZE
        5'h0c: begin listed = 1'b1; in_limits = idle && pwdata[3:0] != 4'd0; end                                 // SQ_WEIGHT
        5'h10: begin listed = 1'b1; in_limits = enable && {1'b0, pwdata[7:0]} < entries; end                     // SQ_TAIL
        5'h08, 5'h14, 5'h18: listed = 1'b1;                                                                      // SQ_CTRL, SQ_HEAD, SQ_STATUS
        default: ;
      endcase
    endcase
    refused = !listed || pwrite && (pstrb != 4'hf || !in_limits);
  end

  ap_refusal: assert property (psel && penable |-> pslverr == refused)
    else $error("ap_refusal: PSLVERR does not follow the rules of section 4.1");

  // The reason of a refusal, each without the others. The last two are a value outside its range, and a register that
  // cannot be written at this time
  logic access, bad_value;
  assign access    = psel && penable;
  assign bad_value = access && pwrite && listed && pstrb == 4'hf && !in_limits;
  cp_no_register: cover property (access && paddr[1:0] == 2'd0 && !listed);
  cp_not_aligned: cover property (access && paddr[1:0] != 2'd0);
  cp_strobe: cover property (access && pwrite && listed && pstrb != 4'hf && in_limits);
  cp_while_idle: cover property (bad_value && idle);
  cp_while_enabled: cover property (bad_value && enable);
  cp_while_busy: cover property (bad_value && !enable && busy);

  // LOG-01: the log changes at the last beat of the read burst, and at the response of the write --------------------

  logic [1:0] bad_before;                                // an earlier beat of the burst with this ID had an error
  logic       read_fails, write_fails;
  assign read_fails  = m_axi_rvalid && m_axi_rready && m_axi_rlast && (m_axi_rresp[1] || bad_before[m_axi_rid]);
  assign write_fails = m_axi_bvalid && m_axi_bready && m_axi_bresp[1];

  always_ff @(posedge clk) begin
    if (!rst_n) bad_before <= 2'b00;
    else if (m_axi_rvalid && m_axi_rready) bad_before[m_axi_rid] <= !m_axi_rlast && (m_axi_rresp[1] || bad_before[m_axi_rid]);
  end

  ap_log_set: assert property (read_fails || write_fails |=> log_valid) else $error("ap_log_set: the log is empty in the cycle after an error");
  ap_log_cause: assert property ($rose(log_valid) |-> $past(read_fails || write_fails)) else $error("ap_log_cause: the log was filled without an error in the cycle before");
  cp_log_read: cover property (!log_valid && read_fails);
  cp_log_write: cover property (!log_valid && write_fails);
endmodule
