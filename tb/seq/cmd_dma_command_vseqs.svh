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
    expect_status(OK, "NOP ignores LEN 4097 with bad addresses", NOP, 4097, src + 4, dst + 1);
    expect_status(OK, "NOP ignores LEN 8191 with bad addresses", NOP, 8191, 32'hffff_ffff, dst + 7);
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
