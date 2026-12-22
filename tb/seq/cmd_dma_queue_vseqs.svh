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

  function string goal(int entries);
    return $sformatf("CQ_SIZE %0d, three rounds with %0d queue(s)", entries, cfg.num_sq > 1 ? 2 : 1);
  endfunction

  virtual task body();
    int sizes[4] = '{2, 3, 16, 256};
    bit [31:0] dst = host.place();          // the same for every command: this test is about the entries
    foreach (sizes[k]) goals.need(goal(sizes[k]));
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
      if (scoreboard.done.size() - start == 3 * entries + 1 && $countones(queues) >= (cfg.num_sq > 1 ? 2 : 1)) goals.hit(goal(entries));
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
        for (int n = 0; n < total; n++) begin
          // One queue alone cannot take them all at once
          if (cfg.num_sq == 1 && n == 255) begin host.ring(0); wait_done(start + 10); end
          submit(n % cfg.num_sq, NOP);
        end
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

// SQ-02: a full queue, an empty one, and a doorbell without a new command
class cmd_dma_sq_full_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_sq_full_vseq)
  function new(string name = "cmd_dma_sq_full_vseq"); super.new(name); endfunction

  // ENTRIES - 1 commands behind one doorbell, and no more of them
  task fill_queue(int n, int entries);
    int          start = scoreboard.done.size(), head = scoreboard.sq_head[n];
    int unsigned fetches = scoreboard.fetches;
    repeat (entries - 1) submit(n, NOP);
    goals.hit("a full queue with the tail below the head", host.tail[n] < head);
    goals.hit($sformatf("SQ_SIZE %0d full from index %0d", entries, head == 0 ? 0 : entries - 1), head == 0 || head == entries - 1);
    run_all(entries - 1);
    cfg.clk_rst.wait_cycles(60);
    expect_equal("the commands completed", scoreboard.done.size() - start, entries - 1);
    expect_equal("the fetches", scoreboard.fetches - fetches, entries - 1);
    // The same tail again. The queue is empty now
    fetches = scoreboard.fetches;
    host.ring(n);
    repeat (5) ops.check(regs.STATUS, 0);
    cfg.clk_rst.wait_cycles(60);
    expect_equal("the fetches after a doorbell without a new command", scoreboard.fetches, fetches);
    goals.hit($sformatf("SQ_SIZE %0d empty at index %0d", entries, scoreboard.sq_head[n] == entries - 1 ? entries - 1 : 0), scoreboard.sq_head[n] inside {0, entries - 1});
  endtask

  virtual task body();
    int sizes[3] = '{2, 3, 256};
    goals.need("a full queue with the tail below the head");
    foreach (sizes[k]) for (int last = 0; last < 2; last++) begin
      goals.need($sformatf("SQ_SIZE %0d full from index %0d", sizes[k], last != 0 ? sizes[k] - 1 : 0));
      goals.need($sformatf("SQ_SIZE %0d empty at index %0d", sizes[k], last != 0 ? sizes[k] - 1 : 0));
    end
    setup.cq_entries = 256;
    for (int n = 0; n < cfg.num_sq; n++) foreach (sizes[k]) begin
      random_memory();
      setup.sq_entries[n] = sizes[k];
      if (host.setup == null) host.start(setup); else restart();
      fill_queue(n, sizes[k]);                       // from index 0
      fill_queue(n, sizes[k]);                       // from ENTRIES - 1
      while (scoreboard.sq_head[n] != 0) begin submit(n, NOP); run_all(1); end
      host.ring(n);                                  // empty at index 0, and nothing new
      ops.check(regs.STATUS, 0);
      goals.hit($sformatf("SQ_SIZE %0d empty at index 0", sizes[k]));
      check_registers();
    end
  endtask
endclass

