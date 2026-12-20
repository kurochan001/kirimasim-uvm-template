// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The common part of the sequences: one place for the end of a failed randomize().
virtual class apb_base_seq extends uvm_sequence #(apb_item);

  function new(string name = "apb_base_seq");
    super.new(name);
  endfunction

  // Call as must(tr.randomize() with {...}): going on with old values would hide the conflict.
  protected function void must(int randomized);
    if (!randomized) `uvm_fatal("APB_RANDOMIZE", {"randomize() failed in ", get_full_name()})
  endfunction

endclass
