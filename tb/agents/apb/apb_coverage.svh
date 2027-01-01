// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Coverage of the protocol alone. Coverage of registers belongs to the environment.
class apb_coverage extends uvm_subscriber #(apb_item);
  `uvm_component_utils(apb_coverage)

  covergroup transfers with function sample(apb_item tr);
    option.per_instance = 1;
    cp_write: coverpoint tr.write       { bins read = {0}; bins write = {1}; }
    cp_error: coverpoint tr.slverr      { bins okay = {0}; bins error = {1}; }
    cp_waits: coverpoint tr.wait_states { bins none = {0}; bins one = {1}; bins few = {[2:7]}; bins many = {[8:$]}; }
    cp_idle:  coverpoint tr.idle        { bins none = {0}; bins one = {1}; bins more = {[2:$]}; }
`ifndef KIRIMA_APB3
    cp_prot:  coverpoint tr.prot;
    cp_strb:  coverpoint tr.strb iff (tr.write) {
      bins none = {4'h0};
`ifdef KIRIMA_APB4_8
      bins full = {APB_FULL};
`elsif KIRIMA_APB4_16
      bins bytes[] = {4'h1, 4'h2};
      bins full = {APB_FULL};
`else
      bins bytes[] = {4'h1, 4'h2, 4'h4, 4'h8}; bins halves[] = {4'h3, 4'hc};
      bins full = {APB_FULL}; bins others = default;
`endif
    }
`endif
    write_x_error: cross cp_write, cp_error;
    write_x_waits: cross cp_write, cp_waits;
    write_x_idle:  cross cp_write, cp_idle;
  endgroup

  // How transfers end. The values of one that did not complete say nothing, so only this group takes it.
  covergroup endings with function sample(apb_item tr);
    option.per_instance = 1;
    cp_end: coverpoint {tr.was_reset, tr.timed_out} {
      bins completed = {2'b00}; bins limit = {2'b01}; bins in_reset = {2'b10}; ignore_bins both = {2'b11};
    }
    // Where the reset struck: at the first access edge, or after a wait state.
    cp_reset: coverpoint (tr.wait_states != 0) iff (tr.was_reset) { bins no_wait = {0}; bins waiting = {1}; }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    transfers = new();
    endings   = new();
  endfunction

  function void write(apb_item t);
    if (t.has_unknown) return;   // its values are not those of the bus
    endings.sample(t);
    if (t.completed()) transfers.sample(t);
  endfunction

endclass
