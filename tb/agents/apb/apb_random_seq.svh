// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A series of random transfers in a range of addresses.
class apb_random_seq extends apb_base_seq;
  `uvm_object_utils(apb_random_seq)

  rand int unsigned count;
  bit [31:0]        first_addr = 32'h0;
  bit [31:0]        last_addr  = 32'hffff_ffff;
  int unsigned      max_idle   = 4;   // 0 gives transfers without an idle cycle between them

  constraint c_count { soft count inside {[10:50]}; }

  function new(string name = "apb_random_seq");
    super.new(name);
  endfunction

  task body();
    repeat (count) begin
      automatic apb_item tr = apb_item::type_id::create("tr");
      start_item(tr);
      must(tr.randomize() with {addr inside {[first_addr:last_addr]}; idle <= max_idle;});
      finish_item(tr);
    end
  endtask

endclass
