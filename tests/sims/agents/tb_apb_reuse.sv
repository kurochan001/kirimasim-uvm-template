// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One requester, two peripherals and an optional observer. The same trace must
// be visible at the pins whether or not the observer exists.
module tb;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  apb_if bus (.clk, .rst_n);
  apb_if left (.clk, .rst_n);
  apb_if right (.clk, .rst_n);

  assign left.psel = bus.psel && !bus.paddr[8];
  assign right.psel = bus.psel && bus.paddr[8];
  assign left.penable = bus.penable;
  assign right.penable = bus.penable;
  assign left.pwrite = bus.pwrite;
  assign right.pwrite = bus.pwrite;
  assign left.paddr = bus.paddr;
  assign right.paddr = bus.paddr;
  assign left.pwdata = bus.pwdata;
  assign right.pwdata = bus.pwdata;
`ifndef KIRIMA_APB3
  assign left.pstrb = bus.pstrb;
  assign right.pstrb = bus.pstrb;
  assign left.pprot = bus.pprot;
  assign right.pprot = bus.pprot;
`endif
  assign bus.pready  = left.psel ? left.pready  : right.psel ? right.pready  : 0;
  assign bus.prdata  = left.psel ? left.prdata  : right.psel ? right.prdata  : 0;
  assign bus.pslverr = left.psel ? left.pslverr : right.psel ? right.pslverr : 0;

  // The runner compares every sample including waits, idle and reset.
  always @(posedge clk) begin
    $display("PINS %0d %b %b%b%b %b%b %h %h %h %h %h %b%b", bus.cycle, rst_n, bus.psel, bus.penable, bus.pwrite,
             left.psel, right.psel, bus.paddr, bus.pwdata, bus.prdata, bus.pstrb, bus.pprot, bus.pready, bus.pslverr);
  end

  class one_access extends apb_base_seq;
    apb_item tr;
    function new();
      super.new("one_access");
      tr = new("tr");
    endfunction
    task body();
      start_item(tr);
      finish_item(tr);
    endtask
  endclass

  class t_apb_reuse extends uvm_test;
    `uvm_component_utils(t_apb_reuse)
    apb_agent master, first, second, snoop;
    uvm_tlm_analysis_fifo #(apb_item) all_q, first_q, second_q, snoop_q;
    bit watching;
    int checks, count0, count1;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function apb_agent create_agent(string name, virtual apb_if vif,
                                    apb_role_e role, int base, int waits, bit passive = 0);
      automatic apb_cfg cfg = new(name);
      cfg.vif = vif;
      cfg.role = role;
      if (passive) cfg.is_active = UVM_PASSIVE;
      cfg.err_mode = APB_ERR_TO_SEQ;
      cfg.base_addr = base;
      cfg.size_bytes = 16;
      cfg.wait_states = waits;
      uvm_config_db #(apb_cfg)::set(this, name, "cfg", cfg);
      return apb_agent::type_id::create(name, this);
    endfunction

    function void build_phase(uvm_phase phase);
      master = create_agent("master", bus, APB_REQUESTER, 0, 0);
      first = create_agent("first", left, APB_COMPLETER, 0, 0);
      second = create_agent("second", right, APB_COMPLETER, 'h100, 3);
      watching = $test$plusargs("APB_OBSERVER");
      if (watching) snoop = create_agent("snoop", bus, APB_REQUESTER, 0, 0, 1);
      all_q = new("all_q", this);
      first_q = new("first_q", this);
      second_q = new("second_q", this);
      snoop_q = new("snoop_q", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      master.ap.connect(all_q.analysis_export);
      first.ap.connect(first_q.analysis_export);
      second.ap.connect(second_q.analysis_export);
      if (watching) snoop.ap.connect(snoop_q.analysis_export);
    endfunction

    function void require_ok(bit ok, string why);
      checks++;
      if (!ok) `uvm_error("APB_REUSE", why)
    endfunction

    function void take(uvm_tlm_analysis_fifo #(apb_item) q, bit wr, int addr, int data, bit fail, int waits);
      apb_item t;
      if (!q.try_get(t)) begin
        require_ok(0, $sformatf("no observation at %h", addr));
        return;
      end
      require_ok(t.completed() && t.write == wr && t.addr == addr && t.slverr == fail &&
                 t.wait_states == waits && t.end_cycle == t.setup_cycle + 1 + waits &&
                 (fail || (wr ? t.wdata : t.rdata) == data), t.convert2string());
    endfunction

    task access(bit wr, int addr, int data, bit fail = 0);
      automatic one_access seq = new();
      automatic int waits = addr[8] ? 3 : 0;
      seq.tr.addr = addr;
      seq.tr.write = wr;
      seq.tr.wdata = wr ? data : 0;
      seq.tr.strb = wr ? apb_profile_pkg::APB_FULL : 0;
      seq.start(master.sequencer);
      @(negedge clk);
      require_ok(seq.tr.completed() && seq.tr.slverr == fail && seq.tr.wait_states == waits &&
                 (wr || fail || seq.tr.rdata == data), {"driver: ", seq.tr.convert2string()});
      take(all_q, wr, addr, data, fail, waits);
      if (watching) take(snoop_q, wr, addr, data, fail, waits);
      if (addr[8]) begin
        take(second_q, wr, addr, data, fail, waits);
        count1++;
      end else begin
        take(first_q, wr, addr, data, fail, waits);
        count0++;
      end
      require_ok(!first_q.used() && !second_q.used() && !all_q.used() && !snoop_q.used(), "extra observation");
    endtask

    task restart();
      rst_n = 0;
      repeat (2) @(negedge clk);
      rst_n = 1;
      @(negedge clk);
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      $display("PART two peripheral ports with different wait counts:");
      restart();
      access(1, 'h004, 'h5a);
      access(1, 'h104, 'ha5);
      access(0, 'h004, 'h5a);
      access(1, 'h014, 'hff, 1);
      access(1, 'h008, 'h36);
      restart();
      access(0, 'h104, 'ha5);
      access(0, 'h008, 'h36);
      access(0, 'h004, 'h5a);
      require_ok(first.completer.memory.write_count() == 2 && second.completer.memory.write_count() == 1 &&
                 first.completer.memory.peek('h104) == 0 && second.completer.memory.peek('h004) == 0,
                 "peripheral state leaked or an error modified memory");
      require_ok(count0 == 6 && count1 == 2, "wrong port counts");
      $display("REUSE observer=%0d first=%0d second=%0d", watching, count0, count1);
      $display("CHECKS %0d", checks);
      phase.drop_objection(this);
    endtask
  endclass

  initial run_test();
endmodule
