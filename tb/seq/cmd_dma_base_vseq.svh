// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The base of the virtual sequences: short names for what they use, and steps that many of them need.
class cmd_dma_base_vseq extends uvm_sequence #(uvm_sequence_item);
  `uvm_object_utils(cmd_dma_base_vseq)
  `uvm_declare_p_sequencer(cmd_dma_vsequencer)

  cmd_dma_env_cfg    cfg;
  cmd_dma_reg_block  regs;
  cmd_dma_host       host;
  cmd_dma_scoreboard scoreboard;
  cmd_dma_perf_monitor perf;
  tb_reg_ops         ops;
  tb_goals           goals;
  cmd_dma_setup      setup;

  function new(string name = "cmd_dma_base_vseq");
    super.new(name);
    setup = cmd_dma_setup::type_id::create("setup");
  endfunction

  virtual task pre_start();
    cfg = p_sequencer.cfg; regs = p_sequencer.regs; host = p_sequencer.host; scoreboard = p_sequencer.scoreboard;
    ops = host.ops; goals = p_sequencer.goals; perf = p_sequencer.perf;
  endtask

  // Going on with old values after a failed randomize() would hide the conflict
  function void must(int randomized);
    if (!randomized) `uvm_fatal("RANDOMIZE", {"randomize() failed in ", get_full_name()})
  endfunction

  // Commands. The sequence calls host.submit() or submit() for each, then host.ring() -------------------

  function cmd_dma_item command(int sq, bit [7:0] opcode, int len = 0, bit [31:0] src = 0, bit [31:0] dst = 0);
    command = cmd_dma_item::type_id::create("command");
    command.sq = 2'(sq); command.opcode = opcode; command.len = 13'(len); command.src = src; command.dst = dst;
    command.post_randomize();
  endfunction

  function void submit(int sq, bit [7:0] opcode, int len = 0, bit [31:0] src = 0, bit [31:0] dst = 0);
    host.submit(command(sq, opcode, len, src, dst));
  endfunction

  // A command with fields from the solver, and places for its data that no other command uses
  function cmd_dma_item random_command(int sq);
    random_command = cmd_dma_item::type_id::create("command");
    must(random_command.randomize() with { sq == local::sq; });
    random_command.src = host.place(8 * random_command.src_line);
    random_command.dst = host.place(8 * random_command.dst_line);
  endfunction

  // Rings every queue that has new commands, takes their entries and waits until the engine is idle
  task run_all(int count);
    for (int n = 0; n < cfg.num_sq; n++) if (host.tail[n] != scoreboard.sq_tail[n]) host.ring(n);
    host.take(count);
    host.wait_idle();
  endtask

  // Errors -------------------------------------------------------------------------------------------------

  localparam bit [31:0] BAD = 32'h3000_0000;        // every burst there ends with an error, see only_bad()

  // Takes back every answer that a test asked for, except the errors in BAD
  function void only_bad();
    cfg.axi.ranges.delete();
    cfg.axi.answer(BAD, BAD + 32'hffff, SLVERR);
  endfunction

  function bit [1:0] an_error();
    return $urandom_range(0, 1) != 0 ? DECERR : SLVERR;
  endfunction

  // A command that ends with this status, if the operation can have it
  function cmd_dma_item ending(int n, bit [7:0] opcode, bit [7:0] status, int len = 24);
    cmd_dma_item t = command(n, opcode, len, host.place(), host.place());
    case (status)
      INVALID_OPCODE:  t.opcode = 8'($urandom_range(CRC + 1, 255));
      INVALID_LENGTH:  t.len = 0;
      INVALID_ADDRESS: begin t.src += 1; t.dst += 1; end
      READ_ERROR:      t.src = BAD;
      WRITE_ERROR:     t.dst = BAD + 32'h8000;      // another place than the reads, which need known data
      default: ;
    endcase
    return t;
  endfunction

  // The same with an operation that can have the status
  function cmd_dma_item any_ending(int n, bit [7:0] status, int len = 24);
    return ending(n, status == WRITE_ERROR ? FILL : COPY, status, len);
  endfunction

  function bit [31:0] next_fetch(int n);            // the address of the next command that submit() writes
    return setup.sq_base[n] + 32'(32 * host.tail[n]);
  endfunction

  function bit [31:0] next_entry();                 // the address of the next completion entry
    return setup.cq_base + 32'(16 * scoreboard.cq_tail);
  endfunction

  // Waits until the scoreboard has seen the events of these bits of INT_STATUS, and 3 cycles for the register
  task wait_bits(bit [3:0] bits);
    int unsigned since = cfg.clk_rst.cycle;
    while ((scoreboard.int_status & bits) != bits) begin
      cfg.clk_rst.wait_cycles(1);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", $sformatf("INT_STATUS bits %b do not come", bits))
    end
    cfg.clk_rst.wait_cycles(3);
  endtask

  // Three commands of queue n: the fetch of the second one fails and stops the queue. Then the completion entry of the
  // first one fails and halts the engine
  task stop_and_halt(int n);
    bit [31:0] second = setup.sq_base[n] + 32'(32 * ((host.tail[n] + 1) % setup.sq_entries[n]));
    cfg.axi.answer(second, second + 31, SLVERR, 1'b1, 1'b0);
    cfg.axi.answer(next_entry(), next_entry() + 15, DECERR, 1'b0, 1'b1);
    cfg.axi.b_delay_min = 50; cfg.axi.b_delay_max = 50;            // so that the fetch ends first
    repeat (3) submit(n, NOP);
    host.ring(n);
    wait_bits(4'b1100);
    host.wait_idle();
  endtask

  task wait_done(int count);
    int unsigned since = cfg.clk_rst.cycle;
    while (scoreboard.done.size() < count) begin
      cfg.clk_rst.wait_cycles(1);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", $sformatf("%0d commands completed instead of %0d", scoreboard.done.size(), count))
    end
  endtask

  task wait_held(int count);
    int unsigned since = cfg.clk_rst.cycle;
    while (scoreboard.held.size() < count) begin
      cfg.clk_rst.wait_cycles(1);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", $sformatf("the engine does not hold %0d commands", count))
    end
  endtask

  // Waits for the first edge that samples irq at 1
  task wait_irq(output int unsigned cycle, input int unsigned limit);
    int unsigned since = cfg.clk_rst.cycle;
    do begin
      @(cfg.irq.vif.cb);
      if (cfg.clk_rst.cycle - since > limit) `uvm_fatal("HANG", $sformatf("irq does not rise in %0d cycles", limit))
    end while (cfg.irq.vif.cb.irq !== 1'b1);
    cycle = cfg.irq.vif.cb.cycle;
  endtask

  function void expect_between(string what, longint got, longint low, longint high);
    if (got < low || got > high) `uvm_error("EXPECT", $sformatf("%s is %0d, and %0d to %0d is expected", what, got, low, high))
  endfunction

  // Another order of the list. kirimasim has no shuffle() for queues (G15 in docs/notes/tool-gaps.md)
  function void mix(ref cmd_dma_item list[$]);
    for (int n = list.size() - 1; n > 0; n--) begin
      int other = $urandom_range(0, n);
      cmd_dma_item t = list[n];
      list[n] = list[other];
      list[other] = t;
    end
  endfunction

  // Submits a list in its order, as many commands at a time as the queues hold, and runs them
  task run_list(ref cmd_dma_item list[$]);
    while (list.size() > 0) begin
      int count = 0;
      int used[4] = '{0, 0, 0, 0};
      while (list.size() > 0 && used[list[0].sq] < host.setup.sq_entries[list[0].sq] - 1) begin
        used[list[0].sq]++;
        host.submit(list.pop_front());
        count++;
      end
      run_all(count);
    end
  endtask

  // Stops the engine and starts it again with the values of setup
  task restart();
    host.stop();
    host.start(setup);
  endtask

  // Another speed of the memory, within the limits of its settings
  function void random_memory();
    must(cfg.axi.randomize());
  endfunction

  // Memory, as software sees it ---------------------------------------------------------------------------

  function void fill_bytes(bit [31:0] at, int count, bit [7:0] value);
    for (int k = 0; k < count; k++) host.memory.write(at + 32'(k), value);
  endfunction

  function void expect_bytes(string what, bit [31:0] at, int count, bit [7:0] value);
    for (int k = 0; k < count; k++) if (host.memory.read(at + 32'(k)) != value) begin
      `uvm_error("MEMORY", $sformatf("%s: the byte at %h is %h instead of %h", what, at + 32'(k), host.memory.read(at + 32'(k)), value))
      return;
    end
  endfunction

  // The destination of a command that completed with OK
  function void check_destination(cmd_dma_item t);
    if (t.writes()) for (int k = 0; k < int'(t.len); k++) begin
      bit [7:0] want = t.opcode == COPY ? t.source[k] : t.pattern[8 * (k % 8) +: 8];
      if (host.memory.read(t.dst + 32'(k)) != want) begin
        `uvm_error("MEMORY", $sformatf("byte %0d of the destination is %h instead of %h: %s", k, host.memory.read(t.dst + 32'(k)), want, t.convert2string()))
        return;
      end
    end
  endfunction

  // Checks -------------------------------------------------------------------------------------------------

  // Every register that the engine changes, against what the scoreboard worked out. Only when it is idle
  task check_registers();
    ops.check(regs.STATUS, {29'h0, scoreboard.halted, 2'b00});
    ops.check(regs.CQ_TAIL, scoreboard.cq_tail);
    ops.check(regs.STAT_CPL, scoreboard.stat_cpl);
    ops.check(regs.STAT_BYTES, scoreboard.stat_bytes);
    for (int n = 0; n < cfg.num_sq; n++) begin
      ops.check(regs.SQ_HEAD[n], scoreboard.sq_head[n]);
      ops.check(regs.SQ_STATUS[n], scoreboard.stopped[n]);
    end
    ops.check(regs.ERR_INFO, {18'h0, scoreboard.log_sq, 2'b00, scoreboard.log_resp, 2'b00, scoreboard.log_place, 2'b00, scoreboard.log_overflow, scoreboard.log_valid});
    ops.check(regs.ERR_ADDR, scoreboard.log_address);
    check_int_status();
  endtask

  // The value that a register has after a reset. get_reset() gives the last value written for a field that
  // has no reset value, and a field that is write-only reads as 0
  function bit [31:0] after_reset(uvm_reg rg);
    uvm_reg_field fields[$];
    rg.get_fields(fields);
    after_reset = '0;
    foreach (fields[f]) if (fields[f].get_access() != "WO") after_reset |= 32'(fields[f].get_reset()) << fields[f].get_lsb_pos();
  endfunction

  function bit write_only(uvm_reg rg);
    uvm_reg_field fields[$];
    rg.get_fields(fields);
    return fields[0].get_access() == "WO";
  endfunction

  // Every test ends with this. The monitor compares the reads with what it counted at the pins
  virtual task read_statistics();
    bit [31:0] value;
    ops.read(regs.STAT_CPL, value);
    ops.read(regs.STAT_BYTES, value);
    ops.read(regs.STAT_CYCLES, value);
  endtask

  task check_int_status();
    scoreboard.settle_timer(cfg.clk_rst.cycle);
    ops.check(regs.INT_STATUS, scoreboard.int_status);
  endtask

  function void expect_equal(string what, longint got, longint wanted);
    if (got != wanted) `uvm_error("EXPECT", $sformatf("%s is %0d, and %0d is expected", what, got, wanted))
  endfunction
endclass
