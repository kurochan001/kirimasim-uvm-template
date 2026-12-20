// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Gap G17: a mailbox of unpacked structures.
module tb;
  typedef struct { logic [7:0] data; int number; } beat_t;
  mailbox #(beat_t) box = new;
  beat_t sent, got;
  initial begin
    sent.data = 8'h55;
    sent.number = 3;
    box.put(sent);
    box.get(got);
    $display("got %h %0d", got.data, got.number);
    $finish;
  end
endmodule
