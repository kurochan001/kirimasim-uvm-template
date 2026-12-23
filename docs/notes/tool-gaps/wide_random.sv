// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// G25: a random variable of more than 64 bits.
module tb;
  class item;
    rand bit [127:0] data;
  endclass

  initial begin
    automatic item it = new();
    if (!it.randomize()) $fatal(1, "randomize() failed");
    $display("done");
    $finish;
  end
endmodule
