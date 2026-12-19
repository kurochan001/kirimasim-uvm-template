// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
class mon_a;
  bit x;
  covergroup cg; cp: coverpoint x { bins lo = {0}; bins hi = {1}; } endgroup
  function new(); cg = new; endfunction
endclass
class mon_b;
  bit [1:0] y;
  covergroup cg; cp: coverpoint y { bins v[] = {[0:3]}; } endgroup
  function new(); cg = new; endfunction
endclass
module tb;
  initial begin
    automatic mon_a a, a2; automatic mon_b b;
    if ($test$plusargs("swap")) begin b = new; a = new; end
    else if ($test$plusargs("extra")) begin a2 = new; a = new; b = new; end
    else begin a = new; b = new; end
    a.x = $test$plusargs("hi"); a.cg.sample();
    b.y = $test$plusargs("hi") ? 2'd3 : 2'd0; b.cg.sample();
  end
endmodule
