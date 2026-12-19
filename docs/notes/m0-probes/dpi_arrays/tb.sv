// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Fixed-size arrays passed to open arrays of DPI-C, in both directions and with both index orders.
module tb;
  import "DPI-C" function int unsigned probe_crc32c(input byte unsigned data[]);
  import "DPI-C" function void probe_fill(output byte unsigned data[], input int unsigned first);

  function automatic void check(string what, int unsigned got, int unsigned expected);
    $display("%s=%h", what, got);
    if (got !== expected) $error("%s: expected %h", what, expected);
  endfunction

  initial begin
    automatic byte unsigned up[9] = '{"1", "2", "3", "4", "5", "6", "7", "8", "9"};
    automatic byte unsigned down[8:0] = '{"1", "2", "3", "4", "5", "6", "7", "8", "9"};
    automatic byte unsigned filled[4096];
    automatic int unsigned wrong = 0;
    // The CRC-32C check value of "123456789".
    check("crc_up", probe_crc32c(up), 32'he3069283);
    check("crc_down", probe_crc32c(down), 32'he3069283);
    probe_fill(filled, 7);
    foreach (filled[i]) if (filled[i] !== 8'(7 + 3 * i)) wrong++;
    check("fill_wrong", wrong, 0);
    $finish;
  end
endmodule
