// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Two slots in a row, between a sender and a receiver.

module pair (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       in_valid,
  output logic       in_ready,
  input  logic [7:0] in_data,
  output logic       out_valid,
  input  logic       out_ready,
  output logic [7:0] out_data,
  input  logic       cancel      // drops both words
);

  logic first_full, move, take;
  logic [7:0] first_data;

  assign take     = out_valid && out_ready;
  assign move     = first_full && (!out_valid || take) && !cancel;
  assign in_ready = (!first_full || move) && !cancel;

  slot u_first (
    .clk(clk), .rst_n(rst_n), .push(in_valid && in_ready), .wdata(in_data), .pop(move), .drop(cancel), .rdata(first_data), .full(first_full)
  );
  slot u_second (
    .clk(clk), .rst_n(rst_n), .push(move), .wdata(first_data), .pop(take), .drop(cancel), .rdata(out_data), .full(out_valid)
  );

  // Properties -------------------------------------------------------------------------------------

  am_word: assume property (@(posedge clk) rst_n && in_valid |-> in_data != 8'hff);
  am_cancel: assume property (@(posedge clk) rst_n && cancel |-> !out_ready);

  ap_held: assert property (@(posedge clk) rst_n && out_valid && !out_ready && !cancel |=> !rst_n || (out_valid && out_data == $past(out_data)));
  cp_both: cover property (@(posedge clk) rst_n && first_full && out_valid);
endmodule
