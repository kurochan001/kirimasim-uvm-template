// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences with errors on the bus. The answers with an error come from the settings of the memory agent.

// ERR-01 and ERR-02: an error in each place of the data of a command, with a correct command behind it
virtual class cmd_dma_data_error_vseq extends cmd_dma_base_vseq;
  function new(string name = "cmd_dma_data_error_vseq"); super.new(name); endfunction

  // Answers that are slow enough for other bursts to be outstanding at the error
  function void slow_memory();
    random_memory();
    cfg.axi.r_delay_min = 5; cfg.axi.r_delay_max = 30; cfg.axi.b_delay_min = 10; cfg.axi.b_delay_max = 40;
  endfunction

  // Runs the command that gets the error, and a COPY behind it in the same queue
  task run_pair(cmd_dma_item bad, bit [7:0] status);
    cmd_dma_item good = command(0, COPY, 64, host.place(), host.place());
    if (bad.writes()) begin
      fill_bytes(bad.dst - 16, 16, 8'h5a);
      fill_bytes(bad.dst + 32'(bad.len), 16, 8'ha5);
    end
    host.submit(bad);
    host.submit(good);
    run_all(2);
    expect_equal({"STATUS of ", bad.convert2string()}, bad.status, status);
    expect_equal({"STATUS of ", good.convert2string()}, good.status, OK);
    check_destination(good);
    if (bad.writes()) begin
      expect_bytes("before the destination", bad.dst - 16, 16, 8'h5a);
      expect_bytes("after the destination", bad.dst + 32'(bad.len), 16, 8'ha5);
    end
    ops.check(regs.INT_STATUS, 4'b0011);
    check_registers();
    ops.write(regs.INT_STATUS, 4'hf);
    ops.write(regs.ERR_INFO, 32'h3);
  endtask
endclass

class cmd_dma_read_error_vseq extends cmd_dma_data_error_vseq;
  `uvm_object_utils(cmd_dma_read_error_vseq)
  function new(string name = "cmd_dma_read_error_vseq"); super.new(name); endfunction

  virtual task body();
    int bursts[3] = '{0, 4, 31}, beats[3] = '{0, 8, 15};
    for (int opcode = COPY; opcode <= CRC; opcode += CRC - COPY) foreach (bursts[b]) foreach (beats[k])
      goals.need($sformatf("operation %0d, burst %0d, beat %0d", opcode, bursts[b], beats[k]));
    goals.need("another read burst was outstanding"); goals.need("a write burst was outstanding");
    host.start(setup);
    for (int opcode = COPY; opcode <= CRC; opcode += CRC - COPY) foreach (bursts[b]) foreach (beats[k]) begin
      cmd_dma_item bad = command(0, 8'(opcode), 4096, host.place(), host.place(64));
      bit [31:0] at = bad.src + 32'(128 * bursts[b] + 8 * beats[k]);
      slow_memory();
      only_bad();
      cfg.axi.answer(at, at + 7, an_error(), 1'b1, 1'b0);
      run_pair(bad, READ_ERROR);
      goals.hit($sformatf("operation %0d, burst %0d, beat %0d", opcode, bursts[b], beats[k]));
      goals.hit("another read burst was outstanding", bad.open_reads > 0);
      goals.hit("a write burst was outstanding", bad.open_writes > 0);
    end
  endtask
endclass

class cmd_dma_write_error_vseq extends cmd_dma_data_error_vseq;
  `uvm_object_utils(cmd_dma_write_error_vseq)
  function new(string name = "cmd_dma_write_error_vseq"); super.new(name); endfunction

  virtual task body();
    int bursts[4] = '{0, 4, 31, 0};         // the last one is the only burst of a command with LEN 8
    for (int opcode = COPY; opcode <= FILL; opcode++) foreach (bursts[b]) goals.need($sformatf("operation %0d, case %0d", opcode, b));
    goals.need("another write burst was outstanding");
    host.start(setup);
    for (int opcode = COPY; opcode <= FILL; opcode++) foreach (bursts[b]) begin
      cmd_dma_item bad = command(0, 8'(opcode), b == 3 ? 8 : 4096, host.place(), host.place());
      bit [31:0] at = bad.dst + 32'(128 * bursts[b]);
      slow_memory();
      only_bad();
      cfg.axi.answer(at, at + 127, an_error(), 1'b0, 1'b1);
      run_pair(bad, WRITE_ERROR);
      goals.hit($sformatf("operation %0d, case %0d", opcode, b));
      goals.hit("another write burst was outstanding", bad.open_writes > 0);
    end
  endtask
endclass

// ERR-06: an error of a fetch stops its queue, and the others go on
class cmd_dma_fetch_error_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_fetch_error_vseq)
  function new(string name = "cmd_dma_fetch_error_vseq"); super.new(name); endfunction

  virtual task body();
    int q = cfg.num_sq - 1;        // the queue with the error
    bit others = q > 0;            // a design with one queue has no other one that could go on
    for (int beat = 1; beat <= 4; beat++) goals.need($sformatf("an error on beat %0d", beat));
    if (others) begin goals.need("commands of another queue before the error"); goals.need("and after it"); end
    goals.need("a doorbell of the stopped queue");
    host.start(setup);
    for (int beat = 0; beat < 4; beat++) begin
      cmd_dma_item target = command(q, FILL, 16, 0, host.place());
      bit [31:0] at = next_fetch(q) + 32'(8 * beat);
      int head = scoreboard.sq_head[q], there = scoreboard.done.size();
      int unsigned fetches;
      random_memory();
      only_bad();
      cfg.axi.answer(at, at + 7, an_error(), 1'b1, 1'b0);
      fill_bytes(target.dst, 16, 8'ha5);
      if (others) begin submit(0, COPY, 2048, host.place(), host.place()); repeat (2) submit(0, NOP); end
      host.submit(target);
      submit(q, NOP);
      if (others) host.ring(0);
      host.ring(q);
      wait_bits(4'b0100);
      if (others) begin
        goals.hit("commands of another queue before the error", scoreboard.held.size() > 0 || scoreboard.done.size() > there);
        host.take(3);
      end
      host.wait_idle();
      ops.check(regs.SQ_STATUS[q], 1);
      ops.check(regs.SQ_HEAD[q], head);
      ops.check(regs.INT_STATUS, {3'b010, others});
      expect_bytes("the destination of the command that was not fetched", target.dst, 16, 8'ha5);
      check_registers();
      fetches = scoreboard.fetches;
      submit(q, NOP);
      host.ring(q);
      cfg.clk_rst.wait_cycles(60);
      expect_equal("the fetches after a doorbell of the stopped queue", scoreboard.fetches, fetches);
      goals.hit("a doorbell of the stopped queue");
      if (others) begin
        submit(0, NOP);
        host.ring(0);
        host.take(1);
        goals.hit("and after it");
      end
      // The queue goes on with the same command (section 6.3)
      only_bad();
      ops.write(regs.SQ_CTRL[q], 0);
      ops.write(regs.SQ_CTRL[q], 1);
      host.take(3);
      host.wait_idle();
      check_destination(target);
      check_registers();
      ops.write(regs.INT_STATUS, 4'hf);
      ops.write(regs.ERR_INFO, 32'h3);
      goals.hit($sformatf("an error on beat %0d", beat + 1));
    end
  endtask
endclass

// ERR-10: an error of a completion write halts the engine
class cmd_dma_entry_error_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_entry_error_vseq)
  function new(string name = "cmd_dma_entry_error_vseq"); super.new(name); endfunction

  virtual task body();
    int last = cfg.num_sq - 1, made[3] = '{5, 3, 9}, indexes[3] = '{0, 3, 4};     // completions before the error, for each index. One is pending then
    cfg.drops_allowed = 1'b1;
    foreach (indexes[k]) for (int status = OK; status <= INVALID_OPCODE; status++) goals.need($sformatf("index %0d, STATUS %0d", indexes[k], status));
    goals.need("commands were left"); goals.need("HALTED with CTRL.ENABLE 1"); goals.need("HALTED with CTRL.ENABLE 0");
    setup.cq_entries = 5; setup.count = 2;
    foreach (indexes[k]) for (int status = OK; status <= INVALID_OPCODE; status++) begin
      int unsigned completions, bytes, fetches;
      random_memory();
      only_bad();
      if (host.setup == null) host.start(setup); else restart();
      repeat (made[k]) begin submit(0, FILL, 8, 0, host.place()); run_all(1); end
      expect_equal("the pending completions before the error", scoreboard.pending, 1);
      ops.write(regs.INT_STATUS, 4'hf);
      ops.write(regs.ERR_INFO, 32'h3);
      ops.read(regs.STAT_CPL, completions);
      ops.read(regs.STAT_BYTES, bytes);
      cfg.axi.answer(next_entry(), next_entry() + 15, an_error(), 1'b0, 1'b1);
      host.submit(any_ending(0, 8'(status)));
      repeat (3) submit(0, NOP);
      host.ring(0);
      wait_held(1);
      repeat (2) submit(last, NOP);
      host.ring(last);
      wait_bits(4'b1000);
      host.wait_idle();
      ops.check(regs.STATUS, 32'h4);
      goals.hit("HALTED with CTRL.ENABLE 1");
      ops.check(regs.INT_STATUS, 4'b1000);
      ops.check(regs.CQ_TAIL, indexes[k]);
      ops.check(regs.STAT_CPL, completions);
      ops.check(regs.STAT_BYTES, bytes);
      check_registers();
      goals.hit("commands were left", scoreboard.rung(0) + scoreboard.rung(last) > 0);
      fetches = scoreboard.fetches;
      submit(0, NOP);
      host.ring(0);
      ops.write(regs.SQ_CTRL[0], 0);
      ops.write(regs.SQ_CTRL[0], 1);
      cfg.clk_rst.wait_cycles(100);
      expect_equal("the fetches of a halted engine", scoreboard.fetches, fetches);
      ops.write(regs.CTRL, 0);
      ops.check(regs.STATUS, 32'h4);
      goals.hit("HALTED with CTRL.ENABLE 0");
      goals.hit($sformatf("index %0d, STATUS %0d", indexes[k], status));
    end
    // It works again after an enable
    only_bad();
    restart();
    submit(0, COPY, 64, host.place(), host.place());
    run_all(1);
    check_registers();
  endtask
endclass

// LOG-01: the first error in the log. The test says itself what has to be there
class cmd_dma_log_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_log_vseq)
  function new(string name = "cmd_dma_log_vseq"); super.new(name); endfunction

  task judge(string what, int place, int n, bit [1:0] resp, bit [31:0] at);
    ops.check(regs.ERR_INFO, {18'h0, 2'(n), 2'b00, resp, 2'b00, 2'(place), 2'b00, 1'b0, 1'b1});
    ops.check(regs.ERR_ADDR, at);
    check_registers();
    ops.write(regs.ERR_INFO, 32'h1);
    ops.write(regs.INT_STATUS, 4'hf);
    goals.hit($sformatf("PLACE %0d", place)); goals.hit($sformatf("RESP %0d", resp)); goals.hit($sformatf("queue %0d", n));
  endtask

  // An error of the third burst of a command with 4 bursts
  task data_error(int place, int n, bit [1:0] resp);
    cmd_dma_item t = command(n, COPY, 512, host.place(), host.place());
    bit [31:0] at = (place == 1 ? t.src : t.dst) + 256;
    only_bad();
    cfg.axi.answer(at, at + 127, resp, place == 1, place == 2);
    host.submit(t);
    run_all(1);
    judge("data", place, n, resp, at);
    goals.hit("a burst that is not the first");
  endtask

  virtual task body();
    cfg.drops_allowed = 1'b1;
    for (int place = 0; place < 4; place++) goals.need($sformatf("PLACE %0d", place));
    goals.need("RESP 2"); goals.need("RESP 3"); goals.need("a burst that is not the first"); goals.need("SLVERR before DECERR"); goals.need("DECERR before SLVERR");
    for (int n = 0; n < cfg.num_sq; n++) goals.need($sformatf("queue %0d", n));
    random_memory();
    cfg.axi.reorder = 1'b0;
    host.start(setup);
    for (int n = 0; n < cfg.num_sq; n++) for (int kind = 0; kind < 2; kind++) begin
      bit [1:0] resp = kind == 0 ? SLVERR : DECERR;
      bit [31:0] at;
      data_error(1, n, resp);
      data_error(2, n, resp);
      // Two different errors in one burst
      begin
        cmd_dma_item t = command(n, CRC, 256, host.place(), 0);
        at = t.src + 128;
        only_bad();
        cfg.axi.answer(at + 24, at + 31, resp, 1'b1, 1'b0);
        cfg.axi.answer(at + 56, at + 63, resp == SLVERR ? DECERR : SLVERR, 1'b1, 1'b0);
        host.submit(t);
        run_all(1);
        judge("two errors", 1, n, resp, at);
        goals.hit(resp == SLVERR ? "SLVERR before DECERR" : "DECERR before SLVERR");
      end
      // A fetch
      only_bad();
      at = next_fetch(n);
      cfg.axi.answer(at, at + 31, resp, 1'b1, 1'b0);
      submit(n, NOP);
      host.ring(n);
      wait_bits(4'b0100);
      host.wait_idle();
      judge("fetch", 0, n, resp, at);
      only_bad();
      ops.write(regs.SQ_CTRL[n], 0);
      ops.write(regs.SQ_CTRL[n], 1);
      host.take(1);
      host.wait_idle();
      // A completion write
      at = next_entry();
      cfg.axi.answer(at, at + 15, resp, 1'b0, 1'b1);
      submit(n, NOP);
      host.ring(n);
      wait_bits(4'b1000);
      host.wait_idle();
      judge("entry", 3, n, resp, at);
      only_bad();
      restart();
    end
  endtask
endclass

// ERR-08: a stopped queue goes on only after SQ_CTRL.ENABLE went to 0 and back to 1, and then with the same entry
class cmd_dma_err_recover_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_err_recover_vseq)
  function new(string name = "cmd_dma_err_recover_vseq"); super.new(name); endfunction

  virtual task body();
    int places[3] = '{0, 2, 4}, q = cfg.num_sq - 1;
    foreach (places[k]) goals.need($sformatf("an error at entry %0d", places[k]));
    goals.need("two errors in a row on the same entry");
    setup.sq_entries[q] = 5;
    foreach (places[k]) begin
      bit [31:0]   at;
      int          there;
      cmd_dma_item list[$];
      random_memory();
      only_bad();
      if (host.setup == null) host.start(setup); else restart();
      repeat (places[k]) begin submit(q, NOP); run_all(1); end
      at = next_fetch(q);
      there = scoreboard.done.size();
      expect_equal("the entry of the error", (at - setup.sq_base[q]) / 32, places[k]);
      cfg.axi.answer(at, at + 31, an_error(), 1'b1, 1'b0);
      repeat (3) begin cmd_dma_item t = command(q, COPY, $urandom_range(1, 200), host.place(), host.place()); host.submit(t); list.push_back(t); end
      host.ring(q);
      for (int round = 0; round < 2; round++) begin
        int unsigned fetches;
        bit [31:0]   head;
        wait_bits(4'b0100);
        host.wait_idle();
        ops.write(regs.INT_STATUS, 4'hf);
        fetches = scoreboard.fetches;
        ops.write(regs.SQ_CTRL[q], 1);               // no change from 0 to 1
        cfg.clk_rst.wait_cycles(60);
        ops.check(regs.SQ_STATUS[q], 1);
        expect_equal("the fetches after a write of 1 over 1", scoreboard.fetches, fetches);
        ops.check(regs.SQ_HEAD[q], places[k]);
        ops.write(regs.SQ_CTRL[q], 0);
        ops.check(regs.SQ_STATUS[q], 1);
        if (round == 1) only_bad();                  // the third fetch succeeds
        ops.write(regs.SQ_CTRL[q], 1);
        ops.read(regs.SQ_HEAD[q], head);
        // The next fetch begins at once, so SQ_HEAD may have moved in the second round
        if (round == 0) expect_equal("SQ_HEAD after the enable", head, places[k]);
        if (round == 0) goals.hit("two errors in a row on the same entry");
      end
      host.take(3);
      host.wait_idle();
      ops.check(regs.SQ_STATUS[q], 0);
      expect_equal("the commands that completed", scoreboard.done.size() - there, 3);
      foreach (list[c]) begin
        expect_equal("the order of the commands", scoreboard.done[there + c] == list[c], 1);
        expect_equal("STATUS", list[c].status, OK);
        check_destination(list[c]);
      end
      goals.hit($sformatf("an error at entry %0d", places[k]));
      check_registers();
    end
  endtask
endclass

// ERR-13: the recovery from a halt, as section 6.1 describes it, with other places and sizes for the queues
class cmd_dma_err_restart_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_err_restart_vseq)
  function new(string name = "cmd_dma_err_restart_vseq"); super.new(name); endfunction

  virtual task body();
    cfg.drops_allowed = 1'b1;
    goals.need("the halt came at an index other than 0"); goals.need("the halt came in a round with PHASE 0");
    setup.cq_entries = 4;
    host.start(setup);
    for (int round = 0; round < 3; round++) begin
      int made = 5 + round, there;                   // the entry with the error is number 1, 2 and 3 of the second round
      random_memory();
      only_bad();
      repeat (made) begin submit(0, NOP); run_all(1); end
      goals.hit("the halt came at an index other than 0", scoreboard.cq_tail != 0);
      goals.hit("the halt came in a round with PHASE 0", !scoreboard.phase);
      cfg.axi.answer(next_entry(), next_entry() + 15, an_error(), 1'b0, 1'b1);
      repeat (2) submit(0, NOP);
      host.ring(0);
      wait_bits(4'b1000);
      ops.check(regs.STATUS, 32'h4, 32'h4);
      ops.write(regs.CTRL, 0);
      host.wait_idle();
      ops.check(regs.STATUS, 32'h4);
      only_bad();
      // Other bases and other sizes
      setup = cmd_dma_setup::type_id::create("setup");
      setup.cq_entries = $urandom_range(2, 9);
      foreach (setup.sq_entries[n]) setup.sq_entries[n] = $urandom_range(3, 20);
      ops.write(regs.CQ_BASE, setup.cq_base);
      ops.write(regs.CQ_SIZE, setup.cq_entries);
      for (int n = 0; n < cfg.num_sq; n++) begin ops.write(regs.SQ_BASE[n], setup.sq_base[n]); ops.write(regs.SQ_SIZE[n], setup.sq_entries[n]); end
      ops.check(regs.STATUS, 32'h4);                 // until the enable takes effect
      host.enable(setup);
      ops.check(regs.STATUS, 0);
      ops.write(regs.INT_STATUS, 4'hf);
      there = scoreboard.done.size();
      begin
        cmd_dma_item list[$];
        for (int k = 0; k < 10; k++) list.push_back(command(k % cfg.num_sq, COPY, $urandom_range(1, 100), host.place(), host.place()));
        run_list(list);
      end
      expect_equal("the commands after the recovery", scoreboard.done.size() - there, 10);
      expect_equal("the index of the first entry", scoreboard.done[there].cq_index, 0);
      expect_equal("its phase bit", scoreboard.done[there].phase, 1);
      for (int k = there; k < scoreboard.done.size(); k++) begin expect_equal("STATUS", scoreboard.done[k].status, OK); check_destination(scoreboard.done[k]); end
      check_registers();
      setup.cq_entries = 4;
      restart();
    end
  endtask
endclass
