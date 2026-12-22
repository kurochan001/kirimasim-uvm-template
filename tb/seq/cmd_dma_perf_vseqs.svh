// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences that measure the engine, and sequences about its statistics registers.
//
// The limits of section 7.2 are not here. They stand in the item table, in the column Measurements, and
// kirimasim-regress compares them with the values that a sequence hands to measure().
//
// The memory is left as its settings are after their creation: it answers at once, as section 7.1 asks. So the
// values do not depend on the seed. The monitor confirms this in each cycle.

// PERF-01: the latency of one NOP
class cmd_dma_perf_nop_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_perf_nop_vseq)
  function new(string name = "cmd_dma_perf_nop_vseq"); super.new(name); endfunction

  virtual task body();
    int unsigned longest = 0;
    goals.need("ten runs"); goals.need("the entry at the last index and at index 0");
    setup.sq_entries[0] = 8;
    host.start(setup);
    for (int n = 0; n < 10; n++) begin
      cmd_dma_times at;
      int unsigned latency;
      submit(0, NOP);
      perf.watch_conditions();
      run_all(1);                          // it returns with STATUS.BUSY at 0
      perf.judge_conditions();
      at = perf.times[perf.times.size()-1];
      latency = at.done - at.ring;
      if (latency > longest) longest = latency;
    end
    goals.hit("ten runs", perf.times.size() == 10);
    goals.hit("the entry at the last index and at index 0", scoreboard.sq_head[0] == 2);
    perf.measure("nop_latency", "cycles", longest);
  endtask
endclass

// PERF-02: the throughput of one COPY of 4096 bytes
class cmd_dma_perf_copy_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_perf_copy_vseq)
  function new(string name = "cmd_dma_perf_copy_vseq"); super.new(name); endfunction

  virtual task body();
    cmd_dma_item t = command(0, COPY, 4096, host.place(), host.place());
    cmd_dma_times at;
    goals.need("a COPY of 4096 bytes between multiples of 4096");
    host.start(setup);
    host.submit(t);
    perf.watch_conditions();
    run_all(1);
    perf.judge_conditions();
    check_destination(t);
    at = perf.times[0];
    goals.hit("a COPY of 4096 bytes between multiples of 4096", t.status == OK && t.src % 4096 == 0 && t.dst % 4096 == 0);
    perf.measure("copy_4096", "cycles", at.last_write - at.first_read);
  endtask
endclass

// PERF-03: the throughput of 64 COPY commands of 512 bytes behind one doorbell
class cmd_dma_perf_stream_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_perf_stream_vseq)
  function new(string name = "cmd_dma_perf_stream_vseq"); super.new(name); endfunction

  virtual task body();
    goals.need("64 commands with OK");
    setup.sq_entries[0] = 128; setup.cq_entries = 128;
    host.start(setup);
    repeat (64) submit(0, COPY, 512, host.place(), host.place(512));
    perf.watch_conditions();
    run_all(64);
    perf.judge_conditions();
    foreach (scoreboard.done[n]) check_destination(scoreboard.done[n]);
    goals.hit("64 commands with OK", perf.times.size() == 64 && scoreboard.stat_bytes == 64 * 512);
    perf.measure("stream_64x512", "cycles", perf.times[63].done - perf.times[0].fetch);
  endtask
endclass

