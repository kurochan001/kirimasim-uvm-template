// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One step of the CRC-32C (section 5.6 of the specification) over a beat of 1 to 8 bytes, without state.
//
// A beat of n bytes is moved to the high end of the 64 bits, with the register already added to it. Zeros
// that go first through a register of 0 leave it at 0, so the matrices serve every length. With fewer
// than 4 bytes, the rest of the register moves down and is added after them.
//
// For each number of bytes, this is built from XOR alone (tests/test_crc.py reads it). The comparison with
// the steps of one bit, cmd_dma_crc_bytes in docs/strategy/blocks.toml, rests on this.

module cmd_dma_crc (
  input  logic [31:0] register,   // before the beat
  input  logic [63:0] data,       // the first byte in the low bits
  input  logic [2:0]  bytes,      // 0 stands for 8
  output logic [31:0] result      // the register after the beat
);

  logic [31:0] crc_in, crc_out, kept;
  logic [63:0] mixed, crc_data;

  assign mixed = data ^ {32'd0, register};

  always_comb begin
    crc_in   = 32'd0;
    kept     = 32'd0;
    crc_data = data;
    case (bytes)
      3'd1: begin
        crc_data = {mixed[7:0], 56'd0};
        kept     = {8'd0, register[31:8]};
      end
      3'd2: begin
        crc_data = {mixed[15:0], 48'd0};
        kept     = {16'd0, register[31:16]};
      end
      3'd3: begin
        crc_data = {mixed[23:0], 40'd0};
        kept     = {24'd0, register[31:24]};
      end
      3'd4:    crc_data = {mixed[31:0], 32'd0};
      3'd5:    crc_data = {mixed[39:0], 24'd0};
      3'd6:    crc_data = {mixed[47:0], 16'd0};
      3'd7:    crc_data = {mixed[55:0], 8'd0};
      default: crc_in = register;
    endcase
  end

  crc32c_x64 u_matrix (.crc_in(crc_in), .data(crc_data), .crc_out(crc_out));

  assign result = crc_out ^ kept;
endmodule
