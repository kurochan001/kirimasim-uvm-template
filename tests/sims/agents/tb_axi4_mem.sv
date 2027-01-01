// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The AXI4 memory agent without a design. A small manager in this module sends bursts and writes down
// what it saw. The test compares its record with what the monitor reports, and with a memory of its
// own. It walks through a burst byte by byte, and so does not share the arithmetic of axi4_pkg.
// "PART" lines say which message IDs must be reported until the next one.
module tb;
  import uvm_pkg::*;
  import axi4_pkg::*;
  import axi4_mem_agent_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;
  axi4_if vif (.clk, .rst_n);
  int checks = 0;

  // The manager --------------------------------------------------------------------------------------

  class sent_t;
    bit write;
    burst_t at;
    bit [3:0] cache = $urandom_range(1) ? 4'($urandom) | 4'h2 : 4'($urandom) & 4'h1;   // no allocate bit without the modifiable bit
    bit [2:0] prot = 3'($urandom);
    bit [63:0] data[$];
    bit [7:0] strb[$];
    bit [1:0] resp[$];
    longint unsigned valid, address, first, last, done;
  endclass
  sent_t ar_todo[$], aw_todo[$], w_todo[$], r_open[16][$], b_open[16][$], done_reads[$], done_writes[$], asked_reads[$], asked_writes[$];
  sent_t ar_now, aw_now, w_now, r_last;
  int w_beat = 0, busy = 0, switches = 0, cycles = 0;
  int early_ar = 0, early_aw = 0, early_w = 0;   // READY at 1 when VALID was not
  int low_ar = 0, low_aw = 0, low_w = 0;
  int slow = 0;              // percent of the cycles in which the manager waits
  bit w_waits = 1'b0;        // no write data while 1
  bit w_unknown = 1'b0;      // write data is X while 1
  bit hand_drive;           // manual manager pins in the routing and conflict tests
  bit stall_answers = 1'b0;  // hold RREADY and BREADY low, still issue requests
  logic was_arvalid = 1'b0, was_awvalid = 1'b0, was_wvalid = 1'b0;

  function automatic bit go();
    return slow == 0 || $urandom_range(99) >= slow;
  endfunction

  always @(posedge clk) begin
    automatic sent_t x;
    if (hand_drive) begin
      // The test drives requests and READY. Only t_axi4_conflict drives responses too.
    end else if (!rst_n) begin
      ar_todo.delete(); aw_todo.delete(); w_todo.delete(); asked_reads.delete(); asked_writes.delete(); done_reads.delete(); done_writes.delete();
      foreach (r_open[id]) begin r_open[id].delete(); b_open[id].delete(); end
      ar_now = null; aw_now = null; w_now = null; r_last = null; w_beat = 0; busy = 0;
      vif.arvalid <= 1'b0; vif.awvalid <= 1'b0; vif.wvalid <= 1'b0; vif.rready <= 1'b1; vif.bready <= 1'b1;
    end else begin
      cycles++;
      low_ar += int'(!vif.arready); low_aw += int'(!vif.awready); low_w += int'(!vif.wready);
      early_ar += int'(vif.arready && !was_arvalid); early_aw += int'(vif.awready && !was_awvalid); early_w += int'(vif.wready && !was_wvalid);
      was_arvalid = vif.arvalid; was_awvalid = vif.awvalid; was_wvalid = vif.wvalid;
      if (vif.bvalid && vif.bready && b_open[vif.bid].size() > 0) begin
        x = b_open[vif.bid].pop_front();
        x.resp.push_back(vif.bresp); x.done = vif.cycle; done_writes.push_back(x); busy--;
      end
      if (vif.rvalid && vif.rready && r_open[vif.rid].size() > 0) begin
        x = r_open[vif.rid][0];
        if (x.data.size() == 0) x.first = vif.cycle;
        if (r_last != null && r_last != x && !r_last.done) switches++;
        x.data.push_back(vif.rdata); x.resp.push_back(vif.rresp); r_last = x;
        if (vif.rlast) begin x.last = vif.cycle; x.done = vif.cycle; void'(r_open[vif.rid].pop_front()); done_reads.push_back(x); busy--; end
      end
      if (vif.arvalid && vif.arready) begin ar_now.address = vif.cycle; r_open[ar_now.at.id].push_back(ar_now); asked_reads.push_back(ar_now); ar_now = null; end
      if (vif.awvalid && vif.awready) begin aw_now.address = vif.cycle; b_open[aw_now.at.id].push_back(aw_now); asked_writes.push_back(aw_now); aw_now = null; end
      if (vif.wvalid && vif.wready) begin
        if (w_beat == 0) w_now.first = vif.cycle;
        w_now.last = vif.cycle; w_beat++;
        if (w_beat == w_now.data.size()) begin w_now = null; w_beat = 0; end
      end
      if (ar_now == null && ar_todo.size() > 0 && go()) begin ar_now = ar_todo.pop_front(); ar_now.valid = vif.cycle + 1; end
      if (aw_now == null && aw_todo.size() > 0 && go()) begin aw_now = aw_todo.pop_front(); aw_now.valid = vif.cycle + 1; end
      if (w_now == null && w_todo.size() > 0 && !w_waits) w_now = w_todo.pop_front();
      vif.arvalid <= ar_now != null;
      if (ar_now != null) begin vif.arid <= ar_now.at.id; vif.araddr <= ar_now.at.addr; vif.arlen <= ar_now.at.len; vif.arsize <= ar_now.at.size; vif.arburst <= ar_now.at.burst; vif.arcache <= ar_now.cache; vif.arprot <= ar_now.prot; end
      vif.awvalid <= aw_now != null;
      if (aw_now != null) begin vif.awid <= aw_now.at.id; vif.awaddr <= aw_now.at.addr; vif.awlen <= aw_now.at.len; vif.awsize <= aw_now.at.size; vif.awburst <= aw_now.at.burst; vif.awcache <= aw_now.cache; vif.awprot <= aw_now.prot; end
      // a beat that is offered stays until it is taken
      if (w_now != null && ((vif.wvalid && !vif.wready) || go())) begin
        vif.wvalid <= 1'b1; vif.wdata <= w_unknown ? 'x : w_now.data[w_beat]; vif.wstrb <= w_now.strb[w_beat]; vif.wlast <= w_beat == w_now.data.size() - 1;
      end else vif.wvalid <= 1'b0;
      vif.rready <= !stall_answers && go(); vif.bready <= !stall_answers && go();
    end
  end

  // Answers the first write and the first read only when the test says so
  class holding_responder extends axi4_mem_responder;
    `uvm_object_utils(holding_responder)
    axi4_mem_item held, held_read;
    function new(string name = "holding_responder"); super.new(name); endfunction
    virtual function void respond(axi4_mem_item t);
      super.respond(t);
      if (t.write && held == null) begin held = t; t.hold = 1'b1; end
      if (!t.write && held_read == null) begin held_read = t; t.hold = 1'b1; end
    endfunction
  endclass

  // The test -------------------------------------------------------------------------------------------

  class t_axi4_mem extends uvm_test;
    `uvm_component_utils(t_axi4_mem)
    axi4_mem_agent    agent, watcher;
    axi4_mem_cfg      cfg, watcher_cfg;
    holding_responder responder;
    uvm_tlm_analysis_fifo #(axi4_mem_item) seen, seen_too, requests;
    bit [7:0] shadow[bit [31:0]];
    string    name;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      axi4_mem_responder::type_id::set_type_override(holding_responder::get_type());
      cfg = axi4_mem_cfg::type_id::create("cfg");
      cfg.vif = vif;
      watcher_cfg = axi4_mem_cfg::type_id::create("watcher_cfg");
      watcher_cfg.vif = vif; watcher_cfg.is_active = UVM_PASSIVE; watcher_cfg.coverage_on = 1'b0;
      uvm_config_db#(axi4_mem_cfg)::set(this, "agent", "cfg", cfg);
      uvm_config_db#(axi4_mem_cfg)::set(this, "watcher", "cfg", watcher_cfg);
      agent = axi4_mem_agent::type_id::create("agent", this);
      watcher = axi4_mem_agent::type_id::create("watcher", this);
      seen = new("seen", this); seen_too = new("seen_too", this); requests = new("requests", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agent.monitor.ap.connect(seen.analysis_export);
      watcher.monitor.ap.connect(seen_too.analysis_export);
      agent.monitor.request_ap.connect(requests.analysis_export);
      if (!$cast(responder, agent.responder)) `uvm_fatal("TEST", "the factory did not replace the responder")
      responder.held = new(); responder.held_read = new();     // so that nothing is held at first
    endfunction

    function void same(string what, longint got, longint expected);
      checks++;
      if (got !== expected) `uvm_error("CHECK", $sformatf("%s: %s: got %0h, expected %0h", name, what, got, expected))
    endfunction

    function void in_range(string what, longint got, longint low, longint high);
      checks++;
      if (got < low || got > high) `uvm_error("CHECK", $sformatf("%s: %s: got %0d, expected %0d to %0d", name, what, got, low, high))
    endfunction

    // The addresses of the bytes of a burst, beat by beat, in the order of the bus
    function void walk(burst_t at, output bit [31:0] bytes[$], output int beat_of[$]);
      bit [31:0] size = 32'd1 << at.size, total = size * (32'(at.len) + 1), position = at.addr, bottom = at.addr / total * total;
      for (int n = 0; n <= int'(at.len); n++) begin
        if (at.burst == 2'd0) position = at.addr;
        do begin bytes.push_back(position); beat_of.push_back(n); position++; end while (position % size != 0);
        if (at.burst == 2'd2 && position == bottom + total) position = bottom;
      end
    endfunction

    function void send(bit write, int id, bit [31:0] addr, int beats, int size = 3, int burst = 1, bit holes = 1'b0);
      sent_t x = new;
      bit [31:0] bytes[$];
      int beat_of[$];
      x.write = write;
      x.at = '{4'(id), addr, 8'(beats - 1), 3'(size), 2'(burst)};
      busy++;
      if (!write) begin ar_todo.push_back(x); return; end
      repeat (beats) begin x.data.push_back({$urandom, $urandom}); x.strb.push_back(8'h0); end
      walk(x.at, bytes, beat_of);
      foreach (bytes[n]) if (!holes || $urandom_range(3) != 0) x.strb[beat_of[n]][bytes[n][2:0]] = 1'b1;
      aw_todo.push_back(x); w_todo.push_back(x);
    endfunction

    task drain();
      for (int n = 0; busy > 0; n++) begin
        @(posedge clk);
        if (n == 20000) begin `uvm_error("CHECK", $sformatf("%s: %0d bursts have no end", name, busy)) break; end
      end
      repeat (2) @(posedge clk);
    endtask

    function bit [1:0] response_of(sent_t x);
      response_of = 2'd0;
      foreach (x.resp[n]) if (x.resp[n] > response_of) response_of = x.resp[n];
    endfunction

    function void compare_item(sent_t x, axi4_mem_item t);
      same("direction", t.write, x.write); same("address, ID and shape", t.at, x.at); same("cache and protection", {t.cache, t.prot}, {x.cache, x.prot});
      same("number of beats", t.data.size(), x.data.size());
      foreach (x.data[n]) same("data", t.data[n], x.data[n]);
      if (x.write) foreach (x.strb[n]) same("strobes", t.strb[n], x.strb[n]);
      same("number of responses", t.resp.size(), x.resp.size());
      foreach (x.resp[n]) same("response", t.resp[n], x.resp[n]);
      same("cycle of VALID", t.valid_cycle, x.valid); same("cycle of the address", t.address_cycle, x.address);
      same("cycle of the first beat", t.first_cycle, x.first); same("cycle of the last beat", t.last_cycle, x.last); same("cycle of the end", t.end_cycle, x.done);
    endfunction

    // Waits for the end of the traffic and compares everything: the memory of the test, the manager's
    // record and the two monitors. A read that overlaps a write of the same round is not allowed.
    task compare(bit [31:0] error_from = '1, bit [31:0] error_to = '0);
      axi4_mem_item t, u;
      sent_t reads[$], writes[$];
      bit [31:0] bytes[$];
      int beat_of[$];
      drain();
      reads = done_reads; writes = done_writes;
      same("bursts seen", seen.used(), reads.size() + writes.size());
      same("requests seen", requests.used(), reads.size() + writes.size());
      same("bursts seen by the passive agent", seen_too.used(), reads.size() + writes.size());
      while (seen.try_get(t)) begin
        void'(requests.try_get(u));
        if (t.write ? done_writes.size() == 0 : done_reads.size() == 0) break;
        if (t.write) compare_item(done_writes.pop_front(), t); else compare_item(done_reads.pop_front(), t);
        if (seen_too.try_get(u)) begin
          same("the passive agent sees the same burst", u.at, t.at);
          same("the passive agent sees the same end", u.end_cycle, t.end_cycle);
        end
      end
      foreach (writes[n]) begin
        bytes.delete(); beat_of.delete();
        walk(writes[n].at, bytes, beat_of);
        same("write response", response_of(writes[n]), bytes[0] >= error_from && bytes[0] <= error_to ? 2'd2 : 2'd0);
        if (response_of(writes[n]) == 2'd0)
          foreach (bytes[k]) if (writes[n].strb[beat_of[k]][bytes[k][2:0]]) shadow[bytes[k]] = writes[n].data[beat_of[k]][8*bytes[k][2:0] +: 8];
      end
      foreach (reads[n]) begin
        bytes.delete(); beat_of.delete();
        walk(reads[n].at, bytes, beat_of);
        foreach (bytes[k]) begin
          bit bad = bytes[k] >= error_from && bytes[k] <= error_to;
          bit [7:0] right;
          same("read response", reads[n].resp[beat_of[k]], bad ? 2'd2 : 2'd0);
          right = shadow.exists(bytes[k]) ? shadow[bytes[k]] : agent.memory.untouched(bytes[k]);
          same($sformatf("byte at %h", bytes[k]), reads[n].data[beat_of[k]][8*bytes[k][2:0] +: 8], bad ? 8'(~right) : right);   // wrong on purpose with an error
        end
      end
      done_reads.delete(); done_writes.delete();
    endtask

    task start_part(string name, string ids = "");
      this.name = name;
      @(negedge clk) $display("PART %s: %s", name, ids);
      @(posedge clk);
      switches = 0; early_ar = 0; early_aw = 0; early_w = 0; cycles = 0; low_ar = 0; low_aw = 0; low_w = 0;
      asked_reads.delete(); asked_writes.delete();
    endtask

    function void timing(int stall, int low, int high, int gap, bit mix);
      cfg.ar_stall = stall; cfg.aw_stall = stall; cfg.w_stall = stall;
      cfg.r_delay_min = low; cfg.r_delay_max = high; cfg.b_delay_min = low; cfg.b_delay_max = high;
      cfg.r_gap_min = gap; cfg.r_gap_max = gap; cfg.reorder = mix; cfg.interleave = mix;
    endfunction

    // Writes to one region and reads from two others, with every shape of burst
    task random_traffic(int count);
      static int round = 0;
      bit [31:0] here = 32'h0010_0000 * (round + 1), there = 32'h0010_0000 * round;
      round++;
      repeat (count) begin
        bit write = 1'($urandom);
        int size = $urandom_range(3), kind = $urandom_range(5), beats = $urandom_range(16, 1);
        bit [31:0] addr = (write ? here : there) + 32'($urandom_range(7)) * 32'h1000 + 32'($urandom_range(32'hf7f));
        if (kind == 0) send(write, $urandom_range(3), addr, beats, size, 0, 1'b1);
        else if (kind == 1) begin beats = 2 << $urandom_range(3); send(write, $urandom_range(3), addr & ~((32'd1 << size) - 1), beats, size, 2, 1'b1); end
        else begin
          if ((addr & 32'hfff) + (beats << size) > 4096) addr &= ~32'hfff;
          send(write, $urandom_range(3), addr, beats, size, 1, 1'b1);
        end
      end
    endtask

    function int out_of_order(sent_t asked[$], sent_t ended[$]);
      out_of_order = 0;
      foreach (ended[n]) if (asked[n] != ended[n]) out_of_order++;
    endfunction

    // Set the counter on an idle falling edge. The manager offers both requests on the next
    // rising edge, so their handshakes are one edge later. Check absolute times as well as gaps.
    task check_delay(longint unsigned accepted, int delay_cycles, int gap, bit mix);
      timing(0, delay_cycles, delay_cycles, gap, mix);
      @(negedge clk);
      vif.cycle = accepted - 1;
      send(1'b0, 0, 32'hc000, 2);
      send(1'b1, 1, 32'hc100, 1);
      repeat (delay_cycles + gap + 5) @(negedge clk);
      if (busy != 0) `uvm_fatal("CHECK", "a read or write response missed its deadline")
      same("AR", done_reads[0].address, accepted);
      same("AW", done_writes[0].address, accepted);
      same("W", done_writes[0].last, accepted);
      same("first R", done_reads[0].first, accepted + delay_cycles + 1);
      same("second R", done_reads[0].last, done_reads[0].first + gap + 1);
      same("B", done_writes[0].done, accepted + delay_cycles + 1);
      compare();
    endtask

    task check_stalled_answers();
      timing(0, 0, 0, 0, 1'b1);
      @(negedge clk);
      vif.cycle = 64'hffff_fffc;
      stall_answers = 1'b1;
      // Both answers to the second pair are due before the low 32 bits roll over.
      repeat (2) begin send(1'b0, 0, 32'hc000, 1); send(1'b1, 1, 32'hc100, 1); end
      repeat (4) @(negedge clk);
      same("both channels stalled", {vif.rvalid, vif.bvalid, vif.rready, vif.bready}, 4'b1100);
      if (asked_reads.size() != 2 || asked_writes.size() != 2) `uvm_fatal("CHECK", "a second request was not accepted")
      same("second AR", asked_reads[1].address, 64'hffff_fffe);
      same("second W", asked_writes[1].last, 64'hffff_fffe);
      stall_answers = 1'b0;
      repeat (5) @(negedge clk);
      if (busy != 0) `uvm_fatal("CHECK", "a due response did not resume after the stall")
      for (int n = 0; n < 2; n++) begin
        same("R after the stall", done_reads[n].done, 64'h1_0000_0001 + n);
        same("B after the stall", done_writes[n].done, 64'h1_0000_0001 + n);
      end
      compare();
    endtask

    task run_phase(uvm_phase phase);
      sent_t first, ended[$], asked[$];
      longint unsigned let_go, previous;
      phase.raise_objection(this);
      repeat (3) @(posedge clk);
      rst_n <= 1'b1;

      start_part("at once");                     // the memory of section 7.1 of the specification of cmd_dma
      for (int n = 0; n < 4; n++) send(1'b0, n % 2, 32'h100 * n, 4 * n + 1);
      for (int n = 0; n < 4; n++) send(1'b1, n % 2, 32'h1000 + 32'h100 * n, 4 * n + 1);
      drain();
      same("cycles with ARREADY, AWREADY or WREADY at 0", low_ar + low_aw + low_w, 0);
      same("reads out of order", out_of_order(asked_reads, done_reads), 0);
      previous = 0;
      foreach (done_reads[n]) begin
        same("first beat", done_reads[n].first, (done_reads[n].address > previous ? done_reads[n].address : previous) + 1);
        same("beats without a gap", done_reads[n].last - done_reads[n].first, done_reads[n].at.len);
        previous = done_reads[n].last;
      end
      foreach (done_writes[n]) same("response", done_writes[n].done, done_writes[n].last + 1);
      compare();

      start_part("delays");
      timing(0, 5, 9, 2, 1'b0);
      for (int n = 0; n < 12; n++) begin
        send(n[0], 1, 32'h3000 + 32'h40 * n, 4);
        drain();
        if (n[0]) in_range("response", done_writes[$].done - done_writes[$].last, 6, 10);
        else begin in_range("first beat", done_reads[$].first - done_reads[$].address, 6, 10); same("the gaps", done_reads[$].last - done_reads[$].first, 9); end
      end
      compare();

      start_part("pressure");
      timing(50, 0, 20, 1, 1'b1);
      slow = 30;
      random_traffic(150); compare();
      random_traffic(150); compare();
      in_range("percent of ARREADY at 0", 100 * low_ar / cycles, 40, 60);
      in_range("percent of AWREADY at 0", 100 * low_aw / cycles, 40, 60);
      in_range("percent of WREADY at 0", 100 * low_w / cycles, 40, 60);
      in_range("changes between bursts in the middle", switches, 20, 1000000);

      start_part("stalls");                      // each channel has its own
      timing(0, 0, 0, 0, 1'b0);
      slow = 0;
      cfg.ar_stall = 10; cfg.aw_stall = 40; cfg.w_stall = 70;
      repeat (2000) @(posedge clk);
      in_range("percent of ARREADY at 0", 100 * low_ar / cycles, 6, 14);
      in_range("percent of AWREADY at 0", 100 * low_aw / cycles, 35, 45);
      in_range("percent of WREADY at 0", 100 * low_w / cycles, 65, 75);

      start_part("in order");
      slow = 30;
      timing(20, 0, 20, 1, 1'b0);
      repeat (60) send(1'b0, $urandom_range(3), 32'h1000 + 32'($urandom_range(255)) * 8, $urandom_range(4, 1));
      for (int n = 0; n < 60; n++) send(1'b1, $urandom_range(3), 32'h6000 + 32'h20 * n, $urandom_range(4, 1));
      drain();
      same("reads out of order", out_of_order(asked_reads, done_reads), 0);
      same("writes out of order", out_of_order(asked_writes, done_writes), 0);
      same("changes between bursts in the middle", switches, 0);
      compare();

      start_part("out of order");                // whole bursts, not mixed
      cfg.reorder = 1'b1;
      slow = 0;
      repeat (60) send(1'b0, $urandom_range(3), 32'h1000 + 32'($urandom_range(255)) * 8, $urandom_range(4, 1));
      for (int n = 0; n < 60; n++) send(1'b1, $urandom_range(3), 32'h6000 + 32'h20 * n, $urandom_range(4, 1));
      drain();
      in_range("reads out of order", out_of_order(asked_reads, done_reads), 10, 60);
      in_range("writes out of order", out_of_order(asked_writes, done_writes), 10, 60);
      same("changes between bursts in the middle", switches, 0);
      compare();

      start_part("errors");
      timing(0, 0, 3, 0, 1'b1);
      cfg.answer(32'h3000, 32'h3fff, 2'd2);
      repeat (40) begin send(1'($urandom), $urandom_range(1), 32'h2000 + 32'($urandom_range(2)) * 32'h1000 + 32'($urandom_range(255)) * 8, $urandom_range(8, 1)); compare(32'h3000, 32'h3fff); end
      cfg.ranges.delete();
      for (int n = 0; n < 16; n++) send(1'b0, 0, 32'h3000 + 32'h80 * n, 16);   // the refused writes have changed nothing
      compare();
      cfg.answer(32'h5000, 32'h5007, OKAY, 1'b1, 1'b0);
      send(1'b0, 0, 32'h5000, 1);
      cfg.answer(32'h5008, 32'h500f, 2'd3, 1'b1, 1'b0);
      send(1'b0, 0, 32'h5000, 2); drain();
      same("OKAY", response_of(done_reads[0]), OKAY);
      same("OKAY and DECERR", {done_reads[1].resp[0], done_reads[1].resp[1]}, {OKAY, DECERR});
      done_reads.delete(); seen.flush(); seen_too.flush(); requests.flush();
      send(1'b1, 0, 32'h5008, 1); drain();
      same("a range for reads alone", done_writes[0].resp[0], 0);
      compare();
      cfg.answer(32'h5020, 32'h5020, 2'd2);      // one address
      send(1'b0, 0, 32'h5018, 3); drain();
      same("a range of one address", {done_reads[0].resp[0], done_reads[0].resp[1], done_reads[0].resp[2]}, {2'd0, 2'd2, 2'd0});
      done_reads.delete(); seen.flush(); seen_too.flush(); requests.flush();
      cfg.ranges.delete();

      start_part("ready after valid");
      timing(0, 0, 0, 0, 1'b0);
      cfg.ready_after_valid = 1'b1;
      repeat (3) @(posedge clk);
      early_ar = 0; early_aw = 0; early_w = 0;
      for (int n = 0; n < 10; n++) send(n[0], 0, n[0] ? 32'h7080 : 32'h7000, 2);
      drain();
      same("ARREADY before ARVALID", early_ar, 0); same("AWREADY before AWVALID", early_aw, 0); same("WREADY before WVALID", early_w, 0);
      compare();
      cfg.ready_after_valid = 1'b0;

      start_part("address after data");
      cfg.aw_after_w = 1'b1; w_waits = 1'b1;
      send(1'b1, 0, 32'h7100, 3);
      repeat (20) @(posedge clk);
      same("AWREADY without data", aw_now != null, 1);
      w_waits = 1'b0;
      repeat (10) send(1'b1, 0, 32'h7100, 3);
      compare();
      cfg.aw_after_w = 1'b0;

      start_part("hold");
      responder.held = null; responder.held_read = null;
      send(1'b1, 2, 32'h8000, 1); send(1'b0, 2, 32'h8100, 1);
      repeat (30) @(negedge clk);
      same("the write waits", done_writes.size(), 0); same("the read waits", done_reads.size(), 0);
      let_go = vif.cycle;                        // the next edge has this number
      responder.held.hold = 1'b0;
      repeat (10) @(negedge clk);
      same("the write went on", done_writes.size(), 1); same("the read still waits", done_reads.size(), 0);
      same("the edge after the next one, for the write", done_writes[0].done, let_go + 1);
      let_go = vif.cycle;
      responder.held_read.hold = 1'b0;
      drain();
      same("the edge after the next one, for the read", done_reads[0].done, let_go + 1);
      compare();

      start_part("reset");
      timing(30, 0, 10, 1, 1'b1);
      random_traffic(60);
      repeat (60) @(posedge clk);
      rst_n <= 1'b0;                             // one edge is enough
      @(posedge clk);
      rst_n <= 1'b1;
      @(negedge clk);
      same("RVALID and BVALID", {vif.rvalid, vif.bvalid}, 0);
      same("open bursts of the monitor", agent.monitor.open_bursts(), 0);
      seen.flush(); seen_too.flush(); requests.flush();
      @(posedge clk);
      // The writes before the reset may have changed the memory, so it starts again
      shadow.delete();
      timing(0, 0, 0, 0, 1'b0);
      agent.memory.clear();
      random_traffic(60); compare();
      cfg.aw_stall = 100;                        // now the write data is there, and its address is not
      send(1'b1, 0, 32'hb000, 4);
      repeat (10) @(posedge clk);
      same("write data is waiting", w_now == null && aw_now != null, 1);
      rst_n <= 1'b0;
      @(posedge clk);
      rst_n <= 1'b1;
      cfg.aw_stall = 0;
      @(posedge clk);
      random_traffic(20); compare();

      start_part("long");
      for (int n = 0; n < 2; n++) begin send(1'b1 ^ n[0], 0, 32'h9000, 256); compare(); end
      if (!cfg.randomize()) `uvm_fatal("RANDOMIZE", "cfg")
      random_traffic(60); compare();
      same("every kind of burst is covered", int'(agent.coverage.cg_burst.cp_kind.get_inst_coverage()), 100);
      same("every number of beats is covered", int'(agent.coverage.cg_burst.x_beats.get_inst_coverage()), 100);
      // The fourth response is injected only by t_axi4_injection, on separate pins in another run.
      same("three non-exclusive responses", int'(agent.coverage.cg_burst.cp_resp.get_inst_coverage()), 75);

      timing(0, 0, 0, 0, 1'b0); cfg.ready_after_valid = 1'b0; cfg.aw_after_w = 1'b0;
      slow = 0;
      start_part("cycle counter");
      check_delay(64'h0000_0010, 4, 0, 1'b0);
      check_delay(64'hffff_fffb, 4, 0, 1'b0);
      check_delay(64'hffff_fffc, 4, 0, 1'b0);
      check_delay(64'hffff_fffe, 4, 0, 1'b1);
      check_delay(64'hffff_fffd, 0, 4, 1'b0);
      check_delay(64'hffff_ffff, 0, 0, 1'b1);
      check_delay(64'h1_0000_0010, 4, 0, 1'b0);
      start_part("stalled across the boundary");
      check_stalled_answers();

      // The assertions are off, so that the messages are those of the two monitors alone
      vif.checks_on = 1'b0;
      timing(0, 0, 0, 0, 1'b0);
      for (int channel = 0; channel < 6; channel++) begin
        start_part($sformatf("unknown %0d", channel), "AXI4_UNKNOWN");
        w_unknown = channel == 2;
        send(channel inside {1, 2, 3}, 0, 32'ha000, 1);
        // between two edges, so that the value is sampled once
        case (channel)
          0: begin while (!vif.arvalid) @(negedge clk); vif.arcache = 'x; end
          1: begin while (!vif.awvalid) @(negedge clk); vif.awprot = 'x; end
          3: begin while (!vif.bvalid) @(negedge clk); vif.bresp = 'x; end
          4: begin while (!vif.rvalid) @(negedge clk); vif.rresp = 'x; end
          5: begin while (!vif.rvalid) @(negedge clk); vif.rdata = 'x; end
          default: ;
        endcase
        drain();
        w_unknown = 1'b0;
      end
      start_part("stray response", "AXI4_STRAY");
      @(negedge clk) vif.bvalid = 1'b1; vif.bresp = '0;
      @(negedge clk) vif.bvalid = 1'b0;
      start_part("stray data", "AXI4_STRAY");
      @(negedge clk) vif.rvalid = 1'b1; vif.rresp = '0; vif.rdata = '0;
      @(negedge clk) vif.rvalid = 1'b0;
      repeat (2) @(posedge clk);
      start_part("open", "AXI4_OPEN");           // the test ends before the response
      send(1'b1, 0, 32'ha000, 1);
      do @(posedge clk); while (!vif.wvalid);
      @(negedge clk);
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      $display("CHECKS %0d", checks);
    endfunction
  endclass

  `include "tb_axi4_matrix.svh"
  `include "tb_axi4_order.svh"
  initial run_test();
endmodule
