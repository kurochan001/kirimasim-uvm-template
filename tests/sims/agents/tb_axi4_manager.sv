// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Exercise the same manager with either a pin-level target plus a passive
// observer or an active memory. Check responses against a byte model.
`ifdef KIRIMA_TEST_TARGET
  `include "tb_axi4_target.svh"
`endif
module tb;
  import uvm_pkg::*;
  import axi4_pkg::*;
  import axi4_mem_agent_pkg::*;
  import axi4_manager_pkg::*;
  `include "uvm_macros.svh"

  localparam int SIZE = $clog2(BYTES);
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  axi4_if bus (.clk, .rst_n);
`ifdef KIRIMA_TEST_TARGET
  localparam bit INDEPENDENT = 1;
  axi4_target target(bus);
`else
  localparam bit INDEPENDENT = 0;
`endif
  always @(posedge clk)
    if ($test$plusargs("AXI4_TRACE"))
      $display("PINS %0d %b %b %b %b %b %b", bus.cycle, rst_n,
               {bus.awvalid,bus.awready,bus.awid,bus.awaddr,bus.awlen,bus.awsize,bus.awburst,bus.awcache,bus.awprot},
               {bus.wvalid,bus.wready,bus.wdata,bus.wstrb,bus.wlast},
               {bus.bvalid,bus.bready,bus.bid,bus.bresp},
               {bus.arvalid,bus.arready,bus.arid,bus.araddr,bus.arlen,bus.arsize,bus.arburst,bus.arcache,bus.arprot},
               {bus.rvalid,bus.rready,bus.rid,bus.rdata,bus.rresp,bus.rlast});

  int offers, accepted, retired, peak, stalls_b, stalls_r;
  always @(posedge clk) begin
    if (!rst_n) begin
      accepted = 0;
      retired = 0;
    end else begin
      if (bus.awvalid || bus.wvalid || bus.arvalid) offers++;
      if (bus.awvalid && bus.awready) accepted++;
      if (bus.arvalid && bus.arready) accepted++;
      if (bus.bvalid && bus.bready) retired++;
      if (bus.rvalid && bus.rready && bus.rlast) retired++;
      if (bus.bvalid && !bus.bready) stalls_b++;
      if (bus.rvalid && !bus.rready) stalls_r++;
      if (accepted-retired > peak) peak = accepted-retired;
    end
  end

  class t_axi4_manager extends uvm_test;
    `uvm_component_utils(t_axi4_manager)
    axi4_manager manager;
    axi4_manager_cfg cfg;
    axi4_mem_agent peer, observer;
    axi4_mem_cfg memory_cfg;
    uvm_tlm_analysis_fifo #(axi4_mem_item) events, copies;
    bit [7:0] model[addr_t];
    int checks, completions;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      cfg = new("cfg");
      cfg.vif = bus;
      cfg.max_outstanding = 4;
      memory_cfg = new("memory_cfg");
      memory_cfg.vif = bus;
      if (INDEPENDENT) memory_cfg.is_active = UVM_PASSIVE;
      else begin
        memory_cfg.answer('he00, 'he00, SLVERR);
        memory_cfg.reorder = 1;
        memory_cfg.interleave = 1;
        memory_cfg.aw_stall = 25;
        memory_cfg.w_stall = 25;
        memory_cfg.ar_stall = 25;
        memory_cfg.r_gap_max = 2;
        memory_cfg.b_delay_max = 3;
      end
      uvm_config_db #(axi4_manager_cfg)::set(this, "manager", "cfg", cfg);
      uvm_config_db #(axi4_mem_cfg)::set(this, "peer", "cfg", memory_cfg);
      manager = axi4_manager::type_id::create("manager", this);
      peer = axi4_mem_agent::type_id::create("peer", this);
      events = new("events", this);
      if ($test$plusargs("AXI4_OBSERVER")) begin
        axi4_mem_cfg passive = new("passive");
        passive.vif = bus;
        passive.is_active = UVM_PASSIVE;
        uvm_config_db #(axi4_mem_cfg)::set(this, "observer", "cfg", passive);
        observer = axi4_mem_agent::type_id::create("observer", this);
        copies = new("copies", this);
      end
    endfunction

    function void check_it(bit ok, string why);
      checks++;
      if (!ok) `uvm_error("AXI4_MANAGER_TEST", $sformatf("cycle %0d: %s", bus.cycle, why))
    endfunction

    function void connect_phase(uvm_phase phase);
      peer.monitor.ap.connect(events.analysis_export);
      if (observer != null) observer.monitor.ap.connect(copies.analysis_export);
    endfunction

    // Compute the next byte by division, independently of the generator.
    function void score(axi4_manager_item r);
      addr_t address, next_addr, cursor;
      int bytes, span, lane;
      bit [7:0] payload;
      bytes = 2**r.at.size;
      span = r.beats()*bytes;
      address = r.at.addr;
      for (int i = 0; i < r.beats(); i++) begin
        next_addr = (address / bytes + 1)*bytes;
        for (cursor = address; cursor < next_addr; cursor++) begin
          lane = cursor % BYTES;
          payload = r.data[i][8*lane +: 8];
          if (r.write) begin
            if (r.strb[i][lane]) model[cursor] = payload;
          end else begin
            checks++;
            if (!model.exists(cursor) || payload != model[cursor])
              `uvm_error("AXI4_DATA", $sformatf("R id=%h beat=%0d addr=%h cycle=%0d expected=%h got=%h",
                         r.at.id, i, cursor, r.end_cycle, model[cursor], payload))
          end
        end
        if (r.at.burst == INCR) address = next_addr;
        if (r.at.burst == WRAP) address = (r.at.addr/span)*span + (next_addr%span);
      end
    endfunction

    function void inspect(axi4_manager_seq seq);
      axi4_mem_item seen[$], t;
      axi4_manager_item q, r;
      int found;
      bit error;
      while (events.try_get(t)) begin
        if (observer != null) begin
          axi4_mem_item other;
          if (!copies.try_get(other)) check_it(0, "passive observer missed a burst");
          else begin
            check_it(other.at == t.at && other.write == t.write && other.cache == t.cache &&
                     other.prot == t.prot && other.valid_cycle == t.valid_cycle &&
                     other.address_cycle == t.address_cycle && other.first_cycle == t.first_cycle &&
                     other.last_cycle == t.last_cycle && other.end_cycle == t.end_cycle,
                     "passive observer control or timing");
            check_it(other.data == t.data && other.strb == t.strb && other.resp == t.resp,
                     "passive observer payload");
          end
        end
        seen.push_back(t);
      end
      if (observer != null) check_it(!copies.used(), "extra passive completion");
      check_it(seq.requests.size() == seq.responses.size() && seen.size() == seq.requests.size(), "completion count");
      foreach (seq.responses[i]) begin
        q = seq.requests[i];
        r = seq.responses[i];
        error = q.at.addr == 'he00;
        check_it(q.at == r.at && q.write == r.write && r.completed() && r.address_accepted &&
                 r.get_transaction_id() == q.get_transaction_id() && r.transferred == q.beats(),
                 {"response association: ", r.convert2string()});
        check_it(r.okay() == !error && r.resp.size() == (q.write ? 1 : q.beats()), "response status");
        found = -1;
        foreach (seen[j])
          if (seen[j].write == q.write && seen[j].at.id == q.at.id) begin found = j; break; end
        if (found < 0) begin
          check_it(0, {"missing observation: ", r.convert2string()});
          return;
        end
        t = seen[found];
        seen.delete(found);
        check_it(t.at == q.at && t.prot == q.prot && t.cache == q.cache &&
                 t.address_cycle == r.address_cycle && t.end_cycle == r.end_cycle &&
                 t.first_cycle == r.first_cycle && t.last_cycle == r.last_cycle, "observed control or time");
        foreach (r.resp[n]) check_it(r.resp[n] == (error ? SLVERR : OKAY) && t.resp[n] == r.resp[n],
                                     "response code at each beat");
        foreach (r.data[n]) begin
          check_it(t.data[n] == r.data[n], "monitor data");
          if (q.write) check_it(t.strb[n] == q.strb[n] && r.data[n] == q.data[n], "W data or strobe");
        end
        if (!error) score(r);
        completions++;
      end
      check_it(!seen.size() && !peer.monitor.open_bursts(), "unmatched observations");
    endfunction

    task run_batch(axi4_manager_seq seq);
      seq.start(manager.sequencer);
      @(negedge clk);
      inspect(seq);
    endtask

    task singles(bit faults);
      axi4_manager_seq seq = new();
      data_t word;
      for (int i = 0; i < BYTES; i++) word[8*i +: 8] = 8'(i+9);
      check_it(seq.add_write('h100, word), "single write");
      run_batch(seq);
      if (faults && $test$plusargs("BAD_BYTE")) $display("PART wrong byte: AXI4_DATA");
      if (faults && $test$plusargs("BAD_ID"))
        $display("PART stray ID followed by the real response: ap_r_wanted AXI4_STRAY AXI4_RESPONSE");
      seq = new();
      check_it(seq.add_read('h100), "readback");
      run_batch(seq);
    endtask

    task bursts(bit wr);
      axi4_manager_seq seq = new();
      check_it(seq.add_burst(wr, 'h200, 0, 4, SIZE, INCR), "INCR");
      check_it(seq.add_burst(wr, 'h340+3*BYTES, '1, 4, SIZE, WRAP), "WRAP4");
      check_it(seq.add_burst(wr, 'h500, 0, 16, SIZE, FIXED), "FIXED");
      check_it(seq.add_burst(wr, 'h600, '1, 8, SIZE, INCR), "INCR8");
      check_it(seq.add_burst(wr, 'h1001, 0, 256, SIZE, INCR), "maximum unaligned burst");
      check_it(seq.add_burst(wr, 'h700, '1, 4, 0, INCR), "narrow INCR");
      if (wr)
        foreach (seq.requests[k]) begin
          axi4_manager_item q = seq.requests[k];
          foreach (q.data[i])
            for (int j = 0; j < BYTES; j++) q.data[i][8*j +: 8] = 8'(3*k + 7*i + 11*j);
        end
      if (wr) cfg.pause_b = 1;
      else cfg.pause_r = 1;
      fork
        run_batch(seq);
        begin
          repeat (36) @(negedge clk);
          cfg.pause_b = 0;
          cfg.pause_r = 0;
        end
      join
    endtask

    task partial_and_errors();
      axi4_manager_seq seq = new();
      check_it(seq.add_write('h100, '1, '1), "sparse write");
      seq.requests[0].strb[0] = 0;
      seq.requests[0].strb[0][0] = 1;
      seq.requests[0].strb[0][BYTES-1] = 1;
      check_it(seq.add_write('h100, 0), "zero strobe");
      seq.requests[1].strb[0] = 0;
      check_it(seq.add_write('he00, '1), "error write");
      check_it(seq.add_read('he00, '1), "error read");
      run_batch(seq);
      seq = new();
      check_it(seq.add_read('h100, '1), "after partial write");
      run_batch(seq);
    endtask

    task abort_pending();
      axi4_manager_seq seq = new();
      cfg.pause_b = 1;
      cfg.pause_r = 1;
      check_it(seq.add_write('h800, '1), "write before reset");
      check_it(seq.add_read('h100, '1), "read before reset");
      check_it(seq.add_read('h100), "second read before reset");
      check_it(seq.add_write('h900, 0, '1), "second write before reset");
      fork
        seq.start(manager.sequencer);
        begin
          repeat (10) @(negedge clk);
          do @(negedge clk); while (!(bus.rvalid && bus.bvalid));
          rst_n = 0;
          repeat (2) @(negedge clk);
          cfg.pause_r = 0;
          cfg.pause_b = 0;
          rst_n = 1;
        end
      join
      check_it(seq.responses.size() == 4 && !events.used(), "one abort per submitted request");
      foreach (seq.responses[i])
        check_it(seq.responses[i].was_reset && !seq.responses[i].completed() &&
                 seq.responses[i].at == seq.requests[i].at, "reset response or association");
      seq = new();
      check_it(seq.add_read('h100, '1), "ID reuse");
      check_it(seq.add_write('ha00, '1), "write after reset");
      run_batch(seq);
    endtask

    task rejected();
      axi4_manager_seq seq = new();
      int initial_offers = offers;
      check_it(!seq.add_burst(0, 'hffe, 0, 2, SIZE, INCR) && !seq.add_burst(1, 0, 0, 257, 0, INCR) &&
               !seq.add_burst(0, 1, 0, 4, 1, WRAP) && !seq.add_burst(0, 0, 0, 17, 0, FIXED) &&
               !seq.add_burst(0, 0, 0, 1, SIZE+1, INCR) && !seq.requests.size(), "invalid shapes");
      check_it(seq.add_write(1, 0, 0, 0), "negative strobe fixture");
      seq.requests[0].strb[0] = 1;
      $display("PART reject outside lanes: AXI4_REQUEST");
      seq.start(manager.sequencer);
      @(negedge clk);
      check_it(offers == initial_offers && seq.responses.size() == 1 && seq.responses[0].invalid &&
               !seq.responses[0].address_accepted, "invalid request leaked onto pins");
    endtask

    task run_phase(uvm_phase phase);
      bit faults = $test$plusargs("BAD_BYTE") || $test$plusargs("BAD_ID");
      phase.raise_objection(this);
      $display("PART single and readback:");
      repeat (3) @(negedge clk);
      rst_n = 1;
      singles(faults);
      if (!faults) begin
        $display("PART multiple bursts and backpressure:");
        bursts(1);
        bursts(0);
        partial_and_errors();
        check_it(peak > 1 && peak <= 4 && stalls_b && stalls_r, "outstanding or backpressure");
        $display("PART reset and new work:");
        abort_pending();
        rejected();
      end
      if (observer != null)
        check_it(observer.driver == null && observer.memory == null && !observer.monitor.open_bursts() &&
                 !copies.used(), "passive component ownership or unfinished burst");
      $display("OBSERVER %0d", observer != null);
      $display("MANAGER independent=%0d dw=%0d completed=%0d peak=%0d", INDEPENDENT, DATA_W, completions, peak);
      $display("CHECKS %0d", checks);
      phase.drop_objection(this);
    endtask
  endclass
  initial run_test();
endmodule
