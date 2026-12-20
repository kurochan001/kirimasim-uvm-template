// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The memory behind the agent. It holds the bytes that were written. Any other byte has a value that
// follows from its address, so that a read from a wrong address gives wrong data.
class axi4_memory extends uvm_object;
  local bit [7:0] bytes[addr_t];

  `uvm_object_utils(axi4_memory)

  function new(string name = "axi4_memory");
    super.new(name);
  endfunction

  virtual function bit [7:0] untouched(addr_t address);
    bit [31:0] mixed = 32'(address ^ (address >> 7)) * 32'h9e37_79b1;
    return mixed[31:24];
  endfunction

  function bit [7:0] read(addr_t address);
    return bytes.exists(address) ? bytes[address] : untouched(address);
  endfunction

  function void write(addr_t address, bit [7:0] value);
    bytes[address] = value;
  endfunction

  // Little-endian, the order of the lanes of AXI
  function bit [31:0] read_word(addr_t address);
    for (int k = 0; k < 4; k++) read_word[8*k +: 8] = read(address + addr_t'(k));
  endfunction

  function void write_word(addr_t address, bit [31:0] value);
    for (int k = 0; k < 4; k++) write(address + addr_t'(k), value[8*k +: 8]);
  endfunction

  function bit written(addr_t address);
    return bytes.exists(address) != 0;
  endfunction

  function void clear();
    bytes.delete();
  endfunction
endclass
