// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Splits one transfer into bursts (section 5.5 of the specification): at most 16 beats, and never
// across a multiple of 4096 bytes. Addresses are in beats of 8 bytes.

module cmd_dma_burst (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        start,        // a new transfer, while valid is 0
  input  logic [28:0] start_addr,
  input  logic [9:0]  start_beats,  // 1 to 512
  input  logic        stop,         // drops the bursts that are left
  input  logic        next,         // the burst that is shown is taken
  output logic        valid,
  output logic [28:0] addr,
  output logic [4:0]  beats,        // 1 to 16
  output logic        last          // the last burst of the transfer
);

  logic [28:0] addr_q;
  logic [9:0] left_q;
  logic [9:0] room;   // the beats up to the next multiple of 4096 bytes
  logic [9:0] limit;

  assign room  = 10'd512 - {1'b0, addr_q[8:0]};
  assign limit = room < 10'd16 ? room : 10'd16;
  assign valid = left_q != 10'd0;
  assign last  = left_q <= limit;
  assign beats = last ? left_q[4:0] : limit[4:0];
  assign addr  = addr_q;

  always_ff @(posedge clk) begin
    if (!rst_n || stop) begin
      left_q <= 10'd0;
    end else if (start) begin
      addr_q <= start_addr;
      left_q <= start_beats;
    end else if (next && valid) begin
      addr_q <= addr_q + {24'd0, beats};
      left_q <= left_q - {5'd0, beats};
    end
  end

  // Properties -------------------------------------------------------------------------------------

  // What the bursts taken so far add up to, and where the transfer began.
  logic [28:0] from_q;
  logic [9:0] total_q, sent_q;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      total_q <= 10'd0;
      sent_q  <= 10'd0;
    end else if (start) begin
      from_q  <= start_addr;
      total_q <= start_beats;
      sent_q  <= 10'd0;
    end else if (next && valid) begin
      sent_q <= sent_q + {5'd0, beats};
    end
  end

  // What is left, what is sent and the address belong to one transfer.
  logic sound;
  assign sound = !valid || ({1'b0, sent_q} + {1'b0, left_q} == {1'b0, total_q} && total_q <= 10'd512 && addr_q == from_q + {19'd0, sent_q});

  am_start: assume property (@(posedge clk) rst_n && start |-> !valid && !stop && start_beats != 10'd0 && start_beats <= 10'd512);
  am_next: assume property (@(posedge clk) rst_n && next |-> valid);

  ap_beats: assert property (@(posedge clk) rst_n && valid |-> beats != 5'd0 && beats <= 5'd16);
  ap_boundary: assert property (@(posedge clk) rst_n && valid |-> {1'b0, addr[8:0]} + {5'd0, beats} <= 10'd512);
  ap_place: assert property (@(posedge clk) rst_n && valid |-> addr == from_q + {19'd0, sent_q});
  ap_total: assert property (@(posedge clk) rst_n && valid |-> last == (sent_q + {5'd0, beats} == total_q));
  ap_longest: assert property (@(posedge clk) rst_n && valid && !last |-> beats == 5'd16 || {1'b0, addr[8:0]} + {5'd0, beats} == 10'd512);

  // A cover counts only after a reset. A sound state may be one that no reset leads to, and a simulation cannot
  // begin in it, so kirimasim-unr could not replay the way to the cover.
  logic from_reset_q = 1'b0;
  always_ff @(posedge clk) if (!rst_n) from_reset_q <= 1'b1;

  cp_cut: cover property (@(posedge clk) rst_n && from_reset_q && valid && !last && beats != 5'd16);
  cp_one: cover property (@(posedge clk) rst_n && from_reset_q && valid && last && beats == 5'd1);
  cp_stop: cover property (@(posedge clk) rst_n && from_reset_q && valid && stop);
  // A transfer with each number of bursts. 33 is the most: 4096 bytes that do not begin at a multiple of 128.
  cp_1_burst: cover property (@(posedge clk) rst_n && start && !valid ##1 valid && last);
  generate
    for (genvar n = 2; n <= 33; n++) begin : bursts
      cp: cover property (@(posedge clk) rst_n && start && !valid ##1 (rst_n && valid && !last && next && !stop)[*n-1] ##1 valid && last);
    end
  endgenerate
  // A formal checker starts in reset or in any sound state. ap_sound shows that a reset gives a sound state and that
  // each cycle keeps it, so what holds here holds after any number of cycles.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_first: assume property (@(posedge clk) !started_q |-> !rst_n || sound);
  ap_sound: assert property (@(posedge clk) rst_n && started_q |-> sound);
endmodule
