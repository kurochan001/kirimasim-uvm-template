// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Reproduction of gap G1 in docs/notes/tool-gaps.md: kirimasim refuses a slice as the argument of an open array, in 0.7.4 too.
module tb;
  import "DPI-C" function int unsigned probe_crc32c(input byte unsigned data[]);
  initial begin
    automatic byte unsigned data[4] = '{1, 2, 3, 4};
    $display("%h", probe_crc32c(data[0:2]));
  end
endmodule
