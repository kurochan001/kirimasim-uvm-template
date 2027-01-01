// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Literal edge vectors. The expected data owner is an argument, independent of the new address.
module tb;
  import uvm_pkg::*;
  import ahb_agent_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  ahb_if bus (.clk, .rst_n);
  ahb_if s0 (.clk, .rst_n);
  ahb_if s1 (.clk, .rst_n);

  // A conflicting pair on an otherwise idle port exercises the build-time diagnostic.
  ahb_if idle (.clk, .rst_n);
  initial begin
    idle.hsel = 0;
    idle.haddr = 0;
    idle.htrans = 0;
    idle.hmastlock = 0;
    idle.hready = 1;
    idle.hreadyout = 1;
    idle.hresp = 0;
  end

  typedef enum {NONE, A, B, C, D, HALF, BYTE} request_e;

  function automatic bit [31:0] address(request_e r);
    case (r)
      A, D: return 32'h20;
      B:    return 32'h404;
      C:    return 32'h24;
      HALF: return 32'h22;
      BYTE: return 32'h407;
      default: return 0;
    endcase
  endfunction

  class expected_report extends uvm_report_catcher;
    int open_count, config_count;
    function new();
      super.new("expected_report");
    endfunction
    function action_e catch();
      if (get_id() == "AHB_OPEN" && get_severity() == UVM_ERROR) begin
        open_count++;
        set_severity(UVM_INFO);
      end
      if (get_id() == "AHB_CONFIG" && get_severity() == UVM_ERROR) begin
        config_count++;
        set_severity(UVM_INFO);
      end
      return THROW;
    endfunction
  endclass

  class t_ahb extends uvm_test;
    `uvm_component_utils(t_ahb)
    ahb_agent whole, left, right, local_view, global_view;
    uvm_tlm_analysis_fifo #(ahb_item) all_items, left_items, right_items;
    int checks, writes;
    expected_report reports;
    bit [31:0] word;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function ahb_agent observe(string name, virtual ahb_if vif, bit combined);
      automatic ahb_cfg cfg = ahb_cfg::type_id::create(name);
      cfg.vif = vif;
      cfg.bus_view = combined;
      uvm_config_db #(ahb_cfg)::set(this, name, "cfg", cfg);
      return ahb_agent::type_id::create(name, this);
    endfunction

    function void build_phase(uvm_phase phase);
      whole = observe("whole", bus, 1);
      left = observe("left", s0, 0);
      right = observe("right", s1, 0);
      local_view = observe("local_view", idle, 0);
      global_view = observe("global_view", idle, 1);
      all_items = new("all_items", this);
      left_items = new("left_items", this);
      right_items = new("right_items", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      whole.ap.connect(all_items.analysis_export);
      left.ap.connect(left_items.analysis_export);
      right.ap.connect(right_items.analysis_export);
      reports = new();
      uvm_report_cb::add(left.monitor, reports);
      uvm_report_cb::add(local_view, reports);
      uvm_report_cb::add(global_view, reports);
    endfunction

    function void require_ok(bit ok, string what);
      checks++;
      if (!ok) `uvm_error("AHB_SELF", $sformatf("cycle %0d: %s", bus.cycle - 1, what))
    endfunction

    function void drive(virtual ahb_if port_vif, bit sel, request_e offer, request_e owner,
                        bit ready, bit local_ready, bit error);
      port_vif.hsel = sel;
      port_vif.haddr = address(offer);
      port_vif.htrans = offer == NONE ? 0 : 2;
      port_vif.hwrite = offer == A || offer == HALF;
      port_vif.hsize = offer == HALF ? 1 : offer == BYTE ? 0 : 2;
      port_vif.hburst = 0;
      port_vif.hprot = offer == HALF ? 4'ha : 4'h3;
      port_vif.hmastlock = 0;
      port_vif.hwdata = owner == HALF ? 32'h55aa_xxxx : owner == A ? 32'h89ab_cdef : 'x;
      port_vif.hready = ready;
      port_vif.hreadyout = local_ready;
      port_vif.hresp = error;
      port_vif.hrdata = 'x;
      if (local_ready && !error) begin
        case (owner)
          B: port_vif.hrdata = 32'hf00d_1234;
          C: port_vif.hrdata = 32'h1357_9bdf;
          D: port_vif.hrdata = word;
          BYTE: port_vif.hrdata = 32'h66xx_xxxx;
          default: ;
        endcase
      end
    endfunction

    function void take(uvm_tlm_analysis_fifo #(ahb_item) fifo, request_e owner, int waits, bit error, bit reset_now, int age);
      ahb_item tr;
      bit [31:0] expected;
      automatic bit [3:0] mask = owner == HALF ? 4'hc : owner == BYTE ? 4'h8 : 4'hf;
      if (!fifo.try_get(tr)) begin
        require_ok(0, $sformatf("missing item for %s", owner.name()));
        return;
      end
      require_ok(tr.addr === address(owner) && tr.write === (owner == A || owner == HALF) &&
                 tr.size === (owner == HALF ? 1 : owner == BYTE ? 0 : 2) &&
                 tr.prot === (owner == HALF ? 4'ha : 4'h3) && tr.trans === 2 && tr.locked === 0 && tr.burst === 0 && tr.lanes == mask,
                 {"saved control: ", tr.convert2string()});
      require_ok(tr.wait_states == waits && tr.end_cycle == bus.cycle - 1 && tr.start_cycle == tr.end_cycle - age,
                 {"saved timing: ", tr.convert2string()});
      require_ok(!tr.invalid && tr.was_reset == reset_now && tr.completed() == !reset_now &&
                 tr.okay() == (!reset_now && !error) && (reset_now || tr.resp === error),
                 {"outcome: ", tr.convert2string()});
      if (!reset_now && !error) begin
        case (owner)
          A: expected = 32'h89ab_cdef;
          B: expected = 32'hf00d_1234;
          C: expected = 32'h1357_9bdf;
          D: expected = writes == 0 ? 0 : 32'h89ab_cdef;
          HALF: expected = 32'h55aa_0000;
          BYTE: expected = 32'h6600_0000;
          default: expected = '0;
        endcase
        require_ok(tr.data === expected, {"active data lanes: ", tr.convert2string()});
      end
    endfunction

    task tick(request_e offer, request_e owner, bit ready = 1, bit error = 0, int waits = 0, bit reset_now = 0,
              int reset_age = 0);
      automatic int age = reset_now ? reset_age : waits + 1 + error;
      automatic bit target = (offer == B || offer == BYTE);
      automatic bit from_s1 = (owner == B || owner == BYTE);
      rst_n = !reset_now;
      drive(bus, 1, offer, owner, ready, ready, error);
      drive(s0, !target, offer, owner, ready, from_s1 ? 1 : ready, !from_s1 && error);
      drive(s1, target, offer, owner, ready, from_s1 ? ready : 1, from_s1 && error);
      @(negedge clk);
      if (owner != NONE && (ready || reset_now)) begin
        take(all_items, owner, waits, error, reset_now, age);
        if (from_s1) take(right_items, owner, waits, error, reset_now, age);
        else         take(left_items, owner, waits, error, reset_now, age);
        if (owner == A && !error && !reset_now) begin
          writes++;
          word = 32'h89ab_cdef;
        end
      end
      require_ok(!all_items.used() && !left_items.used() && !right_items.used(), "early, duplicate or misrouted item");
    endtask

    task start_part(string name);
      $display("PART %s:", name);
      word = 0;
      writes = 0;
      repeat (2) tick(NONE, NONE, 1, 0, 0, 1);
      tick(NONE, NONE);
    endtask

    // The interface test checks the diagnostics for these violations. Here
    // switch off only the pin assertions and check the published transaction.
    task bad_read(int kind, string name);
      ahb_item tr;
      start_part(name);
      s0.checks_on = 0;
      drive(s0, 1, D, NONE, 1, 1, 0);
      @(negedge clk);
      drive(s0, 0, NONE, D, 1, 1, 0);
      case (kind)
        0: s0.hresp = 1;       // missing first half
        1: s0.hrdata = 'x;
        2: s0.hreadyout = 0;   // another port released the bus
        3: begin
          s0.hready = 'x;
          s0.hreadyout = 'x;
          @(negedge clk);
          require_ok(!left_items.used(), "unknown ready cannot finish a transfer");
          drive(s0, 0, NONE, D, 1, 1, 0);
        end
      endcase
      @(negedge clk);
      require_ok(left_items.used() == 1, "one terminal record for a bad response");
      if (left_items.try_get(tr))
        require_ok(tr.invalid && !tr.completed() && !tr.okay(), {"invalid response: ", tr.convert2string()});
      s0.checks_on = 1;
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      start_part("change target and cancel C");
      tick(A, NONE);
      tick(B, A, 0);
      tick(B, A, 1, 0, 1);
      tick(C, B, 0, 1);
      tick(NONE, B, 1, 1);
      tick(D, NONE);
      tick(NONE, D);

      start_part("continue with C after error");
      tick(A, NONE);
      tick(B, A, 0);
      tick(B, A, 1, 0, 1);
      tick(C, B, 0, 1);
      tick(C, B, 1, 1);
      tick(D, C);
      tick(NONE, D);

      start_part("ordinary waits before error");
      tick(A, NONE);
      tick(B, A, 0);
      tick(B, A, 1, 0, 1);
      repeat (2) tick(C, B, 0);
      tick(C, B, 0, 1);
      tick(NONE, B, 1, 1, 2);
      tick(D, NONE);
      tick(NONE, D);

      start_part("reset during a wait");
      tick(A, NONE);
      tick(B, A, 0);
      tick(NONE, A, 1, 0, 1, 1, 2);
      tick(NONE, NONE, 1, 0, 0, 1);
      tick(NONE, NONE);
      tick(D, NONE);
      tick(NONE, D);

      start_part("reset during error");
      tick(A, NONE);
      tick(B, A, 0);
      tick(B, A, 1, 0, 1);
      tick(C, B, 0, 1);
      tick(NONE, B, 1, 0, 0, 1, 2);
      tick(NONE, NONE, 1, 0, 0, 1);
      tick(D, NONE);
      tick(NONE, D);

      start_part("IDLE changes to NONSEQ while waiting");
      tick(A, NONE);
      tick(NONE, A, 0);
      tick(B, A, 0);
      tick(B, A, 1, 0, 2);
      tick(C, B, 0, 1);
      tick(NONE, B, 1, 1);
      tick(D, NONE);
      tick(NONE, D);

      start_part("inactive bytes may be unknown");
      tick(HALF, NONE);
      tick(BYTE, HALF, 0);
      tick(BYTE, HALF, 1, 0, 1);
      tick(NONE, BYTE);
      tick(NONE, NONE);
      bad_read(0, "one cycle error is invalid");
      bad_read(1, "unknown data is invalid");
      bad_read(2, "wrong ready is invalid");
      bad_read(3, "unknown ready cannot be trusted");

      start_part("end with an outstanding address");
      drive(s0, 1, A, NONE, 1, 1, 0);
      @(negedge clk);
      drive(s0, 0, NONE, A, 0, 0, 0);
      @(negedge clk);
      phase.drop_objection(this);
    endtask

    function void check_phase(uvm_phase phase);
      require_ok(reports.config_count == 1, "one conflicting shared configuration report");
      require_ok(reports.open_count == 1 && !left_items.used(), "one open item report and no false completion");
      $display("CHECKS %0d", checks);
    endfunction
  endclass

  initial run_test();
endmodule
