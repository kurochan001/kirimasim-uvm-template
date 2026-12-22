// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G11: an array that is a member of a class, as the open array of a DPI-C function.
module tb;
  import "DPI-C" function void probe_fill(output byte unsigned data[], input int unsigned first);
  class holder;
    byte unsigned data[8];
    function void run();
      probe_fill(data, 47);
    endfunction
  endclass
  initial begin
    static holder h = new;
    h.run();
    for (int i = 0; i < 8; i++)
      if (h.data[i] !== 8'(47 + 3*i)) $error("wrong byte %0d", i);
    $display("done %0d", h.data[0]);
    $finish;
  end
endmodule
