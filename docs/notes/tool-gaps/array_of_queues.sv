// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G3: a fixed-size array whose elements are queues of an unpacked structure.
module tb;
  typedef struct { int a; int b; } pair_t;
  pair_t queues[2][$];
  initial begin
    queues[1].push_back('{1, 2});
    $display("b=%0d", queues[1][0].b);
    $finish;
  end
endmodule
