// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Writes one word. After it, tr holds the response: look at completed() and slverr.
class apb_write_seq extends apb_base_seq;
  `uvm_object_utils(apb_write_seq)

  rand bit [31:0] addr;
  rand bit [31:0] data;
  rand bit [3:0]  strb = 4'hf;
  apb_item        tr;

  constraint c_aligned { soft addr[1:0] == 2'b00; }
  constraint c_strb { soft strb == 4'hf; }

  function new(string name = "apb_write_seq");
    super.new(name);
  endfunction

  task body();
    tr = apb_item::type_id::create("tr");
    start_item(tr);
    must(tr.randomize() with {write; addr == local::addr; wdata == local::data; strb == local::strb;});
    finish_item(tr);
  endtask

endclass
