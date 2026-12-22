// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences about the interrupt and the statistics.

// INT-02: each event sets its own bit of INT_STATUS, with INT_ENABLE at 0x0 and at 0xF
class cmd_dma_irq_sources_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_irq_sources_vseq)
  function new(string name = "cmd_dma_irq_sources_vseq"); super.new(name); endfunction

  string events[7] = '{"a completion", "an invalid command", "an error of a data read", "an error of a data write", "an error of a fetch", "an error of a completion write", "a completion write with an error for a command with an error"};

  function string goal(int n, bit all);
    return $sformatf("%0s, INT_ENABLE %0s", events[n], all ? "0xF" : "0x0");
  endfunction

  // The bits that this event has to set, and no other. Then they are cleared
  task judge(int n, bit [3:0] wanted, bit all);
    ops.check(regs.INT_STATUS, wanted);
    expect_equal({"irq after ", events[n]}, cfg.irq.vif.irq, all);
    if (!all) begin
      ops.write(regs.INT_ENABLE, 4'hf);
      cfg.clk_rst.wait_cycles(1);
      expect_equal({"irq after the write of INT_ENABLE, ", events[n]}, cfg.irq.vif.irq, 1);
      ops.write(regs.INT_ENABLE, 4'h0);
    end
    ops.write(regs.INT_STATUS, wanted);
    ops.check(regs.INT_STATUS, 0);
    expect_equal("irq after the bits are cleared", cfg.irq.vif.irq, 0);
    goals.hit(goal(n, all));
  endtask

  virtual task body();
    int last = cfg.num_sq - 1;
    cfg.drops_allowed = 1'b1;          // a completion write with an error halts the engine
    for (int all = 0; all < 2; all++) foreach (events[n]) goals.need(goal(n, all != 0));
    only_bad();
    for (int all = 0; all < 2; all++) begin
      setup.int_enable = all != 0 ? 4'hf : 4'h0;
      if (all == 0) host.start(setup); else restart();
      submit(0, NOP);
      run_all(1);
      judge(0, 4'b0001, all != 0);
      for (int n = 1; n < 4; n++) begin
        host.submit(any_ending(0, n == 1 ? INVALID_LENGTH : n == 2 ? READ_ERROR : WRITE_ERROR));
        run_all(1);
        judge(n, 4'b0011, all != 0);
      end
      cfg.axi.answer(next_fetch(last), next_fetch(last) + 31, an_error(), 1'b1, 1'b0);
      submit(last, NOP);
      host.ring(last);
      wait_bits(4'b0100);
      judge(4, 4'b0100, all != 0);
      only_bad();
      ops.write(regs.SQ_CTRL[last], 0);
      ops.write(regs.SQ_CTRL[last], 1);
      host.take(1);
      host.wait_idle();
      ops.write(regs.INT_STATUS, 4'hf);
      for (int n = 5; n < 7; n++) begin
        cfg.axi.answer(next_entry(), next_entry() + 15, an_error(), 1'b0, 1'b1);
        host.submit(any_ending(0, n == 5 ? OK : INVALID_LENGTH));
        host.ring(0);
        wait_bits(4'b1000);
        judge(n, 4'b1000, all != 0);
        only_bad();
        restart();
      end
    end
    check_registers();
  endtask
endclass

// INT-04: coalescing by count
class cmd_dma_irq_count_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_irq_count_vseq)
  function new(string name = "cmd_dma_irq_count_vseq"); super.new(name); endfunction

  int made;

  virtual task body();
    int counts[4] = '{1, 2, 3, 255};
    goals.need("COUNT 1"); goals.need("COUNT 255"); goals.need("CPL was 1 when the count was reached again"); goals.need("one pending for 70000 cycles");
    for (int status = OK; status <= WRITE_ERROR; status++) goals.need($sformatf("a completion with STATUS %0d", status));
    only_bad();
    foreach (counts[c]) for (int clear_it = 1; clear_it >= 0; clear_it--) begin
      int count = counts[c], total = 0;
      if (count == 255 && clear_it == 0) continue;
      setup.count = count;
      if (host.setup == null) host.start(setup); else restart();
      ops.write(regs.INT_STATUS, 4'hf);
      while (total < 2 * count + 1) begin
        cmd_dma_item list[$];
        // Up to the last one before the count, and then this one alone
        int missing = count - total % count, step = missing > 1 ? missing - 1 : 1;
        bit wanted;
        if (step > 2 * count + 1 - total) step = 2 * count + 1 - total;
        repeat (step) begin
          list.push_back(any_ending(made % cfg.num_sq, 8'(made % 6)));
          made++;
        end
        run_list(list);
        total += step;
        wanted = clear_it != 0 ? total % count == 0 : total >= count;
        ops.check(regs.INT_STATUS, wanted, 32'h1);
        goals.hit("CPL was 1 when the count was reached again", clear_it == 0 && total == 2 * count);
        if (clear_it != 0 && wanted) ops.write(regs.INT_STATUS, 4'h1);
      end
      if (count == 1) goals.hit("COUNT 1");
      if (count == 255) goals.hit("COUNT 255");
      if (count == 2 && clear_it != 0) begin
        cfg.clk_rst.wait_cycles(70000);
        ops.check(regs.INT_STATUS, 0, 32'h1);
        goals.hit("one pending for 70000 cycles", scoreboard.pending == 1);
      end
    end
    foreach (scoreboard.done[n]) goals.hit($sformatf("a completion with STATUS %0d", scoreboard.done[n].status));
    check_registers();
  endtask
endclass

// INT-05: coalescing by time. INT_ENABLE.CPL is 1, so irq shows the cycle in which the bit becomes 1
class cmd_dma_irq_timer_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_irq_timer_vseq)
  function new(string name = "cmd_dma_irq_timer_vseq"); super.new(name); endfunction

  function int unsigned last_completion();
    return scoreboard.done[scoreboard.done.size()-1].done_cycle;
  endfunction

  task one_command();
    int there = scoreboard.done.size();
    submit(0, NOP);
    host.ring(0);
    wait_done(there + 1);
  endtask

  // The timer of the completion in this cycle ends in its window
  task timer_ends(string what, int unsigned from, int timeout);
    int unsigned rise;
    wait_irq(rise, timeout + 200);
    expect_between({"the cycles of the timer, ", what}, rise - from, timeout, timeout + 2);
    cfg.clk_rst.wait_cycles(3);
    check_int_status();
    ops.write(regs.INT_STATUS, 1);
    ops.check(regs.INT_STATUS, 0);
  endtask

  virtual task body();
    int timeouts[4] = '{1, 2, 100, 65535};
    int unsigned first, rise;
    foreach (timeouts[k]) goals.need($sformatf("TIMEOUT %0d", timeouts[k]));
    goals.need("a timer ended with 3 pending"); goals.need("the count was reached before the timer"); goals.need("a new timer started after it");
    setup.int_enable = 4'h1; setup.count = 255;
    foreach (timeouts[k]) begin
      setup.timeout = timeouts[k];
      if (host.setup == null) host.start(setup); else restart();
      submit(0, NOP);
      host.ring(0);
      wait_held(1);
      wait_irq(rise, timeouts[k] + 500);
      expect_between($sformatf("the cycles of the timer, TIMEOUT %0d", timeouts[k]), rise - last_completion(), timeouts[k], timeouts[k] + 2);
      ops.write(regs.INT_STATUS, 1);
      cfg.clk_rst.wait_cycles(20);
      check_int_status();
      goals.hit($sformatf("TIMEOUT %0d", timeouts[k]));
    end
    // Later completions do not move the timer
    setup.timeout = 100;
    restart();
    one_command();
    first = last_completion();
    repeat (2) begin cfg.clk_rst.wait_cycles(15); one_command(); end
    goals.hit("a timer ended with 3 pending", scoreboard.pending == 3 && cfg.clk_rst.cycle < first + 100);
    timer_ends("three completions", first, 100);
    // The count comes first, and its timer sets nothing
    setup.count = 2;
    restart();
    one_command();
    one_command();
    wait_irq(rise, 100);
    expect_between("the cycles from the second completion to irq", rise - last_completion(), 1, 2);
    ops.write(regs.INT_STATUS, 1);
    cfg.clk_rst.wait_cycles(150);
    ops.check(regs.INT_STATUS, 0);
    goals.hit("the count was reached before the timer");
    one_command();
    timer_ends("after a count", last_completion(), 100);
    goals.hit("a new timer started after it");
    host.wait_idle();
    check_registers();
  endtask
endclass

// STAT-01: the statistics. The test adds them up itself
class cmd_dma_stats_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_stats_vseq)
  function new(string name = "cmd_dma_stats_vseq"); super.new(name); endfunction

  virtual task body();
    cmd_dma_item list[$];
    int lengths[3] = '{1, 100, 4096};
    int unsigned completions, bytes;
    for (int opcode = NOP; opcode <= CRC; opcode++) goals.need($sformatf("operation %0d with OK", opcode));
    for (int status = INVALID_OPCODE; status <= WRITE_ERROR; status++) goals.need($sformatf("STATUS %0d", status));
    only_bad();
    random_memory();
    list.push_back(command(0, NOP, 100));
    for (int opcode = COPY; opcode <= CRC; opcode++) foreach (lengths[k]) list.push_back(command(0, 8'(opcode), lengths[k], host.place(), host.place()));
    for (int status = INVALID_OPCODE; status <= WRITE_ERROR; status++) list.push_back(any_ending(cfg.num_sq - 1, 8'(status), 100));
    mix(list);
    host.start(setup);
    foreach (list[n]) begin
      cmd_dma_item t = list[n];
      host.submit(t);
      run_all(1);
      completions++;
      if (t.status == OK && t.opcode != NOP) bytes += int'(t.len);
      ops.check(regs.STAT_CPL, completions);
      ops.check(regs.STAT_BYTES, bytes);
      goals.hit($sformatf(t.status == OK ? "operation %0d with OK" : "STATUS %0d", t.status == OK ? t.opcode : t.status));
    end
    check_registers();
    ops.write(regs.STAT_CLEAR, 1);
    check_registers();
  endtask
endclass

// INT-07: the count and the timer go on while CTRL.ENABLE is 0, and while the engine is halted
class cmd_dma_irq_stopped_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_irq_stopped_vseq)
  function new(string name = "cmd_dma_irq_stopped_vseq"); super.new(name); endfunction

  localparam int TIMEOUT = 500;

  task begin_run();
    only_bad();
    if (host.setup == null) host.start(setup); else restart();
    ops.write(regs.INT_STATUS, 4'hf);
  endtask

  // The timer of the completion at this edge sets the bit with STATUS as it is named
  task timer_ends(int unsigned from, bit [31:0] status, string goal);
    int unsigned rise;
    wait_irq(rise, TIMEOUT + 200);
    expect_between({"the cycles of the timer: ", goal}, rise - from, TIMEOUT, TIMEOUT + 2);
    ops.check(regs.CTRL, status[2] ? 1 : 0);
    ops.check(regs.STATUS, status);
    check_int_status();
    goals.hit(goal, scoreboard.pending == 0 && scoreboard.cpl_by_timer);
  endtask

  virtual task body();
    bit reached = 1'b0;
    cfg.drops_allowed = 1'b1;
    goals.need("the count was reached with CTRL.ENABLE 0"); goals.need("the timer ended with CTRL.ENABLE 0 and STATUS.BUSY 0"); goals.need("the timer ended with STATUS.HALTED 1");
    setup.count = 3; setup.timeout = TIMEOUT; setup.int_enable = 4'h1;
    // The disable comes with one completion pending, one command held and a fetch outstanding
    for (int attempt = 0; attempt < 20 && !reached; attempt++) begin
      int          there, n = $urandom_range(0, cfg.num_sq - 1);
      int unsigned since;
      begin_run();
      cfg.axi.r_delay_min = 15; cfg.axi.r_delay_max = 20;
      there = scoreboard.done.size();
      repeat (4) submit(n, NOP);
      host.ring(n);
      wait_done(there + 1);
      since = cfg.clk_rst.cycle;
      while (!(scoreboard.held.size() == 1 && scoreboard.fetching) && cfg.clk_rst.cycle - since < 200) cfg.clk_rst.wait_cycles(1);
      ops.write(regs.CTRL, 0);
      host.wait_idle();
      reached = scoreboard.done.size() == there + 3 && scoreboard.off_held == 1 && scoreboard.off_fetching;
      if (reached) begin
        ops.check(regs.CTRL, 0);
        ops.check(regs.INT_STATUS, 1);
        expect_equal("the count was reached before the timer", scoreboard.cpl_by_timer, 0);
        expect_equal("irq", cfg.irq.vif.irq, 1);
      end
    end
    goals.hit("the count was reached with CTRL.ENABLE 0", reached);
    // One completion, and nothing else to do
    begin_run();
    submit(0, NOP);
    run_all(1);
    ops.write(regs.CTRL, 0);
    timer_ends(scoreboard.last_done, 0, "the timer ended with CTRL.ENABLE 0 and STATUS.BUSY 0");
    // One completion, and then an entry with an error
    begin_run();
    submit(0, NOP);
    run_all(1);
    cfg.axi.answer(next_entry(), next_entry() + 15, an_error(), 1'b0, 1'b1);
    submit(0, NOP);
    host.ring(0);
    wait_bits(4'b1000);
    timer_ends(scoreboard.last_done, 32'h4, "the timer ended with STATUS.HALTED 1");
    check_registers();
  endtask
endclass
