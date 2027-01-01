// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One burst. The driver hands it to the responder, which fills in the answer. The monitor publishes
// its own items, filled from the bus alone. Nothing here is randomized: a burst costs no solver call.
class axi4_mem_item extends uvm_sequence_item;
  bit       write;
  burst_t   at;                  // ID, address, length, size and type
  bit [3:0] cache;
  bit [2:0] prot;
  data_t    data[];              // one for each beat
  strb_t    strb[];              // of a write, one for each beat
  bit [1:0] resp[];              // of a read one for each beat, of a write one

  // For the driver: cycles to wait before each read beat, or before the write response. 0 is the next cycle
  int unsigned wait_before[];
  bit          hold;             // no answer starts while this is 1. A test clears it in the cycle it wants

  // From the monitor: values of the cycle counter of the interface
  cycle_t      valid_cycle;      // the first edge with the address VALID
  cycle_t      address_cycle;    // the handshake of the address
  cycle_t      first_cycle;      // the handshake of the first data beat
  cycle_t      last_cycle;       // the handshake of the last data beat
  cycle_t      end_cycle;        // the end: for a write the handshake of the response

  `uvm_object_utils(axi4_mem_item)

  function new(string name = "axi4_mem_item");
    super.new(name);
  endfunction

  function int beats();
    return int'(at.len) + 1;
  endfunction

  // Use on a completed observation. The data of a write may precede AW.
  function cycle_t answer_cycles();
    if (!write) return first_cycle - address_cycle;
    return end_cycle - (address_cycle > last_cycle ? address_cycle : last_cycle);
  endfunction

  // request_ap publishes a handle before the monitor appends data and responses.
  function axi4_mem_item request_snapshot();
    axi4_mem_item copy = new("request_snapshot");
    copy.at = at;
    copy.write = write;
    copy.cache = cache;
    copy.prot = prot;
    copy.valid_cycle = valid_cycle;
    copy.address_cycle = address_cycle;
    return copy;
  endfunction

  // The worst response of the burst: an error wins over EXOKAY and OKAY
  function bit [1:0] worst();
    worst = OKAY;
    foreach (resp[n]) if (resp[n] > worst) worst = resp[n];
  endfunction

  function bit failed();
    return worst() inside {SLVERR, DECERR};
  endfunction

  virtual function string convert2string();
    burst_e kind;
    if (!$cast(kind, at.burst)) return "a burst of the reserved type";
    return $sformatf("%0s id %0d address %h beats %0d size %0d %0s response %0d", write ? "write" : "read", at.id, at.addr, beats(), 1 << at.size, kind.name(), worst());
  endfunction
endclass
