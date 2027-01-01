// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Reads one word into data. After it, tr holds the whole response: look at completed() and slverr.
class apb_read_seq extends apb_base_seq;
  `uvm_object_utils(apb_read_seq)

  rand bit [31:0] addr;
  bit [31:0]      data;
  apb_item        tr;

  constraint c_aligned { addr <= APB_LAST; soft (addr & (APB_BYTES-1)) == 0; }

  function new(string name = "apb_read_seq");
    super.new(name);
  endfunction

  task body();
    tr = apb_item::type_id::create("tr");
    start_item(tr);
    must(tr.randomize() with {!write; addr == local::addr;});
    finish_item(tr);
    data = tr.rdata;
  endtask

endclass
