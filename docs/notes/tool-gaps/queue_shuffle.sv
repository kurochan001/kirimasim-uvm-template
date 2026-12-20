// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G15: shuffle() of a queue.
module tb;
  int waiting[$];
  initial begin
    for (int k = 0; k < 4; k++) waiting.push_back(k);
    waiting.shuffle();
    $display("done %0d", waiting.size());
    $finish;
  end
endmodule