// STAT-02: the busy cycles. The monitor compares each read with the cycles that it counted at the pins
class cmd_dma_stat_cycles_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_stat_cycles_vseq)
  function new(string name = "cmd_dma_stat_cycles_vseq"); super.new(name); endfunction

  task cycles(output bit [31:0] value);
    ops.read(regs.STAT_CYCLES, value);
  endtask

  virtual task body();
    bit [31:0] early, late, last;
    goals.need("a pause between two busy times"); goals.need("a stream of 20 commands");
    goals.need("a wait on a full completion queue"); goals.need("a disable with work left"); goals.need("a read while the engine works");
    cfg.drops_allowed = 1'b1;              // the last enable drops what the disable left
    random_memory();
    foreach (setup.sq_entries[n]) setup.sq_entries[n] = 32;
    setup.cq_entries = 32;
    host.start(setup);
    // Single commands with pauses
    repeat (5) begin
      cycles(early);
      host.submit(random_command($urandom_range(0, cfg.num_sq - 1)));
      run_all(1);
      cycles(late);
      cfg.clk_rst.wait_cycles($urandom_range(1, 100));
      cycles(last);
      goals.hit("a pause between two busy times", late > early && last == late);
    end
    // A stream, with reads in the middle of it
    for (int n = 0; n < 20; n++) host.submit(random_command(0));
    host.ring(0);
    cycles(early);
    cfg.clk_rst.wait_cycles(20);
    cycles(late);
    goals.hit("a read while the engine works", late - early >= 20);
    host.take(20);
    host.wait_idle();
    cycles(late);
    goals.hit("a stream of 20 commands", scoreboard.done.size() == 25);
    // A wait on a full completion queue
    setup.cq_entries = 2;
    restart();
    repeat (3) submit(0, NOP);
    host.ring(0);
    wait_done(26);
    cfg.clk_rst.wait_cycles(200);
    cycles(early);
    cfg.clk_rst.wait_cycles(100);
    cycles(late);
    goals.hit("a wait on a full completion queue", scoreboard.cq_full() && late - early >= 100);
    host.take(3);
    host.wait_idle();
    cycles(late);
    // A disable with work left
    setup.cq_entries = 32;
    restart();
    repeat (8) submit(0, COPY, 256, host.place(), host.place());
    host.ring(0);
    wait_done(29);
    host.stop();
    goals.hit("a disable with work left", scoreboard.rung(0) > 0);
    cycles(early);
    cfg.clk_rst.wait_cycles(50);
    cycles(late);
    expect_equal("the busy cycles after a disable", late, early);
    host.start(setup);
  endtask
endclass

