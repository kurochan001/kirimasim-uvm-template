// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Local port or combined bus. Consume the data phase before looking at the
// simultaneous address. The interface checks the pins independently.
class ahb_monitor extends uvm_monitor;
  `uvm_component_utils(ahb_monitor)

  ahb_cfg cfg;
  virtual ahb_if vif;
  uvm_analysis_port #(ahb_item) ap;
  protected ahb_item pending;
  protected bit in_error;
  protected bit sampled_write;
  protected logic [31:0] held;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  task run_phase(uvm_phase phase);
    vif = cfg.vif;
    forever begin
      @(vif.cb);
      if (vif.cb.rst_n !== 1'b1) begin
        if (pending != null) begin
          pending.was_reset = 1;
          publish();
        end
      end else begin
        if (pending != null) data_phase();
        if (vif.cb.hready === 1'b1 && vif.cb.hsel === 1'b1 && vif.cb.htrans === 2'b10)
          accept();
      end
    end
  endtask

  protected function void accept();
    pending = ahb_item::type_id::create("pending");
    pending.accepted = 1;
    pending.addr = vif.cb.haddr;
    pending.write = vif.cb.hwrite;
    pending.trans = vif.cb.htrans;
    pending.size = vif.cb.hsize;
    pending.burst = vif.cb.hburst;
    pending.prot = vif.cb.hprot;
    pending.locked = vif.cb.hmastlock;
    pending.start_cycle = vif.cb.cycle;
    pending.lanes = vif.lanes(pending.addr[1:0], pending.size);
    pending.invalid = $isunknown({pending.addr, pending.write, pending.prot}) ||
                      pending.burst !== 0 || pending.locked !== 0 || pending.lanes == 0;
    in_error = 0;
    sampled_write = 0;
  endfunction

  protected function void data_phase();
    automatic bit [31:0] mask = {{8{pending.lanes[3]}}, {8{pending.lanes[2]}},
                                 {8{pending.lanes[1]}}, {8{pending.lanes[0]}}};
    if ($isunknown({vif.cb.hready, vif.cb.hreadyout, vif.cb.hresp}) ||
        vif.cb.hready !== vif.cb.hreadyout) pending.invalid = 1;
    if (pending.write) begin
      pending.data = vif.cb.hwdata & mask;
      if ($isunknown(pending.data) || (sampled_write && pending.data !== held)) pending.invalid = 1;
      held = pending.data;
      sampled_write = 1;
    end
    if (vif.cb.hready === 1'b1) begin
      pending.resp = vif.cb.hresp;
      if (pending.resp !== in_error) pending.invalid = 1;
      if (!pending.write && pending.resp === 1'b0) begin
        pending.data = vif.cb.hrdata & mask;
        if ($isunknown(pending.data)) pending.invalid = 1;
      end
      publish();
    end else begin
      if (in_error) pending.invalid = 1;
      in_error = vif.cb.hresp === 1'b1;
      if (vif.cb.hready === 1'b0 && vif.cb.hresp === 1'b0) pending.wait_states++;
    end
  endfunction

  protected function void publish();
    pending.end_cycle = vif.cb.cycle;
    ap.write(pending);
    pending = null;
  endfunction

  function void check_phase(uvm_phase phase);
    if (cfg.checks_on && pending != null)
      `uvm_error("AHB_OPEN", $sformatf("unfinished data phase addr=%h start=%0d waits=%0d",
                                      pending.addr, pending.start_cycle, pending.wait_states))
  endfunction
endclass
