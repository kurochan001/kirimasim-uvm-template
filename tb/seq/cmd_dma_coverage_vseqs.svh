// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences for the points of the coverage that no other test reached. Each goal names the case of such a point.

// Resets that hit an output while it is not at its reset value: a valid signal without its ready, PRDATA and
// PSLVERR in the access phase (section 3)
class cmd_dma_reset_hit_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_reset_hit_vseq)
  function new(string name = "cmd_dma_reset_hit_vseq"); super.new(name); endfunction

  // Resets the block for one edge. It begins in the middle of a cycle, and the reset is synchronous, so the
  // values of the pins at this moment are those that the edge of the reset samples
  task reset_now();
    cfg.clk_rst.reset(1);
    @(negedge cfg.clk_rst.clk);
    expect_equal("ARVALID, AWVALID, WVALID, irq and PSLVERR after the reset", {cfg.axi.vif.arvalid, cfg.axi.vif.awvalid, cfg.axi.vif.wvalid, cfg.irq.vif.irq, cfg.apb.vif.pslverr}, 0);
    expect_equal("PRDATA after the reset", cfg.apb.vif.prdata, 0);
    expect_equal("PREADY after the reset", cfg.apb.vif.pready, 1);
    regs.reset();
    cfg.axi.ar_stall = 0; cfg.axi.aw_stall = 0; cfg.axi.w_stall = 0;
  endtask

  // The block works again from an empty state: the first entry has the index 0 and the phase 1
  task work_again();
    int there = scoreboard.done.size();
    host.start(setup);
    for (int n = 0; n < cfg.num_sq; n++) host.submit(command(n, COPY, 40, host.place(), host.place()));
    run_all(cfg.num_sq);
    expect_equal("the commands completed after the reset", scoreboard.done.size() - there, cfg.num_sq);
    expect_equal("the index of the first completion entry", scoreboard.done[there].cq_index, 0);
    expect_equal("its phase bit", scoreboard.done[there].phase, 1);
    for (int n = there; n < scoreboard.done.size(); n++) check_destination(scoreboard.done[n]);
    check_registers();
  endtask

  // The reset comes at the edge that would end the access phase
  task in_access(string goal, bit write, bit [31:0] offset, bit [31:0] wdata = 0);
    apb_item t = apb_item::type_id::create("t");
    t.write = write; t.addr = offset; t.strb = write ? 4'hf : 4'h0; t.wdata = wdata;
    fork
      begin start_item(t, -1, p_sequencer.apb); finish_item(t); end
      begin
        int unsigned since = cfg.clk_rst.cycle;
        do begin
          @(negedge cfg.clk_rst.clk);
          if (cfg.clk_rst.cycle - since > 100) `uvm_fatal("HANG", "the access phase does not come")
        end while (cfg.apb.vif.penable !== 1'b1);
        case (goal)
          "PRDATA":  goals.hit("a reset with PRDATA not 0", cfg.apb.vif.prdata != 0);
          "PSLVERR": goals.hit("a reset with PSLVERR 1", cfg.apb.vif.pslverr === 1'b1);
          default:   goals.hit("a reset at the end of a write", cfg.apb.vif.pwrite === 1'b1 && cfg.apb.vif.pslverr === 1'b0);
        endcase
        reset_now();
      end
    join
    expect_equal("the access was ended by the reset", t.was_reset, 1);
  endtask

  // The reset comes while a valid signal waits for its ready
  task in_wait(string channel, cmd_dma_item t);
    int unsigned since;
    bit          waiting = 1'b0;
    host.start(setup);
    host.submit(t);
    case (channel)
      "ARVALID of a fetch":           cfg.axi.ar_stall = 100;
      "AWVALID", "AWVALID of an entry": cfg.axi.aw_stall = 100;
      "WVALID":                       cfg.axi.w_stall = 100;
      default: ;
    endcase
    host.ring(int'(t.sq));
    if (channel == "ARVALID of a data read") begin wait_held(1); cfg.axi.ar_stall = 100; end
    since = cfg.clk_rst.cycle;
    while (!waiting) begin
      @(negedge cfg.clk_rst.clk);
      case (channel)
        "ARVALID of a fetch":     waiting = cfg.axi.vif.arvalid === 1'b1 && cfg.axi.vif.arready === 1'b0 && cfg.axi.vif.arid == 0;
        "ARVALID of a data read": waiting = cfg.axi.vif.arvalid === 1'b1 && cfg.axi.vif.arready === 1'b0 && cfg.axi.vif.arid != 0;
        "AWVALID":                waiting = cfg.axi.vif.awvalid === 1'b1 && cfg.axi.vif.awready === 1'b0 && cfg.axi.vif.awid != 0;
        "AWVALID of an entry":    waiting = cfg.axi.vif.awvalid === 1'b1 && cfg.axi.vif.awready === 1'b0 && cfg.axi.vif.awid == 0;
        default:                  waiting = cfg.axi.vif.wvalid === 1'b1 && cfg.axi.vif.wready === 1'b0;
      endcase
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", {"no wait of ", channel})
    end
    goals.hit({"a reset during a wait of ", channel});
    reset_now();
  endtask

  virtual task body();
    string channels[5] = '{"ARVALID of a fetch", "ARVALID of a data read", "AWVALID", "AWVALID of an entry", "WVALID"};
    cfg.drops_allowed = 1'b1;
    foreach (channels[k]) goals.need({"a reset during a wait of ", channels[k]});
    goals.need("a reset with PRDATA not 0"); goals.need("a reset with PSLVERR 1"); goals.need("a reset at the end of a write");
    in_access("PRDATA", 1'b0, 32'(regs.ID.get_offset()));
    work_again();
    in_access("PSLVERR", 1'b0, 32'h01c);             // no register there (section 4.2)
    work_again();
    // The write takes effect at this edge, and so does the reset. Section 3 names the state after it
    in_access("write", 1'b1, 32'(regs.INT_ENABLE.get_offset()), 32'hf);
    ops.check(regs.INT_ENABLE, 0);
    work_again();
    host.stop();
    foreach (channels[k]) begin
      in_wait(channels[k], command($urandom_range(0, cfg.num_sq - 1), channels[k] == "AWVALID of an entry" ? NOP : COPY, 4096, host.place(), host.place()));
      work_again();
      host.stop();
    end
  endtask
endclass

// REG-LIMITS: the registers of section 4.3 on both sides of their limits, in and out of the time for a write
class cmd_dma_reg_limits_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_reg_limits_vseq)
  function new(string name = "cmd_dma_reg_limits_vseq"); super.new(name); endfunction

  uvm_reg    settings[$];          // the registers that can change only while CTRL.ENABLE and STATUS.BUSY are 0
  bit [31:0] others[$];            // a legal value for each, other than the one that it has

  task legal(uvm_reg rg, bit [31:0] value);
    ops.write(rg, value);
    ops.check(rg, value);
  endtask

  // A refused write changes nothing
  task illegal(uvm_reg rg, bit [31:0] value);
    bit [31:0] old;
    ops.read(rg, old);
    cfg.apb.err_mode = APB_ERR_EXPECTED;
    ops.write(rg, value, 1'b1);
    cfg.apb.err_mode = APB_ERR_UNEXPECTED;
    ops.check(rg, old);
  endtask

  task all_refused(string when_written);
    foreach (settings[k]) begin
      bit [31:0] old;
      ops.read(settings[k], old);
      illegal(settings[k], others[k]);
      goals.hit({settings[k].get_name(), " refused ", when_written}, old != others[k]);
    end
  endtask

  virtual task body();
    bit [31:0] sizes_legal[2] = '{2, 256}, sizes_illegal[4] = '{0, 1, 257, 511};
    bit [31:0] enable, status;
    settings.push_back(regs.ARB);          others.push_back(32'h1);
    settings.push_back(regs.INT_COALESCE); others.push_back(32'h0064_0007);
    settings.push_back(regs.CQ_BASE);      others.push_back(32'h0050_0000);
    settings.push_back(regs.CQ_SIZE);      others.push_back(32'd77);
    for (int n = 0; n < cfg.num_sq; n++) begin
      settings.push_back(regs.SQ_BASE[n]);   others.push_back(32'h0051_0000 + 32'(32'h1_0000 * n));
      settings.push_back(regs.SQ_SIZE[n]);   others.push_back(32'(33 + n));
      settings.push_back(regs.SQ_WEIGHT[n]); others.push_back(32'(5 + n));
    end
    foreach (settings[k]) begin
      goals.need({settings[k].get_name(), " refused while CTRL.ENABLE is 1"});
      goals.need({settings[k].get_name(), " refused while only STATUS.BUSY is 1"});
      goals.need({settings[k].get_name(), " changed while both are 0"});
    end
    goals.need("CTRL.ENABLE refused while only STATUS.BUSY is 1"); goals.need("SQ_TAIL refused while only STATUS.BUSY is 1");
    goals.need("CQ_HEAD refused while both are 0"); goals.need("CQ_HEAD accepted while only STATUS.BUSY is 1");

    // While CTRL.ENABLE and STATUS.BUSY are 0: the values alone decide
    legal(regs.INT_COALESCE, 32'h0000_0001);
    legal(regs.INT_COALESCE, 32'hffff_00ff);
    illegal(regs.INT_COALESCE, 32'h0064_0000);               // COUNT is 0, and TIMEOUT alone would be legal
    illegal(regs.CQ_HEAD, 0);
    goals.hit("CQ_HEAD refused while both are 0");
    foreach (sizes_legal[k]) begin
      legal(regs.CQ_SIZE, sizes_legal[k]);
      for (int n = 0; n < cfg.num_sq; n++) legal(regs.SQ_SIZE[n], sizes_legal[k]);
    end
    foreach (sizes_illegal[k]) begin
      illegal(regs.CQ_SIZE, sizes_illegal[k]);
      for (int n = 0; n < cfg.num_sq; n++) illegal(regs.SQ_SIZE[n], sizes_illegal[k]);
    end
    for (int n = 0; n < cfg.num_sq; n++) begin
      legal(regs.SQ_WEIGHT[n], 1); legal(regs.SQ_WEIGHT[n], 15); illegal(regs.SQ_WEIGHT[n], 0);
      illegal(regs.SQ_TAIL[n], 0);
    end

    // While CTRL.ENABLE is 1. The queues are off, so that a doorbell starts nothing
    setup.sq_enable = '0; setup.cq_entries = 2;
    host.start(setup);
    ops.check(regs.STATUS, 0);
    all_refused("while CTRL.ENABLE is 1");
    illegal(regs.CQ_HEAD, 2);                                // the index after the last one
    for (int n = 0; n < cfg.num_sq; n++) begin
      illegal(regs.SQ_TAIL[n], 32'(setup.sq_entries[n]));
      ops.write(regs.SQ_TAIL[n], 32'(setup.sq_entries[n] - 1));
      ops.write(regs.SQ_TAIL[n], 0);
    end
    ops.write(regs.CTRL, 1);                                 // no change from 0 to 1, so it is accepted
    ops.check(regs.CTRL, 1);

    // While STATUS.BUSY alone is 1: the second entry waits for room until CQ_HEAD is written
    setup.sq_enable = '1;
    restart();
    repeat (2) submit(0, NOP);
    host.ring(0);
    wait_done(scoreboard.done.size() + 1);
    wait_held(1);
    ops.write(regs.CTRL, 0);
    ops.read(regs.CTRL, enable);
    ops.read(regs.STATUS, status);
    expect_equal("CTRL and STATUS with an entry that waits", {enable, status}, {32'h0, 32'h3});
    all_refused("while only STATUS.BUSY is 1");
    illegal(regs.CTRL, 1);
    goals.hit("CTRL.ENABLE refused while only STATUS.BUSY is 1");
    for (int n = 0; n < cfg.num_sq; n++) illegal(regs.SQ_TAIL[n], 0);
    goals.hit("SQ_TAIL refused while only STATUS.BUSY is 1");
    ops.check(regs.STATUS, 32'h3);                           // it was so for all of these writes
    host.take(1);                                            // this writes CQ_HEAD, and the second entry follows
    goals.hit("CQ_HEAD accepted while only STATUS.BUSY is 1");
    host.take(1, 1'b0);
    host.wait_idle();                                        // from here on a write of CQ_HEAD is refused again
    illegal(regs.CQ_HEAD, 0);
    check_registers();

    // Both are 0 again, and the same values are accepted
    foreach (settings[k]) begin
      legal(settings[k], others[k]);
      goals.hit({settings[k].get_name(), " changed while both are 0"});
    end
  endtask
endclass

// AXI-09: each response for each kind of burst. OKAY and EXOKAY are a success (section 2.3)
class cmd_dma_resp_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_resp_vseq)
  function new(string name = "cmd_dma_resp_vseq"); super.new(name); endfunction

  string       kinds[4] = '{"a fetch", "a data read", "a data write", "a completion entry"};     // as in ERR_INFO.PLACE
  string       names[4] = '{"OKAY", "EXOKAY", "SLVERR", "DECERR"};
  int unsigned seen[4][4];         // handshakes at the pins, by response and kind

  task watch();
    forever begin
      @(cfg.axi.vif.cb);
      if (cfg.axi.vif.cb.rvalid === 1'b1 && cfg.axi.vif.cb.rready === 1'b1) seen[cfg.axi.vif.cb.rresp][cfg.axi.vif.cb.rid == 0 ? 0 : 1]++;
      if (cfg.axi.vif.cb.bvalid === 1'b1 && cfg.axi.vif.cb.bready === 1'b1) seen[cfg.axi.vif.cb.bresp][cfg.axi.vif.cb.bid == 0 ? 3 : 2]++;
    end
  endtask

  // One command, with this response for one kind of burst and OKAY for the others. The kind 4 stands for all four
  task run_one(bit [7:0] opcode, int kind, bit [1:0] resp);
    int          n = $urandom_range(0, cfg.num_sq - 1), there = scoreboard.done.size(), others = 0, before_it[4];
    bit          fails = resp inside {SLVERR, DECERR};
    cmd_dma_item t = command(n, opcode, $urandom_range(1, 600), host.place(8 * $urandom_range(0, 511)), host.place(8 * $urandom_range(0, 511)));
    bit [31:0]   from[4], to[4];
    from[0] = next_fetch(n); to[0] = from[0] + 31;
    from[1] = t.src;         to[1] = t.src + 32'(t.len) - 1;
    from[2] = t.dst;         to[2] = t.dst + 32'(t.len) - 1;
    from[3] = next_entry();  to[3] = from[3] + 15;
    cfg.axi.ranges.delete();
    for (int k = 0; k < 4; k++) if (kind == k || kind == 4) cfg.axi.answer(from[k], to[k], resp, k < 2, k >= 2);
    for (int k = 0; k < 4; k++) before_it[k] = int'(seen[resp][k]);
    host.submit(t);
    if (fails && kind inside {0, 3}) begin host.ring(n); wait_bits(kind == 0 ? 4'b0100 : 4'b1000); host.wait_idle(); end
    else run_all(1);
    // What the engine does with it: chapter 6 for an error, and nothing for the others
    expect_equal("the completions", scoreboard.done.size() - there, fails && kind inside {0, 3} ? 0 : 1);
    if (scoreboard.done.size() > there) expect_equal({"STATUS of ", t.convert2string()}, t.status, !fails ? OK : kind == 1 ? READ_ERROR : WRITE_ERROR);
    if (!fails) begin
      check_destination(t);
      ops.check(regs.INT_STATUS, 4'b0001);
      ops.check(regs.ERR_INFO, 0, 32'h3);                    // the other fields keep the error before
      ops.check(regs.STATUS, 0);
    end else begin
      // Each beat of a read has the error, and each burst. The later ones set OVERFLOW
      ops.check(regs.INT_STATUS, kind == 0 ? 4'b0100 : kind == 3 ? 4'b1000 : 4'b0011);
      ops.check(regs.ERR_INFO, {18'h0, 2'(n), 2'b00, resp, 2'b00, 2'(kind), 4'h1}, 32'hffff_fffd);
      ops.check(regs.ERR_ADDR, from[kind]);
      ops.check(regs.STATUS, kind == 3 ? 32'h4 : 32'h0);
      ops.check(regs.SQ_STATUS[n], kind == 0 ? 1 : 0);
    end
    check_registers();
    for (int k = 0; k < 4; k++) if (k != kind) others += int'(seen[resp][k]) - before_it[k];
    if (kind == 4) foreach (kinds[k]) goals.hit({names[resp], " for every burst, ", kinds[k]}, int'(seen[resp][k]) > before_it[k]);
    else goals.hit({names[resp], " for ", kinds[kind]}, int'(seen[resp][kind]) > before_it[kind] && (resp == OKAY || others == 0));
    cfg.axi.ranges.delete();
    ops.write(regs.ERR_INFO, 32'h3);
    ops.write(regs.INT_STATUS, 4'hf);
    if (fails && kind inside {0, 3}) restart();
  endtask

  virtual task body();
    cfg.drops_allowed = 1'b1;                                // an error of a completion write drops its command
    foreach (kinds[k]) begin
      foreach (names[resp]) goals.need({names[resp], " for ", kinds[k]});
      goals.need({"EXOKAY for every burst, ", kinds[k]});
    end
    fork watch(); join_none
    random_memory();
    host.start(setup);
    foreach (names[resp]) foreach (kinds[k]) run_one(COPY, k, 2'(resp));
    for (int opcode = NOP; opcode <= CRC; opcode++) run_one(8'(opcode), 4, EXOKAY);
  endtask
endclass

// INT-04 and INT-05 with INT_ENABLE.CPL at 1: the pairs of COUNT and TIMEOUT at their limits and between them
class cmd_dma_irq_mix_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_irq_mix_vseq)
  function new(string name = "cmd_dma_irq_mix_vseq"); super.new(name); endfunction

  function string goal(bit by_timer, int count, int timeout);
    return $sformatf("CPL by the %0s, COUNT %0s, TIMEOUT %0s", by_timer ? "timer" : "count", count == 1 ? "1" : count == 255 ? "255" : "2 to 254",
                     timeout == 0 ? "0" : timeout == 1 ? "1" : timeout == 65535 ? "65535" : "2 to 65534");
  endfunction

  task begin_with(int count, int timeout);
    setup.count = count; setup.timeout = timeout;
    if (host.setup == null) host.start(setup); else restart();
    ops.write(regs.INT_STATUS, 4'hf);
    expect_equal("irq before the first completion", cfg.irq.vif.irq, 0);
  endtask

  // The last of COUNT completions sets the bit, 1 or 2 cycles after its handshake, and the one before does not
  task by_count(int count, int timeout);
    int          there;
    int unsigned rise, first, last;
    begin_with(count, timeout);
    there = scoreboard.done.size();
    if (count > 1) begin
      repeat (count - 1) submit(0, NOP);
      host.ring(0);
      wait_done(there + count - 1);
      host.take(count - 1);
      cfg.clk_rst.wait_cycles(3);
      ops.check(regs.INT_STATUS, 0);
      expect_equal("irq one completion before the count", cfg.irq.vif.irq, 0);
    end
    submit(cfg.num_sq - 1, NOP);
    host.ring(cfg.num_sq - 1);
    wait_irq(rise, 500);
    first = scoreboard.done[there].done_cycle;
    last = scoreboard.done[scoreboard.done.size()-1].done_cycle;
    expect_equal("the completions at the rise of irq", scoreboard.done.size() - there, count);
    expect_between("the cycles from the last completion to irq", rise - last, 1, 2);
    goals.hit(goal(1'b0, count, timeout), scoreboard.done.size() - there == count && (timeout == 0 || last - first < timeout));
    host.take(1);
    host.wait_idle();
    ops.write(regs.INT_STATUS, 4'h1);
    // The count is 0 again, so the timer of the first completion sets nothing
    if (timeout > 0 && timeout < 1000) cfg.clk_rst.wait_cycles(timeout + 10);
    ops.check(regs.INT_STATUS, 0);
  endtask

  // One completion, fewer than COUNT: the timer sets the bit
  task by_timer(int count, int timeout);
    int          there;
    int unsigned rise;
    begin_with(count, timeout);
    there = scoreboard.done.size();
    submit(0, NOP);
    host.ring(0);
    wait_irq(rise, timeout + 500);
    expect_equal("the completions at the rise of irq", scoreboard.done.size() - there, 1);
    expect_between("the cycles from the completion to the end of the timer", rise - scoreboard.done[there].done_cycle, timeout, timeout + 2);
    goals.hit(goal(1'b1, count, timeout));
    cfg.clk_rst.wait_cycles(3);
    host.take(1);
    host.wait_idle();
    ops.write(regs.INT_STATUS, 4'h1);
    ops.check(regs.INT_STATUS, 0);
  endtask

  virtual task body();
    int some;
    // COUNT above 1 with TIMEOUT 1 is not here: two completions are further apart than this timer runs
    goals.need(goal(1'b0, 1, 0)); goals.need(goal(1'b0, 1, 1)); goals.need(goal(1'b0, 1, 2)); goals.need(goal(1'b0, 1, 65535));
    goals.need(goal(1'b0, 2, 0)); goals.need(goal(1'b0, 2, 2)); goals.need(goal(1'b0, 2, 65535));
    goals.need(goal(1'b0, 255, 0)); goals.need(goal(1'b0, 255, 2)); goals.need(goal(1'b0, 255, 65535));
    goals.need(goal(1'b1, 2, 1)); goals.need(goal(1'b1, 2, 2)); goals.need(goal(1'b1, 2, 65535));
    setup.int_enable = 4'h1; setup.cq_entries = 256;
    foreach (setup.sq_entries[n]) setup.sq_entries[n] = 256;
    by_count(1, 0); by_count(1, 1); by_count(1, $urandom_range(2, 200)); by_count(1, 65535);
    some = $urandom_range(2, 254);
    by_count(some, 0); by_count(some, $urandom_range(10000, 65534)); by_count(some, 65535);
    by_count(255, 0); by_count(255, $urandom_range(10000, 65534)); by_count(255, 65535);
    by_timer($urandom_range(2, 254), 1); by_timer($urandom_range(2, 254), $urandom_range(2, 300)); by_timer($urandom_range(2, 254), 65535);
    check_registers();
  endtask
endclass

// INT-06: a second completion in each cycle around the one in which the timer sets the count to 0
class cmd_dma_irq_race_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_irq_race_vseq)
  function new(string name = "cmd_dma_irq_race_vseq"); super.new(name); endfunction

  localparam int    TIMEOUT = 50;
  localparam string PENDING = "tb_top.u_dut.u_irq.pending_q";   // the pins do not show the count (section 5.8)
  int unsigned count_at[int unsigned];     // the count after each edge
  int          counted, ends;              // edges from the first completion to its count, and to the end of its timer

  task follow_count();
    uvm_hdl_data_t value;
    forever begin
      @(negedge cfg.clk_rst.clk);
      if (!uvm_hdl_read(PENDING, value)) `uvm_fatal("COUNT", {"the test cannot read ", PENDING})
      count_at[cfg.clk_rst.cycle - 1] = value[31:0];
    end
  endtask

  // The edges at which irq is seen to rise
  function void rises(int unsigned from, int unsigned to, ref int unsigned at[$]);
    at.delete();
    for (int unsigned now = from; now <= to; now++)
      if (irq_at.exists(now) && irq_at.exists(now - 1) && irq_at[now] && !irq_at[now-1]) at.push_back(now);
  endfunction

  function string goal(int count, int moment);
    string when_counted = moment == 0 ? "in the cycle in which the timer ends" : $sformatf("%0d cycles %0s the end of the timer", moment < 0 ? -moment : moment, moment < 0 ? "before" : "after");
    return $sformatf("COUNT %0d: a completion %0s", count, when_counted);
  endfunction

  // distance: the cycles from the first completion to the second, 0 for no second one
  task one_case(int count, int distance);
    int          there, d;
    int unsigned first, second, last, at[$];
    cmd_dma_gate g;
    setup.count = count; setup.timeout = TIMEOUT; setup.int_enable = 4'h1;
    restart();
    ops.write(regs.INT_STATUS, 4'hf);
    there = scoreboard.done.size();
    if (distance > 0) g = bus.gate(1'b1, next_entry() + 16);
    irq_at.delete(); count_at.delete();
    submit(0, NOP);
    if (distance > 0) submit(0, NOP);
    host.ring(0);
    wait_done(there + 1);
    first = scoreboard.done[there].done_cycle;
    if (distance > 0) begin
      wait_closed(g);
      before_edge(first + distance - ANSWER_EDGES);
      g.open();
      wait_ended(g);
      second = g.end_cycle;
    end
    last = distance > 0 ? second : first;
    d = int'(second) - int'(first);
    // The first event is over, and the bit is cleared before another timer can end
    before_edge((last > first + TIMEOUT ? last : first + TIMEOUT) + 6);
    ops.write(regs.INT_STATUS, 4'h1);
    before_edge(last + TIMEOUT + 20);
    rises(first, last + TIMEOUT + 10, at);
    if (distance == 0) begin
      expect_equal("the interrupts of one completion", at.size(), 1);
      if (at.size() > 0) expect_between("the cycles of the timer", at[0] - first, TIMEOUT, TIMEOUT + 2);
      counted = 0; ends = 0;
      for (int unsigned now = first; now <= first + TIMEOUT + 5; now++) if (count_at.exists(now)) begin
        if (counted == 0 && count_at[now] == 1) counted = int'(now - first) + 1;
        if (counted != 0 && ends == 0 && count_at[now] == 0) ends = int'(now - first) + 1;
      end
      if (counted == 0 || ends == 0) `uvm_fatal("COUNT", "the count of one completion does not go to 1 and back to 0")
    end else begin
      // Section 5.8: before TIMEOUT cycles the second completion belongs to the first event, after TIMEOUT + 2 it
      // starts a timer of its own, and in between both are right. Then the number of interrupts says which it was
      bit alone = at.size() == 2;
      int moment = (int'(second) + counted) - (int'(first) + ends);
      if (at.size() != 1 && at.size() != 2) `uvm_error("EXPECT", $sformatf("%0d interrupts for two completions %0d cycles apart, COUNT %0d", at.size(), d, count))
      else begin
        if (d < TIMEOUT) expect_equal($sformatf("the interrupts of two completions %0d cycles apart, COUNT %0d", d, count), at.size(), 1);
        if (d > TIMEOUT + 2) expect_equal($sformatf("the interrupts of two completions %0d cycles apart, COUNT %0d", d, count), at.size(), 2);
        if (alone || count > 2) expect_between("the cycles of the timer", at[0] - first, TIMEOUT, TIMEOUT + 2);
        else expect_between("the cycles from the completion that reaches the count to irq", longint'(at[0]) - longint'(second), 1, 2);
        if (alone) expect_between("the cycles of the timer of the second completion", at[1] - second, TIMEOUT, TIMEOUT + 2);
      end
      if (moment >= -3 && moment <= 3) goals.hit(goal(count, moment));
    end
    host.take(distance > 0 ? 2 : 1);
    host.wait_idle();
  endtask

  virtual task body();
    int counts[2] = '{255, 2};
    foreach (counts[c]) for (int moment = -3; moment <= 3; moment++) goals.need(goal(counts[c], moment));
    fork follow_count(); join_none
    host.start(setup);
    foreach (counts[c]) begin
      one_case(counts[c], 0);
      for (int moment = -3; moment <= 3; moment++) one_case(counts[c], ends - counted + moment);
    end
    // The scoreboard cannot know which side of the timer a completion was on. An enable sets both counts to 0
    setup = cmd_dma_setup::type_id::create("setup");
    restart();
    same_state();
  endtask
endclass

// LOG-05: an error of a read, one of a write and the write that clears VALID, in one cycle and around it
class cmd_dma_log_race_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_log_race_vseq)
  function new(string name = "cmd_dma_log_race_vseq"); super.new(name); endfunction

  string pairs[2] = '{"a data read and a data write", "a fetch and a completion entry"};

  function string goal(int pair, int later_clear);
    return {"errors of ", pairs[pair], " in one cycle, with ", later_clear == 0 ? "the clear in it" : later_clear < 0 ? "VALID 0" : "VALID 1"};
  endfunction

  // What the log has to hold, by section 6.5: in each cycle first the clear, then the read, then the write
  function void work_out(int unsigned read_end, int unsigned write_end, bit [31:0] cleared, bit [31:0] read_word, bit [31:0] read_at, bit [31:0] write_word, bit [31:0] write_at,
                         ref bit [31:0] word, ref bit [31:0] address);
    int unsigned from = read_end < write_end ? read_end : write_end, to = read_end > write_end ? read_end : write_end;
    if (write_cycle < from) from = write_cycle;
    if (write_cycle > to) to = write_cycle;
    for (int unsigned now = from; now <= to; now++) begin
      if (now == write_cycle) word &= ~(cleared & 32'h3);
      if (now == read_end)  begin if (word[0]) word[1] = 1'b1; else begin word = read_word | (word & 32'h2); address = read_at; end end
      if (now == write_end) begin if (word[0]) word[1] = 1'b1; else begin word = write_word | (word & 32'h2); address = write_at; end end
    end
  endfunction

  // later_write, later_clear: the cycles from the end of the read
  task one_case(int pair, int later_write, int later_clear, output bit exact);
    int          n = $urandom_range(0, cfg.num_sq - 1), m = pair == 0 ? n : (n + 1) % cfg.num_sq;   // the queue of the write and of the read
    bit [1:0]    read_resp = an_error(), write_resp = an_error();
    bit [31:0]   at, read_at, write_at, word, address, cleared = $urandom_range(0, 1) != 0 ? 32'h1 : 32'h3;
    int unsigned the_end;
    cmd_dma_gate r, w;
    // An error that is in the log already
    cfg.axi.ranges.delete();
    ops.write(regs.ERR_INFO, 32'h3);
    host.submit(failing($urandom_range(1, 2), n, an_error(), at));
    run_all(1);
    ops.write(regs.INT_STATUS, 4'hf);
    ops.read(regs.ERR_INFO, word);
    ops.read(regs.ERR_ADDR, address);
    expect_equal("VALID and OVERFLOW before the errors", word[1:0], 2'b01);
    cfg.axi.ranges.delete();
    if (pair == 0) begin
      int          burst = $urandom_range(0, 28), beat = $urandom_range(0, 15);
      cmd_dma_item t = command(n, COPY, 4096, host.place(128 * $urandom_range(0, 31)), host.place(128 * $urandom_range(0, 31)));
      write_at = t.dst + 32'(128 * burst);
      read_at = t.src + 32'(128 * (burst + $urandom_range(1, 2)));
      cfg.axi.answer(read_at + 32'(8 * beat), read_at + 32'(8 * beat + 7), read_resp, 1'b1, 1'b0);
      cfg.axi.answer(write_at, write_at + 127, write_resp, 1'b0, 1'b1);
      r = bus.gate(1'b0, read_at);
      w = bus.gate(1'b1, write_at);
      host.submit(t);
      host.ring(n);
    end else begin
      int beat = $urandom_range(0, 3);
      write_at = next_entry();
      read_at = next_fetch(m);
      cfg.axi.answer(read_at + 32'(8 * beat), read_at + 32'(8 * beat + 7), read_resp, 1'b1, 1'b0);
      cfg.axi.answer(write_at, write_at + 15, write_resp, 1'b0, 1'b1);
      r = bus.gate(1'b0, read_at);
      w = bus.gate(1'b1, write_at);
      submit(n, NOP);
      host.ring(n);
      wait_held(1);                  // the other fetch comes while the entry of this command waits for its response
      submit(m, NOP);
      host.ring(m);
    end
    wait_closed(r);
    wait_closed(w);
    the_end = cfg.clk_rst.cycle + 12;
    fork
      begin before_edge(the_end - ANSWER_EDGES); r.open(); end
      begin before_edge(the_end + later_write - ANSWER_EDGES); w.open(); end
      begin before_edge(the_end + later_clear - WRITE_EDGES); ops.write(regs.ERR_INFO, cleared); end
    join
    wait_ended(r);
    wait_ended(w);
    cfg.clk_rst.wait_cycles(8);
    work_out(r.end_cycle, w.end_cycle, cleared, log_word(pair == 0 ? 1 : 0, m, read_resp, 1'b0, 1'b1), read_at, log_word(pair == 0 ? 2 : 3, n, write_resp, 1'b0, 1'b1), write_at, word, address);
    ops.check(regs.ERR_INFO, word);
    ops.check(regs.ERR_ADDR, address);
    if (r.end_cycle == w.end_cycle && write_cycle == r.end_cycle) expect_equal("VALID and OVERFLOW after all three in one cycle", word[1:0], 2'b11);       // section 6.5
    exact = later_write == 0 && r.end_cycle == w.end_cycle && (later_clear == 0 ? write_cycle == r.end_cycle : later_clear < 0 ? write_cycle < r.end_cycle : write_cycle > r.end_cycle);
    goals.hit(goal(pair, later_clear), exact);
    if (pair == 0) begin
      host.take(1);
      host.wait_idle();
      expect_equal("STATUS of the COPY", scoreboard.done[scoreboard.done.size()-1].status, READ_ERROR);
    end else begin
      // Sections 6.3 and 6.4: the queue of the fetch is stopped, and the engine has halted
      ops.check(regs.INT_STATUS, 4'b1100);
      ops.check(regs.STATUS, 32'h4);
      ops.check(regs.SQ_STATUS[m], 1);
      cfg.axi.ranges.delete();
      restart();
    end
  endtask

  virtual task body();
    bit exact;
    cfg.drops_allowed = 1'b1;          // an error of a completion write drops its command
    foreach (pairs[p]) for (int clear = -1; clear <= 1; clear++) goals.need(goal(p, clear));
    host.start(setup);
    // READY of the engine may move an end, so each of these is tried again until it was right
    foreach (pairs[p]) for (int clear = -1; clear <= 1; clear++) for (int attempt = 0; attempt < 6; attempt++) begin
      random_memory();
      cfg.axi.reorder = 1'b0; cfg.axi.interleave = 1'b0;
      one_case(p, 0, clear, exact);
      if (exact) break;
    end
    foreach (pairs[p]) begin one_case(p, -1, 0, exact); one_case(p, 1, 0, exact); end      // the write one cycle before and after the read
    same_state();
  endtask
endclass

// DATA-01 with the fastest memory: transfers whose bursts follow each other without a pause. A first burst of one
// beat ends early, and makes room for one more
class cmd_dma_split_fast_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_split_fast_vseq)
  function new(string name = "cmd_dma_split_fast_vseq"); super.new(name); endfunction

  int unsigned reads[$], writes[$];        // the handshakes of the addresses of the data bursts

  task watch();
    forever begin
      @(cfg.axi.vif.cb);
      if (cfg.axi.vif.cb.arvalid === 1'b1 && cfg.axi.vif.cb.arready === 1'b1 && cfg.axi.vif.cb.arid != 0) reads.push_back(cfg.axi.vif.cb.cycle);
      if (cfg.axi.vif.cb.awvalid === 1'b1 && cfg.axi.vif.cb.awready === 1'b1 && cfg.axi.vif.cb.awid != 0) writes.push_back(cfg.axi.vif.cb.cycle);
    end
  endtask

  // The splitter has the next burst ready while the one before waits at the pins. So the addresses of all the
  // bursts but the last one show at the pins that it did not pause
  function string goal(bit write, int count);
    return $sformatf("a %0s of %0d bursts, the first %0d addresses in %0d cycles", write ? "write" : "read", count, count - 1, count - 1);
  endfunction

  function void judge(bit write, int count, ref int unsigned at[$]);
    expect_equal(write ? "the write bursts" : "the read bursts", at.size(), count);
    if (at.size() == count && count > 1 && count <= (write ? 3 : 6)) goals.hit(goal(write, count), at[count-2] - at[0] == count - 2);
    at.delete();
  endfunction

  virtual task body();
    for (int count = 3; count <= 6; count++) goals.need(goal(1'b0, count));
    goals.need(goal(1'b1, 3));
    setup.sq_entries[0] = 4;
    fork watch(); join_none
    host.start(setup);
    for (int count = 3; count <= 9; count++) for (int opcode = COPY; opcode <= CRC; opcode++) for (int head = 1; head <= 2; head++) begin
      // `head` beats up to the boundary, then bursts of 16 beats, and at the end one of 1 to 16 beats
      int          len = 8 * head + 128 * (count - 2) + $urandom_range(1, 128), at = 4096 - 8 * head;
      cmd_dma_item t = command(0, 8'(opcode), len, host.place(at), host.place(at));
      host.submit(t);
      run_all(1);
      check_destination(t);
      if (t.reads()) judge(1'b0, count, reads);
      if (t.writes()) judge(1'b1, count, writes);
    end
    check_registers();
  endtask
endclass

// ARB-01 and ARB-02 with every set of queues that have commands, and random amounts
class cmd_dma_arb_sets_vseq extends cmd_dma_arb_vseq;
  `uvm_object_utils(cmd_dma_arb_sets_vseq)
  function new(string name = "cmd_dma_arb_sets_vseq"); super.new(name); endfunction

  function string goal(int n, bit weighted, int rivals);
    return $sformatf("a fetch from queue %0d with %0d queues eligible, %0s", n, rivals, weighted ? "weighted" : "round robin");
  endfunction

  virtual task body();
    for (int n = 0; n < cfg.num_sq; n++) for (int weighted = 0; weighted < 2; weighted++) for (int rivals = 1; rivals <= cfg.num_sq; rivals++) goals.need(goal(n, weighted != 0, rivals));
    // Each queue of each set is once the first one. It gets a weight above 2, so that its turn goes on when the
    // others get their commands
    for (int weighted = 0; weighted < 2; weighted++) for (int set = 1; set < 2 ** cfg.num_sq; set++) for (int first = 0; first < cfg.num_sq; first++) begin
      int counts[4] = '{0, 0, 0, 0}, start = scoreboard.done.size();
      if (!set[first]) continue;
      for (int n = 0; n < cfg.num_sq; n++) begin
        if (set[n]) counts[part(n)] = $urandom_range(2, 4);
        setup.weight[n] = 4'(n == first ? $urandom_range(4, 15) : $urandom_range(0, 2) == 0 ? 1 : $urandom_range(1, 15));
      end
      begin_with(weighted != 0);
      run_order(counts, first);
      for (int k = start; k < scoreboard.done.size(); k++) goals.hit(goal(int'(scoreboard.done[k].sq), scoreboard.done[k].weighted, scoreboard.done[k].rivals));
    end
    check_registers();
  endtask
endclass

// ERR-07: an error of a fetch after a disable, of the engine or of its queue. The other places of an error after a
// disable of the engine are here too, and a command that is held behind an invalid one
class cmd_dma_err_late_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_err_late_vseq)
  function new(string name = "cmd_dma_err_late_vseq"); super.new(name); endfunction

  string places[4] = '{"a fetch", "a data read", "a data write", "a completion entry"};     // as in ERR_INFO.PLACE

  task clear_log();
    cfg.axi.ranges.delete();
    ops.write(regs.ERR_INFO, 32'h3);
    ops.write(regs.INT_STATUS, 4'hf);
  endtask

  // Sections 5.1 and 5.2: the engine completes what it holds and an outstanding fetch, and an error in it counts as
  // always. With queue_only the queue is switched off, and the engine stays on
  task while_disabled(int place, bit queue_only = 1'b0);
    int          n = $urandom_range(0, cfg.num_sq - 1), there = scoreboard.done.size();
    bit [1:0]    resp = an_error();
    bit [31:0]   at;
    cmd_dma_item t = command(n, NOP);
    cmd_dma_gate g;
    clear_log();
    case (place)
      0: begin at = next_fetch(n); cfg.axi.answer(at, at + 31, resp, 1'b1, 1'b0); end
      3: begin at = next_entry(); cfg.axi.answer(at, at + 15, resp, 1'b0, 1'b1); end
      default: t = failing(place, n, resp, at);
    endcase
    g = bus.gate(place >= 2, at);
    host.submit(t);
    host.ring(n);
    wait_closed(g);
    if (queue_only) ops.write(regs.SQ_CTRL[n], 0); else ops.write(regs.CTRL, 0);
    ops.check(regs.STATUS, 32'h1, 32'h1);
    g.open();
    wait_ended(g);
    if (place inside {1, 2}) begin
      wait_done(there + 1);
      host.take(1, 1'b0);                                    // CQ_HEAD cannot be written any more (section 4.3)
      expect_equal({"STATUS after the error of ", places[place]}, t.status, place == 1 ? READ_ERROR : WRITE_ERROR);
    end
    host.wait_idle();
    expect_equal("the completions", scoreboard.done.size() - there, place inside {1, 2} ? 1 : 0);
    case (place)
      0: ops.check(regs.INT_STATUS, 4'b0100);
      3: ops.check(regs.INT_STATUS, 4'b1000);
      default: ops.check(regs.INT_STATUS, 4'b0011);
    endcase
    ops.check(regs.STATUS, place == 3 ? 32'h4 : 32'h0);
    ops.check(regs.SQ_STATUS[n], place == 0 ? 1 : 0);
    ops.check(regs.ERR_INFO, log_word(place, n, resp, 1'b0, 1'b1));
    ops.check(regs.ERR_ADDR, at);
    check_registers();
    goals.hit({"an error of ", places[place], queue_only ? " with SQ_CTRL.ENABLE 0" : " with CTRL.ENABLE 0"}, write_cycle < g.end_cycle);
    cfg.axi.ranges.delete();
    restart();
  endtask

  // Section 6.1: an invalid command stops nothing but itself. The next one is held already. A NOP does not use LEN, SRC
  // and DST, so no value of them is wrong (section 5.4.3)
  task behind_invalid(bit [7:0] opcode);
    int          n = $urandom_range(0, cfg.num_sq - 1), there = scoreboard.done.size();
    cmd_dma_item t = opcode == NOP ? command(n, NOP, $urandom_range(4097, 8191), host.place(4), host.place(1)) : command(n, opcode, $urandom_range(1, 200), host.place(), host.place());
    cmd_dma_gate g = bus.gate(1'b1, next_entry());
    clear_log();
    submit(n, 8'h80);
    host.submit(t);
    host.ring(n);
    wait_held(2);
    finish(g);
    host.take(2);
    host.wait_idle();
    expect_equal("STATUS of the invalid command", scoreboard.done[there].status, INVALID_OPCODE);
    expect_equal("STATUS of the command behind it", t.status, OK);
    check_destination(t);
    ops.check(regs.ERR_INFO, 0, 32'h1);                      // the log is for errors of bursts
    check_registers();
    goals.hit({opcode == NOP ? "a NOP with illegal values in unused fields" : "a COPY", " held behind an invalid command"}, t.fetch_cycle < scoreboard.done[there].done_cycle);
  endtask

  virtual task body();
    cfg.drops_allowed = 1'b1;                                // an error of a completion write drops its command
    foreach (places[k]) goals.need({"an error of ", places[k], " with CTRL.ENABLE 0"});
    goals.need("an error of a fetch with SQ_CTRL.ENABLE 0"); goals.need("a COPY held behind an invalid command");
    goals.need("a NOP with illegal values in unused fields held behind an invalid command");
    host.start(setup);
    repeat (3) begin
      foreach (places[k]) while_disabled(k);
      while_disabled(0, 1'b1);
      behind_invalid(COPY);
      behind_invalid(NOP);
    end
    same_state();
  endtask
endclass

// ERR-12: a fetch that is outstanding when the engine halts runs to its end (section 6.4)
class cmd_dma_err_halt_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_err_halt_vseq)
  function new(string name = "cmd_dma_err_halt_vseq"); super.new(name); endfunction

  function string goal(bit fails, int later);
    return $sformatf("a fetch %0s %0s the halt", fails ? "with an error" : "without an error", later == 0 ? "in the cycle of" : $sformatf("%0d cycles after", later));
  endfunction

  // later: the cycles from the response of the completion entry to the last beat of the fetch
  task one_case(bit fails, int later, output bit exact);
    int          n = $urandom_range(0, cfg.num_sq - 1), m = (n + 1) % cfg.num_sq, there = scoreboard.done.size();
    bit [1:0]    read_resp = an_error(), write_resp = an_error();
    bit [31:0]   read_at = next_fetch(m), write_at = next_entry(), word, address;
    int unsigned the_end;
    cmd_dma_gate r, w;
    cfg.axi.ranges.delete();
    ops.write(regs.ERR_INFO, 32'h3);
    ops.write(regs.INT_STATUS, 4'hf);
    if (fails) cfg.axi.answer(read_at, read_at + 31, read_resp, 1'b1, 1'b0);
    cfg.axi.answer(write_at, write_at + 15, write_resp, 1'b0, 1'b1);
    r = bus.gate(1'b0, read_at);
    w = bus.gate(1'b1, write_at);
    submit(n, NOP);
    host.ring(n);
    wait_held(1);
    submit(m, NOP);
    host.ring(m);
    wait_closed(r);
    wait_closed(w);
    the_end = cfg.clk_rst.cycle + 12;
    fork
      begin before_edge(the_end - ANSWER_EDGES); w.open(); end
      begin before_edge(the_end + later - ANSWER_EDGES); r.open(); end
      if (later > 20) begin
        before_edge(the_end + 6);
        ops.check(regs.STATUS, 32'h5);                       // halted, and busy with the fetch
        ops.check(regs.INT_STATUS, 4'b1000);
        ops.check(regs.SQ_STATUS[m], 0);
      end
    join
    wait_ended(w);
    wait_ended(r);
    host.wait_idle();
    exact = r.end_cycle == w.end_cycle + later;
    goals.hit(goal(fails, later), exact);
    expect_equal("the completions", scoreboard.done.size(), there);
    ops.check(regs.STATUS, 32'h4);
    ops.check(regs.INT_STATUS, fails ? 4'b1100 : 4'b1000);
    ops.check(regs.SQ_STATUS[m], 32'(fails));
    ops.check(regs.SQ_HEAD[m], scoreboard.sq_head[m]);
    // The log keeps the first error. In the same cycle the read counts as the first (section 6.5)
    word = log_word(3, n, write_resp, fails, 1'b1); address = write_at;
    if (fails && r.end_cycle == w.end_cycle) begin word = log_word(0, m, read_resp, 1'b1, 1'b1); address = read_at; end
    ops.check(regs.ERR_INFO, word);
    ops.check(regs.ERR_ADDR, address);
    check_registers();
    cfg.axi.ranges.delete();
    restart();
  endtask

  virtual task body();
    int laters[3] = '{0, 1, 100};
    cfg.drops_allowed = 1'b1;                                // the halt drops the commands
    host.start(setup);
    for (int fails = 0; fails < 2; fails++) foreach (laters[k]) begin
      goals.need(goal(fails != 0, laters[k]));
      for (int attempt = 0; attempt < 8; attempt++) begin
        bit exact;
        random_memory();
        cfg.axi.reorder = 1'b0; cfg.axi.interleave = 1'b0;
        one_case(fails != 0, laters[k], exact);
        if (exact) break;
      end
    end
    // The engine works after the last halt
    repeat (2) submit(0, COPY, 100, host.place(), host.place());
    run_all(2);
    same_state();
  endtask
endclass
