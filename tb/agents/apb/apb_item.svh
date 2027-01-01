// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One transfer. A sequence chooses the first part; the driver and the monitor fill in the second.
class apb_item extends uvm_sequence_item;

  rand bit          write;
  rand bit [31:0]   addr;
  rand bit [31:0]   wdata;
  rand bit [3:0]    strb;
  rand bit [2:0]    prot;
  rand int unsigned idle;   // idle cycles before the setup phase; the driver adds more when the item comes late

  bit [31:0]   rdata;
  bit          slverr;
  bit          rejected;      // cannot represent the request on this profile, no setup driven
  int unsigned wait_states;
  bit          was_reset;     // a reset ended the transfer: no response
  bit          timed_out;     // more wait states than the configuration allows
  bit          has_unknown;   // X or Z where the protocol needs a value: do not trust the values
  int unsigned setup_cycle;   // clock edge that sees the setup phase, counted by the interface
  int unsigned end_cycle;     // clock edge that sees the completion, the reset, or the last wait state

  // Choose the direction before the strobe to keep reads from becoming rare.
  constraint c_order { solve write before strb; }
  // A read has no strobes: a rule of the protocol. The others are soft, so that a sequence can choose otherwise.
  constraint c_read_strobes { !write -> strb == 4'h0; }
  constraint c_width {
    soft addr <= APB_LAST;
    soft wdata <= APB_DATA;
    if (APB_3) soft prot == 0;
  }
  constraint c_write_strobes {
    if (write && APB_3) soft strb == APB_FULL;
    if (write && !APB_3) soft strb dist {APB_FULL := 3, [0:APB_FULL-1] :/ 2};
  }
  constraint c_aligned { soft (addr & (APB_BYTES-1)) == 0; }
  constraint c_idle { soft idle dist {0 := 3, [1:4] :/ 2}; }

  `uvm_object_utils_begin(apb_item)
    `uvm_field_int(write,       UVM_DEFAULT)
    `uvm_field_int(addr,        UVM_DEFAULT)
    `uvm_field_int(wdata,       UVM_DEFAULT)
    `uvm_field_int(strb,        UVM_DEFAULT)
    `uvm_field_int(prot,        UVM_DEFAULT)
    `uvm_field_int(rdata,       UVM_DEFAULT)
    `uvm_field_int(slverr,      UVM_DEFAULT)
    `uvm_field_int(rejected,    UVM_DEFAULT)
    `uvm_field_int(was_reset,   UVM_DEFAULT)
    `uvm_field_int(timed_out,   UVM_DEFAULT)
    `uvm_field_int(has_unknown, UVM_DEFAULT)
    // Timing says when, not what: two equal transfers may differ in it.
    `uvm_field_int(idle,        UVM_DEFAULT | UVM_DEC | UVM_NOCOMPARE)
    `uvm_field_int(wait_states, UVM_DEFAULT | UVM_DEC | UVM_NOCOMPARE)
    `uvm_field_int(setup_cycle, UVM_DEFAULT | UVM_DEC | UVM_NOCOMPARE)
    `uvm_field_int(end_cycle,   UVM_DEFAULT | UVM_DEC | UVM_NOCOMPARE)
  `uvm_object_utils_end

  function new(string name = "apb_item");
    super.new(name);
  endfunction

  function bit fits_profile();
    return addr <= APB_LAST && strb <= APB_FULL && (!write || wdata <= APB_DATA) &&
           (!APB_3 || (prot == 0 && strb == (write ? APB_FULL : 0)));
  endfunction

  // The transfer ended with a response whose values can be used.
  function bit completed();
    return !rejected && !was_reset && !timed_out && !has_unknown;
  endfunction

  function string convert2string();
    automatic string s = write ? "write" : "read ";   // of one length, so that neither is padded
    s = {s, $sformatf(" addr=%h wdata=%h strb=%b prot=%b rdata=%h slverr=%b waits=%0d idle=%0d cycles=%0d..%0d",
      addr, wdata, strb, prot, rdata, slverr, wait_states, idle, setup_cycle, end_cycle)};
    if (rejected)    s = {s, " REJECTED"};
    if (was_reset)   s = {s, " RESET"};
    if (timed_out)   s = {s, " TIMED_OUT"};
    if (has_unknown) s = {s, " UNKNOWN"};
    return s;
  endfunction

endclass
