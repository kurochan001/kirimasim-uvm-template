// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G15: shuffle() of a queue.
module tb;
  int waiting[$];
  initial begin
    automatic bit changed = 0;
    // One shuffle can leave the order unchanged. Exercise a fixed sequence of shuffles.
    repeat (8) begin
      automatic bit [3:0] seen = 0;
      waiting.delete();
      for (int k = 0; k < 4; k++) waiting.push_back(k);
      waiting.shuffle();
      foreach (waiting[k]) begin
        if (waiting[k] < 0 || waiting[k] > 3) $error("out of range");
        else seen[waiting[k]] = 1;
        if (waiting[k] != k) changed = 1;
      end
      if (waiting.size() != 4 || seen != 4'hf) $error("not a permutation");
    end
    if (!changed) $error("all eight shuffles kept the input order");
    $display("done %0d", waiting.size());
    $finish;
  end
endmodule
