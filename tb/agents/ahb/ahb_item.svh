// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One accepted address and its own data phase. Do not use data on an error or abort.
class ahb_item extends uvm_sequence_item;
  logic [31:0] addr;
  logic        write;
  logic [1:0]  trans;
  logic [2:0]  size;
  logic [2:0]  burst;
  logic [3:0]  prot;
  logic        locked;
  ahb_lanes_t  lanes;
  ahb_data_t   data;
  logic        resp;
  longint unsigned start_cycle, end_cycle, wait_states;
  int unsigned busy_before;  // manager inserts this many BUSY cycles before a SEQ beat
  bit accepted, was_reset, invalid;

  `uvm_object_utils_begin(ahb_item)
    `uvm_field_int(addr,        UVM_DEFAULT)
    `uvm_field_int(write,       UVM_DEFAULT)
    `uvm_field_int(trans,       UVM_DEFAULT)
    `uvm_field_int(size,        UVM_DEFAULT)
    `uvm_field_int(burst,       UVM_DEFAULT)
    `uvm_field_int(prot,        UVM_DEFAULT)
    `uvm_field_int(locked,      UVM_DEFAULT)
    `uvm_field_int(lanes,       UVM_DEFAULT)
    `uvm_field_int(data,        UVM_DEFAULT)
    `uvm_field_int(resp,        UVM_DEFAULT)
    `uvm_field_int(start_cycle, UVM_DEFAULT | UVM_NOCOMPARE)
    `uvm_field_int(end_cycle,   UVM_DEFAULT | UVM_NOCOMPARE)
    `uvm_field_int(wait_states, UVM_DEFAULT | UVM_NOCOMPARE)
    `uvm_field_int(busy_before, UVM_DEFAULT | UVM_NOCOMPARE)
    `uvm_field_int(accepted,    UVM_DEFAULT)
    `uvm_field_int(was_reset,   UVM_DEFAULT)
    `uvm_field_int(invalid,     UVM_DEFAULT)
  `uvm_object_utils_end

  function new(string name = "ahb_item");
    super.new(name);
    trans = 2;
    size = 2;
    burst = 0;
    prot = 3;
    locked = 0;
  endfunction

  function bit completed();
    return accepted && !was_reset && !invalid && !$isunknown(resp);
  endfunction

  function bit okay();
    return completed() && !resp;
  endfunction

  function string convert2string();
    return $sformatf("addr=%h write=%b size=%0d lanes=%h data=%h resp=%b waits=%0d cycles=%0d..%0d accepted=%b reset=%b invalid=%b",
                     addr, write, size, lanes, data, resp, wait_states, start_cycle, end_cycle, accepted, was_reset, invalid);
  endfunction
endclass
