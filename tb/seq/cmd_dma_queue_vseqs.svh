// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences about the queues: the places of the entries, the wraps and a full completion queue.

// SQ-01: the addresses of the commands, and the wrap
class cmd_dma_sq_wrap_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_sq_wrap_vseq)
  function new(string name = "cmd_dma_sq_wrap_vseq"); super.new(name); endfunction

  virtual task body();
    int sizes[4] = '{2, 3, 16, 256};
    foreach (sizes[k]) goals.need($sformatf("SQ_SIZE %0d wrapped twice", sizes[k]));
    goals.need("a tail below the old tail"); goals.need("the last byte of the memory was read");
    random_memory();
    for (int n = 0; n < cfg.num_sq; n++) foreach (sizes[k]) for (int b = 0; b < 4; b++) begin
      int entries = sizes[k], left = 2 * entries + 1, start = scoreboard.done.size();
      bit singles = 1'b1;
      setup.sq_entries[n] = entries;
      setup.sq_base[n] = b == 0 ? 32'h0 : b == 1 ? 32'h20 : b == 2 ? 32'h1fe0 : 32'(0 - 32 * entries);
      if (host.setup == null) host.start(setup); else restart();
      while (left > 0) begin
        int count = singles ? 1 : left < entries - 1 ? left : entries - 1;
        int old = host.tail[n];
        repeat (count) submit(n, NOP);
        if (host.tail[n] < old) goals.hit("a tail below the old tail");
        run_all(count);
        left -= count;
        singles = left > entries + entries / 2;       // the first commands one by one, then as many as fit
      end
      expect_equal("SQ_HEAD", scoreboard.sq_head[n], 1);
      ops.check(regs.SQ_HEAD[n], 1);
      if (scoreboard.done.size() - start == 2 * entries + 1) goals.hit($sformatf("SQ_SIZE %0d wrapped twice", entries));
      if (b == 3) goals.hit("the last byte of the memory was read");
    end
    check_registers();
  endtask
endclass