// SQ-03: software writes into an entry as soon as the head has passed it, while its command still waits or runs
class cmd_dma_sq_reuse_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_sq_reuse_vseq)
  function new(string name = "cmd_dma_sq_reuse_vseq"); super.new(name); endfunction

  virtual task body();
    cmd_dma_item list[$];
    goals.need("an entry was overwritten while its command was running"); goals.need("an entry was overwritten while its command was waiting");
    setup.sq_entries[0] = 2;
    host.start(setup);
    for (int k = 0; k < 40; k++) begin
      cmd_dma_item t = command(0, COPY, $urandom_range(200, 1500), host.place(8 * $urandom_range(0, 511)), host.place(8 * $urandom_range(0, 511)));
      bit [31:0]   at = next_fetch(0), head;
      int          index = host.tail[0];
      int unsigned since = cfg.clk_rst.cycle;
      if (k % 8 == 0) random_memory();
      host.submit(t);
      list.push_back(t);
      host.ring(0);
      do begin
        ops.read(regs.SQ_HEAD[0], head);
        if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", "SQ_HEAD does not move")
      end while (head == 32'(index));
      expect_equal("SQ_HEAD after the fetch", head, 1 - index);
      goals.hit("an entry was overwritten while its command was running", scoreboard.held.size() > 0 && scoreboard.held[0] == t);
      goals.hit("an entry was overwritten while its command was waiting", scoreboard.held.size() > 1 && scoreboard.held[1] == t);
      for (int w = 0; w < 32; w += 4) host.memory.write_word(at + 32'(w), $urandom);
      // Entries are taken as they come, so that the completion queue has room
      while (host.taken < scoreboard.done.size()) host.take(1);
    end
    host.take(40 - host.taken);
    host.wait_idle();
    foreach (list[k]) begin
      expect_equal({"STATUS of ", list[k].convert2string()}, list[k].status, OK);
      check_destination(list[k]);
      expect_equal("the CID, in the order of the doorbells", host.entries[k][111:96], list[k].cid);
    end
    check_registers();
  endtask
endclass

// ARB-07: the burst of a fetch. The scoreboard compares its address and its beats with the entry at the head
class cmd_dma_fetch_form_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_fetch_form_vseq)
  function new(string name = "cmd_dma_fetch_form_vseq"); super.new(name); endfunction

  string places[3] = '{"at the start", "in the middle", "at the end"};

  task watch();
    forever begin
      @(cfg.axi.vif.cb);
      if (cfg.axi.vif.cb.arvalid === 1'b1 && cfg.axi.vif.cb.arready === 1'b1 && cfg.axi.vif.cb.arid == 0) begin
        bit [31:0] at = cfg.axi.vif.cb.araddr;
        int        block = int'(at[11:5]), n = -1;
        expect_equal("ARLEN of a fetch", cfg.axi.vif.cb.arlen, 3);
        for (int q = 0; q < cfg.num_sq; q++) if (at[31:13] == setup.sq_base[q][31:13]) n = q;
        if (n < 0) begin `uvm_error("EXPECT", $sformatf("the fetch at %h is in no queue", at)) continue; end
        expect_equal("the index of a fetch", (at - setup.sq_base[n]) / 32, scoreboard.sq_head[n]);
        goals.hit($sformatf("queue %0d, an entry %0s of a block of 4 KiB", n, places[block == 0 ? 0 : block == 127 ? 2 : 1]));
      end
    end
  endtask

  virtual task body();
    for (int n = 0; n < cfg.num_sq; n++) foreach (places[p]) goals.need($sformatf("queue %0d, an entry %0s of a block of 4 KiB", n, places[p]));
    setup.cq_entries = 64;
    foreach (setup.sq_base[n]) begin
      setup.sq_base[n] = {setup.sq_base[n][31:21], 21'h1e_0000} + 32'(32'h2000 * n);      // the start of a block of 8 KiB
      setup.sq_entries[n] = 256;
    end
    random_memory();
    fork watch(); join_none
    host.start(setup);
    for (int round = 0; round < 5; round++) begin
      for (int n = 0; n < cfg.num_sq; n++) begin repeat (28) submit(n, NOP); host.ring(n); end
      host.take(28 * cfg.num_sq);
      host.wait_idle();
    end
    check_registers();
  endtask
endclass

// AXI-02: the ID of each kind of burst. The queues, the sources and the destinations are in different places, so the
// address tells the kind
class cmd_dma_ids_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_ids_vseq)
  function new(string name = "cmd_dma_ids_vseq"); super.new(name); endfunction

  localparam bit [31:0] SOURCES = 32'h4000_0000, DESTINATIONS = 32'h5000_0000;
  string kinds[4] = '{"a fetch", "a data read", "a data write", "a completion entry"};
  int    seen[4];

  function int kind_of(bit [31:0] at);
    if (at[31:28] == SOURCES[31:28]) return 1;
    if (at[31:28] == DESTINATIONS[31:28]) return 2;
    if (at >= setup.cq_base && at < setup.cq_base + 32'(16 * setup.cq_entries)) return 3;
    for (int n = 0; n < cfg.num_sq; n++) if (at >= setup.sq_base[n] && at < setup.sq_base[n] + 32'(32 * setup.sq_entries[n])) return 0;
    return -1;
  endfunction

  function void judge(bit [31:0] at, bit write, int id);
    int kind = kind_of(at);
    if (kind < 0 || write != (kind >= 2) || id != (kind inside {1, 2} ? 1 : 0)) begin
      `uvm_error("AXI_ID", $sformatf("a %0s at %h has the ID %0d", write ? "write" : "read", at, id))
      return;
    end
    seen[kind]++;
    goals.hit(kinds[kind]);
    goals.hit("a fetch while a data read was outstanding", kind == 0 && scoreboard.reads_open > 0);
  endfunction

  task watch();
    forever begin
      @(cfg.axi.vif.cb);
      if (cfg.axi.vif.cb.arvalid === 1'b1 && cfg.axi.vif.cb.arready === 1'b1) judge(cfg.axi.vif.cb.araddr, 1'b0, int'(cfg.axi.vif.cb.arid));
      if (cfg.axi.vif.cb.awvalid === 1'b1 && cfg.axi.vif.cb.awready === 1'b1) judge(cfg.axi.vif.cb.awaddr, 1'b1, int'(cfg.axi.vif.cb.awid));
    end
  endtask

  virtual task body();
    foreach (kinds[k]) goals.need(kinds[k]);
    goals.need("a fetch while a data read was outstanding");
    foreach (setup.sq_base[n]) setup.sq_base[n][31:24] = 8'h60 + 8'(n);
    setup.cq_base[31:24] = 8'h70;
    fork watch(); join_none
    host.start(setup);
    for (int round = 0; round < 6; round++) begin
      int there[4];
      foreach (there[k]) there[k] = seen[k];
      random_memory();
      if (round < 4) begin
        // One operation alone, so that the bursts of each are known
        int n = $urandom_range(0, cfg.num_sq - 1);
        submit(n, 8'(round), 512, SOURCES + 32'(8 * $urandom_range(0, 511)), DESTINATIONS + 32'(8 * $urandom_range(0, 511)));
        run_all(1);
        expect_equal("the fetches", seen[0] - there[0], 1);
        expect_equal("the entries", seen[3] - there[3], 1);
        expect_equal($sformatf("operation %0d reads data", round), seen[1] > there[1], round inside {COPY, CRC});
        expect_equal($sformatf("operation %0d writes data", round), seen[2] > there[2], round inside {COPY, FILL});
      end else begin
        cfg.axi.r_delay_min = 20; cfg.axi.r_delay_max = 40;
        for (int k = 0; k < 12; k++) begin
          submit(k % cfg.num_sq, k < 2 ? COPY : 8'(k % 3 + 1), 2048, SOURCES + 32'(32'h1_0000 * k), DESTINATIONS + 32'(32'h1_0000 * k));
          // The second doorbell comes when the slow reads of the first command are outstanding
          while (k == 1 && scoreboard.reads_open == 0) cfg.clk_rst.wait_cycles(1);
          host.ring(k % cfg.num_sq);
          if (k > 1) cfg.clk_rst.wait_cycles($urandom_range(0, 100));
        end
        host.take(12);
        host.wait_idle();
      end
    end
    check_registers();
  endtask
endclass

// PAR-01: every submission queue that NUM_SQ gives works, and the registers of the others are refused
class cmd_dma_queues_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_queues_vseq)
  function new(string name = "cmd_dma_queues_vseq"); super.new(name); endfunction

  task refused(bit write, bit [31:0] offset);
    apb_item t = apb_item::type_id::create("t");
    t.write = write; t.addr = offset; t.strb = write ? 4'hf : 4'h0; t.wdata = 32'h1;
    start_item(t, -1, p_sequencer.apb);
    finish_item(t);
    if (!t.completed() || !t.slverr || (!write && t.rdata != 0)) `uvm_error("REFUSED", {"the design has no such queue, so this access has to be refused: ", t.convert2string()})
  endtask

  virtual task body();
    for (int n = 0; n < 4; n++) goals.need($sformatf("queue %0d %0s", n, n < cfg.num_sq ? "works" : "is refused"));
    random_memory();
    host.start(setup);
    for (int n = 0; n < 4; n++) begin
      if (n < cfg.num_sq) begin
        cmd_dma_item t = command(n, COPY, $urandom_range(1, 600), host.place(), host.place());
        host.submit(t);
        run_all(1);
        expect_equal("the queue in the entry", host.entries[host.entries.size()-1][81:80], n);
        expect_equal("STATUS", t.status, OK);
        check_destination(t);
        ops.check(regs.SQ_HEAD[n], 1);
        goals.hit($sformatf("queue %0d works", n));
      end else begin
        cfg.apb.err_mode = APB_ERR_EXPECTED;
        for (int offset = 0; offset < 32; offset += 4) begin refused(1'b0, 32'(32'h100 + 32 * n + offset)); refused(1'b1, 32'(32'h100 + 32 * n + offset)); end
        cfg.apb.err_mode = APB_ERR_UNEXPECTED;
        goals.hit($sformatf("queue %0d is refused", n));
      end
    end
    check_registers();
  endtask
endclass
