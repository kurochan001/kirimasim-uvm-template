// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Count only valid observations. A reset abort has no response bit.
class ahb_coverage extends uvm_subscriber #(ahb_item);
  `uvm_component_utils(ahb_coverage)
  covergroup transfers with function sample(ahb_item t);
    option.per_instance = 1;
    cp_write: coverpoint t.write { bins read = {0}; bins write = {1}; }
    cp_size: coverpoint t.size {
      bins byte_access = {0}; bins halfword = {1}; bins word = {2};
`ifdef KIRIMA_AHB64
      bins doubleword = {3};
`endif
    }
    cp_waits: coverpoint t.wait_states { bins none = {0}; bins one = {1}; bins longer = {[2:$]}; }
    cp_end: coverpoint (t.was_reset ? 2 : int'(t.resp)) {
      bins okay = {0}; bins error = {1}; bins in_reset = {2};
    }
    direction_size: cross cp_write, cp_size;
    direction_end: cross cp_write, cp_end;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    transfers = new();
  endfunction

  virtual function void write(ahb_item t);
    if (t.accepted && !t.invalid && (t.was_reset || t.completed())) transfers.sample(t);
  endfunction
endclass

// Avoid empty burst bins on a port configured for SINGLE only.
class ahb_burst_coverage extends ahb_coverage;
  `uvm_component_utils(ahb_burst_coverage)
  covergroup beats with function sample(ahb_item t);
    option.per_instance = 1;
    cp_burst: coverpoint t.burst { bins kinds[] = {[0:7]}; }
    cp_trans: coverpoint t.trans { bins first = {2}; bins following = {3}; }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    beats = new();
  endfunction

  virtual function void write(ahb_item t);
    super.write(t);
    if (t.accepted && !t.invalid && (t.was_reset || t.completed())) beats.sample(t);
  endfunction
endclass
