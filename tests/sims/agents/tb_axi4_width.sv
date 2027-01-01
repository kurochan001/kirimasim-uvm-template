// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Two independent handwritten managers drive the same addresses at once.
// Expected byte locations come from a sequential walk, never from beat_lanes
// or beat_address. Use full-width equality for data and addresses.
module tb;
  import uvm_pkg::*;
  import axi4_pkg::*;
  import axi4_mem_agent_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  axi4_if left (.clk, .rst_n);
  axi4_if right (.clk, .rst_n);

  class width_source;
    virtual axi4_if v;
    bit port1;
    int checks, completed;
    bit [7:0] model[addr_t];
    bit [BYTES-1:0] touched;
    axi4_mem_cfg cfg;
    axi4_mem_agent agent;
    uvm_tlm_analysis_fifo #(axi4_mem_item) received;

    function new(uvm_component parent, string name, virtual axi4_if bus, bit index);
      v = bus;
      port1 = index;
      cfg = new("cfg");
      cfg.vif = bus;
      if (index) begin
        cfg.answer('h7000, 'h700f, DECERR, 0, 1);
        cfg.b_delay_min = 2;
        cfg.b_delay_max = 2;
        cfg.r_delay_min = 1;
        cfg.r_delay_max = 1;
      end
      uvm_config_db #(axi4_mem_cfg)::set(parent, name, "cfg", cfg);
      agent = axi4_mem_agent::type_id::create(name, parent);
      received = new({name,"_observations"}, parent);
    endfunction

    function void idle();
      v.awvalid = 0; v.wvalid = 0; v.arvalid = 0;
      v.rready = 1; v.bready = 1;
      v.awcache = 0; v.awprot = 0;
      v.arcache = 0; v.arprot = 0;
    endfunction

    function void expect_ok(bit ok, string why);
      checks++;
      if (!ok) `uvm_error("AXI4_WIDTH", $sformatf("port=%0d width=%0d cycle=%0d request=%0d %s",
                           port1, DATA_W, v.cycle, completed, why))
    endfunction

    function bit [7:0] expected(addr_t addr);
      return model.exists(addr) ? model[addr] : agent.memory.untouched(addr);
    endfunction

    function data_t line(addr_t base);
      data_t word;
      for (int j = 0; j < BYTES; j++) word[8*j +: 8] = expected(base+j);
      return word;
    endfunction

    task transfer(bit wr, id_t id, addr_t first, int size, int count = 1,
                  int kind = INCR, strb_t mask = '1);
      int width, span;
      addr_t addr, low, base, cursor, limit;
      data_t word, expected_data[$];
      strb_t enables, expected_strobes[$];
      bit [1:0] status;
      axi4_mem_item t;
      width = 1 << size;
      span = count * width;
      low = (first / span) * span;
      addr = first;
      status = wr && port1 && first == 'h7000 ? DECERR : OKAY;
      if (wr) begin
        v.awid = id; v.awaddr = first; v.awlen = count-1; v.awsize = size; v.awburst = kind;
        v.awvalid = 1;
        do @(posedge v.clk); while (v.awready !== 1);
        @(negedge v.clk);
        v.awvalid = 0;
      end else begin
        v.arid = id; v.araddr = first; v.arlen = count-1; v.arsize = size; v.arburst = kind;
        v.arvalid = 1;
        do @(posedge v.clk); while (v.arready !== 1);
        @(negedge v.clk);
        v.arvalid = 0;
      end
      for (int n = 0; n < count; n++) begin
        base = (addr / BYTES) * BYTES;
        limit = (addr / width + 1) * width;
        enables = 0;
        for (cursor = addr; cursor < limit; cursor++)
          enables[cursor % BYTES] = mask[cursor % BYTES];
        if (wr) begin
          for (int j = 0; j < BYTES; j++)
            word[8*j +: 8] = 8'(port1*119 + 13*j + completed + 5*n + 33);
          v.wdata = word; v.wstrb = enables; v.wlast = n == count-1; v.wvalid = 1;
          do @(posedge v.clk); while (v.wready !== 1);
          @(negedge v.clk);
          v.wvalid = 0;
          if (status == OKAY) begin
            touched |= enables;
            for (int j = 0; j < BYTES; j++) if (enables[j]) model[base+j] = word[8*j +: 8];
          end
          expected_strobes.push_back(enables);
        end else begin
          do @(posedge v.clk); while (v.rvalid !== 1);
          word = line(base);
          expect_ok(v.rid === id && v.rlast === (n == count-1) && v.rresp === OKAY,
                    $sformatf("R id=%h beat=%0d", id, n));
          expect_ok(v.rdata === word, $sformatf("R addr=%h beat=%0d expected=%h got=%h", addr, n, word, v.rdata));
          @(negedge v.clk);
        end
        expected_data.push_back(word);
        if (kind != FIXED) addr = kind == WRAP && limit == low+span ? low : limit;
      end
      if (wr) begin
        do @(posedge v.clk); while (v.bvalid !== 1);
        expect_ok(v.bid === id && v.bresp === status, $sformatf("B expected id=%h status=%b", id, status));
        @(negedge v.clk);
      end
      if (!received.try_get(t)) begin
        expect_ok(0, "missing observation");
        return;
      end
      expect_ok(t.at.id == id && t.at.addr == first && t.write == wr && t.beats() == count &&
                t.at.size == size && t.at.burst == kind, "truncated address, ID or control");
      expect_ok(t.data.size() == count && t.resp.size() == (wr ? 1 : count) &&
                t.strb.size() == (wr ? count : 0) && t.worst() == status, "completion shape");
      expect_ok(t.answer_cycles() == (port1 ? (wr ? 3 : 2) : 1), "delay crossed ports");
      for (int i = 0; i < count; i++) begin
        expect_ok(t.data[i] === expected_data[i], $sformatf("monitor data id=%h beat=%0d", id, i));
        if (wr) expect_ok(t.strb[i] == expected_strobes[i], "wrong strobe");
      end
      completed++;
    endtask

    task exercise();
      int size = $clog2(BYTES);
      addr_t first = 'h100;
      addr_t other = ADDR_W == 64 ? 64'h1_0000_0100 : 'h4100;
      strb_t sparse;
      expect_ok($bits(v.arid) == ID_W && $bits(v.awaddr) == ADDR_W &&
                $bits(v.rdata) == DATA_W && $bits(v.wstrb) == BYTES, "pin widths");
      transfer(1, 0, first, size);
      transfer(1, '1, other, size);
      transfer(0, 0, first, size);
      transfer(0, '1, other, size);
      expect_ok(agent.memory.read_line(first) !== agent.memory.read_line(other), "page alias");
      for (int j = 0; j < BYTES; j++) begin
        transfer(1, '1, first+j, 0);
        transfer(0, 0, first, size);
      end
      sparse = 0;
      sparse[0] = 1; sparse[BYTES-1] = 1;
      transfer(1, '1, other, size, 1, INCR, sparse);
      transfer(1, 0, other, size, 1, INCR, 0);
      transfer(0, '1, other, size);
      transfer(1, '1, 'h1001, size, 256);
      transfer(0, '1, 'h1001, size, 256);
      transfer(1, 0, 'h3ff0, size, 16, FIXED);
      transfer(0, 0, 'h3ff0, size, 16, FIXED);
      transfer(1, '1, 'h5000+3*BYTES, size, 4, WRAP);
      transfer(0, '1, 'h5000+3*BYTES, size, 4, WRAP);
      transfer(1, '1, 'h7000, size);
      transfer(0, '1, 'h7000, size);
      if (port1) transfer(0, 0, first, size);
      expect_ok(touched == '1 && received.used() == 0 && agent.monitor.open_bursts() == 0, "lanes or drain");
      expect_ok(agent.memory.marks('h7000) == (port1 ? strb_t'(0) : strb_t'('1)), "error affected memory");
      expect_ok(completed == 15 + 2*BYTES + port1, "number of transfers");
    endtask
  endclass

  class t_axi4_width extends uvm_test;
    `uvm_component_utils(t_axi4_width)
    width_source a, b;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      a = new(this, "first", left, 0);
      b = new(this, "second", right, 1);
    endfunction

    function void connect_phase(uvm_phase phase);
      a.agent.monitor.ap.connect(a.received.analysis_export);
      b.agent.monitor.ap.connect(b.received.analysis_export);
    endfunction

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      $display("PART two independent memories:");
      a.idle();
      b.idle();
      repeat (3) @(negedge clk);
      rst_n = 1;
      @(negedge clk);  // keep VALID low on the first rising edge out of reset
      fork a.exercise(); b.exercise(); join
      a.expect_ok(a.agent.memory.read_line('h100) !== b.agent.memory.read_line('h100), "ports shared data");
      $display("PROFILE aw=%0d dw=%0d id=%0d first=%0d second=%0d", ADDR_W, DATA_W, ID_W, a.completed, b.completed);
      $display("CHECKS %0d", a.checks+b.checks);
      phase.drop_objection(this);
    endtask
  endclass

  initial run_test();
endmodule