// CQ-01: every field of a completion entry, as software finds it in memory
class cmd_dma_entry_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_entry_vseq)
  function new(string name = "cmd_dma_entry_vseq"); super.new(name); endfunction

  virtual task body();
    for (int status = OK; status <= WRITE_ERROR; status++) goals.need($sformatf("STATUS %0d", status));
    for (int n = 0; n < cfg.num_sq; n++) begin goals.need($sformatf("queue %0d", n)); goals.need($sformatf("SQ_HEAD 0 of queue %0d", n)); end
    goals.need("a COPY with an error"); goals.need("a CRC with an error");
    only_bad();
    random_memory();
    foreach (setup.sq_entries[n]) setup.sq_entries[n] = 5;
    host.start(setup);
    for (int n = 0; n < cfg.num_sq; n++) for (int opcode = NOP; opcode <= CRC; opcode++) for (int status = OK; status <= WRITE_ERROR; status++) begin
      cmd_dma_item t;
      bit [31:0] at = setup.cq_base + 32'(16 * host.cq_index);
      int earlier = scoreboard.done.size();
      if (opcode == NOP && status > INVALID_OPCODE) continue;
      if (opcode == FILL && status == READ_ERROR || opcode == CRC && status == WRITE_ERROR) continue;
      t = ending(n, 8'(opcode), 8'(status));
      fill_bytes(at, 16, 8'hff);
      host.submit(t);
      host.ring(n);
      wait_done(earlier + 1);
      for (int word = 0; word < 4; word++)
        expect_equal($sformatf("word %0d of the entry of %s", word, t.convert2string()), host.memory.read_word(at + 32'(4 * word)),
                     cmd_dma_model_entry_word(word, t.crc, t.sq_head, t.sq, t.cid, t.phase, t.status));
      if (t.status != 8'(status)) `uvm_error("STATUS", $sformatf("STATUS is %0d instead of %0d: %s", t.status, status, t.convert2string()))
      goals.hit($sformatf("STATUS %0d", t.status));
      goals.hit($sformatf("queue %0d", n));
      goals.hit($sformatf("SQ_HEAD 0 of queue %0d", n), t.sq_head == 0);
      goals.hit("a COPY with an error", t.opcode == COPY && t.status != OK);
      goals.hit("a CRC with an error", t.opcode == CRC && t.status != OK);
      host.skip_entries(scoreboard.cq_tail, scoreboard.phase);
    end
    host.wait_idle();
    check_registers();
  endtask
endclass

// CQ-02: the addresses of the completion entries, and the phase bit
class cmd_dma_cq_wrap_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_cq_wrap_vseq)
  function new(string name = "cmd_dma_cq_wrap_vseq"); super.new(name); endfunction

  virtual task body();
    int sizes[4] = '{2, 3, 16, 256};
    bit [31:0] dst = host.place();          // the same for every command: this test is about the entries
    foreach (sizes[k]) goals.need($sformatf("CQ_SIZE %0d, three rounds with two queues", sizes[k]));
    random_memory();
    foreach (sizes[k]) for (int b = 0; b < 4; b++) begin
      int entries = sizes[k], left = 3 * entries + 1, start = scoreboard.done.size();
      bit [3:0] queues = '0;
      setup.cq_entries = entries;
      setup.cq_base = b == 0 ? 32'h0 : b == 1 ? 32'h10 : b == 2 ? 32'hff0 : 32'(0 - 16 * entries);
      if (host.setup == null) host.start(setup); else restart();
      while (left > 0) begin
        int count = entries > 16 && left > 12 ? 12 : 1;          // one by one, and the largest queue in groups
        repeat (count) begin submit(left % cfg.num_sq, $urandom_range(0, 1) != 0 ? NOP : FILL, 8, 0, dst); left--; end
        run_all(count);
        ops.check(regs.CQ_TAIL, scoreboard.cq_tail);
      end
      for (int n = start; n < scoreboard.done.size(); n++) begin
        cmd_dma_item t = scoreboard.done[n];
        queues[t.sq] = 1'b1;
        expect_equal("the index of the entry", t.cq_index, (n - start) % entries);
        expect_equal("the phase bit", t.phase, 1 - ((n - start) / entries) % 2);
      end
      if (scoreboard.done.size() - start == 3 * entries + 1 && $countones(queues) >= 2) goals.hit($sformatf("CQ_SIZE %0d, three rounds with two queues", entries));
    end
    check_registers();
  endtask
endclass

// CQ-05: a full completion queue holds the engine, and nothing gets lost
class cmd_dma_cq_full_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_cq_full_vseq)
  function new(string name = "cmd_dma_cq_full_vseq"); super.new(name); endfunction

  // Waits until so many entries are there, and sees that no other follows
  task entries_stay(int wanted, int start, int cycles = 500);
    int unsigned since = cfg.clk_rst.cycle;
    while (scoreboard.done.size() - start < wanted && cfg.clk_rst.cycle - since < cfg.hang_limit) cfg.clk_rst.wait_cycles(10);
    cfg.clk_rst.wait_cycles(cycles);
    expect_equal("the number of entries written", scoreboard.done.size() - start, wanted);
  endtask

  virtual task body();
    int sizes[4] = '{2, 3, 256, 0};
    sizes[3] = $urandom_range(4, 40);                // a larger one only takes longer
    foreach (sizes[k]) goals.need($sformatf("CQ_SIZE %0d full", sizes[k]));
    goals.need("an entry waited in a queue of 4 to 255 entries");
    goals.need("full with the head at 0"); goals.need("full with the head elsewhere"); goals.need("one entry freed"); goals.need("several entries freed");
    random_memory();
    foreach (setup.sq_entries[n]) setup.sq_entries[n] = 256;
    foreach (sizes[k]) begin
      int entries = sizes[k];
      setup.cq_entries = entries;
      if (host.setup == null) host.start(setup); else restart();
      for (int round = 0; round < (entries == 256 ? 2 : 4); round++) begin
        int start = scoreboard.done.size(), written = entries - 1, total = entries + 2;
        for (int n = 0; n < total; n++) submit(n % cfg.num_sq, NOP);
        for (int n = 0; n < cfg.num_sq; n++) host.ring(n);
        entries_stay(written, start);
        ops.check(regs.STATUS, 32'h3);               // BUSY and CQ_FULL
        goals.hit($sformatf("CQ_SIZE %0d full", entries));
        goals.hit(scoreboard.cq_head == 0 ? "full with the head at 0" : "full with the head elsewhere");
        // One entry
        host.take(1, 1'b0);
        host.release_entries();
        written++;
        entries_stay(written, start);
        ops.check(regs.STATUS, 32'h3);
        goals.hit("one entry freed");
        // Every entry that is there
        while (written < total) begin
          int there = entries - 1;
          host.take(there, 1'b0);
          host.release_entries();
          written = written + there > total ? total : written + there;
          entries_stay(written, start, 100);
          if (there > 1) goals.hit("several entries freed");
        end
        host.take(total - (host.taken - start), 1'b1);
        host.wait_idle();
        check_registers();                           // CQ_FULL is 0 again
        for (int n = start; n < scoreboard.done.size(); n++) if (scoreboard.done[n].waited) goals.hit("an entry waited in a queue of 4 to 255 entries", entries inside {[4:255]});
      end
    end
  endtask
endclass
