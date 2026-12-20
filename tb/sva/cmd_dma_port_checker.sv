// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// What chapters 2 and 3 of the specification say about the ports of cmd_dma in every cycle. The rules of the
// buses themselves are in the interfaces of the agents. The comment above each group names its item of the
// verification plan, and the covers say that the cases of the item have occurred.
//
// cmd_dma_bind.sv attaches this module to the design. Arithmetic stands outside the properties, as kirimasim takes
// no function call and no ?: inside one (G6 and G14 in docs/notes/tool-gaps.md).
module cmd_dma_port_checker (
  input logic        clk, rst_n,
  input logic        psel, penable, pwrite, pready, pslverr,
  input logic [31:0] prdata,
  input logic        m_axi_arid, m_axi_arvalid, m_axi_arready,
  input logic [31:0] m_axi_araddr,
  input logic [7:0]  m_axi_arlen,
  input logic [2:0]  m_axi_arsize, m_axi_arprot,
  input logic [1:0]  m_axi_arburst,
  input logic [3:0]  m_axi_arcache,
  input logic        m_axi_rid, m_axi_rlast, m_axi_rvalid, m_axi_rready,
  input logic        m_axi_awid, m_axi_awvalid, m_axi_awready,
  input logic [31:0] m_axi_awaddr,
  input logic [7:0]  m_axi_awlen,
  input logic [2:0]  m_axi_awsize, m_axi_awprot,
  input logic [1:0]  m_axi_awburst,
  input logic [3:0]  m_axi_awcache,
  input logic [63:0] m_axi_wdata,
  input logic [7:0]  m_axi_wstrb,
  input logic        m_axi_wlast, m_axi_wvalid, m_axi_wready,
  input logic        m_axi_bvalid, m_axi_bready,
  input logic        irq,
  input logic [3:0]  int_status, int_enable        // CPL, CMD_ERR, FETCH_ERR, CQ_ERR from bit 0 on
);
  // At the last edge of a reset the disable condition sees rst_n at 1 again, while the sampled values are still
  // those of the reset. So the properties also wait for this bit.
  logic after_reset = 1'b1;
  always_ff @(posedge clk) after_reset <= !rst_n;

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n || after_reset);

  // APB-01: the answers of the register bus ---------------------------------------------------------------------

  ap_pready: assert property (disable iff (1'b0) pready) else $error("ap_pready: PREADY is not 1");
  ap_pslverr: assert property (pslverr |-> psel && penable) else $error("ap_pslverr: PSLVERR is 1 outside an access phase");
  ap_prdata: assert property (!(psel && penable && !pwrite && !pslverr) |-> prdata == 32'd0)
    else $error("ap_prdata: PRDATA is not 0 outside the access phase of a read that is accepted");
  cp_refused_read: cover property (psel && penable && !pwrite && pslverr);
  cp_refused_write: cover property (psel && penable && pwrite && pslverr);
  cp_read_value: cover property (psel && penable && !pwrite && !pslverr && prdata != 32'd0);
  cp_setup: cover property (psel && !penable);
  cp_idle: cover property (!psel);

  // RST-03: the outputs after an edge in reset -------------------------------------------------------------------

  ap_reset_outputs: assert property (disable iff (1'b0) !rst_n |=> {m_axi_arvalid, m_axi_awvalid, m_axi_wvalid, irq, pslverr, prdata} == '0 && pready)
    else $error("ap_reset_outputs: an output has not its reset value after a clock edge in reset");
  cp_reset_arvalid: cover property (disable iff (1'b0) $fell(rst_n) && m_axi_arvalid);
  cp_reset_awvalid: cover property (disable iff (1'b0) $fell(rst_n) && m_axi_awvalid);
  cp_reset_wvalid: cover property (disable iff (1'b0) $fell(rst_n) && m_axi_wvalid);
  cp_reset_irq: cover property (disable iff (1'b0) $fell(rst_n) && irq);
  cp_reset_pslverr: cover property (disable iff (1'b0) $fell(rst_n) && pslverr);
  cp_reset_prdata: cover property (disable iff (1'b0) $fell(rst_n) && prdata != 32'd0);

  // AXI-01: the fixed values of the address channels --------------------------------------------------------------

  ap_ar_fixed: assert property (m_axi_arvalid |-> {m_axi_arsize, m_axi_arburst, m_axi_arcache, m_axi_arprot} == {3'd3, 2'd1, 4'd3, 3'd2})
    else $error("ap_ar_fixed: ARSIZE, ARBURST, ARCACHE or ARPROT has another value than 3, 1, 3 and 2");
  ap_aw_fixed: assert property (m_axi_awvalid |-> {m_axi_awsize, m_axi_awburst, m_axi_awcache, m_axi_awprot} == {3'd3, 2'd1, 4'd3, 3'd2})
    else $error("ap_aw_fixed: AWSIZE, AWBURST, AWCACHE or AWPROT has another value than 3, 1, 3 and 2");
  cp_fetch: cover property (m_axi_arvalid && m_axi_arid == 1'b0);
  cp_data_read: cover property (m_axi_arvalid && m_axi_arid == 1'b1);
  cp_entry: cover property (m_axi_awvalid && m_axi_awid == 1'b0);
  cp_data_write: cover property (m_axi_awvalid && m_axi_awid == 1'b1);

  // AXI-03: valid and its signals until the handshake -------------------------------------------------------------

  logic [7:0] ar_waits, aw_waits, w_waits;         // cycles with valid 1 and ready 0 before this one
  always_ff @(posedge clk) begin
    ar_waits <= !rst_n || !m_axi_arvalid || m_axi_arready ? 8'd0 : ar_waits + 8'(ar_waits != 8'hff);
    aw_waits <= !rst_n || !m_axi_awvalid || m_axi_awready ? 8'd0 : aw_waits + 8'(aw_waits != 8'hff);
    w_waits  <= !rst_n || !m_axi_wvalid || m_axi_wready ? 8'd0 : w_waits + 8'(w_waits != 8'hff);
  end

  ap_ar_stays: assert property (m_axi_arvalid && !m_axi_arready |=> m_axi_arvalid && $stable({m_axi_arid, m_axi_araddr, m_axi_arlen, m_axi_arsize, m_axi_arburst, m_axi_arcache, m_axi_arprot}))
    else $error("ap_ar_stays: the read address channel changed before its handshake");
  ap_aw_stays: assert property (m_axi_awvalid && !m_axi_awready |=> m_axi_awvalid && $stable({m_axi_awid, m_axi_awaddr, m_axi_awlen, m_axi_awsize, m_axi_awburst, m_axi_awcache, m_axi_awprot}))
    else $error("ap_aw_stays: the write address channel changed before its handshake");
  ap_w_stays: assert property (m_axi_wvalid && !m_axi_wready |=> m_axi_wvalid && $stable({m_axi_wdata, m_axi_wstrb, m_axi_wlast}))
    else $error("ap_w_stays: the write data channel changed before its handshake");
  cp_ar_waited: cover property (ar_waits == 8'd1);
  cp_aw_waited: cover property (aw_waits == 8'd1);
  cp_w_waited: cover property (w_waits == 8'd1);
  cp_ar_waited_10: cover property (ar_waits == 8'd10);
  cp_aw_waited_10: cover property (aw_waits == 8'd10);
  cp_w_waited_10: cover property (w_waits == 8'd10);
  cp_partial_waited: cover property (m_axi_wvalid && !m_axi_wready && m_axi_wstrb != 8'hff);

  // AXI-05 to AXI-07: the form, the order and the number of the bursts --------------------------------------------

  logic ar_taken, aw_taken, w_taken, read_ends, write_ends;
  assign ar_taken   = m_axi_arvalid && m_axi_arready;
  assign aw_taken   = m_axi_awvalid && m_axi_awready;
  assign w_taken    = m_axi_wvalid && m_axi_wready;
  assign read_ends  = m_axi_rvalid && m_axi_rready && m_axi_rlast;
  assign write_ends = m_axi_bvalid && m_axi_bready;

  // Bursts whose address was taken and which have not ended. A burst whose address still waits counts as well
  logic [3:0] reads, writes, reads_now, writes_now, to_send;   // to_send: the last beat of their data is not taken
  logic       fetch, fetch_now;                                // one of the reads is a fetch
  logic [7:0] lens[4], w_len, w_beat;                          // the lengths of the bursts of to_send, the oldest first
  assign reads_now  = reads + 4'(m_axi_arvalid);
  assign writes_now = writes + 4'(m_axi_awvalid);
  assign fetch_now  = fetch || m_axi_arvalid && m_axi_arid == 1'b0;
  assign w_len      = to_send == 4'd0 ? m_axi_awlen : lens[0];

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      reads <= 4'd0; writes <= 4'd0; to_send <= 4'd0; fetch <= 1'b0; w_beat <= 8'd0;
    end else begin
      reads   <= reads + 4'(ar_taken) - 4'(read_ends);
      writes  <= writes + 4'(aw_taken) - 4'(write_ends);
      if (ar_taken && m_axi_arid == 1'b0) fetch <= 1'b1;
      else if (read_ends && m_axi_rid == 1'b0) fetch <= 1'b0;
      if (w_taken) w_beat <= m_axi_wlast ? 8'd0 : w_beat + 8'd1;
      to_send <= to_send + 4'(aw_taken) - 4'(w_taken && m_axi_wlast);
      if (w_taken && m_axi_wlast) for (int k = 0; k < 3; k++) lens[k] <= lens[k+1];
      if (aw_taken) lens[2'(to_send - 4'(w_taken && m_axi_wlast))] <= m_axi_awlen;
    end
  end

  // The last beat of a burst, counted in beats from the start of its block of 4 KiB
  logic [9:0] ar_last, aw_last;
  assign ar_last = {1'b0, m_axi_araddr[11:3]} + 10'(m_axi_arlen);
  assign aw_last = {1'b0, m_axi_awaddr[11:3]} + 10'(m_axi_awlen);

  ap_w_after_aw: assert property (m_axi_wvalid |-> to_send != 4'd0 || m_axi_awvalid) else $error("ap_w_after_aw: WVALID is 1 before the AWVALID of its burst");
  cp_w_with_aw: cover property ($rose(m_axi_wvalid) && $rose(m_axi_awvalid));
  cp_w_later: cover property ($rose(m_axi_wvalid) && $stable(m_axi_awvalid));
  cp_w_next_waits: cover property (m_axi_wvalid && to_send != 4'd0 && m_axi_awvalid && !m_axi_awready);

  ap_ar_form: assert property (m_axi_arvalid |-> m_axi_araddr[2:0] == 3'd0 && m_axi_arlen < 8'd16 && ar_last < 10'd512)
    else $error("ap_ar_form: a read burst is not aligned, is longer than 16 beats, or leaves its block of 4 KiB");
  ap_aw_form: assert property (m_axi_awvalid |-> m_axi_awaddr[2:0] == 3'd0 && m_axi_awlen < 8'd16 && aw_last < 10'd512)
    else $error("ap_aw_form: a write burst is not aligned, is longer than 16 beats, or leaves its block of 4 KiB");
  ap_wlast: assert property (m_axi_wvalid |-> m_axi_wlast == (w_beat == w_len)) else $error("ap_wlast: WLAST is not 1 at exactly the last beat");
  cp_read_1: cover property (m_axi_arvalid && m_axi_arlen == 8'd0);
  cp_read_16: cover property (m_axi_arvalid && m_axi_arlen == 8'd15);
  cp_read_to_4k: cover property (m_axi_arvalid && ar_last == 10'd511);
  cp_write_1: cover property (m_axi_awvalid && m_axi_awlen == 8'd0);
  cp_write_16: cover property (m_axi_awvalid && m_axi_awlen == 8'd15);
  cp_write_to_4k: cover property (m_axi_awvalid && aw_last == 10'd511);

  ap_reads_limit: assert property (reads_now <= 4'd4) else $error("ap_reads_limit: more than 4 read bursts are outstanding");
  ap_writes_limit: assert property (writes_now <= 4'd2) else $error("ap_writes_limit: more than 2 write bursts are outstanding");
  cp_reads_4_data: cover property (reads_now == 4'd4 && !fetch_now);
  cp_reads_4_fetch: cover property (reads_now == 4'd4 && fetch_now);
  cp_writes_2: cover property (writes_now == 2);

  // INT-01: the interrupt -----------------------------------------------------------------------------------------

  logic [3:0] active;
  assign active = int_status & int_enable;

  ap_irq: assert property (irq == (active != 4'd0)) else $error("ap_irq: irq is not the OR of the enabled bits of INT_STATUS");
  cp_irq_cpl: cover property ($rose(irq) && active == 4'b0001);
  cp_irq_cmd_err: cover property ($rose(irq) && active == 4'b0010);
  cp_irq_fetch_err: cover property ($rose(irq) && active == 4'b0100);
  cp_irq_cq_err: cover property ($rose(irq) && active == 4'b1000);
  cp_irq_cleared: cover property ($fell(irq) && $stable(int_enable));
  cp_irq_disabled: cover property ($fell(irq) && $stable(int_status));
  cp_irq_masked: cover property ((int_status & ~int_enable) != 4'd0);
endmodule
