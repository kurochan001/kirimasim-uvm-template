// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A burst on its way
class axi4_mem_pending;
  axi4_mem_item t;
  bit           discard;       // an AW with no known route still consumes its W beats
  int           beat;          // the next one
  cycle_t       due;           // the first edge after which it may be driven
  function new(axi4_mem_item t, cycle_t due);
    this.t = t; this.due = due;
  endfunction
endclass

// The subordinate. One process handles the five channels at each clock edge, so a reset needs no care
// beyond emptying the queues, and the order of the steps is always the same.
class axi4_mem_driver extends uvm_component;
  axi4_mem_cfg       cfg;
  axi4_mem_responder responder;

  protected axi4_mem_pending reads[$], writes[$], aw_waiting[$], r_now, b_now;
  protected data_t           w_data[$];
  protected strb_t           w_strb[$];

  `uvm_component_utils(axi4_mem_driver)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    idle();
    forever begin
      @(cfg.vif.cb);
      if (cfg.vif.cb.rst_n !== 1'b1) idle();
      else begin
        read_channels(cfg.vif.cb.cycle);
        write_channels(cfg.vif.cb.cycle);
        drive_ready();
      end
    end
  endtask

  protected function void idle();
    reads.delete(); writes.delete(); aw_waiting.delete(); w_data.delete(); w_strb.delete();
    r_now = null; b_now = null;
    cfg.vif.rvalid <= 1'b0; cfg.vif.bvalid <= 1'b0;
    cfg.vif.rid <= '0; cfg.vif.rdata <= '0; cfg.vif.rresp <= '0; cfg.vif.rlast <= 1'b0; cfg.vif.bid <= '0; cfg.vif.bresp <= '0;
    drive_ready();
  endfunction

  protected function axi4_mem_item request(bit write, burst_t at, bit [3:0] cache, bit [2:0] prot);
    request = axi4_mem_item::type_id::create(write ? "write" : "read");
    request.write = write; request.at = at; request.cache = cache; request.prot = prot;
  endfunction

  protected function void read_channels(cycle_t now);
    if (cfg.vif.cb.arvalid === 1'b1 && cfg.vif.cb.arready === 1'b1 && cfg.vif.cb.ar_routable) begin
      axi4_mem_item t = request(1'b0, '{cfg.vif.cb.arid, cfg.vif.cb.araddr, cfg.vif.cb.arlen, cfg.vif.cb.arsize, cfg.vif.cb.arburst}, cfg.vif.cb.arcache, cfg.vif.cb.arprot);
      axi4_mem_pending p;
      responder.respond(t);
      p = new(t, now + t.wait_before[0]);
      reads.push_back(p);
    end
    if (cfg.vif.cb.rvalid === 1'b1 && cfg.vif.cb.rready !== 1'b1) return;      // the beat on the bus waits
    if (cfg.vif.cb.rvalid === 1'b1 && r_now != null) begin                     // it was taken
      r_now.beat++;
      if (r_now.beat == r_now.t.beats()) begin remove(reads, r_now); r_now = null; end
      else r_now.due = now + r_now.t.wait_before[r_now.beat];
    end
    if (r_now == null || cfg.interleave) r_now = choose(reads, now, r_now);
    if (r_now == null || r_now.due > now || r_now.t.hold) cfg.vif.rvalid <= 1'b0;
    else begin
      cfg.vif.rvalid <= 1'b1;
      cfg.vif.rid    <= r_now.t.at.id;
      cfg.vif.rdata  <= r_now.t.data[r_now.beat];
      cfg.vif.rresp  <= r_now.t.resp[r_now.beat];
      cfg.vif.rlast  <= r_now.beat == r_now.t.beats() - 1;
    end
  endfunction

  protected function void write_channels(cycle_t now);
    if (cfg.vif.cb.awvalid === 1'b1 && cfg.vif.cb.awready === 1'b1) begin
      axi4_mem_item t = request(1'b1, '{cfg.vif.cb.awid, cfg.vif.cb.awaddr, cfg.vif.cb.awlen, cfg.vif.cb.awsize, cfg.vif.cb.awburst}, cfg.vif.cb.awcache, cfg.vif.cb.awprot);
      axi4_mem_pending p = new(t, 0);
      p.discard = !cfg.vif.cb.aw_routable;
      aw_waiting.push_back(p);
    end
    if (cfg.vif.cb.wvalid === 1'b1 && cfg.vif.cb.wready === 1'b1) begin
      w_data.push_back(cfg.vif.cb.wdata); w_strb.push_back(cfg.vif.cb.wstrb);
    end
    while (aw_waiting.size() > 0 && w_data.size() >= aw_waiting[0].t.beats()) begin
      axi4_mem_pending p = aw_waiting.pop_front();
      axi4_mem_item t = p.t;
      t.data = new[t.beats()]; t.strb = new[t.beats()];
      foreach (t.data[n]) begin t.data[n] = w_data.pop_front(); t.strb[n] = w_strb.pop_front(); end
      if (p.discard) continue;
      responder.respond(t);
      p.due = now + t.wait_before[0];
      writes.push_back(p);
    end
    if (cfg.vif.cb.bvalid === 1'b1 && cfg.vif.cb.bready !== 1'b1) return;
    if (cfg.vif.cb.bvalid === 1'b1) begin remove(writes, b_now); b_now = null; end
    b_now = choose(writes, now, null);
    if (b_now == null || b_now.due > now || b_now.t.hold) begin b_now = null; cfg.vif.bvalid <= 1'b0; end
    else begin
      cfg.vif.bvalid <= 1'b1;
      cfg.vif.bid    <= b_now.t.at.id;
      cfg.vif.bresp  <= b_now.t.resp[0];
    end
  endfunction

  // The burst that goes on. Bursts with the same ID keep their order, so only the first of each ID can.
  // `current` goes on when no other burst is ready.
  protected function axi4_mem_pending choose(ref axi4_mem_pending from[$], input cycle_t now, input axi4_mem_pending current);
    axi4_mem_pending ready[$];
    bit     seen[id_t];
    if (from.size() == 0) return null;
    if (!cfg.reorder && !(cfg.interleave && current != null)) return current != null ? current : from[0];
    foreach (from[n]) begin
      if (seen.exists(from[n].t.at.id)) continue;
      seen[from[n].t.at.id] = 1'b1;
      if (from[n].due <= now && !from[n].t.hold) ready.push_back(from[n]);
    end
    if (ready.size() == 0) return current;
    return ready[$urandom_range(ready.size() - 1)];
  endfunction

  protected function void remove(ref axi4_mem_pending from[$], input axi4_mem_pending p);
    foreach (from[n]) if (from[n] == p) begin from.delete(n); return; end
  endfunction

  // READY for the next cycle
  protected function void drive_ready();
    bit aw = go(cfg.aw_stall), w = go(cfg.w_stall), ar = go(cfg.ar_stall);
    if (cfg.ready_after_valid) begin
      aw &= waits(cfg.vif.cb.awvalid, cfg.vif.cb.awready);
      w  &= waits(cfg.vif.cb.wvalid, cfg.vif.cb.wready);
      ar &= waits(cfg.vif.cb.arvalid, cfg.vif.cb.arready);
    end
    // Data that was taken before its address counts too. Otherwise the address would wait for ever
    if (cfg.aw_after_w) aw &= cfg.vif.cb.wvalid === 1'b1 || w_data.size() > 0;
    cfg.vif.awready <= aw;
    cfg.vif.wready  <= w;
    cfg.vif.arready <= ar;
  endfunction

  protected function bit go(int unsigned stall);
    return stall == 0 || $urandom_range(99) >= stall;
  endfunction

  protected function bit waits(logic valid, logic ready);
    return valid === 1'b1 && ready !== 1'b1;
  endfunction
endclass
