// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The exercise of chapter 4 of the course: what the register model knows about two registers of cmd_dma, beside
// what the design really holds. The engine behind the registers is missing. The test plays its part.
interface inside_if (input logic clk);
  logic       cmd_err = 1'b0;                  // 1: the engine reports an error of a command
  logic [3:0] int_enable, int_status;          // the registers themselves, without a bus access
endinterface

package mirror_pkg;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  import cmd_dma_reg_pkg::*;
  `include "uvm_macros.svh"

  class t_mirror extends uvm_test;
    `uvm_component_utils(t_mirror)
    apb_agent         agent;
    cmd_dma_reg_block model;
    virtual inside_if inner;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      apb_cfg cfg = apb_cfg::type_id::create("cfg");
      if (!uvm_config_db#(virtual apb_if)::get(this, "", "vif", cfg.vif) || !uvm_config_db#(virtual inside_if)::get(this, "", "inner", inner))
        `uvm_fatal("CFG", "no interface")
      uvm_config_db#(apb_cfg)::set(this, "agent", "cfg", cfg);
      agent = apb_agent::type_id::create("agent", this);
      model = cmd_dma_reg_block::type_id::create("model");
      model.num_sq = 4;
      model.build();
    endfunction

    // The model knows no bus. The adapter turns its accesses into items of the agent, and back.
    function void connect_phase(uvm_phase phase);
      apb_reg_adapter adapter = apb_reg_adapter::type_id::create("adapter");
      adapter.supports_byte_enable = 1'b0;
      model.default_map.set_sequencer(agent.sequencer, adapter);
      model.default_map.set_auto_predict(1);
    endfunction

    function void show(string step, uvm_reg register, logic [3:0] really);
      `uvm_info("MIRROR", $sformatf("%-34s %-10s wanted %h  mirror %h  design %h", step, register.get_name(),
                                    4'(register.get()), 4'(register.get_mirrored_value()), really), UVM_NONE)
    endfunction

    task run_phase(uvm_phase phase);
      uvm_status_e   status;
      uvm_reg_data_t value;
      phase.raise_objection(this);

      model.INT_ENABLE.write(status, 5);
      show("1 write 5", model.INT_ENABLE, inner.int_enable);
      model.INT_ENABLE.set(3);
      show("2 set 3", model.INT_ENABLE, inner.int_enable);
      model.INT_ENABLE.update(status);
      show("3 update", model.INT_ENABLE, inner.int_enable);

      @(posedge inner.clk) inner.cmd_err <= 1'b1;
      @(posedge inner.clk) inner.cmd_err <= 1'b0;
      @(posedge inner.clk);
      show("4 the engine reports an error", model.INT_STATUS, inner.int_status);
      model.INT_STATUS.read(status, value);
      show($sformatf("5 read gives %h", 4'(value)), model.INT_STATUS, inner.int_status);
      model.INT_STATUS.write(status, 2);
      show("6 write 2", model.INT_STATUS, inner.int_status);

      phase.drop_objection(this);
    endtask
  endclass
endpackage

module tb;
  import uvm_pkg::*;
  import mirror_pkg::*;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;
  apb_if vif (.clk, .rst_n);
  inside_if inner (.clk);
  cmd_dma_regs #(.NUM_SQ(4)) dut (
      .clk, .rst_n, .paddr(vif.paddr[11:0]), .psel(vif.psel), .penable(vif.penable), .pwrite(vif.pwrite), .pwdata(vif.pwdata),
      .pstrb(vif.pstrb), .pready(vif.pready), .prdata(vif.prdata), .pslverr(vif.pslverr),
      .ctrl_enable_o(), .status_busy_i(1'b0), .status_cq_full_i(1'b0), .status_halted_i(1'b0), .arb_mode_o(),
      .int_status_cpl_set_i(1'b0), .int_status_cpl_o(inner.int_status[0]), .int_status_cpl_clear_o(),
      .int_status_cmd_err_set_i(inner.cmd_err), .int_status_cmd_err_o(inner.int_status[1]), .int_status_cmd_err_clear_o(),
      .int_status_fetch_err_set_i(1'b0), .int_status_fetch_err_o(inner.int_status[2]), .int_status_fetch_err_clear_o(),
      .int_status_cq_err_set_i(1'b0), .int_status_cq_err_o(inner.int_status[3]), .int_status_cq_err_clear_o(),
      .int_enable_cpl_o(inner.int_enable[0]), .int_enable_cmd_err_o(inner.int_enable[1]),
      .int_enable_fetch_err_o(inner.int_enable[2]), .int_enable_cq_err_o(inner.int_enable[3]),
      .int_coalesce_count_o(), .int_coalesce_timeout_o(),
      .err_info_valid_set_i(1'b0), .err_info_valid_o(), .err_info_valid_clear_o(), .err_info_overflow_set_i(1'b0), .err_info_overflow_o(), .err_info_overflow_clear_o(),
      .err_info_place_i(2'd0), .err_info_resp_i(2'd0), .err_info_sq_i(2'd0), .err_addr_addr_i(32'h0),
      .stat_cpl_count_i(32'h0), .stat_bytes_count_i(32'h0), .stat_cycles_count_i(32'h0),
      .stat_clear_clear_o(), .stat_clear_clear_we_o(), .cq_base_addr_o(), .cq_size_entries_o(),
      .cq_head_index_o(), .cq_head_index_we_o(), .cq_tail_index_i(8'h0),
      .sq_base_addr_o(), .sq_size_entries_o(), .sq_ctrl_enable_o(), .sq_weight_weight_o(),
      .sq_tail_index_o(), .sq_tail_index_we_o(), .sq_head_index_i('0), .sq_status_stopped_i('0));

  initial begin
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "vif", vif);
    uvm_config_db#(virtual inside_if)::set(null, "uvm_test_top", "inner", inner);
    run_test();
  end
  initial begin
    repeat (4) @(posedge clk);
    rst_n <= 1'b1;
  end
endmodule