// STAT-04: every bit of the counters on its way to PRDATA, and their wrap in the whole design. Counting up to the upper
// bits takes too long, so cmd_dma_stat_setter puts the values into the counters
class cmd_dma_stat_wrap_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_stat_wrap_vseq)
  function new(string name = "cmd_dma_stat_wrap_vseq"); super.new(name); endfunction

  localparam string SETTER = "tb_top.u_dut.u_stat_setter.";
  localparam bit [31:0] ALL = 32'hffff_ffff;
  bit go;

  function void deposit(string name, bit [31:0] value);
    if (!uvm_hdl_deposit({SETTER, name}, uvm_hdl_data_t'(value))) `uvm_fatal("SETTER", {"the test cannot set ", SETTER, name})
  endfunction

  // While the engine is idle. The registers have to show the three values
  task set_counters(bit [31:0] cpl, bit [31:0] bytes, bit [31:0] cycles);
    @(negedge cfg.clk_rst.clk);
    deposit("cpl", cpl); deposit("bytes", bytes); deposit("cycles", cycles);
    go = !go;
    deposit("go", 32'(go));
    scoreboard.stat_cpl = cpl; scoreboard.stat_bytes = bytes;
    perf.set_statistics(cpl, bytes, cycles);
    ops.check(regs.STAT_CPL, cpl); ops.check(regs.STAT_BYTES, bytes); ops.check(regs.STAT_CYCLES, cycles);
  endtask

  virtual task body();
    bit [31:0] value, busy;
    goals.need("each bit alone in each register"); goals.need("a clear of counters with every bit 1");
    goals.need("STAT_CPL and STAT_BYTES wrap"); goals.need("STAT_CYCLES wraps");
    host.start(setup);
    host.wait_idle();
    // One bit in each register, at another place in each, so that a bit of the wrong register or place shows
    for (int n = 0; n < 32; n++) set_counters(32'h1 << n, 32'h1 << (n + 11) % 32, 32'h1 << (n + 22) % 32);
    goals.hit("each bit alone in each register");
    set_counters(ALL, ALL, ALL);
    ops.write(regs.STAT_CLEAR, 1);
    ops.check(regs.STAT_CPL, 0); ops.check(regs.STAT_BYTES, 0); ops.check(regs.STAT_CYCLES, 0);
    goals.hit("a clear of counters with every bit 1");
    // One command takes all three over the end
    repeat (5) begin
      int len  = $urandom_range(1, 4096);
      int left = $urandom_range(1, len);                  // the bytes up to the wrap
      busy = 32'($urandom_range(1, 20));                  // the cycles up to the wrap. Each command needs more
      set_counters(ALL, -left, -busy);
      submit(0, COPY, len, host.place(), host.place());
      run_all(1);
      ops.check(regs.STAT_CPL, 0); ops.check(regs.STAT_BYTES, len - left);
      goals.hit("STAT_CPL and STAT_BYTES wrap", scoreboard.stat_cpl == 0 && scoreboard.stat_bytes < len);
      ops.read(regs.STAT_CYCLES, value);                  // the monitor compares it
      goals.hit("STAT_CYCLES wraps", value < 32'h8000_0000);
    end
  endtask
endclass

// STAT-03: the clear of the statistics, in each cycle around the end of a COPY
class cmd_dma_stat_clear_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_stat_clear_vseq)
  function new(string name = "cmd_dma_stat_clear_vseq"); super.new(name); endfunction

  virtual task check_statistics();
    bit [31:0] value;
    ops.check(regs.STAT_CPL, scoreboard.stat_cpl);
    ops.check(regs.STAT_BYTES, scoreboard.stat_bytes);
    ops.read(regs.STAT_CYCLES, value);     // the monitor compares it
  endtask

  virtual task body();
    bit [31:0] value;
    for (int later = -2; later <= 2; later++) goals.need($sformatf("the clear %0d cycles after the completion", later));
    goals.need("a clear when idle"); goals.need("a clear during a stream"); goals.need("a write of 0");
    host.start(setup);
    for (int later = -2; later <= 2; later++) begin
      int len = $urandom_range(1, 300);
      cmd_dma_gate g;
      submit(0, FILL, 40, 0, host.place());
      run_all(1);
      g = bus.gate(1'b1, next_entry());
      submit(0, COPY, len, host.place(), host.place());
      host.ring(0);
      meet(g, later, regs.STAT_CLEAR, 1);
      goals.hit($sformatf("the clear %0d cycles after the completion", int'(write_cycle) - int'(g.end_cycle)));
      // What the completion adds stays when the clear came first. In the same cycle it is lost
      ops.check(regs.STAT_CPL, write_cycle < g.end_cycle ? 1 : 0);
      ops.check(regs.STAT_BYTES, write_cycle < g.end_cycle ? len : 0);
      check_statistics();
      host.take(1);
      host.wait_idle();
    end
    // Idle: 1 clears, 0 changes nothing
    submit(0, CRC, 100, host.place());
    run_all(1);
    ops.write(regs.STAT_CLEAR, 0);
    ops.read(regs.STAT_CPL, value);
    goals.hit("a write of 0", value != 0);
    check_statistics();
    ops.write(regs.STAT_CLEAR, 1);
    ops.check(regs.STAT_CPL, 0); ops.check(regs.STAT_BYTES, 0); ops.check(regs.STAT_CYCLES, 0);
    goals.hit("a clear when idle");
    // In the middle of a stream
    repeat (10) submit(0, COPY, 200, host.place(), host.place());
    host.ring(0);
    repeat (3) begin
      cfg.clk_rst.wait_cycles($urandom_range(40, 120));
      goals.hit("a clear during a stream", scoreboard.held.size() > 0);
      ops.write(regs.STAT_CLEAR, 1);
      ops.write(regs.STAT_CLEAR, 0);
      read_statistics();                   // the engine works on, so only the monitor knows what each read must give
    end
    host.take(10);
    host.wait_idle();
    check_statistics();
  endtask
endclass
