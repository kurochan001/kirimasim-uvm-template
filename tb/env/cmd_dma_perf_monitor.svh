// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Measures the engine: how long each command takes, how much data moves in a busy cycle, how far the buses are
// used, and how long the notification of a completion waits. It drives nothing.
//
// It also counts completions, bytes and busy cycles by itself, and compares every read of a statistics register
// with them. With +PERF_FILE=<file> it writes what it measured, for scripts/perf.py.
//
// All times are numbers of edges of clk, as in the items of the agents. Section 7.2 of the specification counts
// the cycles between two events as the difference of these numbers.

// The edges at which the stages of one command end. 0 stands for a stage that the command does not have
class cmd_dma_times extends uvm_object;
  cmd_dma_item command;
  int unsigned ring;             // the write of SQ_TAIL that announced it took effect
  int unsigned fetch;            // the handshake of the address of its fetch
  int unsigned first_read;       // the handshake of the first address of a data read
  int unsigned last_write;       // the handshake of the last response of a data write
  int unsigned done;             // the handshake of the response of its completion entry
  int unsigned notice;           // the first edge that sampled irq at 1 after that

  `uvm_object_utils(cmd_dma_times)

  function new(string name = "cmd_dma_times");
    super.new(name);
  endfunction
endclass

class cmd_dma_perf_monitor extends uvm_component;
  `uvm_component_utils(cmd_dma_perf_monitor)

  typedef struct { string name, unit, value; } value_t;

  cmd_dma_env_cfg    cfg;
  cmd_dma_scoreboard scoreboard;         // what the engine holds and which queues have commands
  uvm_analysis_imp_apb       #(apb_item, cmd_dma_perf_monitor)      apb;
  uvm_analysis_imp_request   #(axi4_mem_item, cmd_dma_perf_monitor) request;
  uvm_analysis_imp_burst     #(axi4_mem_item, cmd_dma_perf_monitor) burst;
  uvm_analysis_imp_submitted #(cmd_dma_item, cmd_dma_perf_monitor)  completed;

  // The whole run
  cmd_dma_times times[$];                // the completed commands, in their order
  int unsigned  busy_cycles, bytes, read_beats, write_beats, most_reads, most_writes;
  int unsigned  compared;                // reads of a statistics register

  // The statistics registers as they should be
  protected int unsigned stat_cpl, stat_bytes, stat_cycles, last_bytes, last_done, cleared;
  protected bit          last_busy;      // the cycle before the last edge was counted

  // Commands on their way
  protected int unsigned  rings[4][$], fetches[$], first_read, last_write;
  protected int           tail[4];
  protected bit           was_enabled;
  protected cmd_dma_times unnoticed[$];
  protected axi4_mem_item reads[$], writes[$];     // bursts with an address and no end, the fetch and the entry included

  // The conditions of section 7.1, while a test measures
  protected bit    watching;
  protected string broken;
  protected bit [3:0] used;

  protected value_t values[$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
    apb       = new("apb", this);
    request   = new("request", this);
    burst     = new("burst", this);
    completed = new("completed", this);
  endfunction

  // Every monitor has published what belongs to a rising edge when the clock falls again. So this looks at each
  // cycle in its middle. The reset is synchronous, so only its value at the rising edge counts
  virtual task run_phase(uvm_phase phase);
    forever begin
      bit in_reset;
      @(posedge cfg.clk_rst.clk);
      in_reset = !cfg.clk_rst.rst_n;
      @(negedge cfg.clk_rst.clk);
      if (in_reset) forget(); else look(cfg.clk_rst.cycle - 1);
    end
  endtask

  protected function void forget();
    forget_commands();
    reads.delete(); writes.delete();
    stat_cpl = 0; stat_bytes = 0; stat_cycles = 0; last_busy = 1'b0; was_enabled = 1'b0;
  endfunction

  protected function void forget_commands();
    foreach (rings[n]) begin rings[n].delete(); tail[n] = 0; end
    fetches.delete(); unnoticed.delete();
    first_read = 0; last_write = 0;
  endfunction

  // The cycle that began at the edge `now`
  protected function void look(int unsigned now);
    int open_reads  = reads.size()  + int'(cfg.axi.vif.arvalid === 1'b1);
    int open_writes = writes.size() + int'(cfg.axi.vif.awvalid === 1'b1);
    bit eligible = 1'b0;

    if (scoreboard.enabled && !was_enabled) forget_commands();          // the queues are empty then
    was_enabled = scoreboard.enabled;
    for (int n = 0; n < cfg.num_sq; n++) begin
      while (tail[n] != scoreboard.sq_tail[n]) begin
        rings[n].push_back(now);
        tail[n] = (tail[n] + 1) % scoreboard.sq_entries[n];
      end
      if (scoreboard.sq_enabled[n] && !scoreboard.stopped[n] && scoreboard.rung(n) > 0) begin eligible = 1'b1; used[n] = 1'b1; end
    end

    // Section 5.1: what makes STATUS.BUSY 1
    last_busy = (scoreboard.enabled && !scoreboard.halted && eligible) || scoreboard.held.size() > 0 || open_reads > 0 || open_writes > 0;
    if (last_busy) begin busy_cycles++; stat_cycles++; end
    if (open_reads > most_reads) most_reads = open_reads;
    if (open_writes > most_writes) most_writes = open_writes;

    if (cfg.irq.vif.irq === 1'b1) while (unnoticed.size() > 0) begin
      unnoticed[0].notice = now + 1;
      void'(unnoticed.pop_front());
    end
    if (watching) look_at_conditions();
  endfunction

  // The engine ---------------------------------------------------------------------------------------------

  virtual function void write_request(axi4_mem_item t);
    if (t.write) writes.push_back(t); else reads.push_back(t);
    if (t.write) return;
    if (t.at.id == 0) fetches.push_back(t.address_cycle);
    else if (first_read == 0) first_read = t.address_cycle;
  endfunction

  virtual function void write_burst(axi4_mem_item t);
    if (t.write) begin
      foreach (writes[n]) if (writes[n] == t) begin writes.delete(n); break; end
      write_beats += t.beats();
      if (t.at.id != 0) last_write = t.end_cycle;
    end else begin
      foreach (reads[n]) if (reads[n] == t) begin reads.delete(n); break; end
      read_beats += t.beats();
      if (t.at.id == 0 && t.failed() && fetches.size() > 0) void'(fetches.pop_back());
    end
    if (t.failed()) break_conditions("a response is an error");
  endfunction

  // A completed command, from the scoreboard
  virtual function void write_submitted(cmd_dma_item t);
    cmd_dma_times at = cmd_dma_times::type_id::create("at");
    at.command = t;
    if (rings[t.sq].size() > 0) at.ring = rings[t.sq].pop_front();
    if (fetches.size() > 0) at.fetch = fetches.pop_front();
    at.first_read = first_read; at.last_write = last_write; at.done = t.done_cycle;
    first_read = 0; last_write = 0;
    times.push_back(at);
    if (scoreboard.int_enable[0]) unnoticed.push_back(at);

    last_done = t.done_cycle;
    last_bytes = t.status == OK && t.opcode != NOP ? int'(t.len) : 0;
    bytes += last_bytes;
    if (t.done_cycle == cleared) return;             // lost (section 5.9)
    stat_cpl++;
    stat_bytes += last_bytes;
  endfunction

  // The statistics registers ---------------------------------------------------------------------------------

  // A test has put these values into the counters, while the engine was idle
  function void set_statistics(int unsigned cpl, int unsigned bytes, int unsigned cycles);
    stat_cpl = cpl; stat_bytes = bytes; stat_cycles = cycles;
  endfunction

  virtual function void write_apb(apb_item t);
    bit same = last_done == t.end_cycle;             // a completion at this edge, which the read does not see
    if (!t.completed() || t.slverr) return;
    if (t.write) begin
      if (t.addr[11:0] == 12'h03c && t.wdata[0]) begin
        stat_cpl = 0; stat_bytes = 0; stat_cycles = 0; last_busy = 1'b0;
        cleared = t.end_cycle;
      end
      return;
    end
    case (t.addr[11:0])
      12'h030: compare("STAT_CPL", t, stat_cpl - int'(same && stat_cpl > 0));
      12'h034: compare("STAT_BYTES", t, same && stat_cpl > 0 ? stat_bytes - last_bytes : stat_bytes);
      12'h038: compare("STAT_CYCLES", t, stat_cycles - int'(last_busy));
      default: ;
    endcase
  endfunction

  protected function void compare(string name, apb_item t, int unsigned wanted);
    compared++;
    if (t.rdata != wanted) `uvm_error("PERF_STAT", $sformatf("%s reads %0d, and the monitor counted %0d (cycle %0d)", name, t.rdata, wanted, t.end_cycle))
  endfunction

  // Measuring ------------------------------------------------------------------------------------------------

  // From here on the memory and the setting have to be those of section 7.1, until judge_conditions()
  function void watch_conditions();
    watching = 1'b1; broken = ""; used = '0;
  endfunction

  function void judge_conditions();
    watching = 1'b0;
    if (broken != "") `uvm_error("PERF_CONDITIONS", {"the limits of section 7.2 do not hold here: ", broken})
  endfunction

  protected function void break_conditions(string why);
    if (watching && broken == "") broken = $sformatf("%s (cycle %0d)", why, cfg.clk_rst.cycle - 1);
  endfunction

  protected function void look_at_conditions();
    int whole = 0;
    if (cfg.axi.vif.arready !== 1'b1 || cfg.axi.vif.awready !== 1'b1 || cfg.axi.vif.wready !== 1'b1) break_conditions("a READY is 0");
    // Each read beat comes in the cycle after its address or after the beat before it, so RVALID never waits
    if (reads.size() > 0 && cfg.axi.vif.rvalid !== 1'b1) break_conditions("a read beat is late");
    foreach (writes[n]) if (writes[n].data.size() == writes[n].beats()) whole++;
    if (whole > 0 && cfg.axi.vif.bvalid !== 1'b1) break_conditions("a write response is late");
    if ($countones(used) > 1) break_conditions("more than one submission queue is in use");
    if (scoreboard.cq_full()) break_conditions("the completion queue is full");
  endfunction

  // A value with a name, for the limits in the item table
  function void measure(string name, string unit, int unsigned value);
    note(name, unit, $sformatf("%0d", value));
  endfunction

  protected function void note(string name, string unit, string value);
    value_t v;
    v.name = name; v.unit = unit; v.value = value;
    values.push_back(v);
    `uvm_info("PERF", $sformatf("PERF: %0s %0s %0s", name, value, unit), UVM_LOW)
  endfunction

  protected function string ratio(longint part, longint whole);
    return whole == 0 ? "0" : $sformatf("%0.4f", real'(part) / real'(whole));
  endfunction

  virtual function void check_phase(uvm_phase phase);
    if (compared == 0) `uvm_error("PERF_STAT", "the test read no statistics register, so nothing was compared")
  endfunction

  virtual function void report_phase(uvm_phase phase);
    string path;
    longint total = 0, waited = 0;
    int unsigned longest = 0, latest = 0;
    int noticed = 0;
    foreach (times[n]) begin
      int unsigned latency = times[n].done - times[n].ring;
      total += latency;
      if (latency > longest) longest = latency;
      if (times[n].notice != 0) begin
        int unsigned wait_for_irq = times[n].notice - times[n].done;
        noticed++;
        waited += wait_for_irq;
        if (wait_for_irq > latest) latest = wait_for_irq;
      end
    end
    note("commands", "commands", $sformatf("%0d", times.size()));
    note("bytes", "bytes", $sformatf("%0d", bytes));
    note("busy", "cycles", $sformatf("%0d", busy_cycles));
    note("throughput", "bytes/cycle", ratio(bytes, busy_cycles));
    note("read_use", "beats/cycle", ratio(read_beats, busy_cycles));
    note("write_use", "beats/cycle", ratio(write_beats, busy_cycles));
    note("most_reads", "bursts", $sformatf("%0d", most_reads));
    note("most_writes", "bursts", $sformatf("%0d", most_writes));
    note("latency_mean", "cycles", ratio(total, times.size()));
    note("latency_max", "cycles", $sformatf("%0d", longest));
    if (noticed > 0) begin
      note("notice_mean", "cycles", ratio(waited, noticed));
      note("notice_max", "cycles", $sformatf("%0d", latest));
    end
    if ($value$plusargs("PERF_FILE=%s", path)) write_file(path);
  endfunction

  protected function void write_file(string path);
    int file = $fopen(path, "w");
    if (file == 0) begin
      `uvm_error("PERF_FILE", {"cannot write ", path})
      return;
    end
    $fdisplay(file, "{\"schema\": \"kirimasim-uvm-template.perf/1\",");
    $fdisplay(file, " \"values\": [");
    foreach (values[n]) $fdisplay(file, "  {\"name\": \"%0s\", \"unit\": \"%0s\", \"value\": \"%0s\"}%0s", values[n].name, values[n].unit, values[n].value, n + 1 < values.size() ? "," : "");
    $fdisplay(file, " ],\n \"stages\": [\"ring\", \"fetch\", \"first_read\", \"last_write\", \"done\", \"notice\"],\n \"commands\": [");
    foreach (times[n]) $fdisplay(file, "  {\"sq\": %0d, \"opcode\": %0d, \"len\": %0d, \"status\": %0d, \"ring\": %0d, \"fetch\": %0d, \"first_read\": %0d, \"last_write\": %0d, \"done\": %0d, \"notice\": %0d}%0s",
      times[n].command.sq, times[n].command.opcode, times[n].command.len, times[n].command.status, times[n].ring, times[n].fetch, times[n].first_read, times[n].last_write, times[n].done, times[n].notice,
      n + 1 < times.size() ? "," : "");
    $fdisplay(file, " ]}");
    $fclose(file);
  endfunction
endclass
