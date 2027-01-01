// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Exercise three independent buses in one UVM environment, all at address 0x80.
// A common reset separates each committed write from its readback.
module tb;
  import uvm_pkg::*;
  import apb_profile_pkg::*;
  import apb_agent_pkg::*;
  import ahb_profile_pkg::*;
  import ahb_agent_pkg::*;
  import axi4_pkg::*;
  import axi4_mem_agent_pkg::*;
  import axi4_manager_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  apb_if peripheral(.clk, .rst_n);
  ahb_if combined(.clk, .rst_n);
  ahb_if port_h(.clk, .rst_n);
  axi4_if fabric(.clk, .rst_n);
  assign combined.hsel = 1;
  assign combined.hready = port_h.hreadyout;
  assign combined.hreadyout = combined.hready;
  assign combined.hresp = port_h.hresp;
  assign combined.hrdata = port_h.hrdata;
  assign port_h.hsel = 1;
  assign port_h.hready = combined.hready;
  assign port_h.haddr = combined.haddr;
  assign port_h.htrans = combined.htrans;
  assign port_h.hwrite = combined.hwrite;
  assign port_h.hsize = combined.hsize;
  assign port_h.hburst = combined.hburst;
  assign port_h.hprot = combined.hprot;
  assign port_h.hmastlock = combined.hmastlock;
  assign port_h.hwdata = combined.hwdata;

  class t_vip_together extends uvm_test;
    `uvm_component_utils(t_vip_together)
    apb_agent ps, pt, po;
    ahb_agent hs, ht, ho;
    axi4_manager xs;
    axi4_mem_agent xt, xo;
    uvm_tlm_analysis_fifo #(apb_item) qp;
    uvm_tlm_analysis_fifo #(ahb_item) qh;
    uvm_tlm_analysis_fifo #(axi4_mem_item) qx;
    bit [31:0] pv;
    ahb_data_t hv;
    data_t xv;
    int n;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      apb_cfg p = new("p");
      apb_cfg pc = new("pc");
      apb_cfg pp = new("pp");
      ahb_cfg h = new("h");
      ahb_cfg hc = new("hc");
      ahb_cfg hp = new("hp");
      axi4_manager_cfg x = new("x");
      axi4_mem_cfg xc = new("xc");
      axi4_mem_cfg xp = new("xp");
      p.vif = peripheral;
      pc.vif = peripheral;
      pp.vif = peripheral;
      pc.role = APB_COMPLETER;
      pc.wait_states = 1;
      pp.is_active = UVM_PASSIVE;
      uvm_config_db #(apb_cfg)::set(this, "ps", "cfg", p);
      uvm_config_db #(apb_cfg)::set(this, "pt", "cfg", pc);
      uvm_config_db #(apb_cfg)::set(this, "po", "cfg", pp);
      ps = apb_agent::type_id::create("ps", this);
      pt = apb_agent::type_id::create("pt", this);
      po = apb_agent::type_id::create("po", this);

      h.vif = combined;
      hp.vif = combined;
      hc.vif = port_h;
      h.role = AHB_MANAGER;
      h.is_active = UVM_ACTIVE;
      hc.is_active = UVM_ACTIVE;
      hp.is_active = UVM_PASSIVE;
      h.bus_view = 1;
      hp.bus_view = 1;
      hc.wait_states = 2;
      uvm_config_db #(ahb_cfg)::set(this, "hs", "cfg", h);
      uvm_config_db #(ahb_cfg)::set(this, "ht", "cfg", hc);
      uvm_config_db #(ahb_cfg)::set(this, "ho", "cfg", hp);
      hs = ahb_agent::type_id::create("hs", this);
      ht = ahb_agent::type_id::create("ht", this);
      ho = ahb_agent::type_id::create("ho", this);

      x.vif = fabric;
      xc.vif = fabric;
      xp.vif = fabric;
      xp.is_active = UVM_PASSIVE;
      xc.r_delay_min = 3;
      xc.r_delay_max = 3;
      xc.b_delay_min = 3;
      xc.b_delay_max = 3;
      uvm_config_db #(axi4_manager_cfg)::set(this, "xs", "cfg", x);
      uvm_config_db #(axi4_mem_cfg)::set(this, "xt", "cfg", xc);
      uvm_config_db #(axi4_mem_cfg)::set(this, "xo", "cfg", xp);
      xs = axi4_manager::type_id::create("xs", this);
      xt = axi4_mem_agent::type_id::create("xt", this);
      xo = axi4_mem_agent::type_id::create("xo", this);

      qp = new("qp", this);
      qh = new("qh", this);
      qx = new("qx", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      po.ap.connect(qp.analysis_export);
      ho.ap.connect(qh.analysis_export);
      xo.monitor.ap.connect(qx.analysis_export);
    endfunction

    function void check_it(logic ok, string why);
      if (ok !== 1'b1) `uvm_fatal("TOGETHER", $sformatf("t=%0t %s", $time, why))
      n++;
    endfunction

    task drive_p(bit wr);
      apb_write_seq w = new();
      apb_read_seq r = new();
      if (wr) begin
        w.addr = 'h80; w.data = pv; w.strb = APB_FULL;
        w.start(ps.sequencer);
        check_it(w.tr.completed() && !w.tr.slverr, "APB write");
      end else begin
        r.addr = 'h80;
        r.start(ps.sequencer);
        check_it(r.tr.completed() && !r.tr.slverr && r.data == pv, "APB readback");
      end
    endtask

    task drive_h(bit wr);
      ahb_transfer_seq s = new();
      s.add('h80, wr, hv, $clog2(AHB_BYTES));
      s.start(hs.sequencer);
      check_it(s.responses.size() == 1, "AHB number");
      check_it(s.responses[0].okay() && s.responses[0].data == hv, "AHB data");
    endtask

    task drive_x(bit wr);
      axi4_manager_seq s = new();
      if (wr) check_it(s.add_write('h80, xv, '1), "AXI4 write accepted");
      else check_it(s.add_read('h80, '1), "AXI4 read accepted");
      s.start(xs.sequencer);
      check_it(s.responses.size() == 1, "AXI4 number");
      check_it(s.responses[0].okay() && s.responses[0].data[0] == xv, "AXI4 data");
    endtask

    task group(bit wr);
      apb_item a;
      ahb_item b;
      axi4_mem_item c;
      fork
        drive_p(wr);
        drive_h(wr);
        drive_x(wr);
      join
      @(negedge clk);
      check_it(qp.used() == 1 && qh.used() == 1 && qx.used() == 1, "one observation per port");
      check_it(qp.try_get(a) && qh.try_get(b) && qx.try_get(c), "lost completion");
      check_it(a.completed() && a.addr == 'h80 && a.write == wr && (wr ? a.wdata : a.rdata) == pv &&
               a.wait_states == 1, "APB monitor");
      check_it(b.okay() && b.addr == 'h80 && b.write == wr && b.data == hv && b.wait_states == 2, "AHB monitor");
      check_it(!c.failed() && c.at.id == '1 && c.at.addr == 'h80 && c.write == wr &&
               c.data[0] == xv && c.answer_cycles() == 4, "AXI4 monitor");
      $display("TRAFFIC write=%0d apb=%h ahb=%h axi4=%h", wr, wr ? a.wdata : a.rdata, b.data, c.data[0]);
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      $display("PART independent agents across reset:");
      repeat (3) @(negedge clk);
      rst_n = 1;
      repeat (2) @(negedge clk);
      for (int i = 0; i < 2; i++) begin
        pv = (32'hca67_4523 ^ (i ? '1 : '0)) & APB_DATA;
        hv = ahb_data_t'(64'hbb01_2345_aabb_ccdd) ^ (i ? '1 : '0);
        xv = data_t'(128'hfe78_5634_1201_0203_0405_0607_1020_3040) ^ (i ? '1 : '0);
        group(1);
        rst_n = 0;
        repeat (3) @(negedge clk);
        rst_n = 1;
        repeat (2) @(negedge clk);
        group(0);
      end
      $display("COMBINED apb3=%0d apb=%0d ahb=%0d axi4=%0d checks=%0d", APB_3, APB_DW, AHB_DW, DATA_W, n);
      phase.drop_objection(this);
    endtask
  endclass
  initial run_test();
endmodule
