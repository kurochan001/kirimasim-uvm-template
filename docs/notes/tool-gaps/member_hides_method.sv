// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G10: a member of a class with the name of a virtual method that the class inherits.
module tb;
  class base;
    virtual function void dropped();
      $display("method");
    endfunction
  endclass
  class derived extends base;
    int dropped;
  endclass
  initial begin
    static derived d = new;
    d.dropped = 3;
    $display("done %0d", d.dropped);
    $finish;
  end
endmodule
