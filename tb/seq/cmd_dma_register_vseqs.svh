// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences about the registers, the reset and CTRL.ENABLE.

// REG-RESET: the reset value of every register, after two resets
class cmd_dma_reg_reset_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_reg_reset_vseq)
  function new(string name = "cmd_dma_reg_reset_vseq"); super.new(name); endfunction

  uvm_reg registers[$];

  task read_all(string when_read);
    foreach (registers[n]) begin
      ops.check(registers[n], after_reset(registers[n]));
      goals.hit({registers[n].get_name(), when_read});
    end
  endtask

  virtual task body();
    regs.get_registers(registers);
    foreach (registers[n]) begin goals.need({registers[n].get_name(), " after the first reset"}); goals.need({registers[n].get_name(), " after a reset that follows writes"}); end
    read_all(" after the first reset");
    setup.weighted = 1'b1; setup.count = 7; setup.timeout = 300; setup.int_enable = 4'ha;
    foreach (setup.weight[n]) setup.weight[n] = 4'(n + 3);
    host.start(setup);
    for (int n = 0; n < cfg.num_sq; n++) host.submit(any_ending(n, INVALID_LENGTH));
    run_all(cfg.num_sq);
    cfg.clk_rst.reset(2);
    regs.reset();
    read_all(" after a reset that follows writes");
  endtask
endclass

