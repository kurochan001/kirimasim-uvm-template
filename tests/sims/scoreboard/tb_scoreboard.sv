// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The scoreboard of cmd_dma without the design. The test plays the engine, with one fault at a time, and the
// scoreboard has to report that fault and no other. "PART" lines say which message IDs have to come until the
// next one, and every ID of the scoreboard needs a part.
module tb;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  import axi4_pkg::*;
  import axi4_mem_agent_pkg::*;
  import cmd_dma_model_pkg::*;
  import cmd_dma_env_pkg::*;
  `include "uvm_macros.svh"

  clk_rst_if clk_rst ();
  int checks = 0;

  localparam int BOARDS = 40;                  // at least one for each part
  localparam bit [31:0] SQ = 32'h0020_0020, CQ = 32'h0010_0010, SRC = 32'h1000_0000, DST = 32'h2000_0000;

  // Every part has a scoreboard of its own. The check of UVM at the end would judge all of them together
  class unit_scoreboard extends cmd_dma_scoreboard;
    `uvm_component_utils(unit_scoreboard)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    virtual function void check_phase(uvm_phase phase);
    endfunction
    function void judge();
      super.check_phase(null);
    endfunction
  endclass

  class t_scoreboard extends uvm_test;
    `uvm_component_utils(t_scoreboard)
    unit_scoreboard boards[BOARDS], board;
    cmd_dma_env_cfg cfg;
    axi4_memory     memory;                    // what the engine of this test reads and writes
    int             parts = 0, head = 0, tail = 0, index = 0, entries = 16;
    bit             lap = 1'b1;                // the phase bit of the next entry
    bit [63:0]      beats[$];                  // what the command has to write
    int unsigned    status, crc;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      cfg = cmd_dma_env_cfg::type_id::create("cfg");
      cfg.clk_rst = clk_rst;
      memory = axi4_memory::type_id::create("memory");
      foreach (boards[n]) begin
        boards[n] = unit_scoreboard::type_id::create($sformatf("board%0d", n), this);
        boards[n].cfg = cfg;
      end
    endfunction

    function void same(string what, longint got, longint expected);
      checks++;
      if (got !== expected) `uvm_error("CHECK", $sformatf("%s: got %0h, expected %0h", what, got, expected))
    endfunction

    // Software --------------------------------------------------------------------------------------------

    function void write_register(bit [31:0] address, bit [31:0] data);
      apb_item t = apb_item::type_id::create("t");
      t.write = 1'b1; t.addr = address; t.wdata = data; t.strb = 4'hf; t.end_cycle = clk_rst.cycle;
      board.write_apb(t);
    endfunction

    task part(string name, string ids = "", int cq_entries = 16);
      clk_rst.wait_cycles(2);
      $display("PART %s: %s", name, ids);
      checks++;
      if (parts == BOARDS) `uvm_fatal("PARTS", "more parts than scoreboards")
      board = boards[parts++];
      memory.clear();
      head = 0; tail = 0; index = 0; lap = 1'b1; entries = cq_entries;
      write_register(32'h100, SQ);
      write_register(32'h104, 16);
      write_register(32'h108, 1);
      write_register(32'h040, CQ);
      write_register(32'h044, entries);
      write_register(32'h004, 1);
    endtask

    // A command in the queue, without a doorbell. Its source holds bytes that depend on the seed
    function cmd_dma_item submit(bit [7:0] opcode, int len, bit [31:0] src = SRC, bit [31:0] dst = DST, bit [15:0] cid = 16'($urandom), bit known = 1'b1);
      cmd_dma_item t = cmd_dma_item::type_id::create("t");
      t.sq = 0; t.opcode = opcode; t.len = 13'(len); t.src = src; t.dst = dst; t.cid = cid;
      t.pattern = {$urandom, $urandom};
      if (t.reads() && known) begin
        t.source = new[len];
        foreach (t.source[k]) t.source[k] = 8'($urandom);
        t.store_source(memory);
      end
      board.write_submitted(t);
      return t;
    endfunction

    function void doorbell(int commands);
      tail += commands;
      write_register(32'h110, tail);
    endfunction

    // The engine ------------------------------------------------------------------------------------------

    function axi4_mem_item burst(bit write, int id, bit [31:0] address, int count);
      axi4_mem_item t = axi4_mem_item::type_id::create("t");
      t.write = write;
      t.at.id = id_t'(id); t.at.addr = address; t.at.len = 8'(count - 1); t.at.size = 3'd3; t.at.burst = INCR;
      t.data = new[count];
      if (write) begin t.strb = new[count]; foreach (t.strb[n]) t.strb[n] = 8'hff; end
      t.resp = new[write ? 1 : count];
      return t;
    endfunction

    function void ask(axi4_mem_item t);
      t.valid_cycle = clk_rst.cycle;
      board.write_request(t);
    endfunction

    function void finish(axi4_mem_item t);
      t.end_cycle = clk_rst.cycle;
      board.write_burst(t);
    endfunction

    task send(axi4_mem_item t);
      ask(t);
      clk_rst.wait_cycles(3);
      finish(t);
      clk_rst.wait_cycles(1);
    endtask

    task fetch(cmd_dma_item t, bit [63:0] flip = '0, bit [1:0] resp = OKAY);
      axi4_mem_item b = burst(1'b0, 0, SQ + 32 * head, 4);
      int unsigned words[8];
      t.pack_words(words);
      foreach (b.data[n]) b.data[n] = {words[2*n+1], words[2*n]};
      b.data[1] ^= flip;
      b.resp[3] = resp;
      send(b);
      if (resp == OKAY) head = (head + 1) % 16;
    endtask

    // The results of a command, from the model and from what the memory holds now
    function void work_out(cmd_dma_item t);
      int unsigned  words[8], size, bytes, got_status, got_crc;
      byte unsigned source[4096], result[4096];
      t.pack_words(words);
      for (int at = 0; t.reads() && at < int'(t.len); at += 8) begin
        bit [63:0] line = memory.read_line(t.src + 32'(at));
        for (int k = 0; k < 8 && at + k < 4096; k++) source[at + k] = line[8*k +: 8];
      end
      cmd_dma_model_execute(words, source, result, size, got_status, got_crc, bytes);
      status = got_status; crc = got_crc;
      beats.delete();
      for (int at = 0; at < int'(size); at += 8) begin
        bit [63:0] line;
        for (int k = 0; k < 8; k++) line[8*k +: 8] = result[at + k];
        beats.push_back(line);
      end
    endfunction

    function axi4_mem_item read_of(cmd_dma_item t, int from = 0, int count = 0);
      axi4_mem_item b;
      if (count == 0) count = (int'(t.len) + 7) / 8 - from;
      b = burst(1'b0, 1, t.src + 32'(8 * from), count);
      foreach (b.data[n]) b.data[n] = memory.read_line(b.at.addr + 32'(8 * n));
      return b;
    endfunction

    function axi4_mem_item write_of(cmd_dma_item t, int from = 0, int count = 0);
      axi4_mem_item b;
      if (count == 0) count = (int'(t.len) + 7) / 8 - from;
      b = burst(1'b1, 1, t.dst + 32'(8 * from), count);
      foreach (b.data[n]) begin
        b.data[n] = beats[from + n];
        b.strb[n] = cmd_dma_item::strobes(int'(t.len) - 8 * (from + n));
        memory.write_line(b.at.addr + 32'(8 * n), b.data[n], b.strb[n]);
      end
      return b;
    endfunction

    // The bursts of a command of at most 16 beats
    task move(cmd_dma_item t);
      work_out(t);
      if (status != OK) return;
      if (t.reads()) send(read_of(t));
      if (t.writes()) send(write_of(t));
    endtask

    function axi4_mem_item entry_of(cmd_dma_item t, int queue_head);
      axi4_mem_item b = burst(1'b1, 0, CQ + 32'(16 * index), 2);
      for (int word = 0; word < 4; word++)
        b.data[word / 2][32 * (word % 2) +: 32] = cmd_dma_model_entry_word(word, status == OK ? crc : 0, queue_head, 0, t.cid, lap, status);
      return b;
    endfunction

    function void next_entry();
      index = (index + 1) % entries;
      if (index == 0) lap = !lap;
    endfunction

    task complete(cmd_dma_item t, int queue_head = head);
      send(entry_of(t, queue_head));
      next_entry();
    endtask

    task run_one(cmd_dma_item t);
      fetch(t); move(t); complete(t);
    endtask

    // The parts ---------------------------------------------------------------------------------------------

    task right_engine();
      cmd_dma_item a, b, c, d;
      string digits = "123456789";

      part("four commands behind one doorbell");
      a = submit(COPY, 61); b = submit(FILL, 24, .dst(DST + 32'h100)); c = submit(CRC, 9, .src(SRC + 32'h200)); d = submit(NOP, 0);
      doorbell(4);
      same("open commands", board.open_commands(), 4);
      run_one(a); run_one(b); run_one(c); run_one(d);
      same("completed", board.done.size(), 4);
      same("STAT_CPL", board.stat_cpl, 4);
      same("STAT_BYTES", board.stat_bytes, 61 + 24 + 9);
      same("open commands at the end", board.open_commands(), 0);
      board.judge();

      // The check value of CRC-32C does not come from the model
      part("the check value of the CRC");
      c = cmd_dma_item::type_id::create("c");
      c.opcode = CRC; c.len = 9; c.src = SRC; c.cid = 16'h1234;
      c.source = new[9];
      foreach (c.source[k]) c.source[k] = digits[k];
      c.store_source(memory);
      board.write_submitted(c);
      doorbell(1);
      fetch(c); move(c);
      crc = 32'he306_9283;
      complete(c);
      same("completed", board.done.size(), 1);

      part("two commands with one ID");
      a = submit(COPY, 16, .cid(16'h00aa)); b = submit(COPY, 16, .src(SRC + 32'h100), .dst(DST + 32'h100), .cid(16'h00aa));
      doorbell(2);
      fetch(a); fetch(b);
      move(a); complete(a, 1); move(b); complete(b, 2);
      same("completed", board.done.size(), 2);

      part("a command reads what an earlier one wrote");
      a = submit(FILL, 20); b = submit(COPY, 20, .src(DST), .dst(DST + 32'h100), .known(1'b0));
      doorbell(2);
      run_one(a); run_one(b);
      same("completed", board.done.size(), 2);

      part("commands that the engine refuses");
      a = submit(8'h77, 8); b = submit(COPY, 0); c = submit(FILL, 8, .dst(DST + 32'h4));
      doorbell(3);
      run_one(a); same("status", status, INVALID_OPCODE);
      run_one(b); same("status", status, INVALID_LENGTH);
      run_one(c); same("status", status, INVALID_ADDRESS);
      same("INT_STATUS", board.int_status, 4'b0011);

      part("a copy onto itself may write anything");
      a = submit(COPY, 64, .src(SRC), .dst(SRC + 32'h8));
      doorbell(1);
      fetch(a); work_out(a);
      foreach (beats[n]) beats[n] = ~beats[n];
      crc = ~crc;
      send(read_of(a)); send(write_of(a));
      complete(a);

      part("the phase bit of the second lap", "", 2);
      for (int n = 0; n < 3; n++) begin
        a = submit(NOP, 0);
        doorbell(1);
        run_one(a);
        write_register(32'h048, index);
      end
      same("the phase bit", board.phase, lap);
      same("completed", board.done.size(), 3);
    endtask

    task wrong_data();
      cmd_dma_item  a, b;
      axi4_mem_item t;

      part("one wrong bit of the data", "SCB_DATA");
      a = submit(COPY, 64); doorbell(1);
      fetch(a); work_out(a);
      send(read_of(a));
      t = write_of(a); t.data[$urandom_range(0, 7)][$urandom_range(0, 63)] ^= 1'b1; send(t);
      complete(a);

      part("a wrong bit in a lane without its strobe");
      a = submit(COPY, 61); doorbell(1);
      fetch(a); work_out(a);
      send(read_of(a));
      t = write_of(a); t.data[7][63] ^= 1'b1; send(t);
      complete(a);

      part("a strobe too many on the last beat", "SCB_STROBE");
      a = submit(COPY, 61); doorbell(1);
      fetch(a); work_out(a);
      send(read_of(a));
      t = write_of(a); t.strb[7] = 8'hff; send(t);
      complete(a);

      part("a strobe missing on the last beat", "SCB_STROBE");
      a = submit(FILL, 5); doorbell(1);
      fetch(a); work_out(a);
      t = write_of(a); t.strb[0] = 8'h0f; send(t);
      complete(a);

      // The memory is right again at the end. A comparison of the memory alone would see nothing
      part("a stray write that a later command repairs", "SCB_STRAY");
      a = submit(FILL, 16); b = submit(FILL, 16, .dst(DST + 32'h100)); doorbell(2);
      fetch(a); move(a);
      t = burst(1'b1, 1, DST + 32'h100, 1); t.data[0] = 64'hdead; send(t);
      complete(a);
      run_one(b);
      same("completed", board.done.size(), 2);

      part("a write while no command is executed", "SCB_STRAY");
      send(burst(1'b1, 1, DST, 1));

      part("a burst at a wrong address", "SCB_BURST");
      a = submit(FILL, 16); doorbell(1);
      fetch(a); work_out(a);
      t = write_of(a); t.at.addr += 32'h8; send(t);
      complete(a);

      part("a read that is too short", "SCB_BURST");
      a = submit(CRC, 64); doorbell(1);
      fetch(a); work_out(a);
      send(read_of(a, 0, 7));
      complete(a);

      part("a source that the test did not describe", "SCB_SOURCE");
      a = submit(COPY, 8, .known(1'b0)); doorbell(1);
      run_one(a);
    endtask

    task wrong_entries();
      cmd_dma_item  a, b;
      axi4_mem_item t;

      part("a wrong CRC", "SCB_ENTRY");
      a = submit(COPY, 8, .cid(16'heabe)); doorbell(1);
      fetch(a); move(a);
      crc ^= 32'h1;
      complete(a);

      part("a wrong status", "SCB_ENTRY");
      a = submit(8'h77, 8); doorbell(1);
      fetch(a); move(a);
      status = INVALID_LENGTH;
      complete(a);

      // Both commands have one ID, so only the rest of the entries tells them apart
      part("two entries in the wrong order", "SCB_ENTRY");
      a = submit(COPY, 16, .cid(16'h00aa)); b = submit(COPY, 16, .src(SRC + 32'h100), .dst(DST + 32'h100), .cid(16'h00aa));
      doorbell(2);
      fetch(a); fetch(b);
      move(a); complete(b, 2); move(b); complete(a, 1);

      part("an entry at a wrong place", "SCB_ENTRY");
      a = submit(NOP, 0); doorbell(1);
      fetch(a); move(a);
      index = 1;
      complete(a);

      part("the phase bit of the first lap in the second", "SCB_ENTRY", 2);
      for (int n = 0; n < 3; n++) begin
        a = submit(NOP, 0); doorbell(1);
        fetch(a); move(a);
        lap = 1'b1;
        complete(a);
        write_register(32'h048, index);
      end

      part("an entry without one of its strobes", "SCB_STROBE");
      a = submit(NOP, 0); doorbell(1);
      fetch(a); move(a);
      t = entry_of(a, head); t.strb[1] = 8'h7f; send(t);

      part("an entry before the data", "SCB_EARLY");
      a = submit(FILL, 8); doorbell(1);
      fetch(a); work_out(a);
      complete(a);

      part("a second entry of a command", "SCB_DUPLICATE");
      a = submit(NOP, 0); doorbell(1);
      run_one(a);
      complete(a);
      same("duplicate", board.duplicate, 1);
      same("extra", board.extra, 0);

      part("an entry of no command", "SCB_EXTRA");
      a = submit(NOP, 0, .cid(16'h0001)); doorbell(1);
      run_one(a);
      a.cid = 16'h0002;
      t = entry_of(a, head);
      a.cid = 16'h0001;
      send(t);
      same("extra", board.extra, 1);

      part("an entry into a full queue", "SCB_CQ_FULL", 2);
      a = submit(NOP, 0); b = submit(NOP, 0); doorbell(2);
      run_one(a); run_one(b);
    endtask

    task wrong_fetches();
      cmd_dma_item  a, b, c;

      part("a fetch before the doorbell", "SCB_FETCH");
      a = submit(NOP, 0);
      fetch(a);

      part("a fetch after CTRL.ENABLE went to 0", "SCB_FETCH");
      a = submit(NOP, 0); doorbell(1);
      write_register(32'h004, 0);
      clk_rst.wait_cycles(3);
      fetch(a);

      part("a fetch from a disabled queue", "SCB_FETCH");
      a = submit(NOP, 0); doorbell(1);
      write_register(32'h108, 0);
      clk_rst.wait_cycles(3);
      fetch(a);

      part("a third command in the engine", "SCB_FETCH");
      a = submit(NOP, 0); b = submit(NOP, 0); c = submit(NOP, 0); doorbell(3);
      fetch(a); fetch(b); fetch(c);

      part("the memory holds another command", "SCB_COMMAND");
      a = submit(FILL, 8); doorbell(1);
      fetch(a, 64'h1);

      part("a doorbell for a command that is not there", "SCB_DOORBELL");
      a = submit(NOP, 0);
      doorbell(2);

      part("a command without an entry", "SCB_MISSING");
      a = submit(NOP, 0); doorbell(1);
      fetch(a); move(a);
      board.judge();

      part("a command lost in a reset", "SCB_DROPPED");
      a = submit(NOP, 0); doorbell(1);
      fetch(a);
      clk_rst.reset(2);
      clk_rst.wait_cycles(2);
      same("open commands after the reset", board.open_commands(), 0);
      board.judge();
    endtask

    task bus_errors();
      cmd_dma_item  a;
      axi4_mem_item r, w;

      // The write has begun before the error is known, so its data is free
      part("wrong data together with a read error");
      a = submit(COPY, 64); doorbell(1);
      fetch(a); work_out(a);
      r = read_of(a); r.resp[7] = SLVERR;
      w = write_of(a); w.data[7] = ~w.data[7];
      ask(r); clk_rst.wait_cycles(1);
      ask(w); clk_rst.wait_cycles(1);
      finish(w); finish(r);
      status = READ_ERROR;
      complete(a);
      same("the place in the log", board.log_place, 1);

      // Section 6.5: the log takes the read first, and the write sets OVERFLOW. The monitor gives the write first
      part("a read error and a write error in one cycle");
      a = submit(COPY, 64); doorbell(1);
      fetch(a); work_out(a);
      r = read_of(a); r.resp[7] = SLVERR;
      w = write_of(a); w.resp[0] = DECERR;
      ask(r); clk_rst.wait_cycles(1);
      ask(w); clk_rst.wait_cycles(1);
      finish(w); finish(r);
      status = READ_ERROR;
      complete(a);
      same("the place in the log", board.log_place, 1);
      same("the response in the log", board.log_resp, SLVERR);
      same("the address in the log", board.log_address, SRC);
      same("OVERFLOW", board.log_overflow, 1);

      part("wrong data together with a write error", "SCB_DATA");
      a = submit(FILL, 64); doorbell(1);
      fetch(a); work_out(a);
      w = write_of(a); w.resp[0] = DECERR; w.data[0] = ~w.data[0]; send(w);
      status = WRITE_ERROR;
      complete(a);
      same("the response in the log", board.log_resp, DECERR);

      part("a new burst after an error", "SCB_AFTER_ERROR");
      a = submit(FILL, 256); doorbell(1);
      fetch(a); work_out(a);
      w = write_of(a, 0, 16); w.resp[0] = SLVERR; send(w);
      clk_rst.wait_cycles(3);
      send(write_of(a, 16, 16));
      status = WRITE_ERROR;
      complete(a);
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      clk_rst.reset(2);
      right_engine();
      wrong_data();
      wrong_entries();
      wrong_fetches();
      bus_errors();
      clk_rst.wait_cycles(2);
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      $display("CHECKS %0d", checks);
    endfunction
  endclass

  initial run_test();
endmodule
