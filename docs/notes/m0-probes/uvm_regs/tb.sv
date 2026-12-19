// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The register trial of M0: the driver waits for the reset, each operation's status is checked,
// a read-back is compared with the value written, and X is found before a two-state conversion.
interface apb_if (input logic pclk, presetn);
  logic        psel, penable, pwrite, pready, pslverr;
  logic [7:0]  paddr;
  logic [31:0] pwdata, prdata;
  a_idle_in_reset: assert property (@(posedge pclk) !presetn |-> psel === 1'b0);
endinterface

package probe_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class apb_item extends uvm_sequence_item;
    bit        write;
    bit [7:0]  addr;
    bit [31:0] data;
    bit        failed;  // PSLVERR, or a response with X or Z
    `uvm_object_utils(apb_item)
    function new(string name = "apb_item"); super.new(name); endfunction
  endclass

  class apb_driver extends uvm_driver #(apb_item);
    `uvm_component_utils(apb_driver)
    virtual apb_if vif;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      vif.psel <= 1'b0; vif.penable <= 1'b0; vif.pwrite <= 1'b0; vif.paddr <= '0; vif.pwdata <= '0;
      forever begin
        seq_item_port.get_next_item(req);
        do @(posedge vif.pclk); while (vif.presetn !== 1'b1);
        vif.psel <= 1'b1; vif.pwrite <= req.write; vif.paddr <= req.addr; vif.pwdata <= req.data;
        @(posedge vif.pclk);
        vif.penable <= 1'b1;
        do @(posedge vif.pclk); while (vif.pready !== 1'b1);
        req.failed = (vif.pslverr !== 1'b0);
        if (!req.write) begin
          if ($isunknown(vif.prdata)) req.failed = 1'b1;
          req.data = vif.prdata;
        end
        vif.psel <= 1'b0; vif.penable <= 1'b0;
        seq_item_port.item_done();
      end
    endtask
  endclass

  class apb_monitor extends uvm_monitor;
    `uvm_component_utils(apb_monitor)
    virtual apb_if vif;
    uvm_analysis_port #(apb_item) ap;
    function new(string name, uvm_component parent); super.new(name, parent); ap = new("ap", this); endfunction
    task run_phase(uvm_phase phase);
      forever begin
        @(posedge vif.pclk);
        if (vif.presetn === 1'b1 && vif.psel === 1'b1 && vif.penable === 1'b1 && vif.pready === 1'b1) begin
          logic [31:0] data;
          data = vif.pwrite ? vif.pwdata : vif.prdata;
          if ($isunknown({vif.pwrite, vif.paddr, vif.pslverr, data}))
            `uvm_error("APB_X", $sformatf("unknown value on the bus: write=%b addr=%h slverr=%b data=%h",
                                          vif.pwrite, vif.paddr, vif.pslverr, data))
          else begin
            apb_item t;
            t = apb_item::type_id::create("t");
            t.write = vif.pwrite; t.addr = vif.paddr; t.data = data; t.failed = vif.pslverr;
            ap.write(t);
          end
        end
      end
    endtask
  endclass

  class reg_adapter extends uvm_reg_adapter;
    `uvm_object_utils(reg_adapter)
    function new(string name = "reg_adapter"); super.new(name); endfunction
    virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
      apb_item t;
      t = apb_item::type_id::create("t");
      t.write = (rw.kind == UVM_WRITE); t.addr = rw.addr[7:0]; t.data = rw.data[31:0];
      return t;
    endfunction
    virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
      apb_item t;
      if (!$cast(t, bus_item)) `uvm_fatal("ADAPTER", "the item is not an apb_item")
      rw.kind = t.write ? UVM_WRITE : UVM_READ; rw.addr = t.addr; rw.data = t.data;
      rw.status = t.failed ? UVM_NOT_OK : UVM_IS_OK;
    endfunction
  endclass

  class ctrl_reg extends uvm_reg;
    `uvm_object_utils(ctrl_reg)
    rand uvm_reg_field en, mode;
    function new(string name = "ctrl_reg"); super.new(name, 32, UVM_NO_COVERAGE); endfunction
    virtual function void build();
      en = uvm_reg_field::type_id::create("en");     en.configure(this, 1, 0, "RW", 0, 1'b1, 1, 1, 0);
      mode = uvm_reg_field::type_id::create("mode"); mode.configure(this, 31, 1, "RW", 0, 0, 1, 1, 0);
    endfunction
  endclass

  class thr_reg extends uvm_reg;
    `uvm_object_utils(thr_reg)
    rand uvm_reg_field val;
    function new(string name = "thr_reg"); super.new(name, 32, UVM_NO_COVERAGE); endfunction
    virtual function void build();
      val = uvm_reg_field::type_id::create("val"); val.configure(this, 16, 0, "RW", 0, 16'h0010, 1, 1, 0);
    endfunction
  endclass

  class reg_block extends uvm_reg_block;
    `uvm_object_utils(reg_block)
    rand ctrl_reg ctrl;
    rand thr_reg  thr;
    function new(string name = "reg_block"); super.new(name, UVM_NO_COVERAGE); endfunction
    virtual function void build();
      ctrl = ctrl_reg::type_id::create("ctrl"); ctrl.configure(this); ctrl.build();
      thr = thr_reg::type_id::create("thr");    thr.configure(this);  thr.build();
      default_map = create_map("map", 0, 4, UVM_LITTLE_ENDIAN);
      default_map.add_reg(ctrl, 'h0, "RW");
      default_map.add_reg(thr, 'h4, "RW");
      lock_model();
    endfunction
  endclass

  class probe_env extends uvm_env;
    `uvm_component_utils(probe_env)
    uvm_sequencer #(apb_item)     sqr;
    apb_driver                    drv;
    apb_monitor                   mon;
    reg_block                     model;
    reg_adapter                   adapter;
    uvm_reg_predictor #(apb_item) predictor;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    function void build_phase(uvm_phase phase);
      virtual apb_if vif;
      if (!uvm_config_db#(virtual apb_if)::get(this, "", "vif", vif)) `uvm_fatal("CFG", "no virtual interface")
      sqr = new("sqr", this);
      drv = apb_driver::type_id::create("drv", this);   drv.vif = vif;
      mon = apb_monitor::type_id::create("mon", this);  mon.vif = vif;
      model = reg_block::type_id::create("model");      model.build();
      adapter = reg_adapter::type_id::create("adapter");
      predictor = uvm_reg_predictor#(apb_item)::type_id::create("predictor", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      model.default_map.set_sequencer(sqr, adapter);
      model.default_map.set_auto_predict(0);
      predictor.map = model.default_map; predictor.adapter = adapter;
      mon.ap.connect(predictor.bus_in);
    endfunction
  endclass

  // Register operations whose status and value are checked one by one.
  class base_test extends uvm_test;
    `uvm_component_utils(base_test)
    probe_env env;
    int operations, failed;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    function void build_phase(uvm_phase phase); env = probe_env::type_id::create("env", this); endfunction

    function void check_status(string what, uvm_status_e status);
      operations++;
      if (status != UVM_IS_OK) begin
        failed++;
        `uvm_error("REG_STATUS", $sformatf("%s ended with %s", what, status.name()))
      end
    endfunction

    task write_read(uvm_reg r, bit [31:0] value);
      uvm_status_e status;
      uvm_reg_data_t got;
      r.write(status, value);
      check_status({"write of ", r.get_name()}, status);
      r.read(status, got);
      check_status({"read of ", r.get_name()}, status);
      if (status == UVM_IS_OK && got[31:0] !== value)
        `uvm_error("REG_READBACK", $sformatf("%s: wrote %h, read %h", r.get_name(), value, got[31:0]))
    endtask

    task read_expect(uvm_reg r, bit [31:0] value);
      uvm_status_e status;
      uvm_reg_data_t got;
      r.read(status, got);
      check_status({"read of ", r.get_name()}, status);
      if (status == UVM_IS_OK && got[31:0] !== value)
        `uvm_error("REG_VALUE", $sformatf("%s: expected %h, read %h", r.get_name(), value, got[31:0]))
    endtask

    function void report_phase(uvm_phase phase);
      `uvm_info("REGISTERS", $sformatf("REGISTERS: operations %0d failed %0d", operations, failed), UVM_NONE)
    endfunction
  endclass

  class t_regs extends base_test;
    `uvm_component_utils(t_regs)
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      uvm_reg_hw_reset_seq reset_seq;
      uvm_status_e status;
      phase.raise_objection(this);
      reset_seq = uvm_reg_hw_reset_seq::type_id::create("reset_seq");
      reset_seq.model = env.model;
      reset_seq.start(null);
      write_read(env.model.thr, 32'h0000_1234);
      write_read(env.model.thr, 32'h0000_a5c3);
      write_read(env.model.thr, 32'h0000_5a3c);
      write_read(env.model.ctrl, 32'h8000_0005);
      env.model.thr.mirror(status, UVM_CHECK);
      check_status("mirror of thr", status);
      phase.drop_objection(this);
    endtask
  endclass

  class t_other extends base_test;
    `uvm_component_utils(t_other)
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      read_expect(env.model.ctrl, 32'h0000_0001);
      read_expect(env.model.thr, 32'h0000_0010);
      phase.drop_objection(this);
    endtask
  endclass
endpackage

module tb;
  import uvm_pkg::*;
  import probe_pkg::*;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;
  apb_if vif (.pclk(clk), .presetn(rst_n));
  regs dut (.pclk(clk), .presetn(rst_n), .psel(vif.psel), .penable(vif.penable), .pwrite(vif.pwrite),
            .paddr(vif.paddr), .pwdata(vif.pwdata), .prdata(vif.prdata), .pready(vif.pready), .pslverr(vif.pslverr));
  initial begin
    repeat (4) @(posedge clk);
    rst_n <= 1'b1;
  end
  initial begin
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top.env", "vif", vif);
    run_test();
  end
endmodule
