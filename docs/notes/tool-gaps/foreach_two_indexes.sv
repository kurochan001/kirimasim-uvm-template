// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G13: foreach with two indexes over a member of a class that is an array of queues.
module tb;
  class holder;
    int waiting[2][$];
    function void run();
      waiting[1].push_back(3);
      foreach (waiting[n, k]) $display("done %0d", waiting[n][k]);
    endfunction
  endclass
  initial begin
    static holder h = new;
    h.run();
    $finish;
  end
endmodule
