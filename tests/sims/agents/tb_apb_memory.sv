// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The main test drives two real completer agents from independent pin stimulus.
// A separate interface connects a requester to a third completer.
module tb;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  import apb_profile_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  apb_if p0 (.clk, .rst_n);
  apb_if p1 (.clk, .rst_n);
  apb_if pair_bus (.clk, .rst_n);
  wire ready = p0.psel ? p0.pready : p1.pready;
  wire error = p0.psel ? p0.pslverr : p1.pslverr;
  wire [APB_DW-1:0] result_data = p0.psel ? p0.prdata : p1.prdata;

  class custom_memory extends apb_memory;
    int callbacks;
    function void on_write(bit [31:0] addr, bit [31:0] data, bit [3:0] strb);
      callbacks++;
      super.on_write(addr, data, strb);
    endfunction
  endclass

  class t_apb_memory extends uvm_test;
    `uvm_component_utils(t_apb_memory)
    apb_agent left, right, requester, target, observer;
    apb_cfg cfg0, cfg1, src, dst, watch;
    apb_memory m0, m1;
    custom_memory custom;
    uvm_tlm_analysis_fifo #(apb_item) q0, q1, qsrc, qdst, qwatch;
    int checks, reads[2], writes[2], verified;
    bit [31:0] shadow[2];

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function apb_agent bind_agent(string name, apb_cfg cfg, virtual apb_if vif, int base);
      cfg.vif = vif;
      cfg.err_mode = APB_ERR_TO_SEQ;
      cfg.base_addr = base;
      cfg.size_bytes = 16;
      uvm_config_db #(apb_cfg)::set(this, name, "cfg", cfg);
      return apb_agent::type_id::create(name, this);
    endfunction

    function void build_phase(uvm_phase phase);
      cfg0 = new("cfg0");
      cfg1 = new("cfg1");
      src = new("src");
      dst = new("dst");
      watch = new("watch");
      custom = new();
      cfg0.memory = custom;
      cfg0.role = APB_COMPLETER;
      cfg1.role = APB_COMPLETER;
      dst.role = APB_COMPLETER;
      watch.is_active = UVM_PASSIVE;
      left = bind_agent("left", cfg0, p0, 'h40);
      right = bind_agent("right", cfg1, p1, 'h80);
      requester = bind_agent("requester", src, pair_bus, 'h00);
      target = bind_agent("target", dst, pair_bus, 'h00);
      observer = bind_agent("observer", watch, pair_bus, 'h00);
      q0 = new("q0", this);
      q1 = new("q1", this);
      qsrc = new("qsrc", this);
      qdst = new("qdst", this);
      qwatch = new("qwatch", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      left.ap.connect(q0.analysis_export);
      right.ap.connect(q1.analysis_export);
      requester.ap.connect(qsrc.analysis_export);
      target.ap.connect(qdst.analysis_export);
      observer.ap.connect(qwatch.analysis_export);
    endfunction

    function void require_ok(bit ok, string why);
      checks++;
      if (!ok) `uvm_error("APB_MEMORY", $sformatf("cycle %0d: %s", p0.cycle, why))
    endfunction

    function void pins(virtual apb_if vif, bit sel, int addr, bit wr, bit [31:0] data, bit [3:0] strobe);
      vif.psel = sel;
      vif.penable = 0;
      vif.paddr = addr;
      vif.pwrite = wr;
      vif.pwdata = data;
