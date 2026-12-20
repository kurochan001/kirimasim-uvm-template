// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G9: the last element of a queue of unpacked structures, with $ as the index.
module tb;
  typedef struct { int number; string name; } record_t;
  record_t log[$];
  initial begin
    record_t one;
    one.number = 3;
    log.push_back(one);
    $display("done %0d", log[$].number);
    $finish;
  end
endmodule
