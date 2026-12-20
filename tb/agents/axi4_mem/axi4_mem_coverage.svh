// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// What the bus has seen, for any design. Goals of one design belong to the coverage of its environment.
class axi4_mem_coverage extends uvm_subscriber #(axi4_mem_item);
  `uvm_component_utils(axi4_mem_coverage)

  covergroup cg_burst with function sample(bit write, int beats, bit [1:0] kind, bit [1:0] resp, bit partial);
    option.per_instance = 1;
    cp_write:   coverpoint write { bins read = {0}; bins write = {1}; }
    cp_beats:   coverpoint beats { bins one = {1}; bins few = {[2:15]}; bins sixteen = {16}; bins many = {[17:256]}; }
    cp_kind:    coverpoint kind { bins fixed = {0}; bins incr = {1}; bins wrap = {2}; }
    cp_resp:    coverpoint resp { bins okay = {0}; bins exokay = {1}; bins slverr = {2}; bins decerr = {3}; }
    cp_partial: coverpoint partial iff (write);      // a write with a strobe at 0
    x_beats:    cross cp_write, cp_beats;
    x_resp:     cross cp_write, cp_resp;
  endgroup

  covergroup cg_time with function sample(bit write, int address_wait, int answer);
    option.per_instance = 1;
    cp_write:   coverpoint write { bins read = {0}; bins write = {1}; }
    cp_address: coverpoint address_wait { bins none = {0}; bins short = {[1:3]}; bins long = {[4:$]}; }
    cp_answer:  coverpoint answer { bins next = {1}; bins short = {[2:8]}; bins long = {[9:$]}; }
    x_address:  cross cp_write, cp_address;
    x_answer:   cross cp_write, cp_answer;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg_burst = new();
    cg_time = new();
  endfunction

  virtual function void write(axi4_mem_item t);
    bit partial = 1'b0;
    foreach (t.strb[n]) if (t.strb[n] != '1) partial = 1'b1;
    cg_burst.sample(t.write, t.beats(), t.at.burst, t.worst(), partial);
    cg_time.sample(t.write, int'(t.address_cycle - t.valid_cycle), t.write ? int'(t.end_cycle - t.last_cycle) : int'(t.first_cycle - t.address_cycle));
  endfunction
endclass
