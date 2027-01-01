// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One saved address. The current HSEL may already name the next target.
// Snapshot the response policy at address acceptance and drive only return pins.
class ahb_responder extends uvm_component;
  `uvm_component_utils(ahb_responder)
  ahb_cfg cfg;
  ahb_memory memory;
  protected virtual ahb_if vif;
  protected bit active, writing, fail, second, bad_data, sampled;
  protected bit [31:0] addr;
  protected ahb_data_t held;
  protected ahb_lanes_t lanes;
  protected int unsigned remaining;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    memory = new();
  endfunction

  task run_phase(uvm_phase phase);
    vif = cfg.vif;
    drive();
    forever begin
      @(vif.cb);
      if (vif.cb.rst_n !== 1'b1) active = 0;
      else begin
        if (active) advance();
        if (vif.cb.hready === 1'b1 && vif.cb.hsel === 1'b1 && vif.cb.enabled_beat === 1'b1)
          accept();
      end
      drive();
    end
  endtask

  protected function void accept();
    active = 1;
    addr = vif.cb.haddr;
    writing = vif.cb.hwrite;
    lanes = vif.lanes(vif.cb.haddr, vif.cb.hsize);
    fail = cfg.force_error || lanes == 0 || !cfg.mapped(addr, vif.cb.hsize) ||
           $isunknown({vif.cb.haddr, vif.cb.hwrite, vif.cb.hprot}) ||
           $isunknown(vif.cb.hburst) || (!cfg.bursts && vif.cb.hburst != 0) ||
           vif.cb.bad_burst !== 0 || vif.cb.hmastlock !== 0;
    remaining = cfg.wait_states;
    second = 0;
    bad_data = 0;
    sampled = 0;
  endfunction

  protected function void advance();
    automatic ahb_data_t data = vif.cb.hwdata & ahb_mask(lanes);
    // The assertions report bad routing and unstable data. Never turn them
    // into a memory update, including a later apparently good completion.
    if ($isunknown(vif.cb.hready) || vif.cb.hready !== vif.cb.hreadyout ||
        $isunknown(data) || (sampled && data !== held)) bad_data = 1;
    sampled = 1;
    held = data;
    if (vif.cb.hready === 1'b1) begin
      if (writing && !fail && !bad_data && remaining == 0 &&
          vif.cb.hreadyout === 1'b1 && vif.cb.hresp === 1'b0)
        memory.write_word(addr, lanes, data);
      active = 0;
    end else if (remaining != 0) remaining--;
    else if (fail) second = 1;
  endfunction

  protected function void drive();
    vif.hreadyout <= !active || (remaining == 0 && (!fail || second));
    vif.hresp <= active && remaining == 0 && fail;
    vif.hrdata <= (active && !writing && !fail) ? memory.read_word(addr) : 0;
  endfunction
endclass
