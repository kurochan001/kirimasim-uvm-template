// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// In the handwritten manager fixture. The request snapshot must still be
// empty of data and responses when the two completion streams are checked.
class address_log extends uvm_subscriber #(axi4_mem_item);
  `uvm_component_utils(address_log)
  axi4_mem_item pending[2][2**ID_W][$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void write(axi4_mem_item t);
    pending[t.write][t.at.id].push_back(t.request_snapshot());
  endfunction

  function int count();
    count = 0;
    foreach (pending[d,id]) count += pending[d][id].size();
  endfunction

  function void flush();
    foreach (pending[d,id]) pending[d][id].delete();
  endfunction
endclass

class t_axi4_order extends t_axi4_mem;
  `uvm_component_utils(t_axi4_order)
  address_log captured;
  bit [4:0] stalls;
  int phases, resets;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    captured = address_log::type_id::create("captured", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    agent.monitor.request_ap.connect(captured.analysis_export);
  endfunction

  task collect_stalls();
    forever begin
      @(posedge clk);
      if (rst_n) begin
        if (vif.awvalid && !vif.awready) stalls[0] = 1;
        if (vif.wvalid && vif.wlast && !vif.wready) stalls[1] = 1;
        if (vif.bvalid && !vif.bready) stalls[2] = 1;
        if (vif.arvalid && !vif.arready) stalls[3] = 1;
        if (vif.rvalid && vif.rlast && !vif.rready) stalls[4] = 1;
      end
    end
  endtask

  // Expected data is distinct per address and beat. Writes have a separate
  // range so there is no assumed ordering between reads and writes.
  function data_t value(addr_t addr);
    return data_t'('h9b00_0000 + addr);
  endfunction

  task verify(int total, int pairing = -1);
    axi4_mem_item a, b, q, original;
    sent_t x;
    cycle_t ready_at;
    drain();
    phases++;
    same("number of completed requests", done_reads.size() + done_writes.size(), total);
    same("snapshot count", captured.count(), total);
    same("active count", seen.used(), total);
    same("passive count", seen_too.used(), total);
    while (seen.try_get(a)) begin
      if (!seen_too.try_get(b) || !requests.try_get(original) ||
          !captured.pending[a.write][a.at.id].size()) begin
        same("missing passive, request or snapshot", 0, 1);
        return;
      end
      q = captured.pending[a.write][a.at.id].pop_front();
      same("snapshot has no late data", q.data.size() + q.strb.size() + q.resp.size(), 0);
      same("snapshot address and shape", q.at, a.at);
      same("snapshot attributes", {q.cache,q.prot}, {a.cache,a.prot});
      same("snapshot address cycle", q.address_cycle, a.address_cycle);
      same("snapshot offer cycle", q.valid_cycle, a.valid_cycle);
      if (a.write) x = done_writes.pop_front();
      else x = done_reads.pop_front();
      compare_item(x, a);
      compare_item(x, b);
      if (x.write) begin
        ready_at = x.last > x.address ? x.last : x.address;
        if (pairing == 0) same("AW first", x.address < x.first, 1);
        if (pairing == 1) same("W first", x.last < x.address, 1);
        if (pairing == 2) same("together", x.address, x.first);
        same("B from complete request", a.answer_cycles(), x.done - ready_at);
        if (pairing >= 0) same("next available B", a.answer_cycles(), 1);
        same("B expected per address", x.resp[0], x.at.addr == 'h1040 ? SLVERR : OKAY);
        foreach (x.data[n]) begin
          addr_t addr = x.at.addr + n*BYTES;
          if (x.at.addr == 'h1040) same("refused write", agent.memory.marks(addr), 0);
          else same("data pairing", agent.memory.read_line(addr), x.data[n]);
        end
      end else begin
        same("first R from address", a.answer_cycles(), x.first - x.address);
        foreach (x.data[n]) begin
          same("R expected per beat", x.resp[n], OKAY);
          same($sformatf("R id=%0d addr=%h beat=%0d", x.at.id, x.at.addr, n),
               x.data[n], value(x.at.addr+n*BYTES));
        end
      end
    end
    same("drained", busy + captured.count() + seen_too.used() + requests.used() +
         agent.monitor.open_bursts() + watcher.monitor.open_bursts(), 0);
  endtask

  task address_order();
    start_part("AW first then W");
    w_waits = 1;
    send(1, 0, 'h1100, 2);
    repeat (5) @(negedge clk);
    w_waits = 0;
    verify(1, 0);
    start_part("W before AW");
    cfg.aw_stall = 100;
    repeat (2) @(negedge clk);
    send(1, 0, 'h1120, 2);
    repeat (6) @(negedge clk);
    cfg.aw_stall = 0;
    verify(1, 1);
    start_part("simultaneous address and data");
    send(1, 0, 'h1140, 1);
    verify(1, 2);
  endtask

  task ordered_answers();
    start_part("hold one ID and interleave reads");
    cfg.answer('h1040, 'h1047, SLVERR, 0, 1);
    timing(0, 0, 0, 3, 1);
    responder.held = null;
    responder.held_read = null;
    send(1, 0, 'h1000, 2);
    send(1, 0, 'h1040, 1);
    send(1, 1, 'h1080, 1);
    send(0, 0, 'h2000, 3);
    send(0, 0, 'h2040, 2);
    send(0, 1, 'h2080, 3);
    repeat (20) @(negedge clk);
    same("only other BID", done_writes.size(), 1);
    same("only other RID", done_reads.size(), 1);
    if (done_writes.size()) same("other BID", done_writes[0].at.id, 1);
    if (done_reads.size()) same("other RID", done_reads[0].at.id, 1);
    responder.held.hold = 0;
    responder.held_read.hold = 0;
    send(0, 1, 'h20c0, 3);
    verify(7);
    in_range("interleaved beats", switches, 1, 10);
    cfg.ranges.delete();
    timing(0, 0, 0, 0, 0);
  endtask

  task backpressure();
    start_part("last W and B stalls");
    cfg.ready_after_valid = 1;
    stall_answers = 1;
    repeat (2) @(negedge clk);
    send(1, 1, 'h1200, 3);
    repeat (15) @(negedge clk);
    stall_answers = 0;
    verify(1);
    start_part("last R stall");
    send(0, 0, 'h2100, 3);
    do @(negedge clk); while (!(vif.rvalid && !vif.rlast));
    stall_answers = 1;
    repeat (4) @(negedge clk);
    stall_answers = 0;
    do @(negedge clk); while (!(vif.rvalid && !vif.rlast && vif.rready));
    stall_answers = 1;
    repeat (4) @(negedge clk);
    stall_answers = 0;
    verify(1);
    cfg.ready_after_valid = 0;
    start_part("after stalls");
    send(0, 1, 'h20c0, 1);
    verify(1);
    same("all channels stalled", stalls, 'h1f);
  endtask

  task interrupt(int kind);
    addr_t addr = 'h3000 + kind*64;
    data_t retained;
    start_part($sformatf("reset phase %0d", kind));
    agent.memory.write_line(addr, 'h1234);
    retained = 'h1234;
    stall_answers = kind != 0;
    send(kind != 1, 0, addr, kind == 0 ? 4 : 1);
    if (kind == 0) begin
      do @(negedge clk); while (w_beat != 1);
    end else if (kind == 1) begin
      do @(negedge clk); while (!(vif.rvalid && !vif.rready));
    end else begin
      do @(negedge clk); while (!(vif.bvalid && !vif.bready));
      retained = asked_writes[0].data[0];
    end
    same("old request present", captured.count(), 1);
    rst_n = 0;
    repeat (2) @(negedge clk);
    resets++;
    same("no old completion", seen.used() + seen_too.used(), 0);
    same("no old address", agent.monitor.open_bursts() + watcher.monitor.open_bursts(), 0);
    same("retained bytes", agent.memory.read_line(addr), retained);
    requests.flush();
    captured.flush();
    stall_answers = 0;
    rst_n = 1;
    send(0, 0, addr, 1);
    send(1, 0, addr + BYTES, 1);
    drain();
    same("new ID zero read", done_reads.size(), 1);
    same("new ID zero write", done_writes.size(), 1);
    same("only new responses", seen.used() + seen_too.used(), 4);
    if (done_reads.size()) same("first read after reset", done_reads[0].data[0], retained);
    if (done_writes.size()) same("first write after reset", agent.memory.read_line(addr+BYTES), done_writes[0].data[0]);
    same("drain after reset", agent.monitor.open_bursts() + watcher.monitor.open_bursts(), 0);
    requests.flush();
    captured.flush();
    seen.flush();
    seen_too.flush();
    done_reads.delete();
    done_writes.delete();
  endtask

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    fork collect_stalls(); join_none
    for (int i = 0; i < 40; i++) agent.memory.write_line('h2000+i*BYTES, value('h2000+i*BYTES));
    repeat (3) @(negedge clk);
    rst_n = 1;
    address_order();
    ordered_answers();
    backpressure();
    repeat (2) @(negedge clk);
    for (int i = 0; i < 3; i++) interrupt(i);
    $display("ORDER phases=%0d stalls=%h resets=%0d", phases, stalls, resets);
    phase.drop_objection(this);
  endtask
endclass

class config_report extends uvm_report_catcher;
  int conflicts;
  function new();
    super.new("config_report");
  endfunction
  function action_e catch();
    if (get_id() == "AXI4_CONFIG" && get_severity() == UVM_ERROR) begin
      conflicts++;
      set_severity(UVM_INFO);
    end
    return THROW;
  endfunction
endclass

// Two passive observers. Drive the pins independently of either agent so
// an X on RID or BID cannot be hidden by the active responder.
class t_axi4_conflict extends t_axi4_mem;
  `uvm_component_utils(t_axi4_conflict)
  config_report reports;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    hand_drive = 1;
    cfg.is_active = UVM_PASSIVE;
    watcher_cfg.checks_on = 0;
    reports = new();
    uvm_report_cb::add(agent, reports);
    uvm_report_cb::add(watcher, reports);
  endfunction

  function void connect_phase(uvm_phase phase);
    agent.monitor.ap.connect(seen.analysis_export);
    watcher.monitor.ap.connect(seen_too.analysis_export);
  endfunction

  function void completions(uvm_tlm_analysis_fifo #(axi4_mem_item) fifo);
    axi4_mem_item t;
    same("two completions", fifo.used(), 2);
    if (fifo.try_get(t)) begin
      same("B for zero", t.write && t.at.id == 0 && t.resp[0] == SLVERR, 1);
      same("write address", t.at.addr, 'h40);
    end
    if (fifo.try_get(t)) begin
      same("R for zero", !t.write && t.at.id == 0 && t.data[0] == 'h1234, 1);
      same("read address", t.at.addr, 'h80);
    end
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    $display("PART shared configuration:");
    same("shared interface conflict", reports.conflicts, 1);
    same("both passive", agent.driver == null && watcher.driver == null, 1);
    watcher_cfg.checks_on = 1;
    vif.checks_on = 1;
    vif.awvalid = 0; vif.arvalid = 0; vif.wvalid = 0; vif.rvalid = 0; vif.bvalid = 0;
    vif.awready = 1; vif.arready = 1; vif.wready = 1; vif.rready = 1; vif.bready = 1;
    vif.awid = 0; vif.awaddr = 'h40; vif.awlen = 0; vif.awsize = 2; vif.awburst = INCR;
    vif.awcache = 0; vif.awprot = 0;
    vif.arid = 0; vif.araddr = 'h80; vif.arlen = 0; vif.arsize = 2; vif.arburst = INCR;
    vif.arcache = 0; vif.arprot = 0;
    vif.wdata = 'h5678; vif.wstrb = 'hf; vif.wlast = 1;
    vif.rdata = 0; vif.rlast = 1; vif.rresp = OKAY; vif.bresp = OKAY;
    repeat (3) @(negedge clk);
    rst_n = 1;
    @(negedge clk);
    vif.awvalid = 1; vif.arvalid = 1; vif.wvalid = 1;
    @(negedge clk);
    vif.awvalid = 0; vif.arvalid = 0; vif.wvalid = 0;
    same("ID zero outstanding", agent.monitor.open_bursts(), 2);
    // The rule bench checks pin diagnostics. Isolate the monitor here.
    vif.checks_on = 0;
    $display("PART unknown RID: AXI4_UNKNOWN");
    vif.rid = 'x; vif.rvalid = 1;
    @(negedge clk);
    vif.rvalid = 0;
    $display("PART unknown BID: AXI4_UNKNOWN");
    vif.bid = 'z; vif.bvalid = 1;
    @(negedge clk);
    vif.bvalid = 0;
    $display("PART complete only with a known ID:");
    same("no false completion", seen.used() + seen_too.used(), 0);
    same("ID zero preserved", agent.monitor.open_bursts() + watcher.monitor.open_bursts(), 4);
    vif.checks_on = 1;
    vif.bid = 0; vif.bvalid = 1; vif.bresp = SLVERR;
    @(negedge clk);
    vif.bvalid = 0;
    vif.rid = 0; vif.rdata = 'h1234; vif.rvalid = 1;
    @(negedge clk);
    vif.rvalid = 0;
    completions(seen);
    completions(seen_too);
    same("drained", agent.monitor.open_bursts() + watcher.monitor.open_bursts(), 0);
    $display("CONFIG conflicts=%0d unknown_ids=2", reports.conflicts);
    phase.drop_objection(this);
  endtask
endclass

// Corrupt one routing field at a time. Keep LEN, LAST and all other pins
// well defined so the W beats still have an unambiguous owner.
class t_axi4_routing extends t_axi4_mem;
  `uvm_component_utils(t_axi4_routing)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    hand_drive = 1;
  endfunction

  task rejected();
    @(negedge clk);
    same("all request channels ready", {vif.arready, vif.awready, vif.wready}, 7);
    same("no fabricated R or B", {vif.rvalid, vif.bvalid}, 0);
    same("no published address", requests.used(), 0);
    same("no ID outstanding", agent.monitor.open_bursts() + watcher.monitor.open_bursts(), 0);
  endtask

  function void check_pair(uvm_tlm_analysis_fifo #(axi4_mem_item) fifo);
    axi4_mem_item t;
    same("one write and one read", fifo.used(), 2);
    for (int i = 0; i < 2; i++) begin
      if (!fifo.try_get(t)) return;
      same("correct route", t.write == (i == 0) && t.at.id == 0 && t.at.addr == 'h84, 1);
      same("one beat", t.data.size(), 1);
      if (t.data.size()) same("upper word", t.data[0][63:32], 'h1234_5678);
    end
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    vif.arvalid = 0; vif.awvalid = 0; vif.wvalid = 0;
    vif.rready = 0; vif.bready = 0;
    vif.arid = 0; vif.araddr = 'h40; vif.arlen = 0; vif.arsize = 3; vif.arburst = INCR;
    vif.arcache = 0; vif.arprot = 0;
    vif.awid = 0; vif.awaddr = 'h40; vif.awlen = 1; vif.awsize = 3; vif.awburst = INCR;
    vif.awcache = 0; vif.awprot = 0;
    vif.wdata = 'h1111; vif.wstrb = '1; vif.wlast = 0;
    repeat (3) @(negedge clk);
    rst_n = 1;
    @(negedge clk);
    $display("PART unknown ARID: ap_ar_known AXI4_UNKNOWN");
    vif.arvalid = 1; vif.arid = 'x;
    rejected();
    $display("PART unknown ARADDR: ap_ar_known AXI4_UNKNOWN");
    vif.arid = 0; vif.araddr = {1'bz, 31'b0};
    rejected();
    vif.arvalid = 0;
    $display("PART data before its address:");
    vif.wvalid = 1;
    rejected();
    vif.wdata = 'h2222; vif.wlast = 1;
    rejected();
    vif.wvalid = 0;
    $display("PART unknown AWID: ap_aw_known AXI4_UNKNOWN");
    vif.awvalid = 1; vif.awid = 'z;
    rejected();
    $display("PART unknown AWADDR: ap_aw_known AXI4_UNKNOWN");
    vif.awid = 0; vif.awaddr = {1'bx, 31'b0}; vif.awlen = 0;
    rejected();
    vif.awvalid = 0;
    $display("PART data after its address:");
    vif.wvalid = 1; vif.wdata = 'h3333;
    rejected();
    same("no write to zero", agent.memory.marks(0), 0);
    same("no first word", agent.memory.marks('h40), 0);
    same("no second word", agent.memory.marks('h48), 0);

    $display("PART known ID zero after bad addresses:");
    vif.awvalid = 1; vif.awaddr = 'h84; vif.awsize = 2;
    vif.wdata = 64'h1234_5678_0000_0000; vif.wstrb = 'hf0;
    vif.bready = 1; vif.rready = 1;
    @(negedge clk);
    vif.awvalid = 0; vif.wvalid = 0;
    same("valid B only", {vif.bvalid, vif.rvalid}, 2);
    same("B for ID zero", {vif.bid, vif.bresp}, 0);
    same("good lanes only", agent.memory.marks('h80), 'hf0);
    same("good word", agent.memory.read_word('h84), 'h1234_5678);
    vif.arvalid = 1; vif.araddr = 'h84; vif.arsize = 2;
    @(negedge clk);
    vif.arvalid = 0;
    same("valid R only", {vif.bvalid, vif.rvalid, vif.rlast}, 3);
    same("R for ID zero", {vif.rid, vif.rresp}, 0);
    same("read data", vif.rdata[63:32], 'h1234_5678);
    repeat (2) @(negedge clk);
    same("no extra answers", {vif.rvalid, vif.bvalid}, 0);
    same("drained", agent.monitor.open_bursts() + watcher.monitor.open_bursts(), 0);
    $display("ROUTING accepted=%0d completed=%0d passive=%0d", requests.used(), seen.used(), seen_too.used());
    check_pair(requests);
    check_pair(seen);
    check_pair(seen_too);
    phase.drop_objection(this);
  endtask
endclass
