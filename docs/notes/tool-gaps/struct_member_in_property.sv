// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G23: a member of an unpacked structure in a concurrent assertion, here of an element of an unpacked array.
module tb;
  typedef struct { logic valid; logic [7:0] data; } entry_t;
  logic clk = 0;
  entry_t entries[2];
  always #5 clk = !clk;
  always @(posedge clk) entries[1].valid <= 1'b1;
  ap_known: assert property (@(posedge clk) entries[1].valid !== 1'b0);
  initial begin
    #100 $display("done");
    $finish;
  end
endmodule
