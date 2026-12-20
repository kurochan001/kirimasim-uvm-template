// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G16: an assignment to some bits of a member of an unpacked structure that is a property of a class.
module tb;
  typedef struct { logic [7:0] flags; int count; } info_t;
  class holder;
    info_t info;
  endclass
  holder h;
  initial begin
    h = new;
    h.info.flags = 8'h50;
    h.info.flags[3:0] = 4'h9;
    $display("flags %h", h.info.flags);
    $finish;
  end
endmodule
