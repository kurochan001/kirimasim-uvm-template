// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The generated register model on the generated register block: UVM's reset and bit-bash sequences,
// and random values that meet the limits of the description. apb_agent of M3 will replace the driver.
interface apb_if (input logic clk, rst_n);
  logic        psel, penable, pwrite, pready, pslverr;
  logic [11:0] paddr;
  logic [31:0] pwdata, prdata;
endinterface

package model_pkg;
  import uvm_pkg::*;
  import cmd_dma_reg_pkg::*;
  `include "uvm_macros.svh"

  class apb_item extends uvm_sequence_item;
    bit        write, failed;
    bit [11:0] addr;
    bit [31:0] data;
    `uvm_object_utils(apb_item)
    function new(string name = "apb_item"); super.new(name); endfunction
  endclass

  class apb_driver extends uvm_driver #(apb_item);
    `uvm_component_utils(apb_driver)
    virtual apb_if vif;
    int accesses, failed;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    task run_phase(uvm_phase phase);
      vif.psel <= 1'b0; vif.penable <= 1'b0; vif.pwrite <= 1'b0; vif.paddr <= '0; vif.pwdata <= '0;
      forever begin
        seq_item_port.get_next_item(req);
        do @(posedge vif.clk); while (vif.rst_n !== 1'b1);
        vif.psel <= 1'b1; vif.pwrite <= req.write; vif.paddr <= req.addr; vif.pwdata <= req.data;
        @(posedge vif.clk);
        vif.penable <= 1'b1;
        do @(posedge vif.clk); while (vif.pready !== 1'b1);
        req.failed = (vif.pslverr !== 1'b0) || (!req.write && $isunknown(vif.prdata));
        if (!req.write) req.data = vif.prdata;
        accesses++;
        if (req.failed) failed++;
        vif.psel <= 1'b0; vif.penable <= 1'b0;
        seq_item_port.item_done();
      end
    endtask
  endclass

  class reg_adapter extends uvm_reg_adapter;
    `uvm_object_utils(reg_adapter)
    function new(string name = "reg_adapter"); super.new(name); endfunction
    virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
      apb_item t;
      t = apb_item::type_id::create("t");
      t.write = (rw.kind == UVM_WRITE); t.addr = rw.addr[11:0]; t.data = rw.data[31:0];
      return t;
    endfunction
    virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
      apb_item t;
      if (!$cast(t, bus_item)) `uvm_fatal("ADAPTER", "the item is not an apb_item")
      rw.kind = t.write ? UVM_WRITE : UVM_READ; rw.addr = t.addr; rw.data = t.data;
      rw.status = t.failed ? UVM_NOT_OK : UVM_IS_OK;
    endfunction
  endclass

  class t_reg_model extends uvm_test;
    `uvm_component_utils(t_reg_model)
    uvm_sequencer #(apb_item) sqr;
    apb_driver                drv;
    cmd_dma_reg_block         model;
    reg_adapter               adapter;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      sqr = new("sqr", this);
      drv = apb_driver::type_id::create("drv", this);
      if (!uvm_config_db#(virtual apb_if)::get(this, "", "vif", drv.vif)) `uvm_fatal("CFG", "no virtual interface")
      model = cmd_dma_reg_block::type_id::create("model");
      model.num_sq = 4;
      model.build();
      model.exclude_from_bit_bash();
      adapter = reg_adapter::type_id::create("adapter");
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      model.default_map.set_sequencer(sqr, adapter);
      model.default_map.set_auto_predict(1);
    endfunction

    task check_write_read(uvm_reg r);
      uvm_status_e status;
      uvm_reg_data_t got, wrote;
      if (!r.randomize()) `uvm_fatal("RANDOMIZE", r.get_full_name())
      wrote = r.get();
      r.update(status);
      if (status != UVM_IS_OK) `uvm_error("REG_STATUS", $sformatf("%s refused %h", r.get_name(), wrote))
      r.read(status, got);
      if (status != UVM_IS_OK || got[31:0] !== wrote[31:0])
        `uvm_error("REG_READBACK", $sformatf("%s: wrote %h, read %h", r.get_name(), wrote, got))
    endtask

    task run_phase(uvm_phase phase);
      uvm_reg_hw_reset_seq reset_seq;
      uvm_reg_bit_bash_seq bash_seq;
      phase.raise_objection(this);
      reset_seq = uvm_reg_hw_reset_seq::type_id::create("reset_seq");
      reset_seq.model = model;
      reset_seq.start(null);
      bash_seq = uvm_reg_bit_bash_seq::type_id::create("bash_seq");
      bash_seq.model = model;
      bash_seq.start(null);
      // The registers that the bit-bash sequence leaves out, except CTRL and the doorbells
      repeat (5) begin
        check_write_read(model.INT_COALESCE);
        check_write_read(model.CQ_SIZE);
        foreach (model.SQ_SIZE[n]) check_write_read(model.SQ_SIZE[n]);
        foreach (model.SQ_WEIGHT[n]) check_write_read(model.SQ_WEIGHT[n]);
      end
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      `uvm_info("REGISTERS", $sformatf("REGISTERS: operations %0d failed %0d", drv.accesses, drv.failed), UVM_NONE)
    endfunction
  endclass
endpackage

module tb;
  import uvm_pkg::*;
  import model_pkg::*;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;
  apb_if vif (.clk, .rst_n);
  cmd_dma_regs #(.NUM_SQ(4)) dut (
      .clk, .rst_n, .paddr(vif.paddr), .psel(vif.psel), .penable(vif.penable), .pwrite(vif.pwrite), .pwdata(vif.pwdata),
      .pstrb({4{vif.pwrite}}), .pready(vif.pready), .prdata(vif.prdata), .pslverr(vif.pslverr),
      .ctrl_enable_o(), .status_busy_i(1'b0), .status_cq_full_i(1'b0), .status_halted_i(1'b0), .arb_mode_o(),
      .int_status_cpl_set_i(1'b0), .int_status_cpl_o(), .int_status_cpl_clear_o(), .int_status_cmd_err_set_i(1'b0), .int_status_cmd_err_o(), .int_status_cmd_err_clear_o(),
      .int_status_fetch_err_set_i(1'b0), .int_status_fetch_err_o(), .int_status_fetch_err_clear_o(), .int_status_cq_err_set_i(1'b0), .int_status_cq_err_o(), .int_status_cq_err_clear_o(),
      .int_enable_cpl_o(), .int_enable_cmd_err_o(), .int_enable_fetch_err_o(), .int_enable_cq_err_o(),
      .int_coalesce_count_o(), .int_coalesce_timeout_o(),
      .err_info_valid_set_i(1'b0), .err_info_valid_o(), .err_info_valid_clear_o(), .err_info_overflow_set_i(1'b0), .err_info_overflow_o(), .err_info_overflow_clear_o(),
      .err_info_place_i(2'd0), .err_info_resp_i(2'd0), .err_info_sq_i(2'd0), .err_addr_addr_i(32'h0),
      .stat_cpl_count_i(32'h0), .stat_bytes_count_i(32'h0), .stat_cycles_count_i(32'h0),
      .stat_clear_clear_o(), .stat_clear_clear_we_o(), .cq_base_addr_o(), .cq_size_entries_o(),
      .cq_head_index_o(), .cq_head_index_we_o(), .cq_tail_index_i(8'h0),
      .sq_base_addr_o(), .sq_size_entries_o(), .sq_ctrl_enable_o(), .sq_weight_weight_o(),
      .sq_tail_index_o(), .sq_tail_index_we_o(), .sq_head_index_i('0), .sq_status_stopped_i('0));
  initial begin
    repeat (4) @(posedge clk);
    rst_n <= 1'b1;
  end
  initial begin
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "vif", vif);
    run_test();
  end
endmodule
