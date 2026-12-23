// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// G28 in docs/notes/tool-gaps.md: a package that is imported in the head of a module.
package package_import_pkg;
  typedef logic [3:0] word_t;
endpackage

module package_import import package_import_pkg::*; (input logic clk, input word_t a, output word_t q);
  always_ff @(posedge clk) q <= a;
  ap_q: assert property (@(posedge clk) a == 4'd5 |=> q == 4'd5);
endmodule
