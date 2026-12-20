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

  function void weights(int w0, int w1, int w2, int w3);
    setup.weight[0] = 4'(w0); setup.weight[1] = 4'(w1); setup.weight[2] = 4'(w2); setup.weight[3] = 4'(w3);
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
    int start = scoreboard.order.size(), there = scoreboard.done.size(), total = 2 + refill_count;
    foreach (counts[n]) total += counts[n];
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
        for (int n = 0; n < cfg.num_sq; n++) fill(n, counts[n]);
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
    for (int k = 1; k < 4; k++) goals.need($sformatf("past %0d queues that were not eligible", k));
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
    if (turn_before == 0 && left[previous] > 0 && previous != chosen) begin
      goals.hit("a turn ended by the weight");
      goals.hit("the weight 1 used to the end", setup.weight[previous] == 1);
      goals.hit("the weight 15 used to the end", setup.weight[previous] == 15);
    end
    goals.hit("a turn ended early", turn_before > 0 && previous != chosen);
    goals.hit("two turns of one queue in a row", turn_before == 0 && previous == chosen);
  endfunction

  virtual task body();
    goals.need("a turn ended by the weight"); goals.need("a turn ended early"); goals.need("the weight 1 used to the end"); goals.need("the weight 15 used to the end");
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
