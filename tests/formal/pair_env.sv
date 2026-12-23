// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The block pair with a model of its receiver, for the formal checkers alone. The receiver takes no word in the cycle
// of a cancel, and it never waits for more than one cycle. A real one may be slower.

module pair_env (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       in_valid,
  input  logic [7:0] in_data,
  input  logic       wait_one,
  input  logic       cancel
);

  logic in_ready, out_valid, out_ready, waited_q;
  logic [7:0] out_data;
  logic [1:0] words_q;

  assign out_ready = !cancel && (!wait_one || waited_q);

  pair u_dut (
    .clk(clk), .rst_n(rst_n), .in_valid(in_valid), .in_ready(in_ready), .in_data(in_data), .out_valid(out_valid), .out_ready(out_ready),
    .out_data(out_data), .cancel(cancel)
  );

  always_ff @(posedge clk) begin
    if (!rst_n || cancel) begin
      words_q  <= 2'd0;
      waited_q <= 1'b0;
    end else begin
      words_q  <= words_q + {1'b0, in_valid && in_ready} - {1'b0, out_valid && out_ready};
      waited_q <= out_valid && !out_ready;
    end
  end

  // Properties of the ports alone
  ap_words: assert property (@(posedge clk) rst_n && out_valid |-> words_q == 2'd1 || words_q == 2'd2);
  ap_room: assert property (@(posedge clk) rst_n && words_q == 2'd0 && !cancel |-> in_ready);
  cp_through: cover property (@(posedge clk) rst_n && out_valid && out_ready && out_data == 8'h5a);
endmodule
