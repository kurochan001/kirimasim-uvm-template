// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The sequence may supply its next address once the bus accepts this one.
// The separate response follows at data completion or reset, with the saved ID.
class ahb_driver extends uvm_driver #(ahb_item);
  `uvm_component_utils(ahb_driver)
  ahb_cfg cfg;
  protected virtual ahb_if vif;
  protected ahb_item offer, pending, original;
  protected ahb_chain_t chain;
  protected int unsigned busy_left;
  protected bit in_error;
  protected longint unsigned stalled;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    vif = cfg.vif;
    drive();
    forever begin
      @(vif.cb);
      if (vif.cb.rst_n !== 1'b1) begin
        chain = '0;
        if (pending != null) begin
          pending.was_reset = 1;
          retire();
        end
        if (offer != null) begin
          original.was_reset = 1;
          offer.was_reset = 1;
          offer.end_cycle = vif.cb.cycle;
          seq_item_port.item_done(offer);
          offer = null;
        end
      end else begin
        if (pending != null) sample_response();
        if (vif.cb.hready === 1'b1) begin
          if (offer != null && busy_left != 0) busy_left--;
          else begin
            if (offer != null) begin
              pending = offer;
              offer = null;
              pending.accepted = 1;
              pending.start_cycle = vif.cb.cycle;
              chain = ahb_step(chain, pending.trans, pending.addr, pending.size, pending.burst,
                               pending.write, pending.prot);
              in_error = 0;
              stalled = 0;
              seq_item_port.item_done();
            end else chain = '0;
            next_address();
          end
        end
      end
      drive();
    end
  endtask

  protected task next_address();
    ahb_item req;
    seq_item_port.try_next_item(req);
    if (req == null) return;
    offer = ahb_item::type_id::create("offer");
    original = req;
    original.was_reset = 0;
    offer.set_id_info(req);
    busy_left = req.busy_before;
    offer.addr = req.addr;
    offer.write = req.write;
    offer.size = req.size;
    offer.prot = req.prot;
    offer.trans = req.trans;
    offer.burst = req.burst;
    offer.locked = req.locked;
    offer.lanes = vif.lanes(req.addr, req.size);
    offer.data = 0;
    for (int i = 0; i < AHB_BYTES; i++)
      if (req.write && offer.lanes[i]) offer.data[8*i +: 8] = req.data[8*i +: 8];
    if (req.invalid || offer.lanes == 0 || req.locked !== 0 ||
        $isunknown({req.addr, req.write, req.prot, req.trans, req.burst, offer.data}) ||
        !valid_beat(req)) begin
      offer.invalid = 1;
      offer.end_cycle = vif.cb.cycle;
      `uvm_error("AHB_REQUEST", {"request cannot be driven: ", offer.convert2string()})
      seq_item_port.item_done(offer);
      offer = null;
    end
  endtask

  protected function bit valid_beat(ahb_item t);
    if (t.trans == 2) begin
      if (chain.open && chain.left != 0) return 0;
      return t.busy_before == 0 && (t.burst == 0 || cfg.bursts) && !ahb_crosses(t.addr, t.size, t.burst);
    end
    return cfg.bursts && t.trans == 3 && chain.page == t.addr[31:10] &&
           ahb_matches(chain, t.addr, t.size, t.burst, t.write, t.prot);
  endfunction

  protected function void sample_response();
    if ($isunknown({vif.cb.hresp, vif.cb.hready}) || vif.cb.hready !== vif.cb.hreadyout)
      pending.invalid = 1;
    if (vif.cb.hready === 1'b1) begin
      pending.resp = vif.cb.hresp;
      if (pending.resp !== in_error) pending.invalid = 1;
      if (!pending.write && pending.resp === 0) begin
        for (int i = 0; i < AHB_BYTES; i++)
          if (pending.lanes[i]) pending.data[8*i +: 8] = vif.cb.hrdata[8*i +: 8];
        if ($isunknown(pending.data)) pending.invalid = 1;
      end
      retire();
    end else begin
      if (in_error) pending.invalid = 1;
      in_error = vif.cb.hresp === 1'b1;
      if (vif.cb.hready === 0 && vif.cb.hresp === 0) pending.wait_states++;
      // This is a test watchdog. It never forces a response or releases the bus.
      stalled++;
      if (cfg.max_stall_cycles && stalled == cfg.max_stall_cycles + 1)
        `uvm_error("AHB_STALL", $sformatf("no completion at addr=%h after %0d cycles", pending.addr, stalled))
    end
  endfunction

  protected function void retire();
    pending.end_cycle = vif.cb.cycle;
    seq_item_port.put_response(pending);
    pending = null;
  endfunction

  protected function void drive();
    if (offer == null) begin
      vif.haddr <= 0;
      vif.htrans <= 0;
      vif.hwrite <= 0;
      vif.hsize <= 2;
      vif.hburst <= 0;
      vif.hprot <= 3;
      vif.hmastlock <= 0;
    end else begin
      vif.haddr <= offer.addr;
      vif.htrans <= busy_left != 0 ? 1 : offer.trans;
      vif.hwrite <= offer.write;
      vif.hsize <= offer.size;
      vif.hburst <= offer.burst;
      vif.hprot <= offer.prot;
      vif.hmastlock <= offer.locked;
    end
    if (pending != null && pending.write) vif.hwdata <= pending.data;
    else vif.hwdata <= 0;
  endfunction
endclass
