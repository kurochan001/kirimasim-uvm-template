// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The generated register model on the generated register block, through the APB agent: UVM's reset and
// bit-bash sequences, and random values that meet the limits of the description.
package model_pkg;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  import cmd_dma_reg_pkg::*;
  `include "uvm_macros.svh"

  class t_reg_model extends uvm_test;
    `uvm_component_utils(t_reg_model)
    apb_agent                            agent;
    uvm_tlm_analysis_fifo #(apb_item)    seen;
    cmd_dma_reg_block                    model;
    apb_reg_adapter                      adapter;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      apb_cfg cfg = apb_cfg::type_id::create("cfg");
      if (!uvm_config_db#(virtual apb_if)::get(this, "", "vif", cfg.vif)) `uvm_fatal("CFG", "no virtual interface")
      uvm_config_db#(apb_cfg)::set(this, "agent", "cfg", cfg);
      agent = apb_agent::type_id::create("agent", this);
      seen = new("seen", this);
      model = cmd_dma_reg_block::type_id::create("model");
      model.num_sq = 4;
      model.build();
      model.exclude_from_bit_bash();
      adapter = apb_reg_adapter::type_id::create("adapter");
      adapter.supports_byte_enable = 1'b0;   // the registers of cmd_dma take whole words
    endfunction

    function void connect_phase(uvm_phase phase);
      agent.ap.connect(seen.analysis_export);
      model.default_map.set_sequencer(agent.sequencer, adapter);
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
      if (r.get_mirrored_value() !== got)
        `uvm_error("REG_MIRROR", $sformatf("%s: mirror differs from readback %h", r.get_name(), got))
    endtask

    // The high field shares a whole-word register with COUNT in the low byte.
    task check_high_field();
      uvm_status_e status;
      uvm_reg_data_t got;
      model.INT_COALESCE.write(status, 32'h0007_0005);
      if (status != UVM_IS_OK) `uvm_error("REG_STATUS", "could not set COUNT and TIMEOUT")
      model.INT_COALESCE.TIMEOUT.write(status, 16'habcd);
      if (status != UVM_IS_OK || model.INT_COALESCE.get_mirrored_value() !== 32'habcd_0005)
        `uvm_error("REG_MIRROR", "TIMEOUT field write did not preserve COUNT in the mirror")
      model.INT_COALESCE.read(status, got);
      if (status != UVM_IS_OK || got !== 32'habcd_0005)
        `uvm_error("REG_READBACK", $sformatf("TIMEOUT and COUNT read back as %h", got))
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
      check_high_field();
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      apb_item t;
      int accesses = 0, failed = 0;
      while (seen.try_get(t)) begin
        accesses++;
        if (!t.completed() || t.slverr) failed++;
        if (t.strb != (t.write ? 4'hf : 4'h0))
          `uvm_error("REG_STROBES", t.convert2string())
      end
      `uvm_info("REGISTERS", $sformatf("REGISTERS: operations %0d failed %0d", accesses, failed), UVM_NONE)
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
      .clk, .rst_n, .paddr(vif.paddr[11:0]), .psel(vif.psel), .penable(vif.penable), .pwrite(vif.pwrite), .pwdata(vif.pwdata),
      .pstrb(vif.pstrb), .pready(vif.pready), .prdata(vif.prdata), .pslverr(vif.pslverr),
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
