// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Reproduction of gap G1 in docs/notes/tool-gaps.md: kirimasim 0.6.2 to 0.7.1 refuse this argument of an open array.
// 0.7.4 passes it, and the result is the CRC-32C of the three bytes, f130f21e.
module tb;
  import "DPI-C" function int unsigned probe_crc32c(input byte unsigned data[]);
  initial begin
    automatic byte unsigned data[$] = '{1, 2, 3};
    $display("%h", probe_crc32c(data));
  end
endmodule
