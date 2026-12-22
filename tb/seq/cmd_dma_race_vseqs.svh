// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sequences about two events that come close to each other, or in the same cycle.

// The end of one burst, which comes when the test wants it: the last beat of a read, the response of a write
class cmd_dma_gate extends uvm_object;
  bit           write;
  addr_t        address;
  axi4_mem_item t;                 // null until the memory has the request, and for a write its data
  bit           closed;            // everything before the end is done, and the end waits for open()
  bit           ended;
  int unsigned  end_cycle;         // the handshake of the end

  `uvm_object_utils(cmd_dma_gate)

  function new(string name = "cmd_dma_gate");
    super.new(name);
  endfunction

  function void open();
    t.hold = 1'b0;
  endfunction
endclass

// The answers of the memory with gates. It also follows the read beats at the pins, for the goals of AXI-08
class cmd_dma_gate_responder extends axi4_mem_responder;
  `uvm_object_utils(cmd_dma_gate_responder)

  cmd_dma_gate  gates[$];
  axi4_mem_item reads[2][$], writes[2][$];    // by ID: the bursts without an end, the oldest first
  int           taken[2];                     // by ID: the beats of the oldest read that were taken
  bit           any_beat, last_id, last_end;  // the read beat before: its ID, and whether it was the last of its burst
  bit           inside_data;                  // the first beat of the fetch came in the middle of a data burst
  int           from_data;                    // beats of the fetch, after the first, that followed a beat of data
  // What has happened at the pins
  int unsigned  to_fetch, to_data;            // changes of RID from beat to beat, away from a burst that was not at its end
  int unsigned  fetches_in_turn, fetches_inside, fetches_first, fetches_last;

  function new(string name = "cmd_dma_gate_responder");
    super.new(name);
  endfunction

  function cmd_dma_gate gate(bit write, addr_t address);
    gate = cmd_dma_gate::type_id::create("gate");
    gate.write = write; gate.address = address;
    gates.push_back(gate);
  endfunction

  // In the edge of the address handshake of a read, and of the last data beat of a write
  virtual function void respond(axi4_mem_item t);
    int id = int'(t.at.id[0]);
    super.respond(t);
    t.address_cycle = cfg.vif.cb.cycle;
    foreach (gates[g]) if (gates[g].t == null && gates[g].write == t.write && gates[g].address == t.at.addr) begin
      gates[g].t = t;
      if (t.write || t.beats() == 1) begin t.hold = 1'b1; t.wait_before[0] = 0; end
      else t.wait_before[t.beats()-1] = 4;    // time to close the gate after the beat before it
    end
    if (t.write) writes[id].push_back(t); else reads[id].push_back(t);
    close_gates(id);
  endfunction

  function void close_gates(int id);
    foreach (gates[g]) if (gates[g].t != null && !gates[g].closed) begin
      if (gates[g].write) begin
        if (writes[id].size() > 0 && writes[id][0] == gates[g].t) gates[g].closed = 1'b1;
      end else if (reads[id].size() > 0 && reads[id][0] == gates[g].t && taken[id] == gates[g].t.beats() - 1) begin
        gates[g].t.hold = 1'b1;
        gates[g].closed = 1'b1;
      end
    end
  endfunction

  function void end_gate(axi4_mem_item t, int unsigned now);
    foreach (gates[g]) if (gates[g].t == t) begin
      gates[g].ended = 1'b1; gates[g].end_cycle = now;
      gates.delete(g);
      return;
    end
  endfunction

  task watch();
    forever begin
      @(cfg.vif.cb);
      if (cfg.vif.cb.rvalid === 1'b1 && cfg.vif.cb.rready === 1'b1) read_beat(int'(cfg.vif.cb.rid[0]), cfg.vif.cb.cycle);
      if (cfg.vif.cb.bvalid === 1'b1 && cfg.vif.cb.bready === 1'b1) begin
        int id = int'(cfg.vif.cb.bid[0]);
        if (writes[id].size() > 0) end_gate(writes[id].pop_front(), cfg.vif.cb.cycle);
        close_gates(id);
      end
    end
  endtask

  function void read_beat(int id, int unsigned now);
    axi4_mem_item t;
    bit ends;
    if (reads[id].size() == 0) return;        // the monitor reports it
    t = reads[id][0];
    if (any_beat && !last_end && last_id != id) begin
      if (id == 0) to_fetch++; else to_data++;
    end
    if (id == 0) begin
      if (taken[0] == 0) begin inside_data = taken[1] > 0; from_data = 0; end
      else if (last_id == 1) from_data++;
    end
    taken[id]++;
    ends = taken[id] == t.beats();
    if (ends) begin
      taken[id] = 0;
      void'(reads[id].pop_front());
      if (id == 0) begin
        if (from_data == t.beats() - 1) fetches_in_turn++;
        if (from_data == 0 && inside_data) fetches_inside++;
        if (reads[1].size() > 0 && reads[1][0].address_cycle < t.address_cycle) fetches_first++;
      end else if (reads[0].size() > 0 && t.address_cycle < reads[0][0].address_cycle) fetches_last++;
      end_gate(t, now);
    end
    any_beat = 1'b1; last_id = id != 0; last_end = ends;
    close_gates(id);
  endfunction

  function void hold_reads(int id, bit hold);
    foreach (reads[id][n]) reads[id][n].hold = hold;
  endfunction
endclass

// What the sequences below share: the gates, and what the pins show in each cycle. All numbers of cycles are
// those of the interfaces: the number of the edge at which something is sampled
virtual class cmd_dma_gate_vseq extends cmd_dma_base_vseq;
  cmd_dma_gate_responder bus;
  bit                    irq_at[int unsigned];     // irq at each edge. A sequence deletes it when it starts to look
  int unsigned           write_cycle, write_before; // the edges at which the last two register writes took effect or were refused

  function new(string name = "cmd_dma_gate_vseq"); super.new(name); endfunction

  virtual task pre_start();
    cmd_dma_env env;
    super.pre_start();
    if (!$cast(env, p_sequencer.get_parent()) || !$cast(bus, env.axi.responder)) `uvm_fatal("CFG", "this sequence needs the responder with gates")
    fork
      bus.watch();
      watch_irq();
      watch_writes();
    join_none
  endtask

  task watch_irq();
    forever begin
      @(cfg.irq.vif.cb);
      irq_at[cfg.irq.vif.cb.cycle] = cfg.irq.vif.cb.irq;
    end
  endtask

  task watch_writes();
    forever begin
      @(cfg.apb.vif.cb);
      if (cfg.apb.vif.cb.psel === 1'b1 && cfg.apb.vif.cb.penable === 1'b1 && cfg.apb.vif.cb.pready === 1'b1 && cfg.apb.vif.cb.pwrite === 1'b1) begin
        write_before = write_cycle;
        write_cycle = cfg.apb.vif.cb.cycle;
      end
    end
  endtask

  // The first edge that sampled irq at 1, 0 if there is none
  function int unsigned first_irq();
    foreach (irq_at[cycle]) if (irq_at[cycle]) return cycle;
    return 0;
  endfunction

  // Returns in the middle of the cycle that ends with this edge
  task before_edge(int unsigned edge_number);
    do @(negedge cfg.clk_rst.clk); while (cfg.clk_rst.cycle < edge_number);
  endtask

  // A register write that starts there takes effect 2 edges later, and an answer of the memory is taken 1 edge later
  localparam int WRITE_EDGES = 2, ANSWER_EDGES = 1;

  task wait_closed(cmd_dma_gate g);
    int unsigned since = cfg.clk_rst.cycle;
    while (!g.closed) begin
      cfg.clk_rst.wait_cycles(1);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", $sformatf("the %0s burst at %h does not come to its end", g.write ? "write" : "read", g.address))
    end
  endtask

  task wait_ended(cmd_dma_gate g);
    int unsigned since = cfg.clk_rst.cycle;
    while (!g.ended) begin
      cfg.clk_rst.wait_cycles(1);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", $sformatf("the engine does not take the end of the %0s burst at %h", g.write ? "write" : "read", g.address))
    end
  endtask

  task finish(cmd_dma_gate g);
    wait_closed(g);
    g.open();
    wait_ended(g);
    cfg.clk_rst.wait_cycles(4);
  endtask

  // Lets the burst end, and writes the register so that the write takes effect `later` cycles after this end.
  // READY of the engine may move the end. So the caller looks at g.end_cycle and at write_cycle
  task meet(cmd_dma_gate g, int later, uvm_reg rg, bit [31:0] value);
    int unsigned the_end;
    wait_closed(g);
    the_end = cfg.clk_rst.cycle + 12;
    fork
      begin before_edge(the_end - ANSWER_EDGES); g.open(); end
      begin before_edge(the_end + later - WRITE_EDGES); ops.write(rg, value); end
    join
    wait_ended(g);
    cfg.clk_rst.wait_cycles(8);
  endtask

  function bit [31:0] log_word(int place, int n, bit [1:0] resp, bit overflow, bit valid);
    return {18'h0, 2'(n), 2'b00, resp, 2'b00, 2'(place), 2'b00, overflow, valid};
  endfunction

  // A command with one data burst that gets an error: place 1 a read, 2 a write. `at` is the address of this burst
  function cmd_dma_item failing(int place, int n, bit [1:0] resp, output bit [31:0] at);
    int len = $urandom_range(1, 128), beat;
    at = host.place(8 * $urandom_range(0, 400));
    beat = place == 1 ? $urandom_range(0, (len - 1) / 8) : 0;
    cfg.axi.answer(at + 32'(8 * beat), at + 32'(8 * beat + 7), resp, place == 1, place == 2);
    if (place == 1) return command(n, $urandom_range(0, 1) != 0 ? COPY : CRC, len, at, host.place());
    return command(n, $urandom_range(0, 1) != 0 ? COPY : FILL, len, host.place(), at);
  endfunction

  // When a register write and an event of the engine share a cycle, the scoreboard cannot always tell which of
  // them came first. This clears what it and the design keep, and lets both log the same error
  task same_state();
    bit [31:0] at;
    cfg.axi.ranges.delete();
    ops.write(regs.INT_STATUS, 4'hf);
    ops.write(regs.ERR_INFO, 32'h3);
    host.submit(failing(1, 0, SLVERR, at));
    run_all(1);
    check_registers();
  endtask
endclass

// ACC-01: a W1C bit that the engine sets in the cycle of a write, and one cycle before and after it
class cmd_dma_w1c_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_w1c_vseq)
  function new(string name = "cmd_dma_w1c_vseq"); super.new(name); endfunction

  localparam int CPL = 0, CMD_ERR = 1, FETCH_ERR = 2, CQ_ERR = 3, OVERFLOW = 4;
  string names[5] = '{"CPL", "CMD_ERR", "FETCH_ERR", "CQ_ERR", "OVERFLOW"};
  string moments[3] = '{"one cycle before", "in the cycle", "one cycle after"};
  int    queue;                    // of the command that sets the bit
  int    set_after;                // cycles from the handshake that brings the event to the edge that sets the bit

  function string goal(int b, bit old, bit value, int moment);
    return $sformatf("%0s was %0d: a write of %0d %0s", names[b], old, value, moments[moment + 1]);
  endfunction

  function uvm_reg register_of(int b);
    if (b == OVERFLOW) return regs.ERR_INFO;
    return regs.INT_STATUS;
  endfunction

  function bit [31:0] mask_of(int b);
    return b == OVERFLOW ? 32'h2 : 32'h1 << b;
  endfunction

  // Starts a command that sets this bit, and gives the gate of the burst that does it
  task cause(int b, output cmd_dma_gate g);
    bit [31:0] at;
    int        beat = $urandom_range(0, 3);
    queue = $urandom_range(0, cfg.num_sq - 1);
    cfg.axi.ranges.delete();
    case (b)
      CPL:       begin g = bus.gate(1'b1, next_entry()); submit(queue, NOP); end
      CMD_ERR:   begin g = bus.gate(1'b1, next_entry()); host.submit(ending(queue, COPY, 8'($urandom_range(INVALID_OPCODE, INVALID_ADDRESS)))); end
      FETCH_ERR: begin
        cfg.axi.answer(next_fetch(queue) + 32'(8 * beat), next_fetch(queue) + 32'(8 * beat + 7), an_error(), 1'b1, 1'b0);
        g = bus.gate(1'b0, next_fetch(queue));
        submit(queue, NOP);
      end
      CQ_ERR:    begin
        cfg.axi.answer(next_entry(), next_entry() + 15, an_error(), 1'b0, 1'b1);
        g = bus.gate(1'b1, next_entry());
        submit(queue, NOP);
      end
      default:   begin
        int place = $urandom_range(1, 2);
        cmd_dma_item t = failing(place, queue, an_error(), at);
        g = bus.gate(place == 2, at);
        host.submit(t);
      end
    endcase
    host.ring(queue);
  endtask

  // Brings the engine back after it. INT_STATUS and the error log keep their bits
  task recover(int b);
    cfg.axi.ranges.delete();
    if (b == CQ_ERR) begin restart(); return; end
    if (b == FETCH_ERR) begin ops.write(regs.SQ_CTRL[queue], 0); ops.write(regs.SQ_CTRL[queue], 1); end
    host.take(1);
    host.wait_idle();
  endtask

  // Section 4.1: a write of 1 clears the bit, and the engine wins in the same cycle. irq shows each cycle of a
  // bit of INT_STATUS, because INT_ENABLE has this bit alone
  function void check_irq(int b, bit old, bit value, int unsigned set_edge);
    bit level = old;
    int unsigned low = write_cycle < set_edge ? write_cycle : set_edge, high = write_cycle > set_edge ? write_cycle : set_edge;
    for (int unsigned now = low - 2; now <= high + 3; now++) begin
      if (!irq_at.exists(now) || irq_at[now] != level) begin
        `uvm_error("W1C_IRQ", $sformatf("irq is not %0d at the edge %0d. %0s was %0d, the engine sets it at the edge %0d, and a write of %0d takes effect at the edge %0d", level, now, names[b], old, set_edge, value, write_cycle))
        return;
      end
      if (now == set_edge) level = 1'b1;
      else if (now == write_cycle && value) level = 1'b0;
    end
  endfunction

  task one_case(int b, bit old, bit value, int later, bit first);
    cmd_dma_gate g;
    int unsigned set_edge;
    int          moment;
    ops.write(regs.INT_STATUS, 4'hf);
    ops.write(regs.ERR_INFO, 32'h3);
    repeat (int'(old) + (b == OVERFLOW ? 1 : 0)) begin cause(b, g); finish(g); recover(b); end     // the first error sets VALID
    ops.check(register_of(b), old ? mask_of(b) : 0, mask_of(b));
    irq_at.delete();
    cause(b, g);
    meet(g, later, register_of(b), value ? mask_of(b) : 0);
    if (first && b != OVERFLOW) begin
      int unsigned rise = first_irq();
      expect_between({"the cycles from the handshake to the bit ", names[b]}, longint'(rise) - longint'(g.end_cycle), 1, 2);      // section 5.8
      set_after = int'(rise) - 1 - int'(g.end_cycle);
    end
    set_edge = g.end_cycle + set_after;
    moment = int'(write_cycle) - int'(set_edge);
    ops.check(register_of(b), value && moment > 0 ? 0 : mask_of(b), mask_of(b));
    if (b != OVERFLOW) check_irq(b, old, value, set_edge);
    if (moment >= -1 && moment <= 1) goals.hit(goal(b, old, value, moment));
    recover(b);
  endtask

  virtual task body();
    cfg.drops_allowed = 1'b1;          // an error of a completion write drops its command
    for (int b = CPL; b <= OVERFLOW; b++) for (int old = 0; old < 2; old++) for (int value = 0; value < 2; value++) for (int moment = -1; moment <= 1; moment++)
      goals.need(goal(b, old != 0, value != 0, moment));
    host.start(setup);
    for (int b = CPL; b <= OVERFLOW; b++) begin
      setup.int_enable = b == OVERFLOW ? 4'h0 : 4'(mask_of(b));
      ops.write(regs.INT_ENABLE, setup.int_enable);
      // ERR_INFO changes at the edge of the handshake, and a bit of INT_STATUS there or one edge later. The first
      // case, without a write of 1, shows at irq which of the two it is. The delays cover both
      set_after = 0;
      for (int value = 0; value < 2; value++) for (int old = 0; old < 2; old++) for (int later = -1; later <= 2; later++)
        one_case(b, old != 0, value != 0, later, value == 0 && old == 0 && later == -1);
    end
    same_state();
  endtask
endclass

// AXI-08: the beats of a fetch before, after and between those of the data reads
class cmd_dma_read_order_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_read_order_vseq)
  function new(string name = "cmd_dma_read_order_vseq"); super.new(name); endfunction

  typedef enum {IN_TURN, INSIDE, FETCH_FIRST, FETCH_LAST, AT_RANDOM} way_e;
  way_e way;

  // Says in the middle of each cycle which ID the memory may answer next, while both have a burst
  task conduct();
    forever begin
      bit hold_fetch = 1'b0, hold_data = 1'b0;
      @(negedge cfg.clk_rst.clk);
      if (way != AT_RANDOM && bus.reads[0].size() > 0 && bus.reads[1].size() > 0) begin
        bit on_bus = cfg.axi.vif.rvalid === 1'b1, id = on_bus ? cfg.axi.vif.rid[0] : bus.last_id;
        int given = bus.taken[1] + int'(on_bus && id);          // beats of the data burst, with the one on the bus
        case (way)
          IN_TURN:     begin hold_data = id; hold_fetch = !id; end
          INSIDE:      begin
            hold_data  = bus.taken[0] > 0 || (on_bus && !id) || (given > 0 && given < bus.reads[1][0].beats());
            hold_fetch = !hold_data;
          end
          FETCH_FIRST: hold_data = 1'b1;
          default:     hold_fetch = 1'b1;
        endcase
      end
      bus.hold_reads(0, hold_fetch);
      bus.hold_reads(1, hold_data);
    end
  endtask

  // The next command gets its doorbell when a data read of the COPY is outstanding, so this one started before its fetch
  task run_two(bit [7:0] opcode);
    int          n = $urandom_range(0, cfg.num_sq - 1), there = scoreboard.done.size();
    int unsigned since;
    cmd_dma_item first = command(n, COPY, 4096, host.place(8 * $urandom_range(0, 511)), host.place(8 * $urandom_range(0, 511)));
    cmd_dma_item second = command($urandom_range(0, cfg.num_sq - 1), opcode, $urandom_range(1, 600), host.place(), host.place());
    host.submit(first);
    host.ring(n);
    wait_held(1);
    cfg.clk_rst.wait_cycles($urandom_range(0, 150));
    since = cfg.clk_rst.cycle;
    while (bus.reads[1].size() == 0) begin
      cfg.clk_rst.wait_cycles(1);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", "no data read is outstanding")
    end
    host.submit(second);
    host.ring(int'(second.sq));
    host.take(2);
    host.wait_idle();
    expect_equal("the commands that completed", scoreboard.done.size() - there, 2);
    expect_equal("STATUS of the COPY", first.status, OK);
    expect_equal({"STATUS of ", second.convert2string()}, second.status, OK);
    check_destination(first);
    check_destination(second);
  endtask

  // Section 2.3: a data read that was asked for first also ends first, although beats of the fetch came before its end
  task data_read_first();
    int          n = $urandom_range(0, cfg.num_sq - 1), m = (n + 1) % cfg.num_sq;
    bit [31:0]   src = host.place();
    cmd_dma_item t = command(n, COPY, 128, src, host.place());
    cmd_dma_gate d = bus.gate(1'b0, src), f = bus.gate(1'b0, next_fetch(m));
    random_memory();
    cfg.axi.reorder = 1'b1; cfg.axi.interleave = 1'b1;
    host.submit(t);
    host.ring(n);
    wait_closed(d);
    submit(m, NOP);
    host.ring(m);
    wait_closed(f);
    finish(d);
    goals.hit("a data read ends before a fetch, with mixed beats", !f.ended && d.t.address_cycle < f.t.address_cycle);
    finish(f);
    host.take(2);
    host.wait_idle();
    check_destination(t);
    check_registers();
  endtask

  virtual task body();
    goals.need("RID from 0 to 1 in the middle of a fetch"); goals.need("RID from 1 to 0 in the middle of a data burst");
    goals.need("a fetch in turn with data, beat by beat"); goals.need("a whole fetch in the middle of a data burst");
    goals.need("a fetch ended before a data burst that started earlier"); goals.need("a fetch ended after a data burst that started earlier");
    goals.need("both directions with the order at random"); goals.need("a data read ends before a fetch, with mixed beats");
    host.start(setup);
    data_read_first();             // before conduct(), which would open the gates
    fork conduct(); join_none
    for (int w = IN_TURN; w <= AT_RANDOM; w++) begin
      int unsigned fetch_before, data_before;
      way = way_e'(w);
      fetch_before = bus.to_fetch; data_before = bus.to_data;
      for (int opcode = COPY; opcode <= CRC; opcode++) begin
        random_memory();
        cfg.axi.interleave = 1'b1; cfg.axi.reorder = 1'b1;
        cfg.axi.r_delay_min = 4; cfg.axi.r_delay_max = 20;
        // A slow write side keeps the engine from reading ahead, and then few data reads are outstanding with the fetch
        if (way != AT_RANDOM) begin
          cfg.axi.r_gap_min = 0; cfg.axi.r_gap_max = 0; cfg.axi.b_delay_min = 0; cfg.axi.b_delay_max = 5;
          cfg.axi.aw_stall = $urandom_range(0, 30); cfg.axi.w_stall = $urandom_range(0, 30);
        end
        run_two(8'(opcode));
      end
      if (way == AT_RANDOM) goals.hit("both directions with the order at random", bus.to_fetch > fetch_before && bus.to_data > data_before);
    end
    goals.hit("RID from 0 to 1 in the middle of a fetch", bus.to_data > 0);
    goals.hit("RID from 1 to 0 in the middle of a data burst", bus.to_fetch > 0);
    goals.hit("a fetch in turn with data, beat by beat", bus.fetches_in_turn > 0);
    goals.hit("a whole fetch in the middle of a data burst", bus.fetches_inside > 0);
    goals.hit("a fetch ended before a data burst that started earlier", bus.fetches_first > 0);
    goals.hit("a fetch ended after a data burst that started earlier", bus.fetches_last > 0);
    check_registers();
  endtask
endclass

// EN-06: CTRL.ENABLE cannot go back to 1 while the engine finishes its work
class cmd_dma_enable_busy_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_enable_busy_vseq)
  function new(string name = "cmd_dma_enable_busy_vseq"); super.new(name); endfunction

  // Reads STATUS without a pause until BUSY is 0
  task poll_idle();
    bit [31:0] status;
    int unsigned since = cfg.clk_rst.cycle;
    do begin
      ops.read(regs.STATUS, status);
      if (cfg.clk_rst.cycle - since > cfg.hang_limit) `uvm_fatal("HANG", "STATUS.BUSY does not go to 0")
    end while (status[0]);
  endtask

  virtual task body();
    cfg.drops_allowed = 1'b1;          // the enable drops the commands that are left
    goals.need("a write of 1 with CTRL.ENABLE 0 and STATUS.BUSY 1"); goals.need("it was the access after the write of 0");
    goals.need("a data burst was outstanding"); goals.need("a second command was held"); goals.need("commands were left in the queue");
    host.start(setup);
    for (int round = 0; round < 9; round++) begin
      int          behind = round % 3 == 2 ? 3 : round % 3, n = $urandom_range(0, cfg.num_sq - 1), start;
      int unsigned fetches;
      bit [31:0]   enable, status;
      cmd_dma_item t = command(n, COPY, 4096, host.place(8 * $urandom_range(0, 511)), host.place(8 * $urandom_range(0, 511))), next;
      random_memory();
      host.submit(t);
      repeat (behind) submit(n, FILL, 64, 0, host.place());
      host.ring(n);
      wait_held(behind > 0 ? 2 : 1);
      cfg.clk_rst.wait_cycles($urandom_range(0, 250));
      ops.write(regs.CTRL, 0);
      cfg.apb.err_mode = APB_ERR_EXPECTED;
      ops.write(regs.CTRL, 1, 1'b1);
      cfg.apb.err_mode = APB_ERR_UNEXPECTED;
      ops.read(regs.CTRL, enable);
      ops.read(regs.STATUS, status);
      expect_equal("CTRL after the refused write", enable, 0);
      // BUSY cannot go from 0 to 1 while CTRL.ENABLE is 0, so it was 1 at the write too
      goals.hit("a write of 1 with CTRL.ENABLE 0 and STATUS.BUSY 1", enable == 0 && status[0] && t.done_cycle == 0);
      goals.hit("it was the access after the write of 0", write_cycle - write_before == 2);      // section 2.2: two cycles each
      goals.hit("a data burst was outstanding", scoreboard.off_data);
      goals.hit("a second command was held", scoreboard.off_held == 2);
      poll_idle();
      if (round >= 3) begin ops.check(regs.CTRL, 0); check_registers(); end        // before that the enable comes at once
      expect_equal("the commands that the engine holds when it is idle", scoreboard.held.size(), 0);
      if (t.done_cycle == 0) `uvm_error("EXPECT", "the COPY that was running is not completed")
      expect_equal("its STATUS", t.status, OK);
      check_destination(t);
      goals.hit("commands were left in the queue", scoreboard.rung(n) > 0);
      fetches = scoreboard.fetches;
      host.enable(setup);
      ops.check(regs.CTRL, 1);
      // The engine works again, from empty queues
      start = scoreboard.done.size();
      next = command(n, COPY, 64, host.place(), host.place());
      host.submit(next);
      run_all(1);
      expect_equal("the fetches after the enable", scoreboard.fetches - fetches, 1);
      expect_equal("the index of the first completion entry", scoreboard.done[start].cq_index, 0);
      check_destination(next);
    end
    check_registers();
  endtask
endclass

// ERR-03: an error of a read and one of a write in one command, in both orders and in one cycle
class cmd_dma_two_errors_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_two_errors_vseq)
  function new(string name = "cmd_dma_two_errors_vseq"); super.new(name); endfunction

  // later: the cycles from the end of the read to the response of the write
  task one_case(int later);
    int          n = $urandom_range(0, cfg.num_sq - 1), there = scoreboard.done.size(), burst = $urandom_range(0, 28), beat = $urandom_range(0, 15), moment;
    bit [1:0]    read_resp = an_error(), write_resp = an_error();
    int unsigned the_end;
    cmd_dma_item bad = command(n, COPY, 4096, host.place(128 * $urandom_range(0, 31)), host.place(128 * $urandom_range(0, 31)));
    cmd_dma_item good = command(n, COPY, 64, host.place(), host.place());
    bit [31:0]   write_at = bad.dst + 32'(128 * burst), read_at = bad.src + 32'(128 * (burst + $urandom_range(1, 2)));
    cmd_dma_gate r, w;
    cfg.axi.ranges.delete();
    cfg.axi.answer(read_at + 32'(8 * beat), read_at + 32'(8 * beat + 7), read_resp, 1'b1, 1'b0);
    cfg.axi.answer(write_at, write_at + 127, write_resp, 1'b0, 1'b1);
    r = bus.gate(1'b0, read_at);
    w = bus.gate(1'b1, write_at);
    fill_bytes(bad.dst - 16, 16, 8'h5a);
    fill_bytes(bad.dst + 4096, 16, 8'ha5);
    host.submit(bad);
    host.submit(good);
    host.ring(n);
    wait_closed(r);
    wait_closed(w);
    the_end = cfg.clk_rst.cycle + 12 + (later < 0 ? -later : 0);
    fork
      begin before_edge(the_end - ANSWER_EDGES); r.open(); end
      begin before_edge(the_end + later - ANSWER_EDGES); w.open(); end
    join
    wait_ended(r);
    wait_ended(w);
    host.take(2);
    host.wait_idle();
    // Section 6.2: READ_ERROR in every order, and one entry for each command
    expect_equal("STATUS in the entry", host.entries[host.entries.size()-2][127:120], READ_ERROR);
    expect_equal("CID in the entry", host.entries[host.entries.size()-2][111:96], bad.cid);
    expect_equal("the commands that completed", scoreboard.done.size() - there, 2);
    expect_equal("STATUS of the command behind it", good.status, OK);
    check_destination(good);
    expect_bytes("before the destination", bad.dst - 16, 16, 8'h5a);
    expect_bytes("after the destination", bad.dst + 4096, 16, 8'ha5);
    // Section 6.5: the first error is in the log, and the read when both come in one cycle
    moment = int'(w.end_cycle) - int'(r.end_cycle);
    if (moment >= 0) begin
      ops.check(regs.ERR_INFO, log_word(1, n, read_resp, 1'b1, 1'b1));
      ops.check(regs.ERR_ADDR, read_at);
    end else begin
      ops.check(regs.ERR_INFO, log_word(2, n, write_resp, 1'b1, 1'b1));
      ops.check(regs.ERR_ADDR, write_at);
    end
    ops.check(regs.INT_STATUS, 4'b0011);
    check_registers();                 // the scoreboard has to see the same order
    ops.write(regs.INT_STATUS, 4'hf);
    ops.write(regs.ERR_INFO, 32'h3);
    goals.hit("the read first, with the write outstanding", moment > 0 && bad.open_writes > 0);
    goals.hit("the write first, with the read outstanding", moment < 0 && bad.open_reads > 0);
    goals.hit("the read one cycle before the write", moment == 1);
    goals.hit("the write one cycle before the read", moment == -1);
    goals.hit("both in one cycle", moment == 0);
  endtask

  virtual task body();
    goals.need("the read first, with the write outstanding"); goals.need("the write first, with the read outstanding"); goals.need("both in one cycle");
    goals.need("the read one cycle before the write"); goals.need("the write one cycle before the read");
    host.start(setup);
    repeat (2) for (int later = -3; later <= 3; later++) begin
      random_memory();
      cfg.axi.reorder = 1'b0; cfg.axi.interleave = 1'b0;
      one_case(later);
    end
    one_case(-60);
    one_case(60);
  endtask
endclass

// LOG-04: the write that clears VALID, around the cycle of the next error
class cmd_dma_log_clear_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_log_clear_vseq)
  function new(string name = "cmd_dma_log_clear_vseq"); super.new(name); endfunction

  function string goal(int place, int moment);
    return $sformatf("an error of a %0s, and the clear %0d cycles after it", place == 1 ? "read" : "write", moment);
  endfunction

  // moment: the cycles from the error to the clear, as they were
  task one_case(int place, int later, output int moment);
    int          n = $urandom_range(0, cfg.num_sq - 1), old_place = $urandom_range(1, 2);
    bit [1:0]    old_resp = an_error();
    bit [31:0]   old_at, at;
    cmd_dma_item t;
    cmd_dma_gate g;
    cfg.axi.ranges.delete();
    ops.write(regs.ERR_INFO, 32'h3);
    host.submit(failing(old_place, n, old_resp, old_at));
    run_all(1);
    ops.check(regs.ERR_INFO, log_word(old_place, n, old_resp, 1'b0, 1'b1));
    ops.check(regs.ERR_ADDR, old_at);
    // The second error has another queue, another response and another address
    t = failing(place, (n + 1) % cfg.num_sq, old_resp ^ 2'b01, at);
    g = bus.gate(place == 2, at);
    host.submit(t);
    host.ring(int'(t.sq));
    meet(g, later, regs.ERR_INFO, 32'h1);
    moment = int'(write_cycle) - int'(g.end_cycle);
    if (moment <= 0) begin
      ops.check(regs.ERR_INFO, log_word(place, int'(t.sq), old_resp ^ 2'b01, 1'b0, 1'b1));
      ops.check(regs.ERR_ADDR, at);
    end else begin
      ops.check(regs.ERR_INFO, log_word(old_place, n, old_resp, 1'b1, 1'b0));
      ops.check(regs.ERR_ADDR, old_at);
    end
    if (moment >= -2 && moment <= 2) goals.hit(goal(place, moment));
    host.take(1);
    host.wait_idle();
  endtask

  virtual task body();
    for (int place = 1; place <= 2; place++) for (int moment = -2; moment <= 2; moment++) goals.need(goal(place, moment));
    host.start(setup);
    for (int place = 1; place <= 2; place++) for (int later = -2; later <= 2; later++) for (int attempt = 0; attempt < 4; attempt++) begin
      int moment;
      one_case(place, later, moment);
      if (attempt > 0 && moment == later) break;
    end
    same_state();
  endtask
endclass

// INT-10: the enable in the cycle in which the timer sets the count to 0, and around it
class cmd_dma_timer_enable_vseq extends cmd_dma_gate_vseq;
  `uvm_object_utils(cmd_dma_timer_enable_vseq)
  function new(string name = "cmd_dma_timer_enable_vseq"); super.new(name); endfunction

  localparam int    TIMEOUT = 500;
  localparam string COUNT = "tb_top.u_dut.u_irq.pending_q";     // the pins do not show the count (section 5.8)
  int unsigned count_now, count_zero;                            // the count, and the last edge that set it to 0

  task follow_count();
    uvm_hdl_data_t value;
    forever begin
      @(negedge cfg.clk_rst.clk);
      if (!uvm_hdl_read(COUNT, value)) `uvm_fatal("COUNT", {"the test cannot read ", COUNT})
      if (count_now != 0 && value[31:0] == 0) count_zero = cfg.clk_rst.cycle - 1;
      count_now = value[31:0];
    end
  endtask

  // One completion is pending, and the engine is disabled and idle. first: the handshake of the completion
  task leave_one(output int unsigned first);
    int there;
    restart();
    ops.write(regs.INT_STATUS, 4'hf);
    irq_at.delete();
    there = scoreboard.done.size();
    submit($urandom_range(0, cfg.num_sq - 1), NOP);
    for (int n = 0; n < cfg.num_sq; n++) if (host.tail[n] != 0) host.ring(n);
    wait_done(there + 1);
    first = scoreboard.done[there].done_cycle;
    host.stop();
    expect_equal("the count inside the block", count_now, 1);
  endtask

  function string goal(int moment);
    return $sformatf("the enable %0d cycles after the timer set the count to 0", moment);
  endfunction

  virtual task body();
    int unsigned first, rise, zero_after;
    for (int moment = -3; moment <= 3; moment++) goals.need(goal(moment));
    setup.count = 255; setup.timeout = TIMEOUT; setup.int_enable = 4'h1;
    fork follow_count(); join_none
    host.start(setup);
    // Without an enable: how many cycles after the completion the timer sets the count to 0
    leave_one(first);
    wait_irq(rise, TIMEOUT + 200);
    expect_between("the cycles of the timer", rise - first, TIMEOUT, TIMEOUT + 2);
    cfg.clk_rst.wait_cycles(4);
    expect_equal("the count after the timer", count_now, 0);
    zero_after = count_zero - first;
    for (int later = -3; later <= 3; later++) begin
      int moment;
      leave_one(first);
      before_edge(first + zero_after + later - WRITE_EDGES);
      host.enable(setup);
      cfg.clk_rst.wait_cycles(6);
      moment = int'(write_cycle) - int'(first + zero_after);
      expect_equal("the count after the enable", count_now, 0);
      ops.check(regs.INT_STATUS, moment >= 0, 32'h1);
      if (moment >= 0) expect_between("the cycles of the timer with an enable", longint'(first_irq()) - longint'(first), TIMEOUT, TIMEOUT + 2);
      if (moment >= -3 && moment <= 3) goals.hit(goal(moment), count_zero == (moment < 0 ? write_cycle : first + zero_after));
      // The count is 0: nothing sets the bit without a new completion, and a new one starts the timer
      ops.write(regs.INT_STATUS, 4'h1);
      cfg.clk_rst.wait_cycles(2);
      irq_at.delete();
      cfg.clk_rst.wait_cycles(TIMEOUT + 20);
      expect_equal("the edge with irq at 1 without a new completion", first_irq(), 0);
      ops.check(regs.INT_STATUS, 0, 32'h1);
      submit(0, NOP);
      host.ring(0);
      wait_done(scoreboard.done.size() + 1);
      first = scoreboard.done[scoreboard.done.size()-1].done_cycle;
      wait_irq(rise, TIMEOUT + 200);
      expect_between("the cycles of the timer after the enable", rise - first, TIMEOUT, TIMEOUT + 2);
    end
    same_state();
  endtask
endclass