`ifndef KIRIMA_APB3
      vif.pstrb = wr ? strobe : 0;
      vif.pprot = 0;
`endif
    endfunction

    function void idle();
      pins(p0, 0, 0, 0, 0, 0);
      pins(p1, 0, 0, 0, 0, 0);
    endfunction

    function void unchanged();
      require_ok(m0.write_count() == writes[0] && m1.write_count() == writes[1] &&
                 m0.read_count() == reads[0] && m1.read_count() == reads[1],
                 $sformatf("effects W %0d/%0d R %0d/%0d, expected W %0d/%0d R %0d/%0d",
                           m0.write_count(), m1.write_count(), m0.read_count(), m1.read_count(),
                           writes[0], writes[1], reads[0], reads[1]));
      require_ok(m0.peek('h40) == shadow[0] && m1.peek('h80) == shadow[1], "unexpected memory contents");
      require_ok(custom.callbacks == writes[0], "custom callback count");
      require_ok(!q0.used() && !q1.used(), "early or misrouted observation");
    endfunction

    function void observe(bit port1, bit wr, int addr, bit [31:0] data, bit [3:0] mask,
                          int waits, bit err, bit aborting);
      automatic uvm_tlm_analysis_fifo #(apb_item) fifo = port1 ? q1 : q0;
      apb_item t;
      if (!fifo.try_get(t)) begin
        require_ok(0, "response missing from selected port");
        return;
      end
      verified++;
      require_ok(t.write == wr && t.addr == addr && t.wait_states == waits && t.strb == (wr ? mask : 0) &&
                 t.was_reset == aborting && t.completed() != aborting && (aborting || t.slverr == err),
                 {"observed control: ", t.convert2string()});
      if (!err && !aborting)
        require_ok((wr ? t.wdata : t.rdata) == data, {"observed value: ", t.convert2string()});
    endfunction

    // after_value is an independent expectation for the word at the port's base.
    task transfer(bit port1, bit wr, bit [31:0] data, bit [31:0] after_value, int waits = 0,
                  bit fault = 0, bit effect_on_error = 0, bit [3:0] mask = APB_FULL,
                  int bad_addr = -1, bit aborting = 0);
      automatic apb_cfg cfg = port1 ? cfg1 : cfg0;
      automatic int addr = bad_addr >= 0 ? bad_addr : port1 ? 'h80 : 'h40;
      automatic bit err = fault || bad_addr >= 0;
      automatic bit [31:0] prior = shadow[port1];
      data &= APB_DATA;
      cfg.wait_states = waits;
      cfg.force_error = fault;
      cfg.apply_on_error = effect_on_error;
      pins(p0, !port1, addr, wr, data, mask);
      pins(p1, port1, addr, wr, data, mask);
      @(negedge clk);
      p0.penable = 1;
      p1.penable = 1;
      // Neither a policy change nor a global PENABLE changes the saved access.
      cfg.wait_states = waits + 1;
      cfg.force_error = !fault;
      cfg.apply_on_error = !effect_on_error;
      unchanged();
      repeat (waits) begin
        require_ok(ready === 0 && p0.pready === 0 && p1.pready === 0, "early ready");
        @(negedge clk);
        unchanged();
      end
      require_ok(ready === 1 && error === err && (port1 ? p0.pready : p1.pready) === 0, "response source");
      if (!wr && !err) require_ok(result_data === prior, $sformatf("read %h expected %h", result_data, prior));
      if (aborting) begin
        rst_n = 0;
        idle();
      end
      @(negedge clk);
      if (!aborting && bad_addr < 0 && (!fault || effect_on_error)) begin
        if (wr) writes[port1]++;
        else reads[port1]++;
      end
      shadow[port1] = after_value & APB_DATA;
      observe(port1, wr, addr, wr ? data : prior, mask, waits, err, aborting);
      unchanged();
      require_ok(p0.pready === 0 && p1.pready === 0 && p0.pslverr === 0 && p1.pslverr === 0,
                 "response held after completion or reset");
      idle();
      if (aborting) begin
        @(negedge clk);
        rst_n = 1;
        @(negedge clk);
      end
    endtask

    task matrix(bit port1);
      int delays[3] = '{0, 1, 4};
      bit [31:0] data;
      for (int w = 0; w < 2; w++) for (int k = 0; k < 3; k++) for (int e = 0; e < 2; e++) begin
        data = 32'h12ab_0040 + port1 * 16 + k * 2 + e;
        transfer(port1, w, data, w && !e ? data : shadow[port1], delays[k], e);
        transfer(!port1, 0, 0, shadow[!port1]);
      end
    endtask

    function void match_stream(uvm_tlm_analysis_fifo #(apb_item) fifo, bit wr, int waits, bit fail, bit [31:0] data);
      apb_item t;
      if (!fifo.try_get(t)) begin
        require_ok(0, "missing loopback event");
        return;
      end
      require_ok(t.completed() && t.write == wr && t.addr == 4 && t.wait_states == waits && t.slverr == fail &&
                 (wr ? t.wdata : t.rdata) == data && !fifo.used(), {"loopback: ", t.convert2string()});
    endfunction

    task loopback();
      apb_write_seq w;
      apb_read_seq r;
      for (int k = 0; k < 3; k++) begin
        dst.wait_states = k;
        dst.force_error = k == 1;
        if (k != 2) begin
          w = new();
          w.addr = 4;
          w.data = k == 0 ? 'h63 : 'h87;
          w.start(requester.sequencer);
          require_ok(w.tr.completed() && w.tr.slverr == (k == 1), "requester write response");
        end else begin
          r = new();
          r.addr = 4;
          r.start(requester.sequencer);
          require_ok(r.tr.completed() && !r.tr.slverr && r.data == 'h63, "requester readback");
        end
        @(negedge clk);
        match_stream(qsrc, k != 2, k, k == 1, k == 1 ? 'h87 : 'h63);
        match_stream(qdst, k != 2, k, k == 1, k == 1 ? 'h87 : 'h63);
        match_stream(qwatch, k != 2, k, k == 1, k == 1 ? 'h87 : 'h63);
        require_ok(target.completer.memory.write_count() == 1, "loopback duplicate write");
        unchanged();
      end
    endtask

    task run_phase(uvm_phase phase);
      apb_cfg c;
      phase.raise_objection(this);
      $display("PART roles and window:");
      require_ok(requester.driver != null && requester.sequencer != null && requester.completer == null &&
                 target.driver == null && target.sequencer == null && target.completer != null &&
                 observer.driver == null && observer.sequencer == null && observer.completer == null, "role mismatch");
      c = new();
      c.base_addr = APB_LAST - APB_BYTES + 1;
      c.size_bytes = APB_BYTES;
      require_ok(c.mapped(c.base_addr) && !c.mapped(0), "last mapped word");
      c.size_bytes = APB_BYTES * 2;
      require_ok(!c.valid_window(), "window wraps");
      c.size_bytes = 0;
      require_ok(!c.valid_window(), "empty window");
      m0 = left.completer.memory;
      m1 = right.completer.memory;
      require_ok(m0 != m1 && m0 != target.completer.memory && m1 != target.completer.memory, "memory alias");
      shadow[0] = 32'h1020_3040 & APB_DATA;
      shadow[1] = 32'h8090_a0b0 & APB_DATA;
      m0.preload('h40, shadow[0]);
      m1.preload('h80, shadow[1]);
      idle();
      repeat (2) @(negedge clk);
      rst_n = 1;
      @(negedge clk);
      $display("PART waits errors and two independent ports:");
      matrix(0);
      matrix(1);
      $display("PART write masks and write one to clear:");
      transfer(0, 1, 32'h1234_56ff, 32'h1234_56ff, 2);
      m0.set_write_one_clear('h40, 'h0f);
      if (!APB_3) begin
        transfer(0, 1, 32'hffff_ffa5, 32'h1234_56aa, 1, 0, 0, 1);
        transfer(0, 1, 'h0, 32'h1234_56aa, 1, 0, 0, 0);
      end
      transfer(0, 1, 32'h8765_43f3, APB_3 ? 32'h8765_43fc : 32'h8765_43f8, 1);
      m0.set_write_one_clear('h40, 0);
      $display("PART read to clear and error effects:");
      transfer(1, 1, 32'h7812_34ff, 32'h7812_34ff);
      m1.set_read_clear('h80, 'h0f);
      transfer(1, 0, 0, 32'h7812_34ff, 1, 1);
      transfer(1, 0, 0, 32'h7812_34f0, 3);
      transfer(1, 0, 0, 32'h7812_34f0);
      transfer(1, 1, 32'h8376_45a5, 32'h8376_45a5, 2, 1, 1);
      transfer(1, 0, 0, 32'h8376_45a0, 2, 1, 1);
      $display("PART wrong select unmapped and reset before completion:");
      transfer(0, 1, 'h34, shadow[0], 2, 0, 1, APB_FULL, 'h80);
      transfer(1, 0, 0, shadow[1], 1, 0, 1, APB_FULL, 'h90);
      if (APB_BYTES > 1) transfer(0, 1, 'h34, shadow[0], 1, 0, 1, APB_FULL, 'h41);
      transfer(0, 1, 'hcc, shadow[0], 2, 0, 0, APB_FULL, -1, 1);
      transfer(0, 0, 0, shadow[0]);
      transfer(1, 0, 0, shadow[1]);
      $display("PART active pair and passive observer:");
      loopback();
      $display("COMPLETER transfers=%0d writes=%0d/%0d reads=%0d/%0d", verified, writes[0], writes[1], reads[0], reads[1]);
      $display("CHECKS %0d", checks);
      phase.drop_objection(this);
    endtask
  endclass
  initial run_test();
endmodule
