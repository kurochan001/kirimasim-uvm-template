// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Handwritten manager, registered data owner and a separate byte model. No
// ready or response observed on the bus is used to plan later expectations.
module tb;
  import uvm_pkg::*;
  import ahb_agent_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  ahb_if s0 (.clk, .rst_n);
  ahb_if s1 (.clk, .rst_n);

  // Send all higher addresses to S1, including the hole beyond its memory.
  bit [1:0] owner;
  always @(posedge clk)
    if (!rst_n) owner <= 0;
    else if (s0.hready) owner <= s0.htrans == 0 ? 0 : s0.hsel ? 1 : 2;
  assign s0.hready = owner == 1 ? s0.hreadyout : owner == 2 ? s1.hreadyout : 1;
  assign s1.hready = s0.hready;
  wire response = owner == 1 ? s0.hresp : owner == 2 ? s1.hresp : 0;
  wire [31:0] rdata = owner == 1 ? s0.hrdata : owner == 2 ? s1.hrdata : 0;

  always @(posedge clk)
    $display("PINS %0d %b %b", s0.cycle,
             {rst_n,s0.hsel,s0.haddr,s0.htrans,s0.hwrite,s0.hsize,s0.hburst,s0.hprot,s0.hmastlock,
              s0.hwdata,s0.hready,s0.hreadyout,s0.hresp,s0.hrdata},
             {s1.hsel,s1.haddr,s1.htrans,s1.hwrite,s1.hsize,s1.hburst,s1.hprot,s1.hmastlock,
              s1.hwdata,s1.hready,s1.hreadyout,s1.hresp,s1.hrdata});

  typedef struct packed {
    bit valid, port1, write, fault;
    bit [31:0] addr, data;
    bit [2:0] size;
    bit [3:0] mask;
    int unsigned delay_count;
  } req_t;
  localparam req_t IDLE = '0;

  // Callers specify literal lane masks. They do not use the interface helper.
  function automatic req_t req(bit [31:0] addr, bit wr, bit [31:0] data = 0,
                               int waits = 0, bit fault = 0, bit [2:0] size = 2, bit [3:0] mask = '1);
    return {1'b1, addr >= 1024, wr, fault, addr, data, size, mask, waits};
  endfunction

  class t_ahb_memory extends uvm_test;
    `uvm_component_utils(t_ahb_memory)
    ahb_agent left, right, observer;
    ahb_cfg cfg0, cfg1;
    uvm_tlm_analysis_fifo #(ahb_item) seen0, seen1;
    bit [7:0] expected [bit [31:0]];
    int checks, count0, count1, observations;
    bit [11:0] matrix0, matrix1;
    bit [3:0] turns;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function ahb_agent target(string name, ahb_cfg cfg, virtual ahb_if vif, int base);
      cfg.vif = vif;
      cfg.is_active = UVM_ACTIVE;
      cfg.base_addr = base;
      uvm_config_db #(ahb_cfg)::set(this, name, "cfg", cfg);
      return ahb_agent::type_id::create(name, this);
    endfunction

    function void build_phase(uvm_phase phase);
      ahb_cfg passive;
      if ($test$plusargs("AHB_OBSERVER")) begin
        passive = new("passive");
        passive.vif = s0;
        uvm_config_db #(ahb_cfg)::set(this, "observer", "cfg", passive);
        observer = ahb_agent::type_id::create("observer", this);
      end
      cfg0 = new("cfg0");
      cfg1 = new("cfg1");
      left = target("left", cfg0, s0, 0);
      right = target("right", cfg1, s1, 1024);
      seen0 = new("seen0", this);
      seen1 = new("seen1", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      left.ap.connect(seen0.analysis_export);
      right.ap.connect(seen1.analysis_export);
    endfunction

    function void require_ok(bit ok, string what);
      checks++;
      if (!ok) `uvm_error("AHB_MEMORY", $sformatf("cycle %0d: %s", clk ? s0.cycle : s0.cycle - 1, what))
    endfunction

    function void put(virtual ahb_if v, bit port1, req_t offer, req_t previous);
      v.hsel = offer.valid && offer.port1 == port1;
      v.haddr = offer.addr;
      v.htrans = offer.valid ? 2 : 0;
      v.hwrite = offer.write;
      v.hsize = offer.size;
      v.hburst = 0;
      v.hprot = 3;
      v.hmastlock = 0;
      v.hwdata = previous.data;
      for (int i = 0; i < 4; i++)
        if (!previous.mask[i]) v.hwdata[8*i +: 8] = 'x;
    endfunction

    function bit [31:0] reference_word(req_t r, bit [3:0] mask);
      bit [31:0] value;
      bit [31:0] index;
      value = 0;
      for (int i = 0; i < 4; i++) begin
        index = (r.addr & 32'hffff_fffc) + i;
        if (mask[i] && expected.exists(index)) value[8*i +: 8] = expected[index];
      end
      return value;
    endfunction

    function void inspect(req_t r, int waits, bit error, bit aborting, int age);
      ahb_item t;
      automatic uvm_tlm_analysis_fifo #(ahb_item) fifo = r.port1 ? seen1 : seen0;
      if (!fifo.try_get(t)) begin
        require_ok(0, $sformatf("missing response for %h", r.addr));
        return;
      end
      observations++;
      require_ok(t.addr === r.addr && t.write === r.write && t.size === r.size && t.lanes == r.mask,
            {"wrong address owner: ", t.convert2string()});
      require_ok(t.wait_states == waits && t.end_cycle == s0.cycle - 1 && t.start_cycle == t.end_cycle - age,
            {"wrong timing: ", t.convert2string()});
      require_ok(!t.invalid && t.was_reset == aborting && t.completed() == !aborting &&
            t.okay() == !(error || aborting) && (aborting || t.resp === error),
            {"wrong outcome: ", t.convert2string()});
      if (!error && !aborting)
        require_ok(t.data === reference_word(r, r.mask), {"wrong active bytes: ", t.convert2string()});
    endfunction

    task tick(req_t offer, req_t old, bit ready = 1, bit error = 0, bit aborting = 0,
              int waits = 0, int abort_age = 0);
      automatic bit ending = old.valid && (aborting || ready);
      automatic bit [31:0] base = old.addr & 32'hffff_fffc;
      automatic ahb_memory mem = old.port1 ? right.responder.memory : left.responder.memory;
      rst_n = !aborting;
      // Change the live policy during a wait. Only the next acceptance may see it.
      cfg0.wait_states = offer.port1 ? 0 : offer.delay_count;
      cfg1.wait_states = offer.port1 ? offer.delay_count : 0;
      cfg0.force_error = !offer.port1 && offer.fault;
      cfg1.force_error = offer.port1 && offer.fault;
      put(s0, 0, offer, old);
      put(s1, 1, offer, old);
      @(posedge clk);
      if (!aborting) begin
        require_ok(owner == (!old.valid ? 0 : old.port1 ? 2 : 1), "wrong data owner");
        require_ok(s0.hready === ready && response === error,
              $sformatf("owner %0d address %h, expected ready/resp %b%b, got %b%b",
                         owner, old.addr, ready, error, s0.hready, response));
        if (!old.valid || old.port1) require_ok({s0.hreadyout, s0.hresp} === 2'b10, "S0 did not idle");
        if (!old.valid || !old.port1) require_ok({s1.hreadyout, s1.hresp} === 2'b10, "S1 did not idle");
        if (ending && !error && !old.write)
          for (int i = 0; i < 4; i++)
            if (old.mask[i]) require_ok(rdata[8*i +: 8] === (expected.exists(base+i) ? expected[base+i] : 0),
                                   $sformatf("wrong read byte at %h", base+i));
      end
      @(negedge clk);
      if (aborting)
        require_ok({s0.hreadyout, s0.hresp, s1.hreadyout, s1.hresp} === 4'b1010, "reset did not clear responses");
      if (ending && !error && !aborting && old.write) begin
        if (old.port1) count1++;
        else count0++;
        for (int i = 0; i < 4; i++)
          if (old.mask[i]) expected[base+i] = old.data[8*i +: 8];
      end
      require_ok(left.responder.memory.write_count() == count0 && right.responder.memory.write_count() == count1,
            $sformatf("write count at %h expected %0d/%0d, got %0d/%0d", old.addr, count0, count1,
                       left.responder.memory.write_count(), right.responder.memory.write_count()));
      if (old.valid) require_ok(mem.read_word(base) === reference_word(old, 4'hf), "memory or neighbor changed");
      if (ending) inspect(old, waits, error, aborting, aborting ? abort_age : waits + 1 + error);
      require_ok(!seen0.used() && !seen1.used(), "duplicate, premature or misrouted response");
      if (ending && offer.valid && !aborting) turns[{old.write,offer.write}] = 1;
    endtask

    task finish_beat(req_t r, req_t next_offer = IDLE);
      automatic bit err = r.fault || r.addr >= 2048;
      repeat (r.delay_count) tick(next_offer, r, 0);
      if (err) tick(next_offer, r, 0, 1);
      tick(next_offer, r, 1, err, 0, r.delay_count);
    endtask

    task single_beat(req_t r);
      tick(r, IDLE);
      finish_beat(r);
    endtask

    task matrix(bit target1);
      req_t first, recovery;
      int waits, index;
      automatic int base = target1 ? 1024 : 0;
      for (int w = 0; w < 2; w++)
        for (int k = 0; k < 3; k++)
          for (int e = 0; e < 2; e++) begin
            index = w*6 + k*2 + e;
            waits = k == 0 ? 0 : k == 1 ? 1 : 4;
            first = req(base + 32, w, 32'h8900_1200 + base + index, waits, e);
            recovery = req(1024 - base + 36, k == 1, 32'h7700_3456 + index);
            tick(first, IDLE);
            finish_beat(first, recovery);
            finish_beat(recovery);
            if (target1) matrix1[index] = 1;
            else matrix0[index] = 1;
            single_beat(req(base + 32, 0));
          end
    endtask

    // The separate rule test counts pin diagnostics. Here isolate the memory
    // and analysis port behavior for deliberately invalid transfers.
    task bad_write(int kind);
      ahb_item t;
      automatic req_t r = req(64, 1, 32'h1111_2222, 1);
      if (kind == 0) r.addr = 65;
      if (kind == 1) r.size = 3;
      s0.checks_on = 0;
      tick(r, IDLE);
      put(s0, 0, IDLE, r);
      put(s1, 1, IDLE, r);
      if (kind == 2) s0.hwdata[7:0] = 'x;
      require_ok({s0.hreadyout, s0.hresp} === 2'b00, "missing ordinary wait");
      @(negedge clk);
      require_ok(!seen0.used() && left.responder.memory.write_count() == count0, "write during wait");
      if (kind < 2) begin
        require_ok({s0.hreadyout, s0.hresp} === 2'b01, "missing first ERROR cycle");
        @(negedge clk);
        require_ok({s0.hreadyout, s0.hresp} === 2'b11, "missing second ERROR cycle");
      end else begin
        s0.hwdata = kind == 2 ? r.data : ~r.data;
        require_ok({s0.hreadyout, s0.hresp} === 2'b10, "unexpected extra wait");
      end
      @(negedge clk);
      require_ok(seen0.used() == 1 && !seen1.used(), "invalid write ownership");
      if (seen0.try_get(t)) require_ok(t.invalid && !t.completed() && !t.okay(), "bad transfer accepted");
      require_ok(left.responder.memory.write_count() == count0 &&
                 left.responder.memory.read_word(64) == 32'habcd_9a78, "invalid write changed memory");
      s0.checks_on = 1;
    endtask

    task reset_abort(bit during_error, bit target1 = 0, bit wr = 1);
      automatic int addr = target1 ? 1056 : 32;
      automatic req_t r = req(addr, wr, 32'hdead_beef, during_error ? 0 : 4, during_error);
      tick(r, IDLE);
      tick(req(target1 ? 0 : 1024, 0), r, 0, during_error);
      tick(IDLE, r, 1, 0, 1, !during_error, 2);
      tick(IDLE, IDLE, 1, 0, 1);
      single_beat(req(addr, 0));
    endtask

    task run_phase(uvm_phase phase);
      req_t a, b, c;
      ahb_cfg window;
      phase.raise_objection(this);
      $display("PART address window:");
      window = new();
      window.size_bytes = 0;
      require_ok(!window.valid_window(), "empty window");
      window.base_addr = 32'hffff_fffc;
      window.size_bytes = 4;
      require_ok(window.mapped(32'hffff_fffc, 2) && window.mapped(32'hffff_ffff, 0) &&
            !window.mapped(0, 0) && !window.mapped(32'hffff_fffb, 0), "upper boundary");
      window.size_bytes = 5;
      require_ok(!window.valid_window(), "wraparound window");
      window.size_bytes = 3;
      require_ok(!window.mapped(32'hffff_fffc, 2) && window.mapped(32'hffff_fffc, 1), "partial word");
      repeat (2) tick(IDLE, IDLE, 1, 0, 1);
      tick(IDLE, IDLE);

      $display("PART early write and two-cycle error with cancellation:");
      a = req(32, 1, 32'h89ab_cdef, 1);
      b = req(1028, 0, 0, 0, 1);
      c = req(36, 0);
      tick(a, IDLE);
      tick(b, a, 0);
      tick(b, a, 1, 0, 0, 1);
      tick(c, b, 0, 1);
      tick(IDLE, b, 1, 1);
      single_beat(req(32, 0));
      single_beat(req(1056, 1, 32'hf055_5a5a));

      $display("PART twelve response cases per target and recovery:");
      matrix(0);
      matrix(1);
      require_ok(matrix0 == 12'hfff && matrix1 == 12'hfff && turns == 4'hf, "response or direction case missing");

      $display("PART same address forwarding and inactive lanes:");
      a = req(64, 1, 32'h1234_5678, 1);
      b = req(64, 0);
      tick(a, IDLE);
      finish_beat(a, b);
      finish_beat(b);
      single_beat(req(65, 1, 32'h0000_9a00, 1, 0, 0, 4'h2));
      single_beat(req(66, 1, 32'habcd_0000, 4, 0, 1, 4'hc));
      single_beat(req(65, 0, 0, 0, 0, 0, 4'h2));
      single_beat(req(66, 0, 0, 1, 0, 1, 4'hc));
      single_beat(req(64, 0));
      require_ok(left.responder.memory.read_word(64) == 32'habcd_9a78, "byte ordering");

      single_beat(req(1089, 1, 32'h0000_ef00, 0, 0, 0, 4'h2));
      single_beat(req(1089, 0, 0, 1, 0, 0, 4'h2));
      single_beat(req(1090, 1, 32'h6789_0000, 1, 0, 1, 4'hc));
      single_beat(req(1090, 0, 0, 0, 0, 1, 4'hc));
      $display("PART invalid size or data cannot modify memory:");
      for (int kind = 0; kind < 4; kind++) bad_write(kind);
      single_beat(req(64, 0));
      $display("PART mapped boundary and unmapped default target:");
      single_beat(req(2044, 1, 32'h2468_ace0));
      single_beat(req(2048, 1, 32'h1234_5678, 1));
      single_beat(req(2048, 0));
      single_beat(req(2044, 0));
      $display("PART reset while waiting or in error:");
      reset_abort(0);
      reset_abort(1);
      reset_abort(0, 0, 0);
      reset_abort(1, 1, 1);
      reset_abort(0, 1, 0);
      single_beat(req(1056, 0));
      $display("OBSERVER %0d", observer != null);
      if (observer != null) require_ok(observer.driver == null && observer.responder == null &&
          observer.sequencer == null && observer.coverage != null, "passive agent components");
      $display("AHB matrix=%h/%h turns=%h writes=%0d/%0d observations=%0d", matrix0, matrix1, turns,
               count0, count1, observations);
      $display("CHECKS %0d", checks);
      phase.drop_objection(this);
    endtask
  endclass

  initial run_test();
endmodule
