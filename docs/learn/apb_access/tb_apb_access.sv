// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The exercise of chapter 3 of the course: three APB accesses to the registers of cmd_dma, with a line in the
// log at each step of their way. The driver and the monitor print theirs at the verbosity UVM_HIGH.
package apb_access_pkg;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  `include "uvm_macros.svh"

  // Stands where a scoreboard would stand: it gets each transfer that the monitor has seen.
  class listener extends uvm_subscriber #(apb_item);
    `uvm_component_utils(listener)
    int count;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void write(apb_item t);
      count++;
      `uvm_info("LISTENER", $sformatf("transfer %0d came: address %h, error %b", count, t.addr, t.slverr), UVM_LOW)
    endfunction
  endclass

  class t_apb_access extends uvm_test;
    `uvm_component_utils(t_apb_access)
    apb_agent agent;
    listener  heard;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    // First the parts are built, from the top down.
    function void build_phase(uvm_phase phase);
      apb_cfg cfg = apb_cfg::type_id::create("cfg");
      if (!uvm_config_db #(virtual apb_if)::get(this, "", "vif", cfg.vif)) `uvm_fatal("CFG", "no interface")
      uvm_config_db #(apb_cfg)::set(this, "agent", "cfg", cfg);
      agent = apb_agent::type_id::create("agent", this);
      heard = listener::type_id::create("heard", this);
    endfunction

    // Then they are connected.
    function void connect_phase(uvm_phase phase);
      agent.ap.connect(heard.analysis_export);
    endfunction

    // Then time passes. The simulation goes on until nobody objects to its end.
    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      read_word(32'h000, 32'hcda0_0103);   // ID
      write_word(32'h014, 32'h0000_0005);  // INT_ENABLE
      read_word(32'h014, 32'h0000_0005);
      phase.drop_objection(this);
    endtask

    task write_word(bit [31:0] addr, bit [31:0] data);
      apb_write_seq seq = apb_write_seq::type_id::create("seq");
      seq.addr = addr;
      seq.data = data;
      `uvm_info("SEQUENCE", $sformatf("asks for a write of %h to address %h", data, addr), UVM_LOW)
      seq.start(agent.sequencer);
      `uvm_info("SEQUENCE", "has its answer", UVM_LOW)
    endtask

    task read_word(bit [31:0] addr, bit [31:0] expected);
      apb_read_seq seq = apb_read_seq::type_id::create("seq");
      seq.addr = addr;
      `uvm_info("SEQUENCE", $sformatf("asks for a read of address %h", addr), UVM_LOW)
      seq.start(agent.sequencer);
      `uvm_info("SEQUENCE", $sformatf("has its answer: %h", seq.data), UVM_LOW)
      if (seq.data != expected) `uvm_error("WRONG_DATA", $sformatf("read %h, expected %h", seq.data, expected))
    endtask
  endclass
endpackage

module tb;
  import uvm_pkg::*;
  import apb_access_pkg::*;

  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  apb_if bus (.clk, .rst_n);

  // The register block of cmd_dma. The first two lines are its clock and its bus. The other ports go to the
  // engine in the whole design. Here the engine is missing, so its signals are 0.
  cmd_dma_regs #(.NUM_SQ(1)) dut (
      .clk, .rst_n, .paddr(bus.paddr[11:0]), .psel(bus.psel), .penable(bus.penable), .pwrite(bus.pwrite),
      .pwdata(bus.pwdata), .pstrb(bus.pstrb), .pready(bus.pready), .prdata(bus.prdata), .pslverr(bus.pslverr),
      .ctrl_enable_o(), .ctrl_enable_rise_o(), .sq_ctrl_enable_rise_o(), .status_busy_i(1'b0), .status_cq_full_i(1'b0), .status_halted_i(1'b0), .arb_mode_o(),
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

  // What the wires carry at each clock edge of a transfer
  always @(posedge clk) if (bus.psel)
    $display("           wires @ %0t: psel %b penable %b pwrite %b paddr %h pwdata %h | pready %b prdata %h pslverr %b",
             $time, bus.psel, bus.penable, bus.pwrite, bus.paddr, bus.pwdata, bus.pready, bus.prdata, bus.pslverr);

  initial begin
    repeat (4) @(posedge clk);
    rst_n <= 1'b1;
  end

  initial begin
    uvm_config_db #(virtual apb_if)::set(null, "uvm_test_top", "vif", bus);
    run_test();
  end
endmodule
