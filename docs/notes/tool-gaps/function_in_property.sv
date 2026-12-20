// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G6: a call of a function with sampled arguments inside a concurrent assertion.
module tb;
  bit clk;
  bit [3:0] value = 4'h2;
  always #5 clk = !clk;
  function automatic bit is_even(bit [3:0] number);
    return !number[0];
  endfunction
  ap_even: assert property (@(posedge clk) is_even(value));
  initial begin
    #50 $display("done");
    $finish;
  end
endmodule
