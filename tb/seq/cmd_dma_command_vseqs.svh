// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences about the commands themselves: operations, lengths, places and checks.

// One COPY, the first test to run
class cmd_dma_smoke_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_smoke_vseq)
  function new(string name = "cmd_dma_smoke_vseq"); super.new(name); endfunction

  virtual task body();
    host.start(setup);
    submit(0, COPY, 64, 32'h0001_0000, 32'h0002_0000);
    run_all(1);
    check_registers();
  endtask
endclass

// CMD-01: each operation once, from the doorbell to the completion
class cmd_dma_commands_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_commands_vseq)
  function new(string name = "cmd_dma_commands_vseq"); super.new(name); endfunction

  virtual task body();
    for (int opcode = NOP; opcode <= CRC; opcode++) goals.need($sformatf("operation %0d completed", opcode));
    host.start(setup);
    for (int opcode = NOP; opcode <= CRC; opcode++) begin
      cmd_dma_item t = command(0, 8'(opcode), 64, 32'h0001_0000, 32'h0002_0000);
      t.pattern = 64'h8877_6655_4433_2211;
      fill_bytes(t.dst, 64, 8'ha5);
      host.submit(t);
      run_all(1);
      if (t.writes()) check_destination(t);
      else expect_bytes("a command without a destination", t.dst, 64, 8'ha5);
      goals.hit($sformatf("operation %0d completed", opcode), t.status == OK && scoreboard.done.size() == opcode + 1);
    end
    check_registers();
  endtask
endclass

// CMD-05: COPY and CRC with every kind of length
class cmd_dma_lengths_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_lengths_vseq)
  function new(string name = "cmd_dma_lengths_vseq"); super.new(name); endfunction

  virtual task body();
    cmd_dma_item list[$];
    int lengths[$] = '{1, 7, 8, 9, 15, 16, 127, 128, 129, 4095, 4096};
    random_memory();
    for (int k = 0; k < 8; k++) lengths.push_back($urandom_range(1, 511) * 8 + k);      // every remainder
    repeat (4) lengths.push_back($urandom_range(1, 4096));
    foreach (lengths[n]) for (int opcode = COPY; opcode <= CRC; opcode += CRC - COPY) begin
      cmd_dma_item t = command(n % cfg.num_sq, 8'(opcode), lengths[n]);
      t.src = host.place(8 * $urandom_range(0, 511)); t.dst = host.place(8 * $urandom_range(0, 511));
      list.push_back(t);
    end
    for (int opcode = COPY; opcode <= CRC; opcode += CRC - COPY) begin
      for (int k = 0; k < 8; k++) goals.need($sformatf("operation %0d with the remainder %0d", opcode, k));
      goals.need($sformatf("operation %0d with 1 byte", opcode));
      goals.need($sformatf("operation %0d with 4096 bytes", opcode));
    end
    host.start(setup);
    run_list(list);
    foreach (scoreboard.done[n]) begin
      cmd_dma_item t = scoreboard.done[n];
      if (t.status != OK) continue;
      check_destination(t);
      goals.hit($sformatf("operation %0d with the remainder %0d", t.opcode, t.len % 8));
      if (t.len == 1) goals.hit($sformatf("operation %0d with 1 byte", t.opcode));
      if (t.len == 4096) goals.hit($sformatf("operation %0d with 4096 bytes", t.opcode));
    end
    check_registers();
  endtask
endclass

// CMD-07: the first and the last legal value of each check. The test says the status of each command itself,
// and does not ask the reference model
class cmd_dma_limits_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_limits_vseq)
  function new(string name = "cmd_dma_limits_vseq"); super.new(name); endfunction

  cmd_dma_item list[$];
  bit [7:0]    wanted[$];
  string       goal[$];

  function void expect_status(bit [7:0] status, string what, bit [7:0] opcode, int len, bit [31:0] src, bit [31:0] dst);
    list.push_back(command(list.size() % cfg.num_sq, opcode, len, src, dst));
    wanted.push_back(status);
    goal.push_back($sformatf("%s: %s", what, status == OK ? "passed" : "failed"));
    goals.need(goal[goal.size()-1]);
  endfunction

  // An address at a limit, in the fields that the operation uses: SRC alone, DST alone and both
  function void addresses(bit [7:0] status, string what, int len, bit [31:0] at);
    bit [31:0] good = host.place(), other = host.place();
    expect_status(status, {what, ", SRC alone"}, COPY, len, at, good);
    expect_status(status, {what, ", SRC alone"}, CRC, len, at, other + 1);       // CRC has no DST, so it is free
    expect_status(status, {what, ", DST alone"}, COPY, len, good, at);
    expect_status(status, {what, ", DST alone"}, FILL, len, other + 1, at);      // FILL has no SRC
  endfunction

  virtual task body();
    bit [31:0] src = host.place(), dst = host.place();
    expect_status(OK, "OPCODE", CRC, 8, src, dst);
    expect_status(INVALID_OPCODE, "OPCODE", 8'h04, 8, src, dst);
    expect_status(INVALID_OPCODE, "OPCODE", 8'h80, 8, src, dst);
    expect_status(INVALID_OPCODE, "OPCODE", 8'hff, 8, src, dst);
    expect_status(OK, "NOP ignores the other fields", NOP, 0, src + 1, 32'hffff_ffff);
    for (int opcode = COPY; opcode <= CRC; opcode++) begin
      expect_status(INVALID_LENGTH, $sformatf("LEN at 0, operation %0d", opcode), 8'(opcode), 0, src, dst);
      expect_status(OK, $sformatf("LEN at 0, operation %0d", opcode), 8'(opcode), 1, src, dst);
      expect_status(OK, $sformatf("LEN at 4096, operation %0d", opcode), 8'(opcode), 4096, src, dst);
      expect_status(INVALID_LENGTH, $sformatf("LEN at 4096, operation %0d", opcode), 8'(opcode), 4097, src, dst);
      expect_status(INVALID_LENGTH, $sformatf("LEN at 4096, operation %0d", opcode), 8'(opcode), 8191, src, dst);
    end
    addresses(OK, "alignment", 16, host.place());
    addresses(INVALID_ADDRESS, "alignment", 16, host.place(1));
    addresses(INVALID_ADDRESS, "alignment", 16, host.place(4));
    addresses(INVALID_ADDRESS, "alignment", 16, host.place(7));
    expect_status(OK, "alignment, both", COPY, 16, host.place(), host.place());
    expect_status(INVALID_ADDRESS, "alignment, both", COPY, 16, host.place(4), host.place(1));
    addresses(OK, "end of the memory", 8, 32'hffff_fff8);
    addresses(INVALID_ADDRESS, "end of the memory", 9, 32'hffff_fff8);
    addresses(OK, "end of the memory", 4096, 32'hffff_f000);
    addresses(OK, "end of the memory", 4088, 32'hffff_f008);
    addresses(INVALID_ADDRESS, "end of the memory", 4089, 32'hffff_f008);
    expect_status(INVALID_ADDRESS, "end of the memory, both", COPY, 9, 32'hffff_fff8, 32'hffff_fff8);
    // Both at their last legal place. The two ranges are the same, so the data is free and the status is not
    expect_status(OK, "end of the memory, both", COPY, 8, 32'hffff_fff8, 32'hffff_fff8);

    host.start(setup);
    for (int n = 0; n < wanted.size(); n++) begin      // one at a time: many use the same places
      cmd_dma_item t = list[n];
      host.submit(t);
      run_all(1);
      if (t.status != wanted[n]) `uvm_error("STATUS", $sformatf("STATUS is %0d instead of %0d: %s", t.status, wanted[n], t.convert2string()))
      else goals.hit(goal[n]);
      if (t.status == OK && !t.overlap) check_destination(t);
    end
    check_registers();
  endtask
endclass

// DATA-01: splitting into bursts. The scoreboard checks each burst; the test sees that every case came
class cmd_dma_split_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_split_vseq)
  function new(string name = "cmd_dma_split_vseq"); super.new(name); endfunction

  // What decides about the length of each burst of a range
  function void note(bit [31:0] address, int len);
    int left = (len + 7) / 8;
    while (left > 0) begin
      int room = (4096 - int'(address[11:0])) / 8;
      int beats = left < room ? left : room;
      int reasons;
      if (beats > 16) beats = 16;
      reasons = int'(beats == 16) + int'(beats == left) + int'(beats == room);
      if (reasons > 1) goals.hit("two limits at the same time");
      else if (beats == 16) goals.hit("16 beats alone");
      else if (beats == left) goals.hit("the end of the command alone");
      else goals.hit("the boundary alone");
      address += 32'(8 * beats);
      left -= beats;
    end
  endfunction

  virtual task body();
    cmd_dma_item list[$];
    int lengths[6] = '{8, 120, 128, 136, 2048, 4096};
    int places[6] = '{0, 8, 2048, 3968, 3976, 4088};
    goals.need("16 beats alone"); goals.need("the end of the command alone"); goals.need("the boundary alone"); goals.need("two limits at the same time");
    goals.need("SRC alone crossed"); goals.need("DST alone crossed");
    random_memory();
    foreach (lengths[l]) foreach (places[s]) foreach (places[d])
      list.push_back(command(list.size() % cfg.num_sq, COPY, lengths[l], host.place(places[s]), host.place(places[d])));
    mix(list);
    host.start(setup);
    run_list(list);
    foreach (scoreboard.done[n]) begin
      cmd_dma_item t = scoreboard.done[n];
      bit src_crosses = cmd_dma_coverage::crosses(t.src, t.len), dst_crosses = cmd_dma_coverage::crosses(t.dst, t.len);
      if (t.status != OK) continue;
      note(t.src, int'(t.len)); note(t.dst, int'(t.len));
      goals.hit("SRC alone crossed", src_crosses && !dst_crosses);
      goals.hit("DST alone crossed", dst_crosses && !src_crosses);
    end
    check_registers();
  endtask
endclass

// DATA-02: the last beat, and the bytes around the range
class cmd_dma_strobe_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_strobe_vseq)
  function new(string name = "cmd_dma_strobe_vseq"); super.new(name); endfunction

  virtual task body();
    random_memory();
    for (int opcode = COPY; opcode <= CRC; opcode++) for (int rest = 0; rest < 8; rest++) begin
      goals.need($sformatf("operation %0d, remainder %0d, one beat", opcode, rest));
      goals.need($sformatf("operation %0d, remainder %0d, two bursts", opcode, rest));
    end
    host.start(setup);
    for (int opcode = COPY; opcode <= CRC; opcode++) for (int rest = 0; rest < 8; rest++) for (int long_one = 0; long_one < 2; long_one++) begin
      int len = (rest == 0 ? 8 : rest) + 128 * long_one;
      bit [31:0] src = host.place(), dst = host.place(64);
      cmd_dma_item first = command(0, 8'(opcode), len, src, dst), second = command(0, 8'(opcode), len, src, dst);
      bit [31:0] crc;
      fill_bytes(dst - 16, 16, 8'h5a);
      fill_bytes(dst + 32'(len), 16, 8'ha5);
      host.submit(first);
      run_all(1);
      crc = host.entries[host.entries.size()-1][31:0];
      check_destination(first);
      // The same source with other bytes behind its end
      second.source = first.source; second.pattern = first.pattern;
      host.submit(second);
      run_all(1);
      expect_equal("the CRC with other bytes behind the source", host.entries[host.entries.size()-1][31:0], crc);
      expect_bytes("before the destination", dst - 16, 16, 8'h5a);
      expect_bytes("after the destination", dst + 32'(len), 16, 8'ha5);
      goals.hit($sformatf("operation %0d, remainder %0d, %0s", opcode, rest, long_one != 0 ? "two bursts" : "one beat"), first.status == OK && second.status == OK);
    end
    check_registers();
  endtask
endclass

// CRC-01: the check value of CRC-32C
class cmd_dma_crc_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_crc_vseq)
  function new(string name = "cmd_dma_crc_vseq"); super.new(name); endfunction

  virtual task body();
    goals.need("COPY"); goals.need("CRC");
    host.start(setup);
    for (int opcode = COPY; opcode <= CRC; opcode += CRC - COPY) begin
      cmd_dma_item t = command(0, 8'(opcode), 9, host.place(), host.place());
      t.source = new[9];
      foreach (t.source[k]) t.source[k] = 8'(8'h31 + k);       // the characters 1 to 9
      host.submit(t);
      run_all(1);
      expect_equal("the CRC of 123456789", host.entries[host.entries.size()-1][31:0], 32'he306_9283);
      goals.hit(opcode == COPY ? "COPY" : "CRC", t.status == OK);
    end
    check_registers();
  endtask
endclass

// Random commands on a bus that makes the engine wait. The rules of the interface are assertions (AXI-03)
class cmd_dma_backpressure_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_backpressure_vseq)
  function new(string name = "cmd_dma_backpressure_vseq"); super.new(name); endfunction

  virtual task body();
    cmd_dma_item list[$];
    for (int n = 0; n < 40; n++) list.push_back(random_command(n % cfg.num_sq));
    random_memory();
    cfg.axi.ar_stall = 80; cfg.axi.aw_stall = 80; cfg.axi.w_stall = $urandom_range(40, 80);
    host.start(setup);
    run_list(list);
    foreach (scoreboard.done[n]) check_destination(scoreboard.done[n]);
    check_registers();
  endtask
endclass

// CMD-02: the bytes of a command and of an entry in memory. The command is written byte by byte here, with every
// place counted by hand, and not with the words of cmd_dma_item::pack_words
class cmd_dma_byte_order_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_byte_order_vseq)
  function new(string name = "cmd_dma_byte_order_vseq"); super.new(name); endfunction

  virtual task body();
    goals.need("a FILL with these bytes completed"); goals.need("a COPY with these bytes completed");
    host.start(setup);
    for (int opcode = FILL; opcode >= COPY; opcode--) begin
      cmd_dma_item t = command(0, 8'(opcode), 16'h0708, 32'h0102_0300, 32'h0405_0600);
      bit [31:0]   at = next_fetch(0), entry_at = next_entry();
      bit [7:0]    bytes[32] = '{8'(opcode), 8'h00, 8'hb2, 8'ha1,  8'h08, 8'h07, 8'h00, 8'h00,  8'h00, 8'h03, 8'h02, 8'h01,  8'h00, 8'h00, 8'h00, 8'h00,
                                 8'h00, 8'h06, 8'h05, 8'h04,  8'h00, 8'h00, 8'h00, 8'h00,  8'h11, 8'h22, 8'h33, 8'h44,  8'h55, 8'h66, 8'h77, 8'h88};
      t.cid = 16'ha1b2; t.pattern = 64'h8877_6655_4433_2211; t.reserved = '0;
      host.submit(t);
      foreach (bytes[k]) host.memory.write(at + 32'(k), bytes[k]);
      run_all(1);
      expect_equal("STATUS", t.status, OK);
      expect_equal("the byte of the entry at 0xC", host.memory.read(entry_at + 12), 8'hb2);
      expect_equal("the byte of the entry at 0xD", host.memory.read(entry_at + 13), 8'ha1);
      expect_equal("the byte of the entry at 0xF, STATUS", host.memory.read(entry_at + 15), OK);
      for (int k = 0; k < 9; k++) expect_equal($sformatf("byte %0d of the destination", k), host.memory.read(32'h0405_0600 + 32'(k)), opcode == FILL ? bytes[24 + k % 8] : t.source[k]);
      check_destination(t);
      goals.hit(opcode == FILL ? "a FILL with these bytes completed" : "a COPY with these bytes completed");
    end
    check_registers();
  endtask
endclass

// CMD-03: reserved bits and unused fields. Each operation runs with 0 in all of them, with 1 and illegal values, and
// with random ones. The results have to be the same
class cmd_dma_unused_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_unused_vseq)
  function new(string name = "cmd_dma_unused_vseq"); super.new(name); endfunction

  virtual task body();
    for (int opcode = NOP; opcode <= CRC; opcode++) begin goals.need($sformatf("operation %0d with 1 in every reserved bit", opcode)); goals.need($sformatf("operation %0d with random reserved bits", opcode)); end
    goals.need("LEN illegal and unused"); goals.need("SRC illegal and unused"); goals.need("DST illegal and unused");
    random_memory();
    host.start(setup);
    repeat (2) for (int opcode = NOP; opcode <= CRC; opcode++) begin
      int          len = $urandom_range(1, 200);
      cmd_dma_item first;
      for (int kind = 0; kind < 4; kind++) begin
        cmd_dma_item t = command($urandom_range(0, cfg.num_sq - 1), 8'(opcode), len, host.place(), host.place());
        if (kind == 0) begin t.reserved = '0; first = t; end
        if (kind == 1) t.reserved = '1;
        if (!t.reads() && opcode != FILL) t.len = kind == 0 ? 0 : kind == 1 ? 0 : 13'($urandom_range(4097, 8191));       // NOP uses the CID alone
        if (!t.reads()) t.src = kind == 0 ? 32'h0 : opcode == NOP ? 32'h1 : 32'h7;
        if (!t.writes()) t.dst = kind == 0 ? 32'h0 : opcode == NOP ? 32'h3 : 32'hffff_ffff;
        if (kind == 0 && opcode != FILL) t.pattern = '0;
        if (kind > 0 && t.reads()) begin t.source = new[first.source.size()]; foreach (t.source[k]) t.source[k] = first.source[k]; end
        if (kind > 0 && opcode == FILL) t.pattern = first.pattern;
        host.submit(t);
        run_all(1);
        expect_equal({"STATUS of ", t.convert2string()}, t.status, OK);
        expect_equal({"the CRC of ", t.convert2string()}, host.entries[host.entries.size()-1][31:0], first.crc);
        check_destination(t);
        if (kind == 1) goals.hit($sformatf("operation %0d with 1 in every reserved bit", opcode));
        if (kind > 1) goals.hit($sformatf("operation %0d with random reserved bits", opcode), t.reserved != 0);
        if (opcode == NOP) begin goals.hit("LEN illegal and unused", t.len == 0); goals.hit("SRC illegal and unused", t.src[0]); goals.hit("DST illegal and unused", t.dst[0]); end
      end
    end
    check_registers();
  endtask
endclass

// CMD-04: the CID belongs to software
class cmd_dma_cid_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_cid_vseq)
  function new(string name = "cmd_dma_cid_vseq"); super.new(name); endfunction

  // Two commands at the same time, in the queues n and m
  task run_pair(int n, int m, bit [15:0] cid_n, bit [15:0] cid_m, string goal = "");
    int          there = host.entries.size();
    cmd_dma_item a = command(n, COPY, 512, host.place(), host.place()), b = command(m, CRC, 40, host.place(), 0);
    a.cid = cid_n; b.cid = cid_m;
    host.submit(a);
    host.ring(n);
    wait_held(1);
    host.submit(b);
    host.ring(m);
    wait_held(2);
    if (goal != "") goals.hit(goal, scoreboard.held[0].cid == scoreboard.held[1].cid);
    host.take(2);
    host.wait_idle();
    expect_equal("the CID of the first entry", host.entries[there][111:96], cid_n);
    expect_equal("the CID of the second entry", host.entries[there+1][111:96], cid_m);
    expect_equal("STATUS of the first command", a.status, OK);
    expect_equal("STATUS of the second command", b.status, OK);
    check_destination(a);
  endtask

  virtual task body();
    bit [15:0] cids[4] = '{16'h0000, 16'hffff, 16'h8000, 16'h0001};
    int        last = cfg.num_sq - 1;
    goals.need("two held commands of one queue with the same CID"); goals.need("two held commands of two queues with the same CID");
    host.start(setup);
    foreach (cids[k]) run_pair(0, last, cids[k], ~cids[k]);
    foreach (cids[k]) run_pair(last, last, cids[k], cids[k], "two held commands of one queue with the same CID");
    foreach (cids[k]) run_pair(0, last, cids[k], cids[k], "two held commands of two queues with the same CID");
    check_registers();
  endtask
endclass

// CMD-06: FILL. A data read would be a stray burst for the scoreboard
class cmd_dma_fill_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_fill_vseq)
  function new(string name = "cmd_dma_fill_vseq"); super.new(name); endfunction

  virtual task body();
    int lengths[12] = '{1, 2, 3, 4, 5, 6, 7, 8, 9, 100, 4095, 4096}, places[3] = '{0, 8, 4088};
    for (int k = 0; k < 8; k++) goals.need($sformatf("LEN mod 8 is %0d", k));
    goals.need("a FILL across a boundary of 4 KiB");
    random_memory();
    host.start(setup);
    foreach (lengths[k]) foreach (places[p]) begin
      cmd_dma_item t = command($urandom_range(0, cfg.num_sq - 1), FILL, lengths[k], 0, host.place(places[p]));
      bit [7:0]    first = 8'($urandom);
      for (int b = 0; b < 8; b++) t.pattern[8*b +: 8] = first + 8'(31 * b);        // eight different bytes
      fill_bytes(t.dst - 8, 8, 8'h5a);
      fill_bytes(t.dst + 32'(t.len), 8, 8'ha5);
      host.submit(t);
      run_all(1);
      expect_equal({"STATUS of ", t.convert2string()}, t.status, OK);
      check_destination(t);
      expect_bytes("before the destination", t.dst - 8, 8, 8'h5a);
      expect_bytes("after the destination", t.dst + 32'(t.len), 8, 8'ha5);
      goals.hit($sformatf("LEN mod 8 is %0d", t.len % 8));
      goals.hit("a FILL across a boundary of 4 KiB", places[p] + lengths[k] > 4096);
    end
    check_registers();
  endtask
endclass

// CMD-08: commands for which two or more checks of section 5.4.3 fail
class cmd_dma_check_order_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_check_order_vseq)
  function new(string name = "cmd_dma_check_order_vseq"); super.new(name); endfunction

  task refused(string goal, bit [7:0] opcode, int len, bit [31:0] src, bit [31:0] dst, bit [7:0] status);
    int          n = $urandom_range(0, cfg.num_sq - 1), there = host.entries.size();
    cmd_dma_item bad = command(n, opcode, len, src, dst), good = command(n, COPY, 24, host.place(), host.place());
    int unsigned errors = scoreboard.stat_bytes;
    host.submit(bad);
    host.submit(good);
    run_all(2);
    expect_equal({"STATUS: ", goal}, host.entries[there][127:120], status);
    expect_equal({"the CRC: ", goal}, host.entries[there][31:0], 0);
    expect_equal("STATUS of the command behind it", host.entries[there+1][127:120], OK);
    expect_equal("the bytes that were counted", scoreboard.stat_bytes - errors, 24);
    check_destination(good);
    goals.hit(goal);
  endtask

  virtual task body();
    string pairs[6] = '{"OPCODE and LEN", "OPCODE and a place that is no multiple of 8", "OPCODE and the end of the memory",
                        "LEN and a place that is no multiple of 8", "LEN and the end of the memory", "a place that is no multiple of 8 and the end of the memory"};
    foreach (pairs[k]) goals.need(pairs[k]);
    host.start(setup);
    refused(pairs[0], 8'h04, 0,    32'h1,         host.place(),  INVALID_OPCODE);
    refused(pairs[1], 8'hff, 24,   32'h1,         32'h3,         INVALID_OPCODE);
    refused(pairs[2], 8'h80, 24,   32'hffff_fff8, 32'hffff_fff8, INVALID_OPCODE);
    refused(pairs[3], COPY,  0,    32'h1,         host.place(),  INVALID_LENGTH);
    refused(pairs[3], CRC,   8191, 32'h4,         32'h0,         INVALID_LENGTH);
    refused(pairs[4], FILL,  4097, 32'h0,         32'hffff_fff8, INVALID_LENGTH);
    refused(pairs[4], COPY,  4097, host.place(),  32'hffff_fff8, INVALID_LENGTH);
    refused(pairs[5], CRC,   24,   32'hffff_fff9, 32'h0,         INVALID_ADDRESS);
    refused(pairs[5], COPY,  24,   host.place(),  32'hffff_fff9, INVALID_ADDRESS);
    refused(pairs[5], COPY,  24,   32'h1,         32'hffff_fff8, INVALID_ADDRESS);
    check_registers();
  endtask
endclass

// CMD-10: the commands are executed one at a time, in the order of their fetches. The scoreboard compares each entry
// with the command that was fetched first, and a data burst of a later command would be a stray one for it
class cmd_dma_order_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_order_vseq)
  function new(string name = "cmd_dma_order_vseq"); super.new(name); endfunction

  virtual task body();
    string kinds[3] = '{"a NOP", "an invalid command", "a COPY"};
    goals.need("a command held behind one whose response was delayed");
    for (int k = 0; k < 2; k++) begin goals.need({kinds[k], " held behind a COPY"}); goals.need({"a COPY held behind ", kinds[k]}); end
    setup.sq_entries[0] = 64; setup.sq_entries[1] = 64;
    host.start(setup);
    for (int round = 0; round < 4; round++) begin
      cmd_dma_item list[$];
      int          there = scoreboard.done.size(), from = scoreboard.order.size();
      random_memory();
      // In the first round each pair of `kinds` follows one another ten times, and each entry is late
      cfg.axi.b_delay_min = round == 0 ? 50 : 0; cfg.axi.b_delay_max = 100;
      for (int k = 0; k < 40; k++) begin
        cmd_dma_item t;
        int          pairs[4] = '{4, 0, 4, 1};
        case (round == 0 ? pairs[k % 4] : $urandom_range(0, 5))
          0:       t = command(k % cfg.num_sq, NOP);
          1:       t = any_ending(k % cfg.num_sq, 8'($urandom_range(INVALID_OPCODE, INVALID_ADDRESS)));
          2:       t = command(k % cfg.num_sq, FILL, $urandom_range(1, 300), 0, host.place(8 * $urandom_range(0, 511)));
          3:       t = command(k % cfg.num_sq, CRC, $urandom_range(1, 300), host.place(8 * $urandom_range(0, 511)), 0);
          default: t = command(k % cfg.num_sq, COPY, $urandom_range(1, 300), host.place(8 * $urandom_range(0, 511)), host.place(8 * $urandom_range(0, 511)));
        endcase
        list.push_back(t);
      end
      run_list(list);
      expect_equal("the entries", scoreboard.done.size() - there, 40);
      for (int k = there; k < scoreboard.done.size(); k++) begin
        cmd_dma_item t = scoreboard.done[k], old;
        if (t.status == OK) check_destination(t);
        expect_equal("the queue of the entry, in the order of the fetches", t.sq, scoreboard.order[from + k - there]);
        if (k == there) continue;
        old = scoreboard.done[k-1];
        if (t.fetch_cycle > t.done_cycle || t.fetch_cycle >= old.done_cycle) continue;        // it was not held behind the other one
        goals.hit("a command held behind one whose response was delayed", old.done_cycle - t.fetch_cycle > 10);
        if (old.opcode == COPY && old.status == OK) begin goals.hit("a NOP held behind a COPY", t.opcode == NOP); goals.hit("an invalid command held behind a COPY", t.status inside {[INVALID_OPCODE:INVALID_ADDRESS]}); end
        if (t.opcode == COPY && t.status == OK) begin goals.hit("a COPY held behind a NOP", old.opcode == NOP); goals.hit("a COPY held behind an invalid command", old.status inside {[INVALID_OPCODE:INVALID_ADDRESS]}); end
      end
    end
    check_registers();
  endtask
endclass

// CMD-11: commands that read or write what a command before them wrote
class cmd_dma_chain_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_chain_vseq)
  function new(string name = "cmd_dma_chain_vseq"); super.new(name); endfunction

  // The range from `at` on holds the pattern, from its byte `first` on
  function void expect_pattern(string what, bit [31:0] at, int count, bit [63:0] pattern, int first = 0);
    for (int k = 0; k < count; k++) if (host.memory.read(at + 32'(k)) != pattern[8 * ((first + k) % 8) +: 8]) begin
      `uvm_error("MEMORY", $sformatf("%s: the byte at %h is %h instead of %h", what, at + 32'(k), host.memory.read(at + 32'(k)), pattern[8 * ((first + k) % 8) +: 8]))
      return;
    end
  endfunction

  // FILL a, COPY a to b, CRC of b. The three commands are in the memory before the first doorbell
  task chain(int len, int queues[3], string goal);
    bit [31:0]   a = host.place(8 * $urandom_range(0, 511)), b = host.place(8 * $urandom_range(0, 511));
    cmd_dma_item t[3];
    int          from = scoreboard.order.size();
    t[0] = command(queues[0], FILL, len, 0, a);
    t[1] = command(queues[1], COPY, len, a, b);
    t[2] = command(queues[2], CRC, len, b, 0);
    foreach (t[k]) host.submit(t[k], k > 0);
    foreach (t[k]) begin
      if (k == 0 || queues[k] != queues[k-1]) host.ring(queues[k]);
      if (k < 2 && queues[k+1] != queues[k]) begin          // the next queue gets its doorbell when this command is fetched
        int unsigned since = cfg.clk_rst.cycle;
        while (scoreboard.order.size() <= from + k) begin
          cfg.clk_rst.wait_cycles(1);
          if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", "no fetch")
        end
      end
    end
    host.take(3);
    host.wait_idle();
    foreach (t[k]) expect_equal($sformatf("STATUS of command %0d of the chain", k), t[k].status, OK);
    expect_pattern("the range of the FILL", a, len, t[0].pattern);
    expect_pattern("the range of the COPY", b, len, t[0].pattern);
    expect_equal("the CRC of the COPY and that of the CRC", t[1].crc, t[2].crc);
    goals.hit(goal, t[1].fetch_cycle < t[0].done_cycle);
  endtask

  virtual task body();
    int lengths[3] = '{8, 100, 4096}, last = cfg.num_sq - 1;
    int one[3] = '{0, 0, 0}, two[3];
    two = '{0, last, 0};
    goals.need("a read of what the command before it wrote, in one queue"); goals.need("a read of what the command before it wrote, from another queue");
    goals.need("a range written by three commands"); goals.need("ranges that overlap in part");
    host.start(setup);
    foreach (lengths[k]) begin
      random_memory();
      cfg.axi.b_delay_min = 20; cfg.axi.b_delay_max = 50;
      chain(lengths[k], one, "a read of what the command before it wrote, in one queue");
      chain(lengths[k], two, "a read of what the command before it wrote, from another queue");
      begin
        // One range, three writers in two queues. The data of the one that was fetched last stays
        bit [31:0]   at = host.place(8 * $urandom_range(0, 511));
        cmd_dma_item winner;
        for (int w = 0; w < 3; w++) submit(w == 1 ? last : 0, FILL, lengths[k], 0, at);
        run_all(3);
        winner = scoreboard.done[scoreboard.done.size()-1];
        expect_pattern("the range of three commands", at, lengths[k], winner.pattern);
        goals.hit("a range written by three commands");
      end
      if (lengths[k] >= 100) begin
        // The second FILL begins in the middle of the first
        bit [31:0]   at = host.place(8 * $urandom_range(0, 200));
        int          half = lengths[k] / 16 * 8;
        cmd_dma_item f = command(0, FILL, lengths[k], 0, at), s = command(0, FILL, lengths[k], 0, at + 32'(half));
        host.submit(f);
        host.submit(s);
        run_all(2);
        expect_pattern("the first half", at, half, f.pattern);
        expect_pattern("the second range", at + 32'(half), lengths[k], s.pattern);
        goals.hit("ranges that overlap in part");
      end
    end
    check_registers();
  endtask
endclass

// DATA-05: a COPY whose source and destination overlap. Its data and its CRC are free, and nothing else is
class cmd_dma_overlap_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_overlap_vseq)
  function new(string name = "cmd_dma_overlap_vseq"); super.new(name); endfunction

  task one_case(string goal, int len, int distance);
    bit [31:0]    src = host.place(64), dst = src + 32'(distance), from = (distance < 0 ? dst : src) - 16;
    int           size = 32 + len + (distance < 0 ? -distance : distance), there = scoreboard.done.size();
    byte unsigned before_it[];
    cmd_dma_item  t = command(0, COPY, len, src, dst);
    fill_bytes(from, size, 8'h5a);
    host.submit(t);
    submit(0, NOP);
    before_it = new[size];
    foreach (before_it[k]) before_it[k] = host.memory.read(from + 32'(k));
    run_all(2);
    expect_equal({"STATUS, ", goal}, t.status, OK);
    expect_equal("the commands that completed", scoreboard.done.size() - there, 2);
    ops.check(regs.INT_STATUS, 4'b0001);
    ops.check(regs.ERR_INFO, 0);
    foreach (before_it[k]) begin
      bit [31:0] at = from + 32'(k);
      if (at >= dst && at < dst + 32'(len)) continue;
      if (host.memory.read(at) != before_it[k]) begin `uvm_error("MEMORY", $sformatf("%s: the byte at %h outside the destination changed", goal, at)) break; end
    end
    expect_equal("the scoreboard calls it an overlap", t.overlap, distance < len && distance > -len);
    if (!t.overlap) check_destination(t);
    goals.hit(goal);
  endtask

  virtual task body();
    int lengths[3] = '{64, 256, 4096};
    goals.need("DST at SRC"); goals.need("DST 8 bytes after SRC"); goals.need("DST 8 bytes before SRC"); goals.need("DST at the last 8 bytes of the source"); goals.need("DST at the end of the source, no overlap");
    host.start(setup);
    foreach (lengths[k]) begin
      random_memory();
      one_case("DST at SRC", lengths[k], 0);
      one_case("DST 8 bytes after SRC", lengths[k], 8);
      one_case("DST 8 bytes before SRC", lengths[k], -8);
      one_case("DST at the last 8 bytes of the source", lengths[k], lengths[k] - 8);
      one_case("DST at the end of the source, no overlap", lengths[k], lengths[k]);
    end
    check_registers();
  endtask
endclass

// CRC-02: the CRC of random data, of 0x00 and of 0xFF. The model here works bit by bit with the parameters of
// section 5.6, and shares nothing with the tables of the C++ model
class cmd_dma_crc_rand_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_crc_rand_vseq)
  function new(string name = "cmd_dma_crc_rand_vseq"); super.new(name); endfunction

  // The least significant bit of each byte goes first, so the polynomial is mirrored: 0x1EDC6F41 becomes 0x82F63B78
  function bit [31:0] bit_by_bit(cmd_dma_item t);
    bit [31:0] value = '1;
    foreach (t.source[k]) begin
      bit [7:0] data = t.source[k];
      for (int b = 0; b < 8; b++) value = {1'b0, value[31:1]} ^ (value[0] ^ data[b] ? 32'h82f6_3b78 : 32'h0);
    end
    return ~value;
  endfunction

  virtual task body();
    string kinds[3] = '{"random bytes", "0x00", "0xFF"};
    int    there = scoreboard.done.size();
    cmd_dma_item list[$];
    foreach (kinds[d]) for (int k = 0; k < 8; k++) goals.need($sformatf("%s, LEN mod 8 is %0d", kinds[d], k));
    goals.need("a command behind one with another CRC");
    foreach (kinds[d]) for (int k = 1; k <= 18; k++) for (int opcode = COPY; opcode <= CRC; opcode += CRC - COPY) begin
      cmd_dma_item t = command($urandom_range(0, cfg.num_sq - 1), 8'(opcode), k <= 16 ? k : 4078 + k, host.place(8 * $urandom_range(0, 511)), host.place(8 * $urandom_range(0, 511)));
      t.source = new[int'(t.len)];
      foreach (t.source[b]) t.source[b] = d == 0 ? 8'($urandom) : d == 1 ? 8'h00 : 8'hff;
      list.push_back(t);
    end
    mix(list);
    random_memory();
    cfg.axi.interleave = 1'b1; cfg.axi.reorder = 1'b1; cfg.axi.r_gap_max = 8; cfg.axi.r_delay_max = 40;
    host.start(setup);
    run_list(list);
    for (int n = there; n < scoreboard.done.size(); n++) begin
      cmd_dma_item t = scoreboard.done[n];
      int          d = t.source[0] == 8'h00 && t.source[t.source.size()-1] == 8'h00 ? 1 : t.source[0] == 8'hff && t.source[t.source.size()-1] == 8'hff ? 2 : 0;
      expect_equal({"STATUS of ", t.convert2string()}, t.status, OK);
      expect_equal({"the CRC in the entry of ", t.convert2string()}, host.entries[n - there][31:0], bit_by_bit(t));
      check_destination(t);
      goals.hit($sformatf("%s, LEN mod 8 is %0d", kinds[d], t.len % 8));
      if (n > there) goals.hit("a command behind one with another CRC", t.crc != scoreboard.done[n-1].crc);
    end
    check_registers();
  endtask
endclass
