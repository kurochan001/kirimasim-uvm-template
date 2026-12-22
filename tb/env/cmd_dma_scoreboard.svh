// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Follows the engine from what is on its pins, and compares every burst with what the specification asks.
//
// The expected side knows the commands and the data from the sequences, the settings from the writes on
// APB, and the results from the C++ model. It never looks into the memory: a wrong write of the engine
// would be in there, and would become an expectation.
class cmd_dma_scoreboard extends uvm_component;
  `uvm_component_utils(cmd_dma_scoreboard)

  typedef struct packed { bit [31:0] address; int beats; } piece_t;   // a burst that has to come

  cmd_dma_env_cfg cfg;
  uvm_analysis_imp_submitted #(cmd_dma_item, cmd_dma_scoreboard) submitted;   // a command, before its doorbell
  uvm_analysis_imp_apb       #(apb_item, cmd_dma_scoreboard)     apb;
  uvm_analysis_imp_request   #(axi4_mem_item, cmd_dma_scoreboard) request;    // at the handshake of an address
  uvm_analysis_imp_burst     #(axi4_mem_item, cmd_dma_scoreboard) burst;      // at the end of a burst
  uvm_analysis_port          #(cmd_dma_item)                     completed;

  // The registers, as software wrote them
  bit        enabled, weighted;
  bit [3:0]  sq_enabled, int_enable;
  bit [31:0] sq_base[4], cq_base;
  int        sq_entries[4], cq_entries, sq_tail[4], cq_head, count, timeout;
  bit [3:0]  weight[4];

  // What follows for the engine. The tests compare the registers with these values when the engine is idle
  bit          halted;
  bit [3:0]    stopped;
  int          sq_head[4], cq_tail;
  bit          phase;
  int unsigned stat_cpl, stat_bytes, pending;   // pending: completions below INT_COALESCE.COUNT
  int unsigned stat_cleared;                    // the edge of the last clear of the statistics
  bit [3:0]    int_status;                      // without the timer: see settle_timer
  bit          cpl_by_timer;                    // what has set INT_STATUS.CPL last: the timer, or the count
  bit          log_valid, log_overflow;
  bit [1:0]    log_place, log_resp, log_sq;
  bit [31:0]   log_address;
  protected bit          log_of_write;          // the log holds the error of a write, which came at this edge
  protected int unsigned log_cycle;

  // What the engine was doing when CTRL.ENABLE went to 0
  int          off_held;
  bit          off_fetching, off_data, off_waiting;

  // Commands on their way
  cmd_dma_item waiting[4][$];          // submitted, not fetched
  int          announced[4];           // those of them that are behind the doorbell. SQ_SIZE may change before the enable that drops them
  cmd_dma_item held[$];                // fetched, not completed. The first one is executed
  cmd_dma_item done[$];                // completed, in this order
  int          order[$];               // the queue of each fetch
  int unsigned order_valid[$];         // and the edge that sampled its ARVALID first
  bit          fetching;
  int          reads_open, writes_open;   // data bursts
  int          fetch_sq, fetch_rivals;
  int unsigned counted, discarded, extra, duplicate, last_done, fetches, timer_start;
  int unsigned in_a_row;               // the completions since the last enable or reset

  protected axi4_memory   known;                // the bytes that software wrote and that commands have to write
  protected piece_t       reads[$], writes[$];  // of the command that is executed, in their order
  protected bit [63:0]    expected[];           // what the command has to write, in beats
  protected int unsigned  engine_off, queue_off[4];   // the edge at which a change forbade further fetches (section 5.3)
  protected int unsigned  fetch_failed[4];            // the edge of the last error of a fetch
  protected int unsigned  written_size, model_status, model_crc, model_bytes, offset;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    submitted = new("submitted", this);
    apb       = new("apb", this);
    request   = new("request", this);
    burst     = new("burst", this);
    completed = new("completed", this);
    known     = axi4_memory::type_id::create("known");
    reset_state();
  endfunction

  virtual task run_phase(uvm_phase phase);
    forever begin
      @(posedge cfg.clk_rst.clk);
      if (!cfg.clk_rst.rst_n) reset_state();
    end
  endtask

  // Commands that will still complete: those behind a doorbell, and those that the engine holds
  function int open_commands();
    open_commands = held.size();
    foreach (waiting[n]) open_commands += rung(n);
  endfunction

  // The commands of a queue that the engine may fetch
  function int rung(int n);
    return (sq_tail[n] - sq_head[n] + sq_entries[n]) % sq_entries[n];
  endfunction

  protected function void fault(string id, string text);
    `uvm_error(id, $sformatf("%s (cycle %0d)", text, cfg.clk_rst.cycle))
  endfunction

  protected function void reset_state();
    foreach (waiting[n]) begin
      discarded += waiting[n].size();
      waiting[n].delete();
      sq_base[n] = '0; sq_entries[n] = 2; weight[n] = 1; sq_tail[n] = 0; sq_head[n] = 0; announced[n] = 0;
    end
    drop_held();
    enabled = 0; weighted = 0; sq_enabled = '0; int_enable = '0; cq_base = '0; cq_entries = 2; cq_head = 0; count = 1; timeout = 0;
    halted = 0; stopped = '0; cq_tail = 0; phase = 1; stat_cpl = 0; stat_bytes = 0; pending = 0; int_status = '0;
    log_valid = 0; log_overflow = 0; log_place = 0; log_resp = 0; log_sq = 0; log_address = 0;
    fetching = 0; reads_open = 0; writes_open = 0; in_a_row = 0;
  endfunction

  protected function void drop_held();
    discarded += held.size();
    held.delete(); reads.delete(); writes.delete();
  endfunction

  // Software ------------------------------------------------------------------------------------------

  virtual function void write_submitted(cmd_dma_item t);
    counted++;
    waiting[t.sq].push_back(t);
    t.store_source(known);
  endfunction

  virtual function void write_apb(apb_item t);
    int n = int'(t.addr[6:5]);
    if (!t.write || t.slverr || !t.completed()) return;
    settle_timer(t.end_cycle);
    case (t.addr[11:0]) inside
      12'h004: begin
        if (t.wdata[0] && !enabled) empty_queues();
        if (!t.wdata[0] && enabled) begin
          engine_off = t.end_cycle;
          off_held = held.size(); off_fetching = fetching; off_data = reads_open + writes_open > 0; off_waiting = held.size() > 0 && cq_full() && reads_open + writes_open == 0;
        end
        enabled = t.wdata[0];
      end
      12'h00c: weighted = t.wdata[0];
      12'h010: int_status &= ~t.wdata[3:0];
      12'h014: int_enable = t.wdata[3:0];
      12'h018: begin count = int'(t.wdata[7:0]); timeout = int'(t.wdata[31:16]); end
      12'h020: begin log_valid &= !t.wdata[0]; log_overflow &= !t.wdata[1]; end
      12'h03c: if (t.wdata[0]) begin stat_cpl = 0; stat_bytes = 0; stat_cleared = t.end_cycle; end
      12'h040: cq_base = {t.wdata[31:4], 4'h0};
      12'h044: cq_entries = int'(t.wdata[8:0]);
      12'h048: begin
        if (cq_full() && held.size() > 0) held[0].waited = 1'b1;
        cq_head = int'(t.wdata[7:0]);
      end
      [12'h100:12'h17f]: case (t.addr[4:0])
        5'h00: sq_base[n] = {t.wdata[31:5], 5'h0};
        5'h04: sq_entries[n] = int'(t.wdata[8:0]);
        5'h08: begin
          // An error of a fetch in the same cycle wins (section 6.3), whichever of the two arrives here first
          if (t.wdata[0] && !sq_enabled[n] && fetch_failed[n] != t.end_cycle) stopped[n] = 1'b0;
          if (!t.wdata[0] && sq_enabled[n]) queue_off[n] = t.end_cycle;
          sq_enabled[n] = t.wdata[0];
        end
        5'h0c: weight[n] = t.wdata[3:0];
        5'h10: begin
          sq_tail[n] = int'(t.wdata[7:0]); announced[n] = rung(n);
          if (sq_enabled[n] && rung(n) > waiting[n].size()) fault("SCB_DOORBELL", $sformatf("the doorbell of SQ %0d announces %0d commands, and the test submitted %0d", n, rung(n), waiting[n].size()));
        end
        default: ;
      endcase
      default: ;
    endcase
  endfunction

  // CTRL.ENABLE goes from 0 to 1 (section 5.1)
  protected function void empty_queues();
    foreach (waiting[n]) begin
      repeat (announced[n]) if (waiting[n].size() > 0) begin void'(waiting[n].pop_front()); discarded++; end
      sq_head[n] = 0; sq_tail[n] = 0; announced[n] = 0;
    end
    cq_head = 0; cq_tail = 0; phase = 1; pending = 0; stopped = '0; halted = 0; in_a_row = 0;
  endfunction

  function bit cq_full();
    return (cq_tail + 1) % cq_entries == cq_head;
  endfunction

  // Bursts of the engine --------------------------------------------------------------------------------

  virtual function void write_request(axi4_mem_item t);
    if (t.at.id != 0) begin
      if (t.write) writes_open++; else reads_open++;
      if (held.size() > 0 && (held[0].read_error || held[0].write_error) && t.valid_cycle >= held[0].error_cycle + 2)
        fault("SCB_AFTER_ERROR", {"a new data burst after an error: ", t.convert2string()});
    end
    if (t.write) begin
      if (t.at.id == 0 && cq_full()) fault("SCB_CQ_FULL", "a completion entry is written although the completion queue is full");
      return;
    end
    if (t.at.id != 0) return;
    // Two held commands leave no room, and a change that forbids the fetch holds from the second cycle on
    if (held.size() >= 2) fault("SCB_FETCH", "a fetch although the engine holds two commands");
    if ((!enabled || halted) && t.valid_cycle >= engine_off + 2) fault("SCB_FETCH", "a fetch after CTRL.ENABLE went to 0 or the engine halted");
    if (fetching) fault("SCB_FETCH", "a second fetch starts before the first has ended");
    fetches++;
    fetching = 1'b1; fetch_sq = -1; fetch_rivals = 0;
    for (int n = 0; n < cfg.num_sq; n++) begin
      if (sq_enabled[n] && !stopped[n] && rung(n) > 0) fetch_rivals++;
      if (rung(n) > 0 && t.at.addr == sq_base[n] + 32 * sq_head[n]) fetch_sq = n;
    end
    if (fetch_sq >= 0) begin
      order.push_back(fetch_sq);
      order_valid.push_back(t.valid_cycle);
      if ((!sq_enabled[fetch_sq] || stopped[fetch_sq]) && t.valid_cycle >= queue_off[fetch_sq] + 2) fault("SCB_FETCH", $sformatf("a fetch from SQ %0d, which is disabled or stopped", fetch_sq));
    end
    if (fetch_sq < 0 || t.beats() != 4) fault("SCB_FETCH", {"not the fetch of a command behind a doorbell: ", t.convert2string()});
  endfunction

  virtual function void write_burst(axi4_mem_item t);
    settle_timer(t.end_cycle);
    if (!t.write && t.at.id == 0) fetched(t);
    else if (t.write && t.at.id == 0) entry(t);
    else if (held.size() == 0) fault("SCB_STRAY", {"a data burst, and no command is executed: ", t.convert2string()});
    else begin
      if (t.write) writes_open--; else reads_open--;
      data_burst(t);
      if (t.failed()) begin
        if (!held[0].read_error && !held[0].write_error) begin
          held[0].error_cycle = t.end_cycle; held[0].open_reads = reads_open; held[0].open_writes = writes_open;
        end
        if (t.write) held[0].write_error = 1'b1; else held[0].read_error = 1'b1;
        log_error(t.write ? 2 : 1, t, int'(held[0].sq));
      end
    end
  endfunction

  protected function void fetched(axi4_mem_item t);
    cmd_dma_item command;
    int unsigned words[8];
    fetching = 1'b0;
    if (fetch_sq < 0) return;
    if (t.failed()) begin
      stopped[fetch_sq] = 1'b1; queue_off[fetch_sq] = t.end_cycle; fetch_failed[fetch_sq] = t.end_cycle;
      int_status[2] = 1'b1;
      log_error(0, t, fetch_sq);
      return;
    end
    if (halted || waiting[fetch_sq].size() == 0) return;      // a halted engine drops the command and keeps the head
    command = waiting[fetch_sq].pop_front();
    command.pack_words(words);
    foreach (t.data[n]) if (t.data[n] != {words[2*n+1], words[2*n]}) fault("SCB_COMMAND", {"the memory does not hold the command of the test: ", command.convert2string()});
    sq_head[fetch_sq] = (sq_head[fetch_sq] + 1) % sq_entries[fetch_sq]; announced[fetch_sq]--;
    command.sq_head = 8'(sq_head[fetch_sq]);
    command.fetch_cycle = t.end_cycle;
    command.rivals = fetch_rivals; command.weighted = weighted; command.weight = weight[fetch_sq];
    held.push_back(command);
    if (held.size() == 1) execute(command);
  endfunction

  // The results of a command, and the bursts that it needs (section 5.5)
  protected function void execute(cmd_dma_item t);
    // The arrays for the model are variables of this function: kirimasim does not pass members of a class
    // to an open array (G11 in docs/notes/tool-gaps.md)
    int unsigned  words[8];
    byte unsigned source[4096], result[4096];
    bit           missing = 1'b0;
    t.pack_words(words);
    offset = 0;
    if (t.reads()) for (int at = 0; at < int'(t.len) && at < 4096; at += 8) begin
      bit [63:0] line = known.read_line(t.src + 32'(at));
      if ((cmd_dma_item::strobes(int'(t.len) - at) & ~known.marks(t.src + 32'(at))) != 0) missing = 1'b1;
      for (int k = 0; k < 8; k++) source[at + k] = line[8*k +: 8];
    end
    cmd_dma_model_execute(words, source, result, written_size, model_status, model_crc, model_bytes);
    expected = new[(int'(written_size) + 7) / 8];
    foreach (expected[n]) begin
      bit [63:0] line;
      for (int k = 0; k < 8; k++) line[8*k +: 8] = result[8*n + k];
      expected[n] = line;
    end
    t.overlap = t.opcode == COPY && model_status == OK && t.src < t.dst + t.len && t.dst < t.src + t.len;
    if (model_status != OK) return;
    if (missing) fault("SCB_SOURCE", {"the test did not say what is at SRC: ", t.convert2string()});
    if (t.reads()) split(t.src, int'(t.len), reads);
    if (t.writes()) split(t.dst, int'(t.len), writes);
  endfunction

  protected function void split(bit [31:0] address, int len, ref piece_t pieces[$]);
    int left = (len + 7) / 8;
    while (left > 0) begin
      int beats = (4096 - int'(address[11:0])) / 8;
      if (beats > 16) beats = 16;
      if (beats > left) beats = left;
      pieces.push_back('{address, beats});
      address += 32'(8 * beats);
      left -= beats;
    end
  endfunction

  protected function void data_burst(axi4_mem_item t);
    cmd_dma_item command = held[0];
    piece_t want;
    if ((t.write ? writes.size() : reads.size()) == 0) begin
      fault("SCB_STRAY", $sformatf("%s, and the command needs no more: %s", t.convert2string(), command.convert2string()));
      return;
    end
    want = t.write ? writes.pop_front() : reads.pop_front();
    if (t.at.addr != want.address || t.beats() != want.beats)
      fault("SCB_BURST", $sformatf("%s, and the next one has to be at %h with %0d beats", t.convert2string(), want.address, want.beats));
    if (!t.write) return;
    foreach (t.data[n]) begin
      bit [7:0]  strobes = cmd_dma_item::strobes(int'(command.len) - int'(offset));
      bit [63:0] lanes;
      for (int k = 0; k < 8; k++) lanes[8*k +: 8] = {8{strobes[k]}};
      if (t.strb[n] != strobes) fault("SCB_STROBE", $sformatf("beat %0d has the strobes %b instead of %b: %s", n, t.strb[n], strobes, t.convert2string()));
      // The content of the destination is free when a COPY overlaps itself, and after an error of a read. The
      // engine takes such an error at the end of the read burst, and may have written a part of its data by
      // then. So wrong data waits here until the status of the command is known
      if (command.wrong_data == "" && !command.overlap && ((t.data[n] ^ expected[offset / 8]) & lanes) != 0)
        command.wrong_data = $sformatf("the bytes from %0d on are %h instead of %h in the lanes %b: %s", offset, t.data[n], expected[offset / 8], strobes, command.convert2string());
      offset += 8;
    end
  endfunction

  // A completion entry, at its response (sections 5.7 and 6.4)
  protected function void entry(axi4_mem_item t);
    cmd_dma_item command;
    if (held.size() == 0) begin
      if (done.size() > 0 && t.data.size() == 2 && t.data[1][47:32] == done[done.size()-1].cid && t.data[1][17:16] == done[done.size()-1].sq) begin
        duplicate++;
        fault("SCB_DUPLICATE", {"a second completion entry for ", done[done.size()-1].convert2string()});
      end else begin
        extra++;
        fault("SCB_EXTRA", {"a completion entry, and no command is executed: ", t.convert2string()});
      end
      return;
    end
    command = held[0];
    command.status = command.read_error ? READ_ERROR : command.write_error ? WRITE_ERROR : 8'(model_status);
    command.crc = command.status == OK ? model_crc : 0;
    command.cq_index = cq_tail; command.phase = phase;
    if (command.status inside {READ_ERROR, WRITE_ERROR}) ;
    else if (reads.size() + writes.size() > 0) fault("SCB_EARLY", $sformatf("the completion entry comes before %0d bursts of %s", reads.size() + writes.size(), command.convert2string()));
    if (command.wrong_data != "" && !command.read_error) fault("SCB_DATA", command.wrong_data);
    compare_entry(t, command);

    if (t.failed()) begin
      halted = 1'b1; engine_off = t.end_cycle;
      int_status[3] = 1'b1;
      log_error(3, t, int'(command.sq));
      forget_destination(command);
      drop_held();
      return;
    end
    if (command.status == OK && !command.overlap) 
      foreach (expected[n]) known.write_line(command.dst + 32'(8 * n), expected[n], cmd_dma_item::strobes(int'(written_size) - 8 * n));
    else forget_destination(command);
    command.done_cycle = t.end_cycle;
    last_done = t.end_cycle;
    cq_tail = (cq_tail + 1) % cq_entries;
    if (cq_tail == 0) phase = !phase;
    if (t.end_cycle != stat_cleared) begin       // what comes in the cycle of a clear is lost (section 5.9)
      stat_cpl++;
      if (command.status == OK) stat_bytes += model_bytes;
    end
    if (command.status != OK) int_status[1] = 1'b1;
    if (pending == 0) timer_start = t.end_cycle;
    pending++;
    if (pending >= count) begin int_status[0] = 1'b1; pending = 0; cpl_by_timer = 1'b0; end
    reads.delete(); writes.delete();
    void'(held.pop_front());
    done.push_back(command);
    in_a_row++;
    completed.write(command);
    if (held.size() > 0) execute(held[0]);
  endfunction

  protected function void compare_entry(axi4_mem_item t, cmd_dma_item command);
    if (t.at.addr != cq_base + 32'(16 * cq_tail) || t.beats() != 2) begin
      fault("SCB_ENTRY", $sformatf("%s, and entry %0d is at %h", t.convert2string(), cq_tail, cq_base + 32'(16 * cq_tail)));
      return;
    end
    for (int word = 0; word < 4; word++) begin
      bit [31:0] got = t.data[word / 2][32 * (word % 2) +: 32];
      bit [31:0] want = cmd_dma_model_entry_word(word, command.crc, command.sq_head, command.sq, command.cid, phase, command.status);
      if (got != want && !(word == 0 && command.overlap))
        fault("SCB_ENTRY", $sformatf("word %0d of the completion entry is %h instead of %h: %s", word, got, want, command.convert2string()));
      if (word % 2 == 0 && t.strb[word / 2] != 8'hff) fault("SCB_STROBE", {"a completion entry without all of its strobes: ", command.convert2string()});
    end
  endfunction

  protected function void forget_destination(cmd_dma_item t);
    if (t.writes() && model_status == OK) for (int k = 0; k < int'(t.len); k++) known.forget(t.dst + 32'(k));
  endfunction

  // Errors and the interrupt ----------------------------------------------------------------------------

  // When a read and a write end with an error in one cycle, the log takes the read first (section 6.5). The
  // monitor gives the response of the write first, because section 6.4 needs this order, so the read replaces it here
  protected function void log_error(int place, axi4_mem_item t, int sq);
    if (log_valid) begin
      log_overflow = 1'b1;
      if (t.write || !log_of_write || log_cycle != t.end_cycle) return;
    end
    log_of_write = t.write; log_cycle = t.end_cycle;
    log_valid = 1'b1; log_place = 2'(place); log_sq = 2'(sq); log_address = t.at.addr;
    foreach (t.resp[n]) if (t.resp[n] inside {SLVERR, DECERR}) begin log_resp = t.resp[n]; break; end
  endfunction

  // Section 5.8 leaves 2 cycles for the timer. Ask for INT_STATUS.CPL only when no completion and no change of
  // CTRL.ENABLE is so close to its end: the pins do not show the cycle in which the timer sets the count to 0
  function void settle_timer(int unsigned now);
    if (timeout != 0 && pending > 0 && now > timer_start + timeout) begin int_status[0] = 1'b1; pending = 0; cpl_by_timer = 1'b1; end
  endfunction

  virtual function void check_phase(uvm_phase phase);
    int left = held.size();
    foreach (waiting[n]) left += waiting[n].size();
    if (left > 0) begin
      fault("SCB_MISSING", $sformatf("%0d commands are not completed", left));
      foreach (held[n]) `uvm_info("SCB_MISSING", {"held: ", held[n].convert2string()}, UVM_LOW)
      foreach (waiting[n]) if (waiting[n].size() > 0) `uvm_info("SCB_MISSING", {"not fetched: ", waiting[n][0].convert2string()}, UVM_LOW)
    end
    if (discarded > 0 && !cfg.drops_allowed) fault("SCB_DROPPED", $sformatf("%0d commands were dropped, and this test expects none", discarded));
  endfunction

  virtual function void report_phase(uvm_phase phase);
    int left = held.size();
    foreach (waiting[n]) left += waiting[n].size();
    if (discarded > 0) `uvm_info("SCOREBOARD", $sformatf("%0d of %0d commands were dropped by a reset, an error or an enable", discarded, counted), UVM_NONE)
    `uvm_info("SCOREBOARD", $sformatf("SCOREBOARD: expected %0d completed %0d extra %0d missing %0d duplicate %0d",
                                      counted - discarded, done.size(), extra, left, duplicate), UVM_NONE)
  endfunction
endclass
