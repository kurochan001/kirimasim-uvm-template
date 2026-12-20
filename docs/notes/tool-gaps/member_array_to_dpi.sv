// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G11: an array that is a member of a class, as the open array of a DPI-C function.
module tb;
  import "DPI-C" function void fill(output byte unsigned data[]);
  class holder;
    byte unsigned data[8];
    function void run();
      fill(data);
    endfunction
  endclass
  initial begin
    static holder h = new;
    h.run();
    $display("done %0d", h.data[0]);
    $finish;
  end
endmodule
