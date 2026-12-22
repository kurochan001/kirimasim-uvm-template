// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences about the arbiter. Every command writes 1024 bytes, so that the engine holds two commands most of
// the time. A queue that gets its doorbell then is eligible well before the next choice.

virtual class cmd_dma_arb_vseq extends cmd_dma_base_vseq;
  int left[4];           // commands behind the doorbells, not fetched
  int last, turn;        // the queue chosen last, and what is left of its turn
  int skipped;           // the queues without a command that the last search passed

  function new(string name = "cmd_dma_arb_vseq"); super.new(name); endfunction

  // The rule of section 5.3, as a small model of its own
  function int choose();
    if (setup.weighted && turn > 0 && left[last] > 0) begin
      turn--;
      return last;
    end
    skipped = 0;
    for (int k = 1; k <= cfg.num_sq; k++) begin
      int n = (last + k) % cfg.num_sq;
      if (left[n] > 0) begin
        turn = int'(setup.weight[n]) - 1;
        return n;
      end
      skipped++;
    end
    return -1;
  endfunction

  virtual function void note(int previous, int chosen, int turn_before);
  endfunction

  // The sequences name four queues. In a design with fewer of them its last queue takes the part of queue 3, and the
  // others that are missing have no commands
  function int part(int n);
    return n == cfg.num_sq - 1 ? 3 : n;
  endfunction

  function void weights(int w0, int w1, int w2, int w3);
    int values[4] = '{w0, w1, w2, w3};
    foreach (setup.weight[n]) setup.weight[n] = 4'(values[part(n)]);
  endfunction

  task fill(int n, int count);
    repeat (count) submit(n, FILL, 1024, 0, host.place());
    if (count > 0) host.ring(n);
    left[n] += count;
  endtask

  // Runs commands of the queues and compares the order of the fetches. Two commands of one queue come first
  // and keep the engine busy while the others get their doorbells. After the fetch number `refill_at` a
  // queue gets more.
  task run_order(int counts[4], int first, int refill_at = -1, int refill = 0, int refill_count = 0);
    int start = scoreboard.order.size(), there = scoreboard.done.size(), total = 2;
    for (int n = 0; n < cfg.num_sq; n++) total += counts[part(n)];
    if (refill_at > total - 2) refill_at = total - 2;
    total += refill_count;
    if (first >= cfg.num_sq) first = cfg.num_sq - 1;
    if (refill >= cfg.num_sq) refill = cfg.num_sq - 1;
    fill(first, 2);
    for (int k = 0; k < total; k++) begin
      int previous = last, turn_before = turn, wanted = choose();
      int unsigned since = cfg.clk_rst.cycle;
      while (scoreboard.order.size() <= start + k) begin
        cfg.clk_rst.wait_cycles(1);
        if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", "no further fetch")
      end
      if (scoreboard.order[start + k] != wanted) `uvm_error("ARB_ORDER", $sformatf("fetch %0d is from SQ %0d instead of %0d", k, scoreboard.order[start + k], wanted))
      left[scoreboard.order[start + k]]--;
      last = scoreboard.order[start + k];
      note(previous, wanted, turn_before);
      if (k == 1) begin
        wait_held(2);
        for (int n = 0; n < cfg.num_sq; n++) fill(n, counts[part(n)]);
      end
      if (k == refill_at) begin
        wait_held(2);
        fill(refill, refill_count);
      end
    end
    wait_done(there + total);
    host.take(total);
    host.wait_idle();
  endtask

  task begin_with(bit weighted);
    setup.weighted = weighted;
    foreach (setup.sq_entries[n]) setup.sq_entries[n] = 128;
    setup.cq_entries = 256;
    if (host.setup == null) host.start(setup); else restart();
    last = cfg.num_sq - 1; turn = 0;
    foreach (left[n]) left[n] = 0;
  endtask
endclass

// ARB-01: round robin
class cmd_dma_arb_rr_vseq extends cmd_dma_arb_vseq;
  `uvm_object_utils(cmd_dma_arb_rr_vseq)
  function new(string name = "cmd_dma_arb_rr_vseq"); super.new(name); endfunction

  virtual function void note(int previous, int chosen, int turn_before);
    goals.hit("from the last queue to queue 0", previous == cfg.num_sq - 1 && chosen == 0);
    if (skipped > 0) goals.hit($sformatf("past %0d queues that were not eligible", skipped));
    goals.hit("back to the same queue", previous == chosen);
  endfunction

  virtual task body();
    goals.need("from the last queue to queue 0"); goals.need("back to the same queue");
    for (int k = 1; k < cfg.num_sq; k++) goals.need($sformatf("past %0d queues that were not eligible", k));
    weights(3, 1, 4, 2);
    begin_with(1'b0);
    run_order('{10, 10, 10, 10}, 0);
    run_order('{6, 0, 6, 0}, 0);
    run_order('{0, 0, 0, 5}, 3);
    run_order('{8, 0, 8, 8}, 0, 8, 1, 6);          // queue 1 comes back while the others are filled
    run_order('{4, 0, 0, 4}, 3);
    check_registers();
  endtask
endclass

// ARB-02: weighted round robin
class cmd_dma_arb_wrr_vseq extends cmd_dma_arb_vseq;
  `uvm_object_utils(cmd_dma_arb_wrr_vseq)
  function new(string name = "cmd_dma_arb_wrr_vseq"); super.new(name); endfunction

  virtual function void note(int previous, int chosen, int turn_before);
    goals.hit("two turns of one queue in a row", turn_before == 0 && previous == chosen);
    if (cfg.num_sq == 1) return;
    if (turn_before == 0 && left[previous] > 0 && previous != chosen) begin
      goals.hit("a turn ended by the weight");
      goals.hit("the weight 1 used to the end", setup.weight[previous] == 1);
      goals.hit("the weight 15 used to the end", setup.weight[previous] == 15);
    end
    goals.hit("a turn ended early", turn_before > 0 && previous != chosen);
  endfunction

  virtual task body();
    if (cfg.num_sq > 1) begin                        // a turn that ends needs another queue
      goals.need("a turn ended by the weight"); goals.need("a turn ended early"); goals.need("the weight 1 used to the end"); goals.need("the weight 15 used to the end");
    end
    goals.need("two turns of one queue in a row");
    weights(1, 2, 5, 15);
    begin_with(1'b1);
    run_order('{6, 10, 22, 62}, 0);
    run_order('{6, 10, 2, 40}, 0, 10, 2, 11);        // queue 2 gets more during the turn of queue 3
    weights(1, 1, 1, 1);
    begin_with(1'b1);
    run_order('{5, 5, 5, 5}, 0);
    weights(15, 15, 15, 15);
    begin_with(1'b1);
    run_order('{20, 20, 20, 20}, 0);
    check_registers();
  endtask
endclass

// ARB-03: a turn that ends early, and one that goes on after a pause without an eligible queue. The test names the
// queue of each fetch itself. Queue 1 has the weight 2, and queue 0 has 8
class cmd_dma_arb_turns_vseq extends cmd_dma_arb_vseq;
  `uvm_object_utils(cmd_dma_arb_turns_vseq)
  function new(string name = "cmd_dma_arb_turns_vseq"); super.new(name); endfunction

  int start;                       // the fetches before this run

  task wait_fetch(int count);      // so many fetches of this run have started
    int unsigned since = cfg.clk_rst.cycle;
    while (scoreboard.order.size() < start + count) begin
      cfg.clk_rst.wait_cycles(1);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", $sformatf("fetch %0d does not come", count))
    end
  endtask

  function void expect_order(string what, int wanted[$]);
    expect_equal({"the fetches, ", what}, scoreboard.order.size() - start, wanted.size());
    foreach (wanted[k]) if (start + k < scoreboard.order.size() && scoreboard.order[start + k] != wanted[k]) begin
      `uvm_error("ARB_ORDER", $sformatf("%s: fetch %0d is from SQ %0d instead of %0d", what, k, scoreboard.order[start + k], wanted[k]))
      return;
    end
  endfunction

  // The first two commands are of queue 1 and use up its turn. Then queue 0 starts its turn of 8
  task begin_run(int count_0, int count_1);
    begin_with(1'b1);
    ops.write(regs.INT_STATUS, 4'hf);
    ops.write(regs.ERR_INFO, 32'h3);
    start = scoreboard.order.size();
    fill(1, 2);
    wait_held(2);
    fill(0, count_0);
    if (count_1 > 0) fill(1, count_1);
  endtask

  function void add(ref int list[$], input int n, input int count);
    repeat (count) list.push_back(n);
  endfunction

  virtual task body();
    goals.need("a turn that ended because its queue was turned off"); goals.need("a turn that ended because its queue stopped"); goals.need("a turn that went on after a pause");
    weights(8, 2, 2, 2);                              // queue 1 is the last one in a design with two, so it has 2 in either place
    for (int stops = 0; stops < 2; stops++) begin
      int wanted[$];
      int there = scoreboard.done.size();
      begin_run(20, 6);
      if (stops != 0) begin
        bit [31:0] at = setup.sq_base[0] + 32 * 3;               // the fourth command of queue 0
        cfg.axi.answer(at, at + 31, SLVERR, 1'b1, 1'b0);
        wait_fetch(2 + 4);
        wait_bits(4'b0100);
      end else begin
        wait_fetch(2 + 3);
        ops.write(regs.SQ_CTRL[0], 0);
      end
      // During the turn of queue 1 queue 0 comes back, and its next turn has 8 fetches again
      wait_fetch(2 + 3 + stops + 1);
      cfg.axi.ranges.delete();
      if (stops != 0) ops.write(regs.SQ_CTRL[0], 0);
      ops.write(regs.SQ_CTRL[0], 1);
      goals.hit(stops != 0 ? "a turn that ended because its queue stopped" : "a turn that ended because its queue was turned off", scoreboard.order.size() == start + 2 + 3 + stops + 1);
      wait_done(there + 28);
      host.take(28);
      host.wait_idle();
      add(wanted, 1, 2); add(wanted, 0, 3 + stops); add(wanted, 1, 2); add(wanted, 0, 8); add(wanted, 1, 2); add(wanted, 0, 8); add(wanted, 1, 2); add(wanted, 0, 1);
      expect_order(stops != 0 ? "queue 0 stopped" : "queue 0 off", wanted);
      check_registers();
    end
    // Queue 0 has 3 commands, and no other queue has one. While two of them are held nothing can be fetched, so both
    // queues are eligible at the next choice
    begin
      int wanted[$];
      int there = scoreboard.done.size();
      cfg.axi.b_delay_min = 40; cfg.axi.b_delay_max = 50;
      begin_run(3, 0);
      wait_fetch(2 + 3);
      wait_held(2);
      cfg.clk_rst.wait_cycles(50);
      goals.hit("a turn that went on after a pause", scoreboard.rung(0) == 0 && scoreboard.rung(1) == 0 && scoreboard.held.size() == 2);
      fill(0, 12);
      fill(1, 4);
      expect_equal("the commands that are held after the doorbells", scoreboard.held.size(), 2);
      wait_done(there + 21);
      host.take(21);
      host.wait_idle();
      add(wanted, 1, 2); add(wanted, 0, 3 + 5); add(wanted, 1, 2); add(wanted, 0, 7); add(wanted, 1, 2);
      expect_order("a pause", wanted);
      check_registers();
    end
  endtask
endclass

// ARB-08: every end of a turn, with the smallest weight, one in the middle and the largest. The covergroup cg_turn of
// cmd_dma_state_checker.sv counts them
class cmd_dma_turn_ends_vseq extends cmd_dma_arb_turns_vseq;
  `uvm_object_utils(cmd_dma_turn_ends_vseq)
  function new(string name = "cmd_dma_turn_ends_vseq"); super.new(name); endfunction

  localparam int BY_WEIGHT = 0, EMPTY = 1, OFF = 2, STOPPED = 3;
  string ends[4] = '{"by its weight", "empty", "off", "stopped"};

  // Queue 0 has its turn, and queue 1 the next one. `length` is the number of fetches of the turn, 0 when only a
  // limit is known
  task one_turn(int weight, int ended);
    int there = scoreboard.done.size(), count = ended == EMPTY ? weight - 1 : weight + 2, got, length = ended == BY_WEIGHT ? weight : ended == EMPTY ? weight - 1 : ended == STOPPED ? 2 : 0;
    cfg.axi.ranges.delete();
    weights(weight, 2, 2, 2);
    begin_run(count, 4);
    if (ended == STOPPED) begin
      cfg.axi.answer(setup.sq_base[0] + 32, setup.sq_base[0] + 63, SLVERR, 1'b1, 1'b0);
      wait_bits(4'b0100);
    end
    if (ended == OFF) wait_fetch(2 + 1);
    if (ended inside {OFF, STOPPED}) begin
      ops.write(regs.SQ_CTRL[0], 0);
      wait_fetch(2 + 1);
      while (scoreboard.order[scoreboard.order.size()-1] == 0) wait_fetch(scoreboard.order.size() - start + 1);      // until queue 1 has its turn
      cfg.axi.ranges.delete();
      ops.write(regs.SQ_CTRL[0], 1);
    end
    wait_done(there + 2 + count + 4);
    host.take(2 + count + 4);
    host.wait_idle();
    while (start + 2 + got < scoreboard.order.size() && scoreboard.order[start + 2 + got] == 0) got++;
    if (length > 0) expect_equal($sformatf("the fetches of a turn that ended %0s, weight %0d", ends[ended], weight), got, length);
    else expect_between("the fetches of a turn whose queue was turned off", got, 1, weight - 1);
    expect_equal("the queue after the turn", scoreboard.order[start + 2 + got], 1);
    goals.hit($sformatf("weight %0d: %0s", weight inside {1, 15} ? weight : 2, ends[ended]));
    check_registers();
  endtask

  virtual task body();
    int kinds[3] = '{1, 2, 15};
    foreach (kinds[k]) foreach (ends[e]) if (kinds[k] > 1 || e == BY_WEIGHT) goals.need($sformatf("weight %0d: %0s", kinds[k], ends[e]));
    foreach (kinds[k]) foreach (ends[e]) if (kinds[k] > 1 || e == BY_WEIGHT) one_turn(kinds[k] == 2 ? $urandom_range(4, 14) : kinds[k], e);
  endtask
endclass
