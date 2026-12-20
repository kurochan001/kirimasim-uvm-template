// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The memory behind the agent. It holds the bytes that were written. Any other byte has a value that
// follows from its address, so that a read from a wrong address gives wrong data.
//
// The bytes are kept in beats of the bus, and the beats in pages of 4 KiB: with one entry of an associative
// array for each byte, the memory took most of the time of a long test.
localparam int PAGE_BITS = 12;     // the size of a page, as a power of 2

class axi4_memory_page;
  bit [8*BYTES-1:0] lines[];
  bit [BYTES-1:0]   marks[];      // the bytes that were written

  function new();
    lines = new[(1 << PAGE_BITS) / BYTES];
    marks = new[(1 << PAGE_BITS) / BYTES];
  endfunction
endclass

class axi4_memory extends uvm_object;
  local axi4_memory_page pages[addr_t];

  `uvm_object_utils(axi4_memory)

  function new(string name = "axi4_memory");
    super.new(name);
  endfunction

  virtual function bit [7:0] untouched(addr_t address);
    bit [31:0] mixed = 32'(address ^ (address >> 7)) * 32'h9e37_79b1;
    return mixed[31:24];
  endfunction

  // Whole beats. The address may be any in the beat; lane 0 is the lowest address, as on the bus ---------

  // Which bytes of the beat were written
  function bit [BYTES-1:0] marks(addr_t address);
    return pages.exists(address >> PAGE_BITS) ? pages[address >> PAGE_BITS].marks[line_of(address)] : '0;
  endfunction

  function bit [8*BYTES-1:0] read_line(addr_t address);
    addr_t          start = address & ~addr_t'(BYTES - 1);
    bit [BYTES-1:0] mark = marks(address);
    if (mark != '0) read_line = pages[address >> PAGE_BITS].lines[line_of(address)];
    if (mark != '1) for (int k = 0; k < BYTES; k++) if (!mark[k]) read_line[8*k +: 8] = untouched(start + addr_t'(k));
  endfunction

  function void write_line(addr_t address, bit [8*BYTES-1:0] value, bit [BYTES-1:0] strobes = '1);
    axi4_memory_page  page = page_at(address);
    int               n = line_of(address);
    bit [8*BYTES-1:0] line = value;
    if (strobes != '1) begin
      line = page.lines[n];
      for (int k = 0; k < BYTES; k++) if (strobes[k]) line[8*k +: 8] = value[8*k +: 8];
    end
    page.lines[n] = line;
    page.marks[n] = page.marks[n] | strobes;
  endfunction

  // Single bytes and words ---------------------------------------------------------------------------------

  function bit [7:0] read(addr_t address);
    bit [8*BYTES-1:0] line;
    if (!written(address)) return untouched(address);
    line = pages[address >> PAGE_BITS].lines[line_of(address)];
    return line[8 * int'(address % BYTES) +: 8];
  endfunction

  function void write(addr_t address, bit [7:0] value);
    int lane = int'(address % BYTES);
    write_line(address, (8*BYTES)'(value) << (8 * lane), BYTES'(1) << lane);
  endfunction

  // Little-endian, the order of the lanes of AXI
  function bit [31:0] read_word(addr_t address);
    for (int k = 0; k < 4; k++) read_word[8*k +: 8] = read(address + addr_t'(k));
  endfunction

  function void write_word(addr_t address, bit [31:0] value);
    for (int k = 0; k < 4; k++) write(address + addr_t'(k), value[8*k +: 8]);
  endfunction

  function bit written(addr_t address);
    bit [BYTES-1:0] mark = marks(address);
    return mark[int'(address % BYTES)];
  endfunction

  // The byte is as if it had never been written
  function void forget(addr_t address);
    axi4_memory_page page;
    if (!written(address)) return;
    page = pages[address >> PAGE_BITS];
    page.marks[line_of(address)] = page.marks[line_of(address)] & ~(BYTES'(1) << int'(address % BYTES));
  endfunction

  function void clear();
    pages.delete();
  endfunction

  local function int line_of(addr_t address);
    return int'(address % (1 << PAGE_BITS)) / BYTES;
  endfunction

  local function axi4_memory_page page_at(addr_t address);
    if (!pages.exists(address >> PAGE_BITS)) begin
      axi4_memory_page page = new;
      pages[address >> PAGE_BITS] = page;
    end
    return pages[address >> PAGE_BITS];
  endfunction
endclass
