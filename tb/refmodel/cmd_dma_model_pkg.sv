// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The reference model of cmd_dma, through DPI-C. cmd_dma_model.h explains it.
package cmd_dma_model_pkg;

  // Words of a command in, the bytes from SRC on in; the bytes from DST on out, with their number.
  // Give arrays of a fixed size: 8 words, and 4096 bytes for the data.
  import "DPI-C" function void cmd_dma_model_execute(
      input int unsigned command[], input byte unsigned source[], output byte unsigned written[],
      output int unsigned written_size, output int unsigned status, output int unsigned crc, output int unsigned bytes);

  // One of the four words of a completion entry.
  import "DPI-C" function int unsigned cmd_dma_model_entry_word(
      input int unsigned word, input int unsigned crc, input int unsigned sq_head, input int unsigned sq,
      input int unsigned cid, input int unsigned phase, input int unsigned status);

endpackage
