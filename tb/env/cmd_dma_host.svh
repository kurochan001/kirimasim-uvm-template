// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The software of the host: it writes commands into memory, rings doorbells and takes completion entries.
// The sequences call its tasks. It keeps what driver software keeps, the places in the rings.
class cmd_dma_host extends uvm_component;
  `uvm_component_utils(cmd_dma_host)

  cmd_dma_env_cfg   cfg;
  cmd_dma_reg_block regs;
  axi4_memory       memory;
  tb_reg_ops        ops;
  uvm_analysis_port #(cmd_dma_item) submitted;

  cmd_dma_setup setup;                 // of the last start
  int           tail[4], cq_index, taken;
  bit           cq_phase;
  bit [127:0]   entries[$];            // every completion entry taken, as it was in memory
  int           next_place;
  rand bit [10:0] area[240];           // of each place for data: the upper bits of its address. 0 before the first use
  constraint c_area { foreach (area[n]) { area[n] inside {[1:2046]}; area[n] != cmd_dma_setup::NO_AREA; } }

  function new(string name, uvm_component parent);
    super.new(name, parent);
    submitted = new("submitted", this);
    ops = tb_reg_ops::type_id::create("ops");
  endfunction

  // Sets up the queues and enables the engine, which has to be disabled and idle
  task start(cmd_dma_setup s);
    ops.write(regs.ARB, s.weighted);
    ops.write(regs.INT_COALESCE, {16'(s.timeout), 8'h0, 8'(s.count)});
    ops.write(regs.INT_ENABLE, s.int_enable);
    ops.write(regs.CQ_BASE, s.cq_base);
    ops.write(regs.CQ_SIZE, s.cq_entries);
    for (int n = 0; n < cfg.num_sq; n++) begin
      ops.write(regs.SQ_BASE[n], s.sq_base[n]);
      ops.write(regs.SQ_SIZE[n], s.sq_entries[n]);
      ops.write(regs.SQ_WEIGHT[n], s.weight[n]);
      ops.write(regs.SQ_CTRL[n], s.sq_enable[n]);
    end
    enable(s);
  endtask

  // Section 9.2 of the specification: the entries are 0 before the engine is enabled
  task enable(cmd_dma_setup s);
    setup = s;
    for (int k = 0; k < 16 * s.cq_entries; k += 8) memory.write_line(s.cq_base + 32'(k), '0);
    ops.write(regs.CTRL, 1);
    foreach (tail[n]) tail[n] = 0;
    cq_index = 0; cq_phase = 1'b1;
  endtask

  // Stops the engine and waits until it has finished what it holds
  task stop();
    ops.write(regs.CTRL, 0);
    wait_idle();
  endtask

  task wait_idle();
    bit [31:0] status;
    int unsigned start = cfg.clk_rst.cycle;
    ops.read(regs.STATUS, status);
    while (status[0]) begin
      cfg.clk_rst.wait_cycles(10);
      ops.read(regs.STATUS, status);
      if (cfg.clk_rst.cycle - start > cfg.hang_limit) `uvm_fatal("HANG", $sformatf("STATUS.BUSY is still 1 after %0d cycles", cfg.hang_limit))
    end
  endtask

  // A place for data, 0 to 4088 bytes after the start of a block of 4 KiB. The last 240 places are all
  // different, and then they come again: the more data a test keeps, the slower kirimasim runs it. Each one is in an
  // area of 2 MiB of its own, below the queues of cmd_dma_setup
  function bit [31:0] place(int at = 0);
    if (area[0] == 0 && !randomize()) `uvm_fatal("RANDOMIZE", "no areas for the data")
    place = {area[next_place], 8'(next_place), 13'h0} + 32'(at);
    next_place = (next_place + 1) % 240;
  endfunction

  // Writes the command and its source into memory and tells the scoreboard. The engine sees it after ring().
  // chained: an earlier command writes the source
  function void submit(cmd_dma_item t, bit chained = 1'b0);
    int unsigned words[8];
    int n = int'(t.sq);
    if (t.reads() && !chained && t.source.size() == 0) fill_source(t);
    t.store_source(memory);
    // Random bytes behind the end of the source, which must not get into the CRC
    if (t.reads() && !chained) for (int k = t.source.size(); k % 8 != 0; k++) memory.write(t.src + 32'(k), 8'($urandom));
    t.pack_words(words);
    foreach (words[w]) memory.write_word(setup.sq_base[n] + 32'(32 * tail[n] + 4 * w), words[w]);
    tail[n] = (tail[n] + 1) % setup.sq_entries[n];
    submitted.write(t);
  endfunction

  protected function void fill_source(cmd_dma_item t);
    int unsigned word;
    int size = int'(t.len) > 4096 ? 4096 : int'(t.len);
    t.source = new[size];
    foreach (t.source[k]) begin
      if (k % 4 == 0) word = $urandom;
      t.source[k] = word[8 * (k % 4) +: 8];
    end
  endfunction

  task ring(int n);
    ops.write(regs.SQ_TAIL[n], tail[n]);
  endtask

  // Waits for completion entries, as software does that polls the phase bit. `release_each` gives each one
  // back to the engine at once, otherwise the test moves CQ_HEAD itself with release_entries()
  task take(int count, bit release_each = 1'b1);
    repeat (count) begin
      bit [31:0] at = setup.cq_base + 32'(16 * cq_index);
      int unsigned start = cfg.clk_rst.cycle;
      while (memory.read(at + 14) % 2 != int'(cq_phase)) begin
        cfg.clk_rst.wait_cycles(1);
        if (cfg.clk_rst.cycle - start > cfg.hang_limit) `uvm_fatal("HANG", $sformatf("no completion entry %0d after %0d cycles", cq_index, cfg.hang_limit))
      end
      entries.push_back({memory.read_word(at + 12), memory.read_word(at + 8), memory.read_word(at + 4), memory.read_word(at)});
      taken++;
      cq_index = (cq_index + 1) % setup.cq_entries;
      if (cq_index == 0) cq_phase = !cq_phase;
      if (release_each) release_entries();
    end
  endtask

  task release_entries();
    ops.write(regs.CQ_HEAD, cq_index);
  endtask

  // For a test that looks at the entries itself: goes on behind the last entry that the engine has written
  task skip_entries(int index, bit phase_bit);
    cq_index = index; cq_phase = phase_bit;
    release_entries();
  endtask
endclass
