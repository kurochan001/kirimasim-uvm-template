// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The design, the interfaces of its buses, and the start of the test.
module tb_top;
  import uvm_pkg::*;
  import cmd_dma_test_pkg::*;

  clk_rst_if clk_rst ();
  wire clk = clk_rst.clk, rst_n = clk_rst.rst_n;
  apb_if  apb (.clk, .rst_n);
  axi4_if axi (.clk, .rst_n);
  irq_if  irq (.clk, .rst_n);

  // The design has 1 bit of ID, and the agent has 4
  logic arid, awid;
  assign axi.arid = {3'b000, arid};
  assign axi.awid = {3'b000, awid};

`ifdef CMD_DMA_DEFAULT_SQ
  cmd_dma_top u_dut (                                       // the design with its own value, which has to be that of the environment
`else
  cmd_dma_top #(.NUM_SQ(cmd_dma_env_pkg::NUM_SQ)) u_dut (
`endif
    .clk, .rst_n,
    .paddr(apb.paddr[11:0]), .psel(apb.psel), .penable(apb.penable), .pwrite(apb.pwrite), .pwdata(apb.pwdata), .pstrb(apb.pstrb),
    .pready(apb.pready), .prdata(apb.prdata), .pslverr(apb.pslverr),
    .m_axi_arid(arid), .m_axi_araddr(axi.araddr), .m_axi_arlen(axi.arlen), .m_axi_arsize(axi.arsize), .m_axi_arburst(axi.arburst),
    .m_axi_arcache(axi.arcache), .m_axi_arprot(axi.arprot), .m_axi_arvalid(axi.arvalid), .m_axi_arready(axi.arready),
    .m_axi_rid(axi.rid[0]), .m_axi_rdata(axi.rdata), .m_axi_rresp(axi.rresp), .m_axi_rlast(axi.rlast), .m_axi_rvalid(axi.rvalid), .m_axi_rready(axi.rready),
    .m_axi_awid(awid), .m_axi_awaddr(axi.awaddr), .m_axi_awlen(axi.awlen), .m_axi_awsize(axi.awsize), .m_axi_awburst(axi.awburst),
    .m_axi_awcache(axi.awcache), .m_axi_awprot(axi.awprot), .m_axi_awvalid(axi.awvalid), .m_axi_awready(axi.awready),
    .m_axi_wdata(axi.wdata), .m_axi_wstrb(axi.wstrb), .m_axi_wlast(axi.wlast), .m_axi_wvalid(axi.wvalid), .m_axi_wready(axi.wready),
    .m_axi_bid(axi.bid[0]), .m_axi_bresp(axi.bresp), .m_axi_bvalid(axi.bvalid), .m_axi_bready(axi.bready),
    .irq(irq.irq));

  initial begin
    uvm_config_db#(virtual clk_rst_if)::set(null, "uvm_test_top", "clk_rst", clk_rst);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "apb", apb);
    uvm_config_db#(virtual axi4_if)::set(null, "uvm_test_top", "axi", axi);
    uvm_config_db#(virtual irq_if)::set(null, "uvm_test_top", "irq", irq);
    run_test();
  end
endmodule
