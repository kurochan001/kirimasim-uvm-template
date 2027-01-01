// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Little-endian byte store. The responder checks the address window before
// accessing the store. An uninitialized byte reads as zero.
class ahb_memory;
  protected bit [7:0] contents [bit [31:0]];
  protected longint unsigned writes;

  function bit [7:0] read_byte(bit [31:0] addr);
    return contents.exists(addr) ? contents[addr] : 0;
  endfunction

  function bit [31:0] read_word(bit [31:0] addr);
    automatic bit [31:0] base = {addr[31:2], 2'b00};
    for (int lane = 0; lane < 4; lane++)
      read_word[8*lane +: 8] = read_byte(base + lane);
  endfunction

  function void write_word(bit [31:0] addr, bit [3:0] lanes, bit [31:0] data);
    automatic bit [31:0] base = {addr[31:2], 2'b00};
    for (int lane = 0; lane < 4; lane++)
      if (lanes[lane]) contents[base + lane] = data[8*lane +: 8];
    if (lanes != 0) writes++;
  endfunction

  function longint unsigned write_count();
    return writes;
  endfunction
endclass
