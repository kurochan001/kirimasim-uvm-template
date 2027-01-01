// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The widths of the AXI4 bus, and the arithmetic of a burst. The interface, the agent and its
// self-test use the same functions, so the self-test also computes addresses in a way of its own.
// One simulation has one set of widths. A design with fewer ID or address bits connects the low ones.
package axi4_pkg;
  // One build-wide switch selects a tested set. Keep array dimensions
  // bounded even when the interface will reject an unsupported value.
`ifdef KIRIMA_AXI4_DATA_W
  localparam int REQUESTED_DATA_W = `KIRIMA_AXI4_DATA_W;
`else
  localparam int REQUESTED_DATA_W = 64;
`endif
  localparam int DATA_W = REQUESTED_DATA_W == 32 ? 32 : REQUESTED_DATA_W == 128 ? 128 : 64;
  localparam int ID_W = DATA_W == 32 ? 1 : DATA_W == 128 ? 8 : 4;
  localparam int ADDR_W = DATA_W == 128 ? 64 : 32;
  localparam int BYTES = DATA_W / 8;

  typedef longint unsigned cycle_t;  // absolute clock edges, including deadlines across 2**32
  typedef bit [ID_W-1:0]   id_t;
  typedef bit [ADDR_W-1:0] addr_t;
  typedef bit [DATA_W-1:0] data_t;
  typedef bit [BYTES-1:0]  strb_t;

  typedef enum bit [1:0] {FIXED = 2'd0, INCR = 2'd1, WRAP = 2'd2} burst_e;
  localparam bit [1:0] OKAY = 2'd0, EXOKAY = 2'd1, SLVERR = 2'd2, DECERR = 2'd3;

  // What an address channel says. Packed, so that it can be the element of an array of queues
  // (G3 in docs/notes/tool-gaps.md).
  typedef struct packed {
    id_t      id;
    addr_t    addr;
    bit [7:0] len;     // beats minus 1
    bit [2:0] size;    // log2 of the bytes in a beat
    bit [1:0] burst;
  } burst_t;

  // The address of beat n, with 0 for the first. Only the first beat can be unaligned.
  function automatic addr_t beat_address(burst_t b, int n);
    addr_t bytes = addr_t'(1) << b.size;
    addr_t first = b.addr & ~(bytes - 1);
    addr_t total = bytes * (addr_t'(b.len) + 1);
    addr_t bottom = b.addr & ~(total - 1);       // of a WRAP burst, whose total is a power of 2
    if (n == 0 || b.burst == FIXED) return b.addr;
    if (b.burst == WRAP) return bottom | ((first + addr_t'(n) * bytes) & (total - 1));
    return first + addr_t'(n) * bytes;
  endfunction

  // The byte lanes that beat n may use
  function automatic strb_t beat_lanes(burst_t b, int n);
    addr_t address = beat_address(b, n);
    int bytes = 1 << b.size;
    int low = int'(address % BYTES), top = low - low % bytes + bytes - 1;
    strb_t lanes = '0;
    for (int k = low; k <= top && k < BYTES; k++) lanes[k] = 1'b1;
    return lanes;
  endfunction
endpackage
