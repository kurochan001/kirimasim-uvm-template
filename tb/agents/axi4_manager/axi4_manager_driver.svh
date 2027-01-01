// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The driver owns a copy after item_done. AW and W advance independently,
// but both queues take their order from the same stream of writes.
class axi4_manager_driver extends uvm_driver #(axi4_manager_item);
  `uvm_component_utils(axi4_manager_driver)
  axi4_manager_cfg cfg;
  protected virtual axi4_if v;
  protected axi4_manager_item outstanding[$], ar[$], aw[$], w[$];
  protected axi4_manager_item reads[2**ID_W][$], writes[2**ID_W][$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    v = cfg.vif;
    drive(0);
    forever begin
      @(v.cb);
      if (v.cb.rst_n !== 1'b1) begin
        if (outstanding.size()) abort_all();
        drive(0);
      end else begin
        // A response cannot belong to an address or final beat accepted now.
        if (v.cb.rvalid === 1 && v.cb.rready === 1) accept_r();
        if (v.cb.bvalid === 1 && v.cb.bready === 1) accept_b();
        accept_requests();
        if (outstanding.size() < cfg.max_outstanding) acquire();
        drive(1);
      end
    end
  endtask

  protected task acquire();
    axi4_manager_item req, t;
    seq_item_port.try_next_item(req);
    if (req == null) return;
    t = axi4_manager_item::type_id::create("response");
    t.set_id_info(req);
    t.write = req.write;
    t.at = req.at;
    t.cache = req.cache;
    t.prot = req.prot;
    if (!req.valid_request()) begin
      t.invalid = 1;
      t.end_cycle = v.cb.cycle;
      `uvm_error("AXI4_REQUEST", {"cannot drive ", t.convert2string()})
      seq_item_port.item_done(t);
      return;
    end
    t.data = new[t.beats()];
    t.resp = new[t.write ? 1 : t.beats()];
    if (t.write) begin
      t.data = req.data;
      t.strb = req.strb;
      aw.push_back(t);
      w.push_back(t);
    end else ar.push_back(t);
    outstanding.push_back(t);
    seq_item_port.item_done();
  endtask

  protected function void accept_requests();
    axi4_manager_item t;
    if (v.cb.arvalid === 1 && v.cb.arready === 1) begin
      t = ar.pop_front();
      t.address_accepted = 1;
      t.address_cycle = v.cb.cycle;
      reads[t.at.id].push_back(t);
    end
    if (v.cb.awvalid === 1 && v.cb.awready === 1) begin
      t = aw.pop_front();
      t.address_accepted = 1;
      t.address_cycle = v.cb.cycle;
      writes[t.at.id].push_back(t);
    end
    if (v.cb.wvalid === 1 && v.cb.wready === 1) begin
      t = w[0];
      if (!t.transferred) t.first_cycle = v.cb.cycle;
      t.last_cycle = v.cb.cycle;
      t.transferred++;
      if (t.transferred == t.beats()) void'(w.pop_front());
    end
  endfunction

  protected function void accept_r();
    axi4_manager_item t;
    int n;
    strb_t lanes;
    if ($isunknown(v.cb.rid) || !reads[id_t'(v.cb.rid)].size()) begin
      `uvm_error("AXI4_RESPONSE", $sformatf("R id=%h has no request at cycle %0d", v.cb.rid, v.cb.cycle))
      return;
    end
    t = reads[v.cb.rid][0];
    n = t.transferred;
    if (!n) t.first_cycle = v.cb.cycle;
    t.last_cycle = v.cb.cycle;
    t.data[n] = v.cb.rdata;
    t.resp[n] = v.cb.rresp;
    lanes = beat_lanes(t.at, n);
    for (int j = 0; j < BYTES; j++)
      if (lanes[j] && $isunknown(v.cb.rdata[8*j +: 8])) t.invalid = 1;
    t.transferred++;
    if ($isunknown(v.cb.rresp) || v.cb.rlast !== (t.transferred == t.beats())) t.invalid = 1;
    if (v.cb.rlast === 1 || t.transferred == t.beats()) begin
      void'(reads[t.at.id].pop_front());
      complete(t);
    end
  endfunction

  protected function void accept_b();
    axi4_manager_item t;
    if ($isunknown(v.cb.bid) || !writes[id_t'(v.cb.bid)].size() ||
        writes[id_t'(v.cb.bid)][0].transferred != writes[id_t'(v.cb.bid)][0].beats()) begin
      `uvm_error("AXI4_RESPONSE", $sformatf("B id=%h has no complete request at cycle %0d", v.cb.bid, v.cb.cycle))
      return;
    end
    t = writes[v.cb.bid].pop_front();
    t.resp[0] = v.cb.bresp;
    t.invalid = $isunknown(v.cb.bresp);
    complete(t);
  endfunction

  protected function void complete(axi4_manager_item t);
    foreach (outstanding[i]) if (outstanding[i] == t) begin
      outstanding.delete(i);
      t.end_cycle = v.cb.cycle;
      t.finished = 1;
      if (t.invalid) `uvm_error("AXI4_RESPONSE", {"invalid response: ", t.convert2string()})
      seq_item_port.put_response(t);
      return;
    end
    `uvm_fatal("AXI4_RESPONSE", "duplicate completion")
  endfunction

  protected function void abort_all();
    ar.delete();
    aw.delete();
    w.delete();
    foreach (reads[id]) begin reads[id].delete(); writes[id].delete(); end
    foreach (outstanding[i]) begin
      outstanding[i].was_reset = 1;
      outstanding[i].end_cycle = v.cb.cycle;
      seq_item_port.put_response(outstanding[i]);
    end
    outstanding.delete();
  endfunction

  protected function void drive(bit live);
    axi4_manager_item t;
    v.rready <= live && !cfg.pause_r;
    v.bready <= live && !cfg.pause_b;
    v.arvalid <= live && ar.size() != 0;
    v.awvalid <= live && aw.size() != 0;
    v.wvalid <= live && w.size() != 0;
    if (live && ar.size()) begin
      t = ar[0];
      v.arid <= t.at.id;
      v.araddr <= t.at.addr;
      v.arlen <= t.at.len;
      v.arsize <= t.at.size;
      v.arburst <= t.at.burst;
      v.arcache <= t.cache;
      v.arprot <= t.prot;
    end
    if (live && aw.size()) begin
      t = aw[0];
      v.awid <= t.at.id;
      v.awaddr <= t.at.addr;
      v.awlen <= t.at.len;
      v.awsize <= t.at.size;
      v.awburst <= t.at.burst;
      v.awcache <= t.cache;
      v.awprot <= t.prot;
    end
    if (live && w.size()) begin
      t = w[0];
      v.wdata <= t.data[t.transferred];
      v.wstrb <= t.strb[t.transferred];
      v.wlast <= t.transferred == t.beats() - 1;
    end
  endfunction

  function void check_phase(uvm_phase phase);
    if (cfg.checks_on && outstanding.size())
      `uvm_error("AXI4_OPEN", $sformatf("%0d manager requests have no response", outstanding.size()))
  endfunction
endclass
