// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences whose stimulus has to come at a certain moment: a register write that is moved cycle by cycle around an
// answer of the memory, a delay before one answer, and resets in the middle of the work. Most of them use the gates
// of cmd_dma_race_vseqs.svh, and all numbers of cycles are counted as there.

// APB-02: a write takes effect in the first cycle after its access phase, and a read samples in its access phase.
// cmd_dma_state_checker.sv compares each value that is read with the state in that cycle
class cmd_dma_apb_timing_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_apb_timing_vseq)
  function new(string name = "cmd_dma_apb_timing_vseq"); super.new(name); endfunction

  int unsigned access_at[$];       // the edges that ended an access phase

  task watch_accesses();
    forever begin
      @(cfg.apb.vif.cb);
      if (cfg.apb.vif.cb.psel === 1'b1 && cfg.apb.vif.cb.penable === 1'b1 && cfg.apb.vif.cb.pready === 1'b1) access_at.push_back(cfg.apb.vif.cb.cycle);
    end
  endtask

  // Two transfers without an idle cycle are two cycles apart
  function bit no_gap();
    return access_at.size() > 1 && access_at[access_at.size()-1] - access_at[access_at.size()-2] == 2;
  endfunction

  virtual task body();
    bit [3:0] values[6] = '{4'h0, 4'h5, 4'hf, 4'h0, 4'hf, 4'h5}, old = 4'h0;
    int       in_a_row = 0, there;
    goals.need("a write and a read of one register without an idle cycle"); goals.need("irq in the first cycle after a write that turns it on"); goals.need("irq in the first cycle after a write that turns it off");
    goals.need("a hundred reads without an idle cycle while commands ran");
    fork watch_accesses(); join_none
    host.start(setup);
    submit(0, NOP);
    run_all(1);                                       // INT_STATUS.CPL is 1, so irq follows INT_ENABLE.CPL
    foreach (values[k]) begin
      irq_at.delete();
      ops.write(regs.INT_ENABLE, values[k]);
      ops.check(regs.INT_ENABLE, values[k]);
      goals.hit("a write and a read of one register without an idle cycle", no_gap());
      expect_equal("irq at the edge of the write", irq_at[write_cycle], old[0]);
      expect_equal("irq one edge later", irq_at[write_cycle+1], values[k][0]);
      goals.hit("irq in the first cycle after a write that turns it on", !old[0] && values[k][0]);
      goals.hit("irq in the first cycle after a write that turns it off", old[0] && !values[k][0]);
      old = values[k];
    end
    // The status registers, read without a pause while they change
    setup.sq_entries[0] = 128; setup.cq_entries = 128;
    restart();
    there = scoreboard.done.size();
    repeat (100) submit(0, NOP);
    host.ring(0);
    while (scoreboard.done.size() < there + 100) begin
      bit [31:0] value;
      ops.read(regs.SQ_HEAD[0], value);
      ops.read(regs.CQ_TAIL, value);
      in_a_row = no_gap() ? in_a_row + 1 : 0;
      ops.read(regs.STATUS, value);
      goals.hit("a hundred reads without an idle cycle while commands ran", in_a_row >= 34);
    end
    host.take(100);
    host.wait_idle();
    check_registers();
  endtask
endclass

// ACC-04: one illegal field refuses the whole write, and CTRL.ENABLE and STATUS.BUSY count in the access phase
class cmd_dma_whole_write_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_whole_write_vseq)
  function new(string name = "cmd_dma_whole_write_vseq"); super.new(name); endfunction

  bit [31:0] now_there = 32'h0000_0001;               // INT_COALESCE

  // The write, whose answer the caller judges, and then a read
  task try_write(bit [31:0] value, output bit refused);
    apb_item t = apb_item::type_id::create("t");
    t.write = 1'b1; t.addr = 32'(regs.INT_COALESCE.get_offset()); t.strb = 4'hf; t.wdata = value;
    cfg.apb.err_mode = APB_ERR_TO_SEQ;
    start_item(t, -1, p_sequencer.apb);
    finish_item(t);
    cfg.apb.err_mode = APB_ERR_UNEXPECTED;
    refused = t.slverr;
    if (!refused) now_there = value;
  endtask

  task judge(string what, bit [31:0] value, bit wanted);
    bit refused;
    try_write(value, refused);
    expect_equal({"PSLVERR: ", what}, refused, wanted);
    ops.check(regs.INT_COALESCE, now_there);
    goals.hit(what);
  endtask

  function string goal(int moment);
    return $sformatf("the access phase %0d cycles after the last one with STATUS.BUSY 1", moment);
  endfunction

  virtual task body();
    goals.need("COUNT 0 with a new TIMEOUT"); goals.need("COUNT 1 and 255 with a new TIMEOUT"); goals.need("a legal write while CTRL.ENABLE is 1"); goals.need("a legal write while only STATUS.BUSY is 1");
    for (int moment = -1; moment <= 2; moment++) goals.need(goal(moment));
    judge("COUNT 0 with a new TIMEOUT", 32'h0064_0000, 1'b1);
    judge("COUNT 1 and 255 with a new TIMEOUT", 32'hffff_0001, 1'b0);
    judge("COUNT 1 and 255 with a new TIMEOUT", 32'hffff_00ff, 1'b0);
    judge("COUNT 0 with a new TIMEOUT", 32'h0064_0000, 1'b1);
    for (int later = -1; later <= 2; later++) begin
      cmd_dma_gate g;
      bit          refused;
      int unsigned the_end;
      int          moment;
      setup.count = 1; setup.timeout = 0;
      host.start(setup);
      now_there = 32'h1;
      judge("a legal write while CTRL.ENABLE is 1", 32'h0064_0007, 1'b1);
      g = bus.gate(1'b1, next_entry());
      submit(0, NOP);
      host.ring(0);
      wait_closed(g);
      ops.write(regs.CTRL, 0);
      judge("a legal write while only STATUS.BUSY is 1", 32'h0064_0007, 1'b1);
      // The response of the entry is the last thing that the engine waits for
      the_end = cfg.clk_rst.cycle + 12;
      fork
        begin before_edge(the_end - ANSWER_EDGES); g.open(); end
        begin before_edge(the_end + later - WRITE_EDGES); try_write(32'h0123_0045, refused); end
      join
      wait_ended(g);
      moment = int'(write_cycle) - int'(g.end_cycle);
      ops.check(regs.INT_COALESCE, now_there);
      expect_equal({"PSLVERR: ", goal(moment)}, refused, moment <= 0);
      if (moment >= -1 && moment <= 2) goals.hit(goal(moment));
      host.take(1, 1'b0);
      host.wait_idle();
      ops.write(regs.INT_STATUS, 4'hf);
    end
    // The count is pending no more after an enable
    host.start(setup);
    check_registers();
  endtask
endclass

// SQ-04: one queue is turned off while its fetch is outstanding, and while its command is held
class cmd_dma_sq_off_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_sq_off_vseq)
  function new(string name = "cmd_dma_sq_off_vseq"); super.new(name); endfunction

  virtual task body();
    string cases[2] = '{"off during a fetch of the queue", "off with a held command of the queue"};
    foreach (cases[k]) goals.need(cases[k]);
    goals.need("a doorbell while the queue was off"); goals.need("queue 0 went on while queue 1 was off");
    host.start(setup);
    for (int round = 0; round < 6; round++) begin
      int          kind = round % 2, there = scoreboard.done.size(), head, others;
      cmd_dma_item list[$];
      cmd_dma_gate g;
      random_memory();
      cfg.axi.reorder = 1'b1;
      g = kind == 0 ? bus.gate(1'b0, next_fetch(1)) : bus.gate(1'b1, next_entry());
      repeat (4) begin cmd_dma_item t = command(1, FILL, 40, 0, host.place()); host.submit(t); list.push_back(t); end
      host.ring(1);
      wait_closed(g);
      if (kind == 0) goals.hit(cases[0], scoreboard.fetching && scoreboard.fetch_sq == 1);
      else goals.hit(cases[1], scoreboard.held.size() > 0 && scoreboard.held[0].sq == 1);
      ops.write(regs.SQ_CTRL[1], 0);
      // What is outstanding or held goes on, and queue 0 too. The scoreboard sees that no fetch from queue 1 starts
      for (int k = 0; k < 6; k++) submit(0, NOP);
      host.ring(0);
      finish(g);
      repeat (2) begin cmd_dma_item t = command(1, FILL, 40, 0, host.place()); host.submit(t); list.push_back(t); end
      host.ring(1);
      goals.hit("a doorbell while the queue was off");
      cfg.clk_rst.wait_cycles(500);
      host.wait_idle();                                 // a slow memory can need longer for what was held
      head = scoreboard.sq_head[1];
      others = scoreboard.done.size() - there;
      ops.check(regs.SQ_HEAD[1], head);
      ops.check(regs.STATUS, 0);
      expect_equal("the commands of queue 1 that are left", scoreboard.rung(1), 6 - (others - 6));
      goals.hit("queue 0 went on while queue 1 was off", scoreboard.rung(0) == 0);
      ops.write(regs.SQ_CTRL[1], 1);
      host.take(12);
      host.wait_idle();
      foreach (list[k]) begin expect_equal("STATUS", list[k].status, OK); check_destination(list[k]); end
      for (int k = 1; k < list.size(); k++) expect_equal("the commands of queue 1 are in their order", list[k-1].done_cycle < list[k].done_cycle, 1);
      check_registers();
    end
  endtask
endclass

// ARB-09: another queue becomes eligible, or is no longer, around the cycle in which the arbiter chooses. The test
// works out the choice of every cycle that section 5.3 allows, and the address of the fetch shows which one it was
class cmd_dma_arb_race_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_arb_race_vseq)
  function new(string name = "cmd_dma_arb_race_vseq"); super.new(name); endfunction

  string kinds[3] = '{"a doorbell", "an enable of the queue", "a disable of the queue"};

  // Queue a was chosen for the last two fetches, and has more commands
  function int choice(int a, int b, bit b_eligible);
    int from;
    if (setup.weighted && setup.weight[a] > 2) return a;           // its turn goes on
    for (int k = 1; k <= cfg.num_sq; k++) begin
      from = (a + k) % cfg.num_sq;
      if (from == a || (from == b && b_eligible)) return from;
    end
    return a;
  endfunction

  task one_case(int kind, int a, int b, int later);
    cmd_dma_gate g;
    int          start, there = scoreboard.done.size(), got;
    int unsigned true_from, seen_at;
    bit          allowed = 1'b0;
    setup.sq_enable = '1;
    if (kind == 1) setup.sq_enable[b] = 1'b0;
    if (host.setup == null) host.start(setup); else restart();
    start = scoreboard.order.size();
    g = bus.gate(1'b1, next_entry());
    repeat (3) submit(a, NOP);
    submit(b, NOP);
    host.ring(a);
    wait_held(2);
    if (kind != 0) host.ring(b);
    case (kind)
      0:       meet(g, later, regs.SQ_TAIL[b], host.tail[b]);
      1:       meet(g, later, regs.SQ_CTRL[b], 1);
      default: meet(g, later, regs.SQ_CTRL[b], 0);
    endcase
    // A command has left the engine at the edge of the response, so the statements are true from the next cycle on
    true_from = g.end_cycle + 1;
    if (scoreboard.order.size() < start + 3) begin `uvm_error("ARB_RACE", "the third fetch does not come") return; end
    got = scoreboard.order[start + 2];
    seen_at = scoreboard.order_valid[start + 2];
    for (int unsigned now = true_from; now < seen_at; now++) if (choice(a, b, (now > write_cycle) != (kind == 2)) == got) allowed = 1'b1;
    if (!allowed) `uvm_error("ARB_RACE", $sformatf("%s takes effect at the edge %0d, and the fetch with ARVALID at the edge %0d is from SQ %0d. No cycle from %0d on allows this", kinds[kind], write_cycle, seen_at, got, true_from));
    goals.hit($sformatf("%0s, %0d cycles after the statements became true", kinds[kind], later - 1), write_cycle == g.end_cycle + later);
    goals.hit({kinds[kind], " between the first cycle of the statements and ARVALID"}, write_cycle >= true_from && write_cycle < seen_at);
    if (kind == 2) ops.write(regs.SQ_CTRL[b], 1);
    host.take(4);
    host.wait_idle();
    expect_equal("the commands completed", scoreboard.done.size() - there, 4);
  endtask

  virtual task body();
    foreach (kinds[k]) begin
      for (int moment = -2; moment <= 5; moment++) goals.need($sformatf("%0s, %0d cycles after the statements became true", kinds[k], moment));
      goals.need({kinds[k], " between the first cycle of the statements and ARVALID"});
    end
    cfg.axi.b_delay_min = 20; cfg.axi.b_delay_max = 30;            // the fourth fetch comes long after the third
    for (int mode = 0; mode < 3; mode++) begin
      setup.weighted = mode != 0;
      foreach (setup.weight[n]) setup.weight[n] = mode == 2 ? 3 : 2;          // the turn is over, or one fetch is left
      foreach (kinds[k]) for (int later = -1; later <= 6; later++) begin
        int a = $urandom_range(0, cfg.num_sq - 1), b = (a + $urandom_range(1, cfg.num_sq - 1)) % cfg.num_sq;
        one_case(k, a, b, later);
      end
    end
    check_registers();
  endtask
endclass

// CQ-04: nothing that shows a completion changes before the response of its entry
class cmd_dma_cq_delay_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_cq_delay_vseq)
  function new(string name = "cmd_dma_cq_delay_vseq"); super.new(name); endfunction

  virtual task body();
    int delays[3] = '{0, 1, 100};
    foreach (delays[k]) goals.need($sformatf("a response %0d cycles after it could come", delays[k]));
    goals.need("a COPY waited behind the entry");
    host.start(setup);
    repeat (3) foreach (delays[k]) begin
      cmd_dma_gate g = bus.gate(1'b1, next_entry());
      cmd_dma_item next = command(0, COPY, 200, host.place(), host.place());
      int          tail = scoreboard.cq_tail, there = scoreboard.done.size();
      int unsigned completions = scoreboard.stat_cpl, written;
      ops.write(regs.INT_STATUS, 4'hf);
      submit(0, NOP);
      host.submit(next);
      host.ring(0);
      wait_closed(g);
      written = cfg.clk_rst.cycle;
      if (delays[k] == 100) begin
        wait_held(2);
        ops.check(regs.CQ_TAIL, tail);
        ops.check(regs.STAT_CPL, completions);
        ops.check(regs.INT_STATUS, 0);
        while (cfg.clk_rst.cycle < written + 100) cfg.clk_rst.wait_cycles(1);
        ops.check(regs.CQ_TAIL, tail);
        ops.check(regs.STAT_CPL, completions);
        ops.check(regs.INT_STATUS, 0);
        expect_equal("the data reads of the command behind it", bus.reads[1].size() + scoreboard.reads_open, 0);
        expect_equal("the completions before the response", scoreboard.done.size(), there);
        goals.hit("a COPY waited behind the entry", scoreboard.held.size() == 2 && next.done_cycle == 0);
      end else repeat (delays[k]) @(negedge cfg.clk_rst.clk);
      g.open();
      wait_ended(g);
      goals.hit($sformatf("a response %0d cycles after it could come", delays[k]), delays[k] < 100 || g.end_cycle >= written + 100);
      cfg.clk_rst.wait_cycles(2);
      ops.check(regs.INT_STATUS, 1);
      host.take(2);
      host.wait_idle();
      check_destination(next);
      check_registers();
    end
  endtask
endclass

// CQ-06: software frees an entry around the response that fills the queue, and around the cycle in which the next
// entry is ready. cmd_dma_state_checker.sv compares STATUS.CQ_FULL with the free entries in each cycle
class cmd_dma_cq_edge_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_cq_edge_vseq)
  function new(string name = "cmd_dma_cq_edge_vseq"); super.new(name); endfunction

  function string goal(int moment);
    return $sformatf("CQ_HEAD written %0d cycles after the response that fills the queue", moment);
  endfunction

  virtual task body();
    for (int moment = -3; moment <= 9; moment++) goals.need(goal(moment));
    setup.cq_entries = 3;
    for (int round = 0; round < 3; round++) for (int later = -3; later <= 9; later++) begin
      cmd_dma_gate g;
      int          there = scoreboard.done.size(), first = round;           // the index of the entry that software frees
      if (host.setup == null) host.start(setup); else restart();
      repeat (first) begin submit(0, NOP); run_all(1); end
      // One entry is there and not freed. The response of the second one fills the queue, and a third command waits
      submit(0, NOP);
      host.ring(0);
      wait_done(there + first + 1);
      g = bus.gate(1'b1, next_entry());
      repeat (2) submit(0, NOP);
      host.ring(0);
      host.take(1, 1'b0);
      wait_held(2);
      meet(g, later, regs.CQ_HEAD, host.cq_index);
      goals.hit(goal(later), write_cycle == g.end_cycle + later);
      wait_done(there + first + 3);
      host.take(2);
      host.wait_idle();
      for (int k = 0; k < first + 3; k++) expect_equal("the index of an entry", scoreboard.done[there + k].cq_index, k % 3);
      check_registers();
    end
  endtask
endclass

// AXI-04: WVALID does not wait for AWREADY
class cmd_dma_w_first_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_w_first_vseq)
  function new(string name = "cmd_dma_w_first_vseq"); super.new(name); endfunction

  virtual task body();
    string kinds[2] = '{"a completion entry", "a data write"};
    foreach (kinds[k]) goals.need({"WVALID before the address handshake of ", kinds[k]});
    host.start(setup);
    repeat (4) foreach (kinds[k]) begin
      cmd_dma_item t = k == 0 ? command(0, NOP) : command(0, COPY, $urandom_range(1, 1000), host.place(), host.place());
      int unsigned since;
      random_memory();
      cfg.axi.ready_after_valid = 1'b0; cfg.axi.aw_after_w = 1'b0;
      cfg.axi.aw_stall = 100;
      host.submit(t);
      host.ring(0);
      since = cfg.clk_rst.cycle;
      do begin
        @(negedge cfg.clk_rst.clk);
        if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", {"WVALID waits for AWREADY: ", kinds[k]})
      end while (cfg.axi.vif.wvalid !== 1'b1);
      expect_equal("AWVALID and AWREADY", {cfg.axi.vif.awvalid, cfg.axi.vif.awready}, 2'b10);
      goals.hit({"WVALID before the address handshake of ", kinds[k]}, cfg.axi.vif.awid[0] == k);
      cfg.clk_rst.wait_cycles($urandom_range(0, 40));
      cfg.axi.aw_stall = 0;
      host.take(1);
      host.wait_idle();
      expect_equal("STATUS", t.status, OK);
      check_destination(t);
    end
    check_registers();
  endtask
endclass

// ERR-05: the bursts that are outstanding at an error run to their end. The scoreboard, the monitors and the port
// checker count their beats
class cmd_dma_err_open_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_err_open_vseq)
  function new(string name = "cmd_dma_err_open_vseq"); super.new(name); endfunction

  string channels[3] = '{"ARVALID waited for its ready", "AWVALID waited for its ready", "write data was not sent"};
  int    in_burst;                 // the write data beats that were taken since the last WLAST

  task watch_data();
    forever begin
      @(cfg.axi.vif.cb);
      if (cfg.axi.vif.cb.wvalid === 1'b1 && cfg.axi.vif.cb.wready === 1'b1) in_burst = cfg.axi.vif.cb.wlast === 1'b1 ? 0 : in_burst + 1;
    end
  endtask

  // This channel stops in the middle of a COPY, and then a read or a write burst ends with an error
  task one_case(int channel, bit of_write, bit slow_writes);
    int          n = $urandom_range(0, cfg.num_sq - 1), burst = $urandom_range(4, 20), reads = 0, writes = 0;
    int unsigned since;
    bit          waits = 1'b0, part = 1'b0;
    cmd_dma_item bad = command(n, COPY, 4096, host.place(), host.place()), good = command(n, COPY, 64, host.place(), host.place());
    bit [31:0]   at = (of_write ? bad.dst : bad.src) + 32'(128 * burst);
    cmd_dma_gate g;
    cfg.axi.ranges.delete();
    cfg.axi.answer(at, at + 127, an_error(), !of_write, of_write);
    cfg.axi.reorder = 1'b0; cfg.axi.interleave = 1'b0; cfg.axi.ready_after_valid = 1'b0; cfg.axi.aw_after_w = 1'b0;
    cfg.axi.ar_stall = 0; cfg.axi.aw_stall = 0; cfg.axi.w_stall = 0;
    // With slow responses two writes are outstanding most of the time. With fast ones the engine reads far ahead
    cfg.axi.b_delay_min = slow_writes ? 200 : 0; cfg.axi.b_delay_max = slow_writes ? 220 : 0;
    g = bus.gate(of_write, at);
    host.submit(bad);
    host.submit(good);
    host.ring(n);
    wait_closed(g);
    // From here on the channel does not answer. The engine fills what it may have outstanding
    case (channel) 0: cfg.axi.ar_stall = 100; 1: cfg.axi.aw_stall = 100; default: begin cfg.clk_rst.wait_cycles($urandom_range(0, 14)); cfg.axi.w_stall = 100; end endcase
    since = cfg.clk_rst.cycle;
    while (!waits && cfg.clk_rst.cycle - since < 260) begin
      @(negedge cfg.clk_rst.clk);
      case (channel)
        0:       waits = cfg.axi.vif.arvalid === 1'b1 && cfg.axi.vif.arready === 1'b0;
        1:       waits = cfg.axi.vif.awvalid === 1'b1 && cfg.axi.vif.awready === 1'b0;
        default: waits = cfg.axi.vif.wvalid === 1'b1 && cfg.axi.vif.wready === 1'b0;
      endcase
    end
    reads = bus.reads[1].size() + int'(cfg.axi.vif.arvalid === 1'b1);
    writes = scoreboard.writes_open + int'(cfg.axi.vif.awvalid === 1'b1);
    part = in_burst > 0;
    g.open();
    wait_ended(g);
    if (waits) goals.hit({channels[channel], " at the error"});
    goals.hit("a part of the write data of a burst was sent at the error", channel == 2 && waits && part);
    goals.hit("4 reads were outstanding at the error of a read", !of_write && reads == 4);
    goals.hit("a second write was outstanding at the error", writes == 2);
    // The answers of the others come late
    bus.hold_reads(1, 1'b1);
    cfg.clk_rst.wait_cycles(200);
    expect_equal("the commands completed while bursts are outstanding", bad.done_cycle, 0);
    bus.hold_reads(1, 1'b0);
    cfg.axi.ar_stall = 0; cfg.axi.aw_stall = 0; cfg.axi.w_stall = 0;
    host.take(2);
    host.wait_idle();
    expect_equal("STATUS of the command with the error", bad.status, of_write ? WRITE_ERROR : READ_ERROR);
    expect_equal("STATUS of the command behind it", good.status, OK);
    expect_equal("the bursts that are left", bus.reads[1].size() + bus.writes[1].size(), 0);
    check_destination(good);
    check_registers();
    ops.write(regs.ERR_INFO, 32'h3);
    ops.write(regs.INT_STATUS, 4'hf);
  endtask

  virtual task body();
    foreach (channels[k]) goals.need({channels[k], " at the error"});
    goals.need("a part of the write data of a burst was sent at the error"); goals.need("4 reads were outstanding at the error of a read"); goals.need("a second write was outstanding at the error");
    fork watch_data(); join_none
    host.start(setup);
    for (int round = 0; round < 4; round++) foreach (channels[k]) for (int w = 0; w < 2; w++) one_case(k, w != 0, round % 2 != 0);
  endtask
endclass

// ERR-09: the error of a fetch around the cycle in which SQ_CTRL.ENABLE goes from 0 to 1
class cmd_dma_err_enable_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_err_enable_vseq)
  function new(string name = "cmd_dma_err_enable_vseq"); super.new(name); endfunction

  function string goal(int moment);
    return $sformatf("the error %0d cycles after the enable of the queue", moment);
  endfunction

  virtual task body();
    for (int moment = -2; moment <= 2; moment++) goals.need(goal(moment));
    host.start(setup);
    repeat (3) for (int later = -2; later <= 2; later++) begin
      cmd_dma_gate g;
      int          moment, there = scoreboard.done.size();
      cmd_dma_item t = command(0, FILL, 16, 0, host.place());
      cfg.axi.answer(next_fetch(0), next_fetch(0) + 31, an_error(), 1'b1, 1'b0);
      g = bus.gate(1'b0, next_fetch(0));
      host.submit(t);
      host.ring(0);
      wait_closed(g);
      cfg.axi.ranges.delete();                        // the answer of this fetch is decided, and the next one succeeds
      ops.write(regs.SQ_CTRL[0], 0);
      meet(g, later, regs.SQ_CTRL[0], 1);
      moment = int'(g.end_cycle) - int'(write_cycle);
      // Section 6.3: the error wins in the same cycle. When it came before, the enable cleared STOPPED again
      ops.check(regs.SQ_STATUS[0], moment >= 0);
      goals.hit(goal(moment), moment >= -2 && moment <= 2);
      if (moment >= 0) begin
        cfg.clk_rst.wait_cycles(60);
        expect_equal("the completions of a stopped queue", scoreboard.done.size(), there);
        ops.write(regs.SQ_CTRL[0], 0);
        ops.write(regs.SQ_CTRL[0], 1);
      end
      host.take(1);
      host.wait_idle();
      expect_equal("STATUS", t.status, OK);
      check_destination(t);
      ops.check(regs.SQ_STATUS[0], 0);
      check_registers();
      ops.write(regs.INT_STATUS, 4'hf);
      ops.write(regs.ERR_INFO, 32'h3);
    end
  endtask
endclass

// ERR-11: a command that is held at a halt is dropped, without an access to its data
class cmd_dma_err_held_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_err_held_vseq)
  function new(string name = "cmd_dma_err_held_vseq"); super.new(name); endfunction

  virtual task body();
    cfg.drops_allowed = 1'b1;
    goals.need("a second command was held at the error");
    for (int round = 0; round < 6; round++) begin
      int          there = scoreboard.done.size(), taken = host.taken;
      bit [31:0]   first_entry;
      cmd_dma_gate g;
      cmd_dma_item behind = command($urandom_range(0, cfg.num_sq - 1), round % 2 == 0 ? COPY : FILL, 256, host.place(), host.place());
      random_memory();
      cfg.axi.ranges.delete();
      if (host.setup == null) host.start(setup); else restart();
      first_entry = next_entry();
      cfg.axi.answer(first_entry, first_entry + 15, an_error(), 1'b0, 1'b1);
      fill_bytes(behind.dst, 256, 8'h5a);
      g = bus.gate(1'b1, first_entry);
      submit(0, round < 3 ? NOP : FILL, 64, 0, host.place());
      host.ring(0);
      wait_held(1);
      host.submit(behind);
      host.ring(int'(behind.sq));
      wait_held(2);
      wait_closed(g);
      goals.hit("a second command was held at the error", scoreboard.held.size() == 2 && scoreboard.held[1] == behind);
      expect_equal("the data reads of the command that is held", bus.reads[1].size() + scoreboard.reads_open, 0);
      finish(g);
      host.wait_idle();
      ops.check(regs.STATUS, 32'h4);
      cfg.clk_rst.wait_cycles(300);
      // A data burst or an entry after the halt would be a stray one for the scoreboard
      expect_bytes("the destination of the command that was held", behind.dst, 256, 8'h5a);
      expect_equal("the completions", scoreboard.done.size(), there);
      for (int k = 0; k < 32; k++) if (k >= 16) expect_equal("a byte of the next entry", host.memory.read(first_entry + 32'(k)), 0);
      ops.check(regs.INT_STATUS, 4'b1000);
      check_registers();
      ops.write(regs.INT_STATUS, 4'hf);
      ops.write(regs.ERR_INFO, 32'h3);
    end
    cfg.axi.ranges.delete();
    restart();
    submit(0, NOP);
    run_all(1);
    check_registers();
  endtask
endclass

// LOG-02 and LOG-03: what the errors after the first one do to the log, and what a clear leaves in it
class cmd_dma_log_full_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_log_full_vseq)
  function new(string name = "cmd_dma_log_full_vseq"); super.new(name); endfunction

  bit [31:0] word, address;        // the log of the last error that was caused

  // One error of this place in queue n. A stopped queue is turned on again, without the error
  task cause(int place, int n, bit [1:0] resp);
    cfg.axi.ranges.delete();
    if (place == 0) begin
      address = next_fetch(n);
      cfg.axi.answer(address, address + 31, resp, 1'b1, 1'b0);
      submit(n, NOP);
      host.ring(n);
      wait_bits(4'b0100);
      cfg.axi.ranges.delete();
      ops.write(regs.SQ_CTRL[n], 0);
      ops.write(regs.SQ_CTRL[n], 1);
      host.take(1);
      host.wait_idle();
    end else begin
      host.submit(failing(place, n, resp, address));
      run_all(1);
    end
    ops.write(regs.INT_STATUS, 4'hf);
    word = log_word(place, n, resp, 1'b0, 1'b1);
  endtask

  virtual task body();
    int last = cfg.num_sq - 1;
    goals.need("the second error had another place, response, queue and address"); goals.need("OVERFLOW came back after its clear");
    host.start(setup);
    for (int first = 0; first < 3; first++) for (int step = 1; step < 3; step++) begin
      int        second = (first + step) % 3;
      bit [1:0]  resp = an_error();
      bit [31:0] kept, kept_at;
      ops.write(regs.ERR_INFO, 32'h3);
      cause(first, last, resp);
      kept = word; kept_at = address;
      ops.check(regs.ERR_INFO, kept);
      ops.check(regs.ERR_ADDR, kept_at);
      cause(second, 0, ~resp ^ 2'b10);                // SLVERR and DECERR change places
      goals.hit("the second error had another place, response, queue and address", word[5:4] != kept[5:4] && word[9:8] != kept[9:8] && word[13:12] != kept[13:12] && address != kept_at);
      ops.check(regs.ERR_INFO, kept | 32'h2);
      ops.check(regs.ERR_ADDR, kept_at);
      cause(3 - first - second, 0, resp);
      ops.check(regs.ERR_INFO, kept | 32'h2);
      ops.check(regs.ERR_ADDR, kept_at);
      ops.write(regs.ERR_INFO, 32'h2);
      ops.check(regs.ERR_INFO, kept);
      cause(second, 0, resp);
      ops.check(regs.ERR_INFO, kept | 32'h2);
      ops.check(regs.ERR_ADDR, kept_at);
      goals.hit("OVERFLOW came back after its clear");
      check_registers();
    end
  endtask
endclass

class cmd_dma_log_keep_vseq extends cmd_dma_log_full_vseq;
  `uvm_object_utils(cmd_dma_log_keep_vseq)
  function new(string name = "cmd_dma_log_keep_vseq"); super.new(name); endfunction

  virtual task body();
    int last = cfg.num_sq - 1;
    goals.need("the next error had other values in every field"); goals.need("VALID alone was cleared while OVERFLOW was 1");
    host.start(setup);
    for (int overflow = 0; overflow < 2; overflow++) for (int first = 0; first < 3; first++) begin
      int        second = (first + 1 + overflow) % 3;
      bit [1:0]  resp = an_error();
      bit [31:0] kept, kept_at;
      ops.write(regs.ERR_INFO, 32'h3);
      cause(first, 0, resp);
      kept = word; kept_at = address;
      if (overflow != 0) begin cause(second, 0, resp); goals.hit("VALID alone was cleared while OVERFLOW was 1"); end
      kept[1] = overflow != 0;
      ops.write(regs.ERR_INFO, 32'h1);
      kept[0] = 1'b0;
      ops.check(regs.ERR_INFO, kept);
      ops.check(regs.ERR_ADDR, kept_at);
      cfg.clk_rst.wait_cycles(100);
      ops.check(regs.ERR_INFO, kept);
      ops.check(regs.ERR_ADDR, kept_at);
      cause(second, last, ~resp ^ 2'b10);
      goals.hit("the next error had other values in every field", word[5:4] != kept[5:4] && word[9:8] != kept[9:8] && word[13:12] != kept[13:12] && address != kept_at);
      word[1] = overflow != 0;                        // OVERFLOW stays until software clears it
      ops.check(regs.ERR_INFO, word);
      ops.check(regs.ERR_ADDR, address);
      ops.write(regs.ERR_INFO, 32'h2);
      word[1] = 1'b0;
      ops.check(regs.ERR_INFO, word);
      check_registers();
    end
  endtask
endclass

// RST-02: a reset in each state of the engine, and work after it
class cmd_dma_reset_work_vseq extends cmd_dma_reset_hit_vseq;
  `uvm_object_utils(cmd_dma_reset_work_vseq)
  function new(string name = "cmd_dma_reset_work_vseq"); super.new(name); endfunction

  string states[10] = '{"a fetch outstanding", "data reads outstanding", "data writes outstanding", "an entry before its response", "an entry that waits for room",
                        "two commands held", "a timer running", "ARVALID without ARREADY", "AWVALID without AWREADY", "WVALID without WREADY"};
  bit    entry_open;               // the address of an entry was taken, and its response has not come

  function bit reached(int state);
    case (state)
      0:       return scoreboard.fetching;
      1:       return scoreboard.reads_open > 0;
      2:       return scoreboard.writes_open > 0;
      3:       return entry_open;
      4:       return scoreboard.held.size() > 0 && scoreboard.cq_full() && scoreboard.writes_open == 0 && !entry_open;
      5:       return scoreboard.held.size() == 2;
      6:       return scoreboard.pending > 0;
      7:       return cfg.axi.vif.arvalid === 1'b1 && cfg.axi.vif.arready === 1'b0;
      8:       return cfg.axi.vif.awvalid === 1'b1 && cfg.axi.vif.awready === 1'b0;
      default: return cfg.axi.vif.wvalid === 1'b1 && cfg.axi.vif.wready === 1'b0;
    endcase
  endfunction

  task watch_entries();
    forever begin
      @(cfg.axi.vif.cb);
      if (cfg.axi.vif.cb.rst_n !== 1'b1) entry_open = 1'b0;
      else if (cfg.axi.vif.cb.awvalid === 1'b1 && cfg.axi.vif.cb.awready === 1'b1 && cfg.axi.vif.cb.awid == 0) entry_open = 1'b1;
      else if (cfg.axi.vif.cb.bvalid === 1'b1 && cfg.axi.vif.cb.bready === 1'b1 && cfg.axi.vif.cb.bid == 0) entry_open = 1'b0;
    end
  endtask

  virtual task body();
    cfg.drops_allowed = 1'b1;
    foreach (states[k]) goals.need({"a reset with ", states[k]});
    fork watch_entries(); join_none
    repeat (2) foreach (states[k]) begin
      int          there;
      int unsigned since;
      setup.cq_entries = k == 4 ? 2 : 16;
      setup.count = k == 6 ? 200 : 1; setup.timeout = k == 6 ? 400 : 0;
      // Slow enough that the state still holds at the edge of the reset
      cfg.axi.r_delay_min = 20; cfg.axi.r_delay_max = 40; cfg.axi.b_delay_min = 20; cfg.axi.b_delay_max = 40;
      host.start(setup);
      if (k inside {4, 6}) repeat (3) submit(0, NOP);
      else for (int c = 0; c < 6; c++) submit(c % cfg.num_sq, COPY, 4096, host.place(8 * $urandom_range(0, 511)), host.place(8 * $urandom_range(0, 511)));
      for (int n = 0; n < cfg.num_sq; n++) host.ring(n);
      if (k == 3) begin cfg.axi.r_delay_min = 0; cfg.axi.r_delay_max = 0; end
      if (k == 7) cfg.axi.ar_stall = 100;
      if (k == 8) cfg.axi.aw_stall = 100;
      if (k == 9) cfg.axi.w_stall = 100;
      since = cfg.clk_rst.cycle;
      do begin
        @(negedge cfg.clk_rst.clk);
        if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", {"the engine does not reach the state: ", states[k]})
      end while (!reached(k));
      if (k inside {5, 6}) begin cfg.clk_rst.wait_cycles($urandom_range(0, 10)); @(negedge cfg.clk_rst.clk); end
      goals.hit({"a reset with ", states[k]}, reached(k));
      reset_now();
      // Four commands, from entry 0 and with the phase bit 1. An entry of a dropped command would be one too many
      setup.cq_entries = 16; setup.count = 1; setup.timeout = 0;
      there = scoreboard.done.size();
      host.start(setup);
      for (int c = 0; c < 4; c++) submit(c % cfg.num_sq, c == 0 ? NOP : COPY, 300, host.place(), host.place());
      run_all(4);
      cfg.clk_rst.wait_cycles(500);
      expect_equal("the commands completed after the reset", scoreboard.done.size() - there, 4);
      for (int c = 0; c < 4; c++) begin
        expect_equal("the index of an entry", scoreboard.done[there+c].cq_index, c);
        expect_equal("its phase bit", scoreboard.done[there+c].phase, 1);
        check_destination(scoreboard.done[there+c]);
      end
      check_registers();
      ops.write(regs.INT_STATUS, 4'hf);
      host.stop();
    end
  endtask
endclass

// ARB-05 and ARB-06: only the number of reads keeps a fetch back, and the end of a read lets it start.
// cmd_dma_state_checker.sv has the assertions
class cmd_dma_fetch_waits_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_fetch_waits_vseq)
  function new(string name = "cmd_dma_fetch_waits_vseq"); super.new(name); endfunction

  virtual task body();
    goals.need("a doorbell while 4 data reads were outstanding"); goals.need("the fetch came after the end of a data read");
    host.start(setup);
    for (int round = 0; round < 8; round++) begin
      // 512 bytes from the start of a block are 4 reads, and no other one follows. 2048 bytes need more
      cmd_dma_item first = command(0, round % 2 == 0 ? CRC : COPY, round < 4 ? 512 : 2048, host.place(), host.place());
      cmd_dma_item second = command($urandom_range(0, cfg.num_sq - 1), NOP);
      int unsigned fetches = scoreboard.fetches, since = cfg.clk_rst.cycle;
      random_memory();
      cfg.axi.r_delay_min = 60; cfg.axi.r_delay_max = 60;
      host.submit(first);
      host.ring(0);
      while (bus.reads[1].size() < 4) begin
        @(negedge cfg.clk_rst.clk);
        if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", "4 data reads are never outstanding")
      end
      bus.hold_reads(1, 1'b1);
      host.submit(second);
      host.ring(int'(second.sq));
      goals.hit("a doorbell while 4 data reads were outstanding", bus.reads[1].size() == 4);
      cfg.clk_rst.wait_cycles($urandom_range(20, 40));
      expect_equal("the fetches while 4 data reads are outstanding", scoreboard.fetches, fetches + 1);
      cfg.axi.r_delay_min = 0; cfg.axi.r_delay_max = 0;
      bus.hold_reads(1, 1'b0);
      while (scoreboard.fetches == fetches + 1) begin
        @(negedge cfg.clk_rst.clk);
        if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", "the second fetch does not come")
      end
      goals.hit("the fetch came after the end of a data read", scoreboard.held.size() == 1);
      host.take(2);
      host.wait_idle();
      expect_equal("STATUS", first.status, OK);
      check_destination(first);
    end
    check_registers();
  endtask
endclass

// ERR-04: a data burst in the first cycle after an error. The address of a read waits for its ready, and the response
// of a write waits at a gate. When both end in one cycle, the next read has begun before the engine knows the error.
// Section 6.1 allows this burst. The scoreboard and cmd_dma_state_checker.sv accept none after it
class cmd_dma_err_burst_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_err_burst_vseq)
  function new(string name = "cmd_dma_err_burst_vseq"); super.new(name); endfunction

  localparam string GOAL = "a data burst started in the first cycle after an error";

  task watch();
    bit failed, waited, is_new;
    forever begin
      @(cfg.axi.vif.cb);
      is_new = cfg.axi.vif.cb.arvalid === 1'b1 && !waited && cfg.axi.vif.cb.arid == 1;
      goals.hit(GOAL, failed && is_new);
      failed = cfg.axi.vif.cb.bvalid === 1'b1 && cfg.axi.vif.cb.bready === 1'b1 && cfg.axi.vif.cb.bid == 1 && cfg.axi.vif.cb.bresp[1] === 1'b1;
      waited = cfg.axi.vif.cb.arvalid === 1'b1 && cfg.axi.vif.cb.arready !== 1'b1;
    end
  endtask

  virtual task body();
    goals.need(GOAL);
    random_memory();
    fork watch(); join_none
    host.start(setup);
    repeat (4) for (int later = -3; later <= 3; later++) begin
      cmd_dma_item bad = command($urandom_range(0, cfg.num_sq - 1), COPY, 4096, host.place(), host.place());
      cmd_dma_gate g;
      int unsigned the_end;
      cfg.axi.ranges.delete();
      cfg.axi.answer(bad.dst, bad.dst + 127, an_error(), 1'b0, 1'b1);
      cfg.axi.ready_after_valid = 1'b0; cfg.axi.ar_stall = 0;
      g = bus.gate(1'b1, bad.dst);
      host.submit(bad);
      host.ring(int'(bad.sq));
      while (bus.reads[1].size() == 0) @(negedge cfg.clk_rst.clk);
      cfg.axi.ar_stall = 100;                         // at most one more address is taken, so there is room for others
      wait_closed(g);
      the_end = cfg.clk_rst.cycle + 12;
      fork
        begin before_edge(the_end - ANSWER_EDGES); g.open(); end
        begin before_edge(the_end + later); cfg.axi.ar_stall = 0; end
      join
      wait_ended(g);
      host.take(1);
      host.wait_idle();
      expect_equal("STATUS of the command with the error", bad.status, WRITE_ERROR);
    end
    check_registers();
  endtask
endclass

// INT-09: each error bit with both of its old values and both values of INT_ENABLE, and two bits in one cycle. The
// covergroups cg_int_set and cg_int_two of cmd_dma_state_checker.sv count them
class cmd_dma_irq_set_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_irq_set_vseq)
  function new(string name = "cmd_dma_irq_set_vseq"); super.new(name); endfunction

  // A completion and an error of a fetch at the same edge. The completion sets CPL, or CMD_ERR alone
  task same_cycle(bit cmd_err);
    int          last = cfg.num_sq - 1;
    cmd_dma_gate done, failed;
    bit [3:0]    bits = cmd_err ? 4'b0110 : 4'b0101;
    only_bad();
    setup.count = cmd_err ? 200 : 1; setup.int_enable = 4'hf;
    if (host.setup == null) host.start(setup); else restart();
    ops.write(regs.INT_STATUS, 4'hf);
    done = bus.gate(1'b1, next_entry());
    if (cmd_err) submit(0, CRC, 0); else submit(0, NOP);
    host.ring(0);
    wait_closed(done);
    cfg.axi.answer(next_fetch(last), next_fetch(last) + 31, an_error(), 1'b1, 1'b0);
    failed = bus.gate(1'b0, next_fetch(last));
    submit(last, NOP);
    host.ring(last);
    wait_closed(failed);
    before_edge(cfg.clk_rst.cycle + 4);
    irq_at.delete();
    done.open(); failed.open();
    wait_ended(done); wait_ended(failed);
    cfg.clk_rst.wait_cycles(4);
    goals.hit(cmd_err ? "CMD_ERR and FETCH_ERR in one cycle" : "CPL and FETCH_ERR in one cycle", done.end_cycle == failed.end_cycle);
    expect_between("the cycles from both events to irq", first_irq() - done.end_cycle, 1, 2);
    ops.check(regs.INT_STATUS, bits);
    ops.write(regs.INT_STATUS, 1);
    ops.check(regs.INT_STATUS, bits & 4'b1110);
    host.take(1);
    host.wait_idle();
    check_registers();
  endtask

  // An error of a fetch, one of a command and one of a completion entry, with these old values of their bits
  task three_errors(bit on, bit old);
    only_bad();
    setup.count = 1; setup.int_enable = {4{on}};
    restart();
    if (!old) ops.write(regs.INT_STATUS, 4'hf);
    ops.check(regs.INT_STATUS, old ? 4'hf : 4'h0);
    host.submit(any_ending(0, READ_ERROR));
    run_all(1);
    stop_and_halt(cfg.num_sq - 1);
    ops.check(regs.INT_STATUS, 4'hf);
    expect_equal("irq", cfg.irq.vif.irq, on);
    check_registers();
    goals.hit($sformatf("every bit was set again: old value %0d, INT_ENABLE %0d", old, on));
  endtask

  virtual task body();
    cfg.drops_allowed = 1'b1;
    goals.need("CPL and FETCH_ERR in one cycle"); goals.need("CMD_ERR and FETCH_ERR in one cycle");
    for (int k = 0; k < 4; k++) goals.need($sformatf("every bit was set again: old value %0d, INT_ENABLE %0d", k / 2, k % 2));
    random_memory();
    same_cycle(1'b0);
    same_cycle(1'b1);
    for (int on = 0; on < 2; on++) begin three_errors(on != 0, 1'b0); three_errors(on != 0, 1'b1); end
    only_bad();
    restart();                                        // the commands that are left are dropped
    check_registers();
  endtask
endclass
