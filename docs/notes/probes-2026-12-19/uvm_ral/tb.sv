// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
interface apb_if (input logic pclk, presetn);
  logic psel, penable, pwrite, pready, pslverr; logic [7:0] paddr; logic [31:0] pwdata, prdata;
endinterface
package tbp;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  class apb_item extends uvm_sequence_item;
    rand bit write; rand bit [7:0] addr; rand bit [31:0] data; bit err;
    `uvm_object_utils(apb_item)
    function new(string name = "apb_item"); super.new(name); endfunction
  endclass
  class apb_driver extends uvm_driver #(apb_item);
    `uvm_component_utils(apb_driver)
    virtual apb_if vif;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      vif.psel <= 0; vif.penable <= 0;
      forever begin
        seq_item_port.get_next_item(req);
        @(posedge vif.pclk); vif.psel <= 1; vif.pwrite <= req.write; vif.paddr <= req.addr; vif.pwdata <= req.data;
        @(posedge vif.pclk); vif.penable <= 1;
        do @(posedge vif.pclk); while (!vif.pready);
        req.err = vif.pslverr; if (!req.write) req.data = vif.prdata;
        vif.psel <= 0; vif.penable <= 0;
        seq_item_port.item_done();
      end
    endtask
  endclass
  class apb_monitor extends uvm_monitor;
    `uvm_component_utils(apb_monitor)
    virtual apb_if vif; uvm_analysis_port #(apb_item) ap;
    function new(string name, uvm_component parent); super.new(name, parent); ap = new("ap", this); endfunction
    task run_phase(uvm_phase phase);
      forever begin
        @(posedge vif.pclk);
        if (vif.psel && vif.penable && vif.pready) begin
          apb_item t = apb_item::type_id::create("t");
          t.write = vif.pwrite; t.addr = vif.paddr; t.data = vif.pwrite ? vif.pwdata : vif.prdata; t.err = vif.pslverr;
          ap.write(t);
        end
      end
    endtask
  endclass
  class reg_adapter extends uvm_reg_adapter;
    `uvm_object_utils(reg_adapter)
    function new(string name = "reg_adapter"); super.new(name); endfunction
    virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
      apb_item t = apb_item::type_id::create("t");
      t.write = (rw.kind == UVM_WRITE); t.addr = rw.addr; t.data = rw.data; return t;
    endfunction
    virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
      apb_item t; $cast(t, bus_item);
      rw.kind = t.write ? UVM_WRITE : UVM_READ; rw.addr = t.addr; rw.data = t.data;
      rw.status = t.err ? UVM_NOT_OK : UVM_IS_OK;
    endfunction
  endclass
  class ctrl_reg extends uvm_reg;
    `uvm_object_utils(ctrl_reg)
    rand uvm_reg_field en; rand uvm_reg_field mode;
    function new(string name = "ctrl"); super.new(name, 32, UVM_NO_COVERAGE); endfunction
    virtual function void build();
      en = uvm_reg_field::type_id::create("en"); en.configure(this, 1, 0, "RW", 0, 1'b1, 1, 1, 0);
      mode = uvm_reg_field::type_id::create("mode"); mode.configure(this, 31, 1, "RW", 0, 0, 1, 1, 0);
    endfunction
  endclass
  class thr_reg extends uvm_reg;
    `uvm_object_utils(thr_reg)
    rand uvm_reg_field val;
    function new(string name = "thr"); super.new(name, 32, UVM_NO_COVERAGE); endfunction
    virtual function void build();
      val = uvm_reg_field::type_id::create("val"); val.configure(this, 16, 0, "RW", 0, 16'h0010, 1, 1, 0);
    endfunction
  endclass
  class blk extends uvm_reg_block;
    `uvm_object_utils(blk)
    rand ctrl_reg ctrl; rand thr_reg thr;
    function new(string name = "blk"); super.new(name, UVM_NO_COVERAGE); endfunction
    virtual function void build();
      ctrl = ctrl_reg::type_id::create("ctrl"); ctrl.configure(this); ctrl.build();
      thr = thr_reg::type_id::create("thr"); thr.configure(this); thr.build();
      default_map = create_map("map", 0, 4, UVM_LITTLE_ENDIAN);
      default_map.add_reg(ctrl, 'h0, "RW"); default_map.add_reg(thr, 'h4, "RW");
      lock_model();
    endfunction
  endclass
  class env extends uvm_env;
    `uvm_component_utils(env)
    uvm_sequencer #(apb_item) sqr; apb_driver drv; apb_monitor mon; blk rm; reg_adapter ad;
    uvm_reg_predictor #(apb_item) pred;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    function void build_phase(uvm_phase phase);
      virtual apb_if vif;
      if (!uvm_config_db#(virtual apb_if)::get(this, "", "vif", vif)) `uvm_fatal("CFG", "no vif")
      sqr = new("sqr", this); drv = apb_driver::type_id::create("drv", this); mon = apb_monitor::type_id::create("mon", this);
      drv.vif = vif; mon.vif = vif;
      rm = blk::type_id::create("rm"); rm.build(); ad = reg_adapter::type_id::create("ad");
      pred = uvm_reg_predictor#(apb_item)::type_id::create("pred", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      rm.default_map.set_sequencer(sqr, ad); rm.default_map.set_auto_predict(0);
      pred.map = rm.default_map; pred.adapter = ad; mon.ap.connect(pred.bus_in);
    endfunction
  endclass
  class t_regs extends uvm_test;
    `uvm_component_utils(t_regs)
    env e;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    function void build_phase(uvm_phase phase); e = env::type_id::create("e", this); endfunction
    task run_phase(uvm_phase phase);
      uvm_status_e st; uvm_reg_data_t v;
      uvm_reg_hw_reset_seq rs = uvm_reg_hw_reset_seq::type_id::create("rs");
      phase.raise_objection(this);
      rs.model = e.rm; rs.start(null);
      e.rm.thr.write(st, 32'h1234); e.rm.ctrl.write(st, 32'h5);
      e.rm.thr.mirror(st, UVM_CHECK); e.rm.ctrl.mirror(st, UVM_CHECK);
      e.rm.thr.read(st, v); `uvm_info("T", $sformatf("thr=%0h st=%s", v, st.name()), UVM_LOW)
      phase.drop_objection(this);
    endtask
  endclass
endpackage
module tb;
  import uvm_pkg::*; import tbp::*;
  logic clk = 0, rst_n = 0; always #5 clk = ~clk;
  apb_if vif (clk, rst_n);
  regs dut (.pclk(clk), .presetn(rst_n), .psel(vif.psel), .penable(vif.penable), .pwrite(vif.pwrite), .paddr(vif.paddr),
            .pwdata(vif.pwdata), .prdata(vif.prdata), .pready(vif.pready), .pslverr(vif.pslverr));
  initial begin #22 rst_n = 1; end
  initial begin uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top.e", "vif", vif); run_test("t_regs"); end
endmodule
