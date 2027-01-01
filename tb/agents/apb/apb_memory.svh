// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Word-addressed test memory with byte strobes. Addresses are byte addresses.
// Direct initialization and peeks have no side effects. The counts cover only
// accesses that reach their configured effect on a completion edge.
class apb_memory;
  protected bit [31:0] words [bit [31:0]];
  protected bit [31:0] read_clear [bit [31:0]];
  protected bit [31:0] one_clear [bit [31:0]];
  protected longint unsigned reads, writes;

  function void preload(bit [31:0] addr, bit [31:0] data);
    words[addr] = data & APB_DATA;
  endfunction

  function void set_read_clear(bit [31:0] addr, bit [31:0] mask);
    read_clear[addr] = mask & APB_DATA;
  endfunction

  function void set_write_one_clear(bit [31:0] addr, bit [31:0] mask);
    one_clear[addr] = mask & APB_DATA;
  endfunction

  virtual function bit [31:0] peek(bit [31:0] addr);
    return words.exists(addr) ? words[addr] : 0;
  endfunction

  virtual function void on_read(bit [31:0] addr);
    reads++;
    if (read_clear.exists(addr)) words[addr] = peek(addr) & ~read_clear[addr];
  endfunction

  virtual function void on_write(bit [31:0] addr, bit [31:0] data, bit [3:0] strb);
    automatic bit [31:0] mask = 0;
    automatic bit [31:0] prior = peek(addr);
    automatic bit [31:0] clear = one_clear.exists(addr) ? one_clear[addr] : 0;
    for (int i = 0; i < APB_BYTES; i++)
      if (strb[i]) mask[8*i +: 8] = '1;
    words[addr] = (prior & ~mask) | (mask & ((data & ~clear) | (prior & clear & ~data)));
    writes++;
  endfunction

  function longint unsigned read_count();
    return reads;
  endfunction

  function longint unsigned write_count();
    return writes;
  endfunction
endclass
