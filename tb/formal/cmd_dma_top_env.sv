// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// cmd_dma_top with a short model of what is around it, for the formal checkers alone. No simulation uses this file.
//
// The model leaves these things out, and the memory of the simulation does them:
// * The memory answers the reads in the order in which it took their addresses, also those of the two IDs, and never
//   mixes the beats of two bursts.
// * It answers the writes in the order in which it took their addresses.
// Everything else is free: every wait, every response, every word of the memory, so every command, and every access of the
// registers that follows the rules of APB. What software may write (section 9.2 of the specification) is not here.
// docs/strategy/blocks.toml names the one rule of it that an inner block needs.

module cmd_dma_top_env (
  input  logic        clk,
  input  logic        rst_n,
  input  logic [11:0] paddr,
  input  logic        psel,
  input  logic        penable,
  input  logic        pwrite,
  input  logic [31:0] pwdata,
  input  logic [3:0]  pstrb,
  input  logic        arready,
  input  logic        rid,
  input  logic [63:0] rdata,
  input  logic [1:0]  rresp,
  input  logic        rlast,
  input  logic        rvalid,
  input  logic        awready,
  input  logic        wready,
  input  logic        bid,
  input  logic [1:0]  bresp,
  input  logic        bvalid
);

  localparam logic FETCH = 1'b0, ENTRY = 1'b0;   // the IDs of a read and of a write. The other one is that of the data

  logic pready, pslverr, irq, arid, arvalid, rready, awid, awvalid, wlast, wvalid, bready;
  logic [31:0] prdata, araddr, awaddr;
  logic [7:0] arlen, awlen, wstrb;
  logic [2:0] arsize, arprot, awsize, awprot;
  logic [1:0] arburst, awburst;
  logic [3:0] arcache, awcache;
  logic [63:0] wdata;

  cmd_dma_top u_dut (
    .clk, .rst_n, .paddr, .psel, .penable, .pwrite, .pwdata, .pstrb, .pready, .prdata, .pslverr,
    .m_axi_arid(arid), .m_axi_araddr(araddr), .m_axi_arlen(arlen), .m_axi_arsize(arsize), .m_axi_arburst(arburst),
    .m_axi_arcache(arcache), .m_axi_arprot(arprot), .m_axi_arvalid(arvalid), .m_axi_arready(arready),
    .m_axi_rid(rid), .m_axi_rdata(rdata), .m_axi_rresp(rresp), .m_axi_rlast(rlast), .m_axi_rvalid(rvalid), .m_axi_rready(rready),
    .m_axi_awid(awid), .m_axi_awaddr(awaddr), .m_axi_awlen(awlen), .m_axi_awsize(awsize), .m_axi_awburst(awburst),
    .m_axi_awcache(awcache), .m_axi_awprot(awprot), .m_axi_awvalid(awvalid), .m_axi_awready(awready),
    .m_axi_wdata(wdata), .m_axi_wstrb(wstrb), .m_axi_wlast(wlast), .m_axi_wvalid(wvalid), .m_axi_wready(wready),
    .m_axi_bid(bid), .m_axi_bresp(bresp), .m_axi_bvalid(bvalid), .m_axi_bready(bready), .irq);

  // The bus master ---------------------------------------------------------------------------------

  am_apb_enable: assume property (@(posedge clk) rst_n && penable |-> psel);
  am_apb_first: assume property (@(posedge clk) !rst_n |=> !penable);
  am_apb_setup: assume property (@(posedge clk) rst_n && psel && !penable |=> !rst_n || psel && penable && paddr == $past(paddr)
    && pwrite == $past(pwrite) && pwdata == $past(pwdata) && pstrb == $past(pstrb));
  am_apb_access: assume property (@(posedge clk) rst_n && penable |=> !penable);   // PREADY is always 1

  // The memory -------------------------------------------------------------------------------------

  // The bursts that are accepted and not answered, the oldest one first
  logic [1:0] read_in_q, read_out_q;       // places in the list
  logic [3:0] read_ids_q;
  logic [3:0][7:0] read_lens_q;
  logic [2:0] reads_q, data_reads_q;       // how many there are, and how many of them read data
  logic [7:0] beat_q;
  logic write_in_q, write_out_q;
  logic [1:0] write_ids_q;
  logic [1:0] writes_q, ended_q;           // the bursts without a response, and those whose last beat has been taken
  logic ar_go, r_end, aw_go, w_end, b_go;
  assign ar_go = arvalid && arready;
  assign r_end = rvalid && rready && rlast;
  assign aw_go = awvalid && awready;
  assign w_end = wvalid && wready && wlast;
  assign b_go  = bvalid && bready;

  // What the memory answers next. kirimasim takes no variable index inside a property.
  logic read_id, write_id;
  logic [7:0] read_len;
  assign read_id  = read_ids_q[read_out_q];
  assign read_len = read_lens_q[read_out_q];
  assign write_id = write_ids_q[write_out_q];

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      read_in_q    <= 2'd0;
      read_out_q   <= 2'd0;
      reads_q      <= 3'd0;
      data_reads_q <= 3'd0;
      beat_q       <= 8'd0;
      write_in_q   <= 1'b0;
      write_out_q  <= 1'b0;
      writes_q     <= 2'd0;
      ended_q      <= 2'd0;
    end else begin
      if (ar_go) begin
        read_ids_q[read_in_q]  <= arid;
        read_lens_q[read_in_q] <= arlen;
        read_in_q              <= read_in_q + 2'd1;
      end
      if (r_end) read_out_q <= read_out_q + 2'd1;
      reads_q      <= reads_q + {2'd0, ar_go} - {2'd0, r_end};
      data_reads_q <= data_reads_q + {2'd0, ar_go && arid != FETCH} - {2'd0, r_end && rid != FETCH};
      if (rvalid && rready) beat_q <= rlast ? 8'd0 : beat_q + 8'd1;
      if (aw_go) begin
        write_ids_q[write_in_q] <= awid;
        write_in_q              <= !write_in_q;
      end
      if (b_go) write_out_q <= !write_out_q;
      writes_q <= writes_q + {1'b0, aw_go} - {1'b0, b_go};
      ended_q  <= ended_q + {1'b0, w_end} - {1'b0, b_go};
    end
  end

  am_read: assume property (@(posedge clk) rst_n && rvalid |-> reads_q != 3'd0 && rid == read_id && rlast == (beat_q == read_len));
  am_response: assume property (@(posedge clk) rst_n && bvalid |-> writes_q != 2'd0 && ended_q != 2'd0 && bid == write_id);

  // Properties of the ports ------------------------------------------------------------------------

  // Chapter 3: the outputs after a reset
  ap_reset: assert property (@(posedge clk) !rst_n |=> !arvalid && !awvalid && !wvalid && !irq && !pslverr && prdata == 32'd0 && pready);
  // Section 2.3: a channel that waits keeps its signals
  ap_ar_stays: assert property (@(posedge clk) rst_n && arvalid && !arready |=> !rst_n || arvalid && arid == $past(arid) && araddr == $past(araddr) && arlen == $past(arlen));
  ap_aw_stays: assert property (@(posedge clk) rst_n && awvalid && !awready |=> !rst_n || awvalid && awid == $past(awid) && awaddr == $past(awaddr) && awlen == $past(awlen));
  ap_w_stays: assert property (@(posedge clk) rst_n && wvalid && !wready |=> !rst_n || wvalid && wdata == $past(wdata) && wstrb == $past(wstrb) && wlast == $past(wlast));
  // The form of a burst, with those of a fetch (section 5.3) and of a completion entry (section 5.7)
  ap_ar_form: assert property (@(posedge clk) rst_n && arvalid |-> arsize == 3'd3 && arburst == 2'd1 && arcache == 4'd3 && arprot == 3'd2 && araddr[2:0] == 3'd0
    && arlen <= 8'd15 && {1'b0, araddr[11:3]} + {2'd0, arlen} <= 10'd511 && (arid != FETCH || arlen == 8'd3 && araddr[4:3] == 2'd0));
  ap_aw_form: assert property (@(posedge clk) rst_n && awvalid |-> awsize == 3'd3 && awburst == 2'd1 && awcache == 4'd3 && awprot == 3'd2 && awaddr[2:0] == 3'd0
    && awlen <= 8'd15 && {1'b0, awaddr[11:3]} + {2'd0, awlen} <= 10'd511 && (awid != ENTRY || awlen == 8'd1 && !awaddr[3]));
  // The bursts that are outstanding, with the one whose address waits
  ap_four_reads: assert property (@(posedge clk) rst_n && arvalid |-> reads_q < 3'd4);
  ap_two_writes: assert property (@(posedge clk) rst_n && awvalid |-> writes_q < 2'd2);
  ap_address_first: assert property (@(posedge clk) rst_n && wvalid |-> ended_q < writes_q + {1'b0, awvalid});
  // Section 5.7: the entry of a command comes after its data
  ap_entry_last: assert property (@(posedge clk) rst_n && awvalid && awid == ENTRY |-> writes_q == 2'd0 && data_reads_q == 3'd0 && !(arvalid && arid != FETCH));
  // The model counts on these two: it holds no answer back. The specification lets both be 0.
  ap_ready: assert property (@(posedge clk) rst_n |-> rready && bready);

  cp_four_reads: cover property (@(posedge clk) rst_n && arvalid && reads_q == 3'd3);
  cp_two_writes: cover property (@(posedge clk) rst_n && awvalid && writes_q == 2'd1);
  cp_fetch_beside_data: cover property (@(posedge clk) rst_n && arvalid && arid == FETCH && data_reads_q != 3'd0);
  cp_entry: cover property (@(posedge clk) rst_n && b_go && bid == ENTRY && !bresp[1]);
  cp_irq: cover property (@(posedge clk) rst_n && irq);

  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
