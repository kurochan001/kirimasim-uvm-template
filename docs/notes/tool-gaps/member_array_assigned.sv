// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G12: the assignment of a whole array to a member of a class.
module tb;
  class holder;
    byte unsigned data[8];
    function void take(byte unsigned from[8]);
      data = from;
    endfunction
  endclass
  initial begin
    static holder h = new;
    static byte unsigned from[8];
    foreach (from[i]) from[i] = 8'(3 + i);
    h.take(from);
    foreach (from[i]) if (h.data[i] !== from[i]) $error("wrong byte %0d", i);
    $display("done %0d", h.data[0]);
    $finish;
  end
endmodule
