// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Sample a setup once. Keep the read value and response through every wait.
// Only a matching terminal access may apply an effect.
class apb_completer extends uvm_component;
  `uvm_component_utils(apb_completer)
  apb_cfg cfg;
  apb_memory memory;
  protected virtual apb_if vif;
  protected bit pending, error, apply_error, valid;
  protected int unsigned waits;
  protected logic [APB_AW-1:0] addr;
  protected logic [APB_DW-1:0] data;
  protected logic [APB_BYTES-1:0] strb;
  protected logic [2:0] prot;
  protected logic writing;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    if (cfg.memory == null) memory = new();
    else memory = cfg.memory;
  endfunction

  task run_phase(uvm_phase phase);
    vif = cfg.vif;
    idle();
    forever begin
      @(vif.cb);
      if (vif.cb.rst_n !== 1'b1 || vif.cb.psel !== 1'b1) idle();
      else if (vif.cb.penable === 1'b0) setup();
      else if (vif.cb.penable === 1'b1 && pending) access_phase();
      else idle();
    end
  endtask

  protected function void idle();
    pending = 0;
    vif.pready <= 0;
    vif.pslverr <= 0;
    vif.prdata <= 0;
  endfunction

  protected function void setup();
    pending = 1;
    addr = vif.cb.paddr;
    writing = vif.cb.pwrite;
    data = vif.cb.pwdata;
    strb = vif.cb.pstrb;
    prot = vif.cb.pprot;
    valid = !$isunknown({addr, writing, strb, prot}) && cfg.mapped(addr);
    if (!writing && strb !== '0) valid = 0;
    for (int i = 0; i < APB_BYTES; i++)
      if (strb[i] && $isunknown(data[8*i +: 8])) valid = 0;
    waits = cfg.wait_states;
    error = cfg.force_error || !valid;
    apply_error = cfg.apply_on_error;
    vif.pready <= waits == 0;
    vif.pslverr <= error;
    vif.prdata <= (!writing && valid) ? memory.peek(addr) : 0;
  endfunction

  protected function void access_phase();
    if ({addr, writing, strb, prot} !== {vif.cb.paddr, vif.cb.pwrite, vif.cb.pstrb, vif.cb.pprot} ||
        (writing && data !== vif.cb.pwdata)) valid = 0;
    if (waits != 0) begin
      waits--;
      vif.pready <= waits == 0;
    end else begin
      if (valid && vif.cb.pready === 1'b1 && vif.cb.pslverr === error && (!error || apply_error)) begin
        if (writing) memory.on_write(addr, data, strb);
        else memory.on_read(addr);
      end
      idle();
    end
  endfunction
endclass