// REG-ACCESS: every bit of every register, written with 0 and with 1 within its limits
class cmd_dma_reg_access_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_reg_access_vseq)
  function new(string name = "cmd_dma_reg_access_vseq"); super.new(name); endfunction

  uvm_reg    registers[$];
  bit [31:0] ones[string], zeros[string];         // the bits that were written so

  task put(uvm_reg rg, bit [31:0] value);
    ops.write(rg, value);
    ones[rg.get_name()] |= value;
    zeros[rg.get_name()] |= ~value;
  endtask

  // The bits of the fields with one of these types of access
  function bit [31:0] bits_of(uvm_reg rg, string access);
    uvm_reg_field fields[$];
    rg.get_fields(fields);
    bits_of = '0;
    foreach (fields[f]) if (fields[f].get_access() == access) bits_of |= 32'(((64'h1 << fields[f].get_n_bits()) - 1) << fields[f].get_lsb_pos());
  endfunction

  task write_read(uvm_reg rg, bit [31:0] values[4]);
    foreach (values[k]) begin
      put(rg, values[k]);
      ops.check(rg, values[k] & bits_of(rg, "RW"));
    end
  endtask

  // A doorbell stores nothing that can be read
  task ring_all(uvm_reg rg, bit [31:0] values[4]);
    foreach (values[k]) begin
      put(rg, values[k]);
      ops.check(rg, 0);
    end
  endtask

  // Writes 0, which changes nothing, and then 1 to one bit after the other
  task clear_bits(uvm_reg rg, bit [31:0] expected);
    bit [31:0] bits = bits_of(rg, "W1C");
    ops.check(rg, expected);
    put(rg, 0);
    ops.check(rg, expected);
    for (int k = 0; k < 32; k++) if (bits[k]) begin
      goals.hit($sformatf("%0s bit %0d cleared while it was 1", rg.get_name(), k), expected[k]);
      put(rg, 32'h1 << k);
      expected[k] = 1'b0;
      ops.check(rg, expected);
    end
  endtask

  virtual task body();
    bit [31:0] any[4] = '{32'hffff_ffff, 32'h5555_5555, 32'haaaa_aaaa, 32'h0000_0000};
    bit [31:0] coalesce[4] = '{32'hffff_00ff, 32'h5555_0055, 32'haaaa_00aa, 32'h0000_0001};
    bit [31:0] sizes[4] = '{32'h100, 32'h0ff, 32'h0aa, 32'h002};
    bit [31:0] any_index[4] = '{32'hff, 32'h55, 32'haa, 32'h00}, heads[4] = '{32'h55, 32'haa, 32'hff, 32'h00};
    bit [31:0] weights[4] = '{32'hf, 32'h5, 32'ha, 32'h1};
    cfg.drops_allowed = 1'b1;
    regs.get_registers(registers);
    foreach (registers[n]) begin
      bit [31:0] w1c = bits_of(registers[n], "W1C");
      goals.need({registers[n].get_name(), ": each writable bit with 0 and 1"});
      for (int k = 0; k < 32; k++) if (w1c[k]) goals.need($sformatf("%0s bit %0d cleared while it was 1", registers[n].get_name(), k));
    end
    // RW, while CTRL.ENABLE and STATUS.BUSY are 0
    write_read(regs.ARB, any); write_read(regs.INT_ENABLE, any); write_read(regs.CQ_BASE, any);
    write_read(regs.INT_COALESCE, coalesce);
    write_read(regs.CQ_SIZE, sizes);
    for (int n = 0; n < cfg.num_sq; n++) begin
      write_read(regs.SQ_BASE[n], any); write_read(regs.SQ_CTRL[n], any);
      write_read(regs.SQ_SIZE[n], sizes); write_read(regs.SQ_WEIGHT[n], weights);
    end
    put(regs.STAT_CLEAR, 1); ops.check(regs.STAT_CLEAR, 0);
    put(regs.STAT_CLEAR, 0); ops.check(regs.STAT_CLEAR, 0);
    // RO: a write is ignored, without an error
    foreach (registers[n]) if (bits_of(registers[n], "RO") != 0 && bits_of(registers[n], "W1C") == 0) begin
      bit [31:0] value;
      ops.read(registers[n], value);
      foreach (any[k]) begin
        ops.write(registers[n], any[k]);
        ops.check(registers[n], value);
      end
    end
    // CTRL and the doorbells. The queues are disabled, so that nothing is fetched
    ops.write(regs.CQ_SIZE, 256);
    for (int n = 0; n < cfg.num_sq; n++) ops.write(regs.SQ_SIZE[n], 256);
    put(regs.CTRL, 32'hffff_ffff);
    ops.check(regs.CTRL, 1);
    for (int n = 0; n < cfg.num_sq; n++) ring_all(regs.SQ_TAIL[n], any_index);
    put(regs.CTRL, 0);
    ops.check(regs.CTRL, 0);
    // CQ_HEAD may move over entries that were written, and over no other. So 256 commands come first
    setup.cq_entries = 256;
    foreach (setup.sq_entries[n]) setup.sq_entries[n] = 256;
    host.start(setup);
    repeat (255) submit(0, NOP);
    host.ring(0);
    wait_done(255);
    for (int k = 0; k < 4; k++) begin
      if (k == 3) begin submit(1, NOP); host.ring(1); wait_done(256); cfg.clk_rst.wait_cycles(60); end
      put(regs.CQ_HEAD, heads[k]);
      ops.check(regs.CQ_HEAD, 0);
    end
    host.stop();
    ops.write(regs.INT_STATUS, 4'hf);
    // W1C: a completion with an error, an error of a fetch and one of a completion write set every bit
    only_bad();
    host.start(setup);
    host.submit(any_ending(0, READ_ERROR));
    run_all(1);
    cfg.axi.answer(next_fetch(1), next_fetch(1) + 31, SLVERR, 1'b1, 1'b0);
    submit(1, NOP);
    host.ring(1);
    wait_bits(4'b0100);
    cfg.axi.answer(next_entry(), next_entry() + 15, SLVERR, 1'b0, 1'b1);
    submit(0, NOP);
    host.ring(0);
    wait_bits(4'b1000);
    host.wait_idle();
    clear_bits(regs.INT_STATUS, 4'hf);
    clear_bits(regs.ERR_INFO, {18'h0, scoreboard.log_sq, 2'b00, scoreboard.log_resp, 2'b00, scoreboard.log_place, 2'b00, 2'b11});
    only_bad();
    restart();                // the command that is left in queue 1 is dropped
    check_registers();
    foreach (registers[n]) begin
      string     name = registers[n].get_name();
      bit [31:0] bits = bits_of(registers[n], "RW") | bits_of(registers[n], "W1C") | bits_of(registers[n], "WO");
      goals.hit({name, ": each writable bit with 0 and 1"}, bits == 0 || (ones.exists(name) && (ones[name] & bits) == bits && (zeros[name] & bits) == bits));
    end
  endtask
endclass

// REG-REFUSED: offsets without a register, and writes with a strobe at 0. No access of the model can do this
class cmd_dma_reg_refused_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_reg_refused_vseq)
  function new(string name = "cmd_dma_reg_refused_vseq"); super.new(name); endfunction

  uvm_reg    registers[$];
  bit [31:0] values[$];                    // what each register holds

  task refused(bit write, bit [31:0] offset, bit [3:0] strb);
    apb_item t = apb_item::type_id::create("t");
    t.write = write; t.addr = offset; t.strb = strb; t.wdata = $urandom();
    t.prot = 3'($urandom);                 // the block has no port for it (section 2.1)
    start_item(t, -1, p_sequencer.apb);
    finish_item(t);
    if (t.completed()) goals.hit($sformatf("an access with PPROT %0d", t.prot));
    if (!t.completed() || !t.slverr || (!write && t.rdata != 0))
      `uvm_error("REFUSED", {"this access should end with PSLVERR, and a read with 0: ", t.convert2string()})
  endtask

  task nothing_changed(string after_what);
    cfg.apb.err_mode = APB_ERR_UNEXPECTED;
    foreach (registers[n]) ops.check(registers[n], values[n]);
    cfg.apb.err_mode = APB_ERR_EXPECTED;
    goals.hit({"the registers keep their values after ", after_what});
  endtask

  virtual task body();
    bit listed[bit [31:0]];
    bit [31:0] last = 0;
    regs.get_registers(registers);
    foreach (registers[n]) begin
      listed[32'(registers[n].get_offset())] = 1'b1;
      if (registers[n].get_offset() > last) last = 32'(registers[n].get_offset());
    end
    goals.need("an offset between the registers"); goals.need("an offset after the last register"); goals.need("a register of a queue that is left out");
    for (int prot = 0; prot < 8; prot++) goals.need($sformatf("an access with PPROT %0d", prot));
    goals.need("the registers keep their values after accesses without a register"); goals.need("the registers keep their values after writes with a strobe at 0");
    // Other values than those of the reset, so that a register that is cleared shows as well
    ops.write(regs.ARB, 1); ops.write(regs.INT_ENABLE, 4'h5); ops.write(regs.INT_COALESCE, 32'h1234_0056);
    ops.write(regs.CQ_BASE, 32'h89ab_cde0); ops.write(regs.CQ_SIZE, 77);
    for (int n = 0; n < cfg.num_sq; n++) begin
      ops.write(regs.SQ_BASE[n], 32'h7654_3200 + 32 * n); ops.write(regs.SQ_SIZE[n], 33 + n);
      ops.write(regs.SQ_CTRL[n], 1); ops.write(regs.SQ_WEIGHT[n], 6 + n);
    end
    foreach (registers[n]) begin bit [31:0] value; ops.read(registers[n], value); values.push_back(value); end
    cfg.apb.err_mode = APB_ERR_EXPECTED;
    for (bit [31:0] offset = 0; offset < 32'h1000; offset++) begin
      if (listed.exists(offset) || (offset[1:0] != 0 && offset > 32'h1ff)) continue;
      refused(1'b0, offset, 4'h0);
      refused(1'b1, offset, 4'hf);
      goals.hit("an offset between the registers", offset < last);
      goals.hit("an offset after the last register", offset > last);
      goals.hit("a register of a queue that is left out", offset[1:0] == 0 && offset >= 32'h100 + 32 * cfg.num_sq && offset < 32'h180);
    end
    nothing_changed("accesses without a register");
    foreach (registers[n]) for (int strb = 0; strb < 15; strb++) refused(1'b1, 32'(registers[n].get_offset()), 4'(strb));
    nothing_changed("writes with a strobe at 0");
    cfg.apb.err_mode = APB_ERR_UNEXPECTED;
  endtask
endclass

// RST-01: the state after a reset of 1, 2 and 10 clock edges, and a pulse that covers no edge
class cmd_dma_reset_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_reset_vseq)
  function new(string name = "cmd_dma_reset_vseq"); super.new(name); endfunction

  uvm_reg registers[$];

  // Gives every register that can have one another value than that of the reset
  task make_dirty();
    setup.weighted = 1'b1; setup.count = 3; setup.timeout = 0; setup.int_enable = 4'h5; setup.cq_entries = 9;
    foreach (setup.weight[n]) begin setup.weight[n] = 4'(n + 3); setup.sq_entries[n] = 7; end
    only_bad();
    host.start(setup);
    for (int n = 0; n < cfg.num_sq; n++) host.submit(any_ending(n, READ_ERROR));          // the second one sets OVERFLOW
    submit(0, FILL, 100, 0, host.place());
    run_all(cfg.num_sq + 1);
    for (int n = 0; n < cfg.num_sq; n++) begin          // stopped queues, with commands left
      cfg.axi.answer(next_fetch(n), next_fetch(n) + 31, SLVERR, 1'b1, 1'b0);
      submit(n, NOP);
      host.ring(n);
    end
    cfg.clk_rst.wait_cycles(60);
    foreach (registers[n]) begin
      bit [31:0] value;
      ops.read(registers[n], value);
      if (can_differ(registers[n])) goals.hit({registers[n].get_name(), " was not at its reset value"}, value != after_reset(registers[n]));
    end
  endtask

  // ID never changes, a WO register reads 0, and STATUS is 0 while the engine is idle
  function bit can_differ(uvm_reg rg);
    return !(rg.get_name() inside {"ID", "STATUS"}) && !write_only(rg);
  endfunction

  virtual task body();
    int edges[3] = '{1, 2, 10};
    cfg.drops_allowed = 1'b1;
    regs.get_registers(registers);
    foreach (registers[n]) if (can_differ(registers[n])) goals.need({registers[n].get_name(), " was not at its reset value"});
    foreach (edges[k]) goals.need($sformatf("a reset of %0d edges in the middle of a command", edges[k]));
    goals.need("a pulse without an edge");
    foreach (edges[k]) begin
      make_dirty();
      // A pulse of rst_n between two edges changes nothing
      cfg.clk_rst.glitch();
      check_registers();
      ops.check(regs.CQ_SIZE, 9);
      goals.hit("a pulse without an edge");
      // The reset comes in the middle of a command
      only_bad();
      ops.write(regs.SQ_CTRL[0], 0);
      ops.write(regs.SQ_CTRL[0], 1);
      submit(0, COPY, 4096, host.place(), host.place());
      host.ring(0);
      wait_held(1);
      cfg.clk_rst.wait_cycles($urandom_range(0, 200));
      goals.hit($sformatf("a reset of %0d edges in the middle of a command", edges[k]), scoreboard.held.size() > 0);
      cfg.clk_rst.reset(edges[k]);
      @(negedge cfg.clk_rst.clk);
      expect_equal("ARVALID, AWVALID, WVALID, irq and PSLVERR after the reset", {cfg.axi.vif.arvalid, cfg.axi.vif.awvalid, cfg.axi.vif.wvalid, cfg.irq.vif.irq, cfg.apb.vif.pslverr}, 0);
      expect_equal("PRDATA after the reset", cfg.apb.vif.prdata, 0);
      expect_equal("PREADY after the reset", cfg.apb.vif.pready, 1);
      regs.reset();
      foreach (registers[n]) ops.check(registers[n], after_reset(registers[n]));
      // No completion from before the reset is pending: COUNT 2 needs two new ones
      setup = cmd_dma_setup::type_id::create("setup");
      setup.count = 2;
      host.start(setup);
      for (int n = 0; n < 2; n++) begin
        submit(0, NOP);
        run_all(1);
        ops.check(regs.INT_STATUS, n);
      end
      check_registers();
      host.stop();
      ops.write(regs.INT_STATUS, 4'hf);
    end
  endtask
endclass

// EN-01: the state after CTRL.ENABLE goes from 0 to 1
class cmd_dma_enable_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_enable_vseq)
  function new(string name = "cmd_dma_enable_vseq"); super.new(name); endfunction

  virtual task body();
    int there;
    int unsigned fetches;
    cfg.drops_allowed = 1'b1;
    goals.need("heads and CQ_TAIL were not 0"); goals.need("STOPPED and HALTED were 1"); goals.need("the next phase bit was 0"); goals.need("a queue with commands left");
    random_memory();
    only_bad();
    setup.cq_entries = 4;
    host.start(setup);
    for (int n = 0; n < cfg.num_sq; n++) repeat (3) submit(n, NOP);
    run_all(3 * cfg.num_sq);
    cfg.axi.answer(next_fetch(1), next_fetch(1) + 31, SLVERR, 1'b1, 1'b0);
    repeat (2) submit(1, NOP);
    host.ring(1);
    wait_bits(4'b0100);
    cfg.axi.answer(next_entry(), next_entry() + 15, DECERR, 1'b0, 1'b1);
    submit(0, NOP);
    host.ring(0);
    wait_bits(4'b1000);
    host.wait_idle();
    check_registers();
    goals.hit("heads and CQ_TAIL were not 0", scoreboard.sq_head[0] != 0 && scoreboard.sq_head[1] != 0 && scoreboard.cq_tail != 0);
    goals.hit("STOPPED and HALTED were 1", scoreboard.stopped[1] && scoreboard.halted);
    goals.hit("the next phase bit was 0", !scoreboard.phase);
    goals.hit("a queue with commands left", scoreboard.rung(1) == 2);
    only_bad();
    restart();
    fetches = scoreboard.fetches;
    for (int n = 0; n < cfg.num_sq; n++) begin ops.check(regs.SQ_HEAD[n], 0); ops.check(regs.SQ_STATUS[n], 0); end
    ops.check(regs.CQ_TAIL, 0);
    ops.check(regs.STATUS, 0);
    cfg.clk_rst.wait_cycles(100);
    expect_equal("the fetches before a doorbell", scoreboard.fetches, fetches);
    there = scoreboard.done.size();
    for (int n = 0; n < cfg.num_sq; n++) submit(n, NOP);
    run_all(cfg.num_sq);
    expect_equal("the index of the first completion entry", scoreboard.done[there].cq_index, 0);
    expect_equal("its phase bit", scoreboard.done[there].phase, 1);
    check_registers();
  endtask
endclass

// EN-04: CTRL.ENABLE goes to 0 in the middle of the work. The scoreboard sees that no fetch starts after it
class cmd_dma_disable_vseq extends cmd_dma_base_vseq;
  `uvm_object_utils(cmd_dma_disable_vseq)
  function new(string name = "cmd_dma_disable_vseq"); super.new(name); endfunction

  // Waits for a fetch beside one held command, or for a data burst
  task wait_work(bit fetch);
    int unsigned since = cfg.clk_rst.cycle;
    while (fetch ? !(scoreboard.held.size() == 1 && scoreboard.fetching) : scoreboard.reads_open + scoreboard.writes_open == 0) begin
      cfg.clk_rst.wait_cycles(1);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", fetch ? "no fetch beside one held command" : "no data burst")
    end
  endtask

  virtual task body();
    string cases[4] = '{"a fetch outstanding and one command held", "two commands held", "the data of a COPY", "an entry that waits for room"};
    bit [3:0] seen;
    cfg.drops_allowed = 1'b1;
    foreach (cases[k]) goals.need(cases[k]);
    goals.need("CQ_HEAD written with CTRL.ENABLE 0 and STATUS.BUSY 1"); goals.need("commands left in the queues");
    for (int attempt = 0; attempt < 60 && (seen != 4'hf || attempt < 8); attempt++) begin
      int wanted = attempt % 4, there;
      int unsigned fetches;
      random_memory();
      cfg.axi.r_delay_min = 10; cfg.axi.r_delay_max = 30;
      setup.cq_entries = wanted == 3 ? 2 : 16;
      if (host.setup == null) host.start(setup); else restart();
      for (int k = 0; k < 5; k++) for (int n = 0; n < cfg.num_sq; n++) submit(n, wanted == 3 ? NOP : COPY, 256, host.place(), host.place());
      for (int n = 0; n < cfg.num_sq; n++) host.ring(n);
      case (wanted)
        0: wait_work(1'b1);
        1: wait_held(2);
        2: wait_work(1'b0);
        default: begin wait_done(scoreboard.done.size() + 1); cfg.clk_rst.wait_cycles(40); end
      endcase
      cfg.clk_rst.wait_cycles($urandom_range(0, 8));
      ops.write(regs.CTRL, 0);
      if (scoreboard.off_fetching && scoreboard.off_held == 1) seen[0] = 1'b1;
      if (scoreboard.off_held == 2) seen[1] = 1'b1;
      if (scoreboard.off_data) seen[2] = 1'b1;
      if (scoreboard.off_waiting) seen[3] = 1'b1;
      // A full completion queue holds BUSY at 1 until software frees an entry
      while (wanted == 3 && (scoreboard.held.size() > 0 || scoreboard.fetching)) begin
        ops.check(regs.STATUS, 32'h1, 32'h1);
        goals.hit("CQ_HEAD written with CTRL.ENABLE 0 and STATUS.BUSY 1");
        host.take(1);
        cfg.clk_rst.wait_cycles(60);
      end
      host.wait_idle();
      there = scoreboard.done.size(); fetches = scoreboard.fetches;
      goals.hit("commands left in the queues", scoreboard.rung(0) > 0);
      expect_equal("the commands that the engine holds when it is idle", scoreboard.held.size(), 0);
      cfg.clk_rst.wait_cycles(60);
      ops.check(regs.STATUS, 0);
      expect_equal("the completions after the engine became idle", scoreboard.done.size(), there);
      expect_equal("the fetches after the engine became idle", scoreboard.fetches, fetches);
      check_registers();
    end
    foreach (cases[k]) goals.hit(cases[k], seen[k]);
    restart();                // the commands that are left are dropped
    check_registers();
  endtask
endclass
