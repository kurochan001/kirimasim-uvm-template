// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The checks of a command before it accesses data (section 5.4.3 of the specification). The block has
// no state: the clock is there for its properties alone.

module cmd_dma_check (
  input  logic        clk,
  input  logic        valid,        // the fields are those of a command
  input  logic [7:0]  opcode,
  input  logic [12:0] len,
  input  logic [31:0] src,
  input  logic [31:0] dst,
  output logic        reads_data,   // the command uses SRC
  output logic        writes_data,  // the command uses DST
  output logic [7:0]  status        // OK, or the status of the first check that fails
);

  localparam logic [7:0] NOP = 8'd0, COPY = 8'd1, FILL = 8'd2, CRC = 8'd3;
  localparam logic [7:0] OK = 8'd0, INVALID_OPCODE = 8'd1, INVALID_LENGTH = 8'd2, INVALID_ADDRESS = 8'd3;

  logic too_long;
  logic [32:0] src_end, dst_end;

  assign reads_data  = opcode == COPY || opcode == CRC;
  assign writes_data = opcode == COPY || opcode == FILL;
  assign src_end     = {1'b0, src} + {20'd0, len};
  assign dst_end     = {1'b0, dst} + {20'd0, len};
  assign too_long    = (reads_data && src_end > 33'h1_0000_0000) || (writes_data && dst_end > 33'h1_0000_0000);

  always_comb begin
    if (opcode > CRC)                                                  status = INVALID_OPCODE;
    else if (opcode == NOP)                                            status = OK;
    else if (len == 13'd0 || len > 13'd4096)                           status = INVALID_LENGTH;
    else if ((reads_data && src[2:0] != 3'd0) || (writes_data && dst[2:0] != 3'd0) || too_long) status = INVALID_ADDRESS;
    else                                                               status = OK;
  end

  // Properties -------------------------------------------------------------------------------------

  // The table of section 5.4.3, one signal for each row. The bytes that are left up to the end of the
  // address space are compared with LEN, so that this sum is not the one above.
  logic row1, row2, row3, row4;
  logic [32:0] src_room, dst_room;
  assign src_room = 33'h1_0000_0000 - {1'b0, src};
  assign dst_room = 33'h1_0000_0000 - {1'b0, dst};
  assign row1 = opcode[7:2] != 6'd0;
  assign row2 = opcode != NOP && (len == 13'd0 || (len[12] && len[11:0] != 12'd0));
  assign row3 = ((opcode == COPY || opcode == CRC) && (src & 32'd7) != 32'd0) || ((opcode == COPY || opcode == FILL) && (dst & 32'd7) != 32'd0);
  assign row4 = ((opcode == COPY || opcode == CRC) && src_room < {20'd0, len}) || ((opcode == COPY || opcode == FILL) && dst_room < {20'd0, len});

  ap_opcode: assert property (@(posedge clk) valid && row1 |-> status == INVALID_OPCODE);
  ap_length: assert property (@(posedge clk) valid && !row1 && row2 |-> status == INVALID_LENGTH);
  ap_aligned: assert property (@(posedge clk) valid && !row1 && !row2 && row3 |-> status == INVALID_ADDRESS);
  ap_range: assert property (@(posedge clk) valid && !row1 && !row2 && !row3 && row4 |-> status == INVALID_ADDRESS);
  ap_ok: assert property (@(posedge clk) valid && !row1 && !row2 && !row3 && !row4 |-> status == OK);

  cp_opcode: cover property (@(posedge clk) valid && status == INVALID_OPCODE);
  cp_length: cover property (@(posedge clk) valid && status == INVALID_LENGTH);
  cp_aligned: cover property (@(posedge clk) valid && status == INVALID_ADDRESS && !row4);
  cp_range: cover property (@(posedge clk) valid && status == INVALID_ADDRESS && !row3);
  cp_last_byte: cover property (@(posedge clk) valid && opcode == CRC && status == OK && src_room == {20'd0, len});
  cp_unused: cover property (@(posedge clk) valid && opcode == NOP && status == OK && len > 13'd4096 && src[2:0] != 3'd0);
endmodule
