// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// PORT-01: the width of every port, compared at time 0 with the table in section 2.1 of the specification. A tool
// cuts or extends a value at a port of another width with a warning at most. cmd_dma_bind.sv attaches this module, so
// it finds the ports by the name of the module around it. A name that is not there stops the build.
module cmd_dma_port_widths (
  input logic clk
);
  int compared = 0, wrong = 0;

  `define PORT(NAME, WIDTH) \
    compared++; \
    if ($bits(cmd_dma_top.NAME) != WIDTH) begin wrong++; $display("the port %s has %0d bits instead of %0d", `"NAME`", $bits(cmd_dma_top.NAME), WIDTH); end

  initial begin
    `PORT(clk, 1)
    `PORT(rst_n, 1)
    `PORT(paddr, 12)
    `PORT(psel, 1)
    `PORT(penable, 1)
    `PORT(pwrite, 1)
    `PORT(pwdata, 32)
    `PORT(pstrb, 4)
    `PORT(pready, 1)
    `PORT(prdata, 32)
    `PORT(pslverr, 1)
    `PORT(m_axi_arid, 1)
    `PORT(m_axi_araddr, 32)
    `PORT(m_axi_arlen, 8)
    `PORT(m_axi_arsize, 3)
    `PORT(m_axi_arburst, 2)
    `PORT(m_axi_arcache, 4)
    `PORT(m_axi_arprot, 3)
    `PORT(m_axi_arvalid, 1)
    `PORT(m_axi_arready, 1)
    `PORT(m_axi_rid, 1)
    `PORT(m_axi_rdata, 64)
    `PORT(m_axi_rresp, 2)
    `PORT(m_axi_rlast, 1)
    `PORT(m_axi_rvalid, 1)
    `PORT(m_axi_rready, 1)
    `PORT(m_axi_awid, 1)
    `PORT(m_axi_awaddr, 32)
    `PORT(m_axi_awlen, 8)
    `PORT(m_axi_awsize, 3)
    `PORT(m_axi_awburst, 2)
    `PORT(m_axi_awcache, 4)
    `PORT(m_axi_awprot, 3)
    `PORT(m_axi_awvalid, 1)
    `PORT(m_axi_awready, 1)
    `PORT(m_axi_wdata, 64)
    `PORT(m_axi_wstrb, 8)
    `PORT(m_axi_wlast, 1)
    `PORT(m_axi_wvalid, 1)
    `PORT(m_axi_wready, 1)
    `PORT(m_axi_bid, 1)
    `PORT(m_axi_bresp, 2)
    `PORT(m_axi_bvalid, 1)
    `PORT(m_axi_bready, 1)
    `PORT(irq, 1)
  end
  `undef PORT

  ap_port_widths: assert property (@(posedge clk) wrong == 0) else $error("ap_port_widths: a port does not have the width of the table in section 2.1");
  cp_ports_compared: cover property (@(posedge clk) compared == 45);
endmodule
