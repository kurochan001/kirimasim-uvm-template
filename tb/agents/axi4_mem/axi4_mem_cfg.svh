// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The settings of the agent. A test may change the settings of the timing and the responses while it
// runs. With the values below the memory answers at once: every READY is 1, the first read beat comes
// in the cycle after its address, and the write response in the cycle after the last data beat.
class axi4_mem_cfg extends uvm_object;
  virtual axi4_if         vif;
  uvm_active_passive_enum is_active = UVM_ACTIVE;
  bit                     coverage_on = 1'b1;
  bit                     checks_on = 1'b1;      // the assertions of the interface and the checks of the monitor

  // Percent of the cycles in which a READY is 0
  rand int unsigned ar_stall, aw_stall, w_stall;
  // Cycles before the first read beat, between read beats, and before a write response
  rand int unsigned r_delay_min, r_delay_max, r_gap_min, r_gap_max, b_delay_min, b_delay_max;
  // Answers of different IDs: out of the order of their addresses, and read beats of two bursts mixed
  rand bit          reorder, interleave;
  // READY waits for the VALID of its channel. AWREADY waits for WVALID too, as AXI4 allows
  rand bit          ready_after_valid, aw_after_w;

  constraint c_stall { ar_stall <= 80; aw_stall <= 80; w_stall <= 80; }
  constraint c_delay { r_delay_min <= r_delay_max; r_delay_max <= 50; r_gap_min <= r_gap_max; r_gap_max <= 8; b_delay_min <= b_delay_max; b_delay_max <= 50; }

  // Responses by address. The first range that holds an address decides; elsewhere the response is OKAY
  typedef struct { addr_t from, to; bit [1:0] resp; bit reads, writes; } range_t;
  range_t ranges[$];

  `uvm_object_utils(axi4_mem_cfg)

  function new(string name = "axi4_mem_cfg");
    super.new(name);
  endfunction

  function void answer(addr_t from, addr_t to, bit [1:0] resp, bit reads = 1'b1, bit writes = 1'b1);
    ranges.push_back('{from, to, resp, reads, writes});
  endfunction

  function bit [1:0] response_at(addr_t address, bit write);
    foreach (ranges[n])
      if (address >= ranges[n].from && address <= ranges[n].to && (write ? ranges[n].writes : ranges[n].reads)) return ranges[n].resp;
    return OKAY;
  endfunction
endclass
