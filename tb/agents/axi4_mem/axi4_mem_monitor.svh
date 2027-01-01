// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Follows the bus and publishes each burst, from the signals alone.
//   request_ap  at the handshake of the address, with the item that is still being filled
//   ap          at the end of the burst
class axi4_mem_monitor extends uvm_monitor;
  axi4_mem_cfg cfg;
  uvm_analysis_port #(axi4_mem_item) request_ap, ap;

  protected axi4_mem_item reads[2**ID_W][$], writes[2**ID_W][$], need_data[$];   // writes wait for their response
  protected data_t        w_data[$];
  protected strb_t        w_strb[$];
  protected cycle_t       w_cycle[$], ar_since, aw_since;
  protected bit           ar_offered, aw_offered;

  `uvm_component_utils(axi4_mem_monitor)

  function new(string name, uvm_component parent);
    super.new(name, parent);
    request_ap = new("request_ap", this);
    ap = new("ap", this);
  endfunction

  virtual task run_phase(uvm_phase phase);
    forever begin
      @(cfg.vif.cb);
      if (cfg.vif.cb.rst_n !== 1'b1) forget();
      else begin
        // Data and responses first: they belong to requests of earlier cycles
        response(cfg.vif.cb.cycle);
        read_data(cfg.vif.cb.cycle);
        addresses(cfg.vif.cb.cycle);
        write_data(cfg.vif.cb.cycle);
      end
    end
  endtask

  // The bursts that have an address and no end yet
  function int open_bursts();
    open_bursts = 0;
    foreach (reads[id]) open_bursts += reads[id].size() + writes[id].size();
  endfunction

  virtual function void check_phase(uvm_phase phase);
    if (cfg.checks_on && (open_bursts() > 0 || w_data.size() > 0))
      `uvm_error("AXI4_OPEN", $sformatf("the test ends with %0d bursts open and %0d beats of write data without an address", open_bursts(), w_data.size()))
  endfunction

  protected function void forget();
    foreach (reads[id]) begin reads[id].delete(); writes[id].delete(); end
    need_data.delete(); w_data.delete(); w_strb.delete(); w_cycle.delete();
    ar_offered = 1'b0; aw_offered = 1'b0;
  endfunction

  protected function void known(string channel, bit unknown);
    if (unknown && cfg.checks_on) `uvm_error("AXI4_UNKNOWN", {"X or Z at a handshake of the channel ", channel})
  endfunction

  protected function void addresses(cycle_t now);
    if (cfg.vif.cb.arvalid === 1'b1) begin
      if (!ar_offered) ar_since = now;
      ar_offered = cfg.vif.cb.arready !== 1'b1;
      if (!ar_offered) begin
        known("AR", $isunknown({cfg.vif.cb.arid, cfg.vif.cb.araddr, cfg.vif.cb.arlen, cfg.vif.cb.arsize, cfg.vif.cb.arburst, cfg.vif.cb.arcache, cfg.vif.cb.arprot}));
        start(1'b0, '{cfg.vif.cb.arid, cfg.vif.cb.araddr, cfg.vif.cb.arlen, cfg.vif.cb.arsize, cfg.vif.cb.arburst}, cfg.vif.cb.arcache, cfg.vif.cb.arprot, ar_since, now);
      end
    end
    if (cfg.vif.cb.awvalid === 1'b1) begin
      if (!aw_offered) aw_since = now;
      aw_offered = cfg.vif.cb.awready !== 1'b1;
      if (!aw_offered) begin
        known("AW", $isunknown({cfg.vif.cb.awid, cfg.vif.cb.awaddr, cfg.vif.cb.awlen, cfg.vif.cb.awsize, cfg.vif.cb.awburst, cfg.vif.cb.awcache, cfg.vif.cb.awprot}));
        start(1'b1, '{cfg.vif.cb.awid, cfg.vif.cb.awaddr, cfg.vif.cb.awlen, cfg.vif.cb.awsize, cfg.vif.cb.awburst}, cfg.vif.cb.awcache, cfg.vif.cb.awprot, aw_since, now);
      end
    end
  endfunction

  protected function void publish(axi4_mem_item t);
    `uvm_info("AXI4_SEEN", t.convert2string(), UVM_HIGH)
    ap.write(t);
  endfunction

  protected function void start(bit write, burst_t at, bit [3:0] cache, bit [2:0] prot, cycle_t since, cycle_t now);
    axi4_mem_item t = axi4_mem_item::type_id::create(write ? "write" : "read");
    t.write = write; t.at = at; t.cache = cache; t.prot = prot; t.valid_cycle = since; t.address_cycle = now;
    if (write) begin
      // Reserve the W beats even when this AW cannot name a response queue.
      need_data.push_back(t);
      if (!cfg.vif.cb.aw_routable) return;
      writes[at.id].push_back(t);
    end else begin
      if (!cfg.vif.cb.ar_routable) return;
      reads[at.id].push_back(t);
    end
    request_ap.write(t);
  endfunction

  protected function void write_data(cycle_t now);
    if (cfg.vif.cb.wvalid === 1'b1 && cfg.vif.cb.wready === 1'b1) begin
      bit unknown = $isunknown({cfg.vif.cb.wstrb, cfg.vif.cb.wlast});
      for (int k = 0; k < BYTES; k++) if (cfg.vif.cb.wstrb[k] === 1'b1 && $isunknown(cfg.vif.cb.wdata[8*k +: 8])) unknown = 1'b1;
      known("W", unknown);
      w_data.push_back(cfg.vif.cb.wdata); w_strb.push_back(cfg.vif.cb.wstrb); w_cycle.push_back(now);
    end
    while (need_data.size() > 0 && w_data.size() > 0) begin
      axi4_mem_item t = need_data[0];
      int n = t.data.size();
      t.data = new[n + 1](t.data); t.strb = new[n + 1](t.strb);
      t.data[n] = w_data.pop_front(); t.strb[n] = w_strb.pop_front();
      t.last_cycle = w_cycle.pop_front();
      if (n == 0) t.first_cycle = t.last_cycle;
      if (n == int'(t.at.len)) void'(need_data.pop_front());
    end
  endfunction

  protected function void read_data(cycle_t now);
    axi4_mem_item t;
    int n;
    if (cfg.vif.cb.rvalid !== 1'b1 || cfg.vif.cb.rready !== 1'b1) return;
    known("R", $isunknown({cfg.vif.cb.rid, cfg.vif.cb.rresp, cfg.vif.cb.rlast}));
    // An unknown ID cannot identify a queue. Casting it first can consume ID zero.
    if ($isunknown(cfg.vif.cb.rid)) return;
    if (reads[id_t'(cfg.vif.cb.rid)].size() == 0) begin
      if (cfg.checks_on) `uvm_error("AXI4_STRAY", $sformatf("read data with ID %0d, which no burst waits for", cfg.vif.cb.rid))
      return;
    end
    t = reads[id_t'(cfg.vif.cb.rid)][0];
    n = t.data.size();
    for (int k = 0; k < BYTES; k++) if (beat_lanes(t.at, n)[k] && $isunknown(cfg.vif.cb.rdata[8*k +: 8])) begin known("R", 1'b1); break; end
    t.data = new[n + 1](t.data); t.resp = new[n + 1](t.resp);
    t.data[n] = cfg.vif.cb.rdata; t.resp[n] = cfg.vif.cb.rresp;
    if (n == 0) t.first_cycle = now;
    if (n == int'(t.at.len)) begin
      t.last_cycle = now; t.end_cycle = now;
      void'(reads[t.at.id].pop_front());
      publish(t);
    end
  endfunction

  protected function void response(cycle_t now);
    axi4_mem_item t;
    if (cfg.vif.cb.bvalid !== 1'b1 || cfg.vif.cb.bready !== 1'b1) return;
    known("B", $isunknown({cfg.vif.cb.bid, cfg.vif.cb.bresp}));
    if ($isunknown(cfg.vif.cb.bid)) return;
    if (writes[id_t'(cfg.vif.cb.bid)].size() == 0 || writes[id_t'(cfg.vif.cb.bid)][0].data.size() < writes[id_t'(cfg.vif.cb.bid)][0].beats()) begin
      if (cfg.checks_on) `uvm_error("AXI4_STRAY", $sformatf("a write response with ID %0d, which no complete burst waits for", cfg.vif.cb.bid))
      return;
    end
    t = writes[id_t'(cfg.vif.cb.bid)].pop_front();
    t.resp = new[1]; t.resp[0] = cfg.vif.cb.bresp; t.end_cycle = now;
    publish(t);
  endfunction
endclass
