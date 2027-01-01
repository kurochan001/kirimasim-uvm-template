// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A single requester selects one of two peripheral ports. Both see the same enable.
module tb;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import apb_agent_pkg::*;

  logic clk = 0;
  logic rst_n = 0;
  always #5 clk = ~clk;
  apb_if a (.clk, .rst_n);
  apb_if b (.clk, .rst_n);
  apb_if conflict (.clk, .rst_n);

  // The conflicting agents never see traffic. Only their elaboration report is expected.
  assign conflict.psel = 1'b0;
  assign conflict.penable = 1'b0;

  class listener extends uvm_subscriber #(apb_item);
    apb_item items[$];
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void write(apb_item t);
      items.push_back(t);
    endfunction
  endclass

  class conflict_report extends uvm_report_catcher;
    int count;
    function new();
      super.new("conflict_report");
    endfunction
    function action_e catch();
      if (get_id() == "APB_CHECKS" && get_severity() == UVM_ERROR) begin
        count++;
        set_severity(UVM_INFO);
      end
      return THROW;
    endfunction
  endclass

  class t_apb_shared extends uvm_test;
    `uvm_component_utils(t_apb_shared)

    apb_agent first, second, checks, no_checks;
    listener left, right;
    conflict_report reports;
    int count;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function apb_agent observe(string name, virtual apb_if vif, bit enable_checks);
      automatic apb_cfg cfg = apb_cfg::type_id::create(name);
      cfg.vif = vif;
      cfg.is_active = UVM_PASSIVE;
      cfg.coverage_on = 0;
      cfg.checks_on = enable_checks;
      uvm_config_db #(apb_cfg)::set(this, name, "cfg", cfg);
      return apb_agent::type_id::create(name, this);
    endfunction

    function void build_phase(uvm_phase phase);
      first = observe("first", a, 1);
      second = observe("second", b, 1);
      checks = observe("checks", conflict, 1);
      no_checks = observe("no_checks", conflict, 0);
      reports = new();
      uvm_report_cb::add(checks, reports);
      uvm_report_cb::add(no_checks, reports);
      left = new("left", this);
      right = new("right", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      first.ap.connect(left.analysis_export);
      second.ap.connect(right.analysis_export);
    endfunction

    function void check_it(bit ok, string why);
      count++;
      if (!ok) `uvm_error("SELF_TEST", why)
    endfunction

    task idle();
      a.psel = 0;
      b.psel = 0;
      a.penable = 0;
      b.penable = 0;
      @(negedge clk);
    endtask

    task access(bit target, bit write, int waits);
      automatic int n_left = left.items.size(), n_right = right.items.size();
      automatic bit [31:0] addr = target ? 32'h1004 : 32'h0008;
      automatic bit [31:0] data = target ? 32'h5678_9abc : 32'h1234_5678;
      apb_item tr;
      a.psel = !target;
      b.psel = target;
      a.penable = 0;
      b.penable = 0;
      a.paddr = addr;
      b.paddr = addr;
      a.pwrite = write;
      b.pwrite = write;
      a.pprot = 3'b010;
      b.pprot = 3'b010;
      a.pwdata = data;
      b.pwdata = data;
      a.pstrb = write ? 4'hf : 0;
      b.pstrb = write ? 4'hf : 0;
      a.pready = 0;
      b.pready = 0;
      a.prdata = 'x;
      b.prdata = 'x;
      a.pslverr = 'x;
      b.pslverr = 'x;
      @(negedge clk);
      a.penable = 1;
      b.penable = 1;
      repeat (waits) @(negedge clk);
      check_it(left.items.size() == n_left && right.items.size() == n_right, "no early publication");
      a.pready = !target;
      b.pready = target;
      a.prdata = target ? 'x : data;
      b.prdata = target ? data : 'x;
      a.pslverr = target ? 1'bx : 1'b0;
      b.pslverr = target ? 1'b0 : 1'bx;
      @(negedge clk);
      check_it(left.items.size() == n_left + !target && right.items.size() == n_right + target,
               "publish only at the selected port");
      if (target && right.items.size() > n_right) tr = right.items[n_right];
      if (!target && left.items.size() > n_left) tr = left.items[n_left];
      if (tr != null) begin
        check_it(tr.completed() && !tr.slverr && tr.addr == addr && tr.write == write &&
                 (write ? tr.wdata : tr.rdata) == data, "associated address, direction and data");
        check_it(tr.wait_states == waits && tr.end_cycle - tr.setup_cycle == waits + 1, "one complete access");
      end
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      $display("PART shared settings:");
      check_it(reports.count == 1, "one conflict on the shared interface");
      check_it(first.driver == null && second.driver == null, "both endpoints are passive");
      repeat (3) idle();
      rst_n = 1;
      idle();
      for (int pair = 0; pair < 4; pair++) begin
        for (int mode = 0; mode < 3; mode++) begin
          $display("PART direction %0d spacing %0d:", pair, mode);
          access(0, pair[1], 1);
          if (mode == 1) idle();
          access(mode == 2, pair[0], 2);
          idle();
        end
      end
      check_it(left.items.size() == 20 && right.items.size() == 4, "all 24 requests accounted for");
      $display("CHECKS %0d", count);
      phase.drop_objection(this);
    endtask
  endclass

  initial run_test();
endmodule
