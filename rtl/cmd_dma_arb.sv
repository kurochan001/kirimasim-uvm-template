// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The choice of the next submission queue: round robin or weighted round robin (section 5.3 of the
// specification). It always looks at four queues. A queue that does not exist is never eligible.

module cmd_dma_arb (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        clear,     // the next search starts with queue 0, and no turn is open
  input  logic        wrr,       // 0 is round robin, 1 is weighted round robin
  input  logic [15:0] weights,   // 4 bits for each queue, 1 to 15, queue 0 in the low bits
  input  logic [3:0]  eligible,
  input  logic        choose,    // the choice of this cycle is used
  output logic        valid,     // some queue is eligible
  output logic [1:0]  choice
);

  logic [1:0] last_q;   // the queue chosen last
  logic [3:0] left_q;   // what is left of its turn
  logic [3:0] order;    // the eligible queues in the order of the search, the first in bit 0
  logic [1:0] steps, found;
  logic [3:0] weight;
  logic go_on;

  always_comb begin
    case (last_q)
      2'd0:    order = {eligible[0], eligible[3], eligible[2], eligible[1]};
      2'd1:    order = {eligible[1], eligible[0], eligible[3], eligible[2]};
      2'd2:    order = {eligible[2], eligible[1], eligible[0], eligible[3]};
      default: order = {eligible[3], eligible[2], eligible[1], eligible[0]};
    endcase
  end

  always_comb begin
    if (order[0])      steps = 2'd1;
    else if (order[1]) steps = 2'd2;
    else if (order[2]) steps = 2'd3;
    else               steps = 2'd0;  // the queue chosen last, after a whole round
  end

  assign found  = last_q + steps;
  assign go_on  = wrr && left_q != 4'd0 && order[3];
  assign valid  = eligible != 4'd0;
  assign choice = go_on ? last_q : found;

  always_comb begin
    case (choice)
      2'd0:    weight = weights[3:0];
      2'd1:    weight = weights[7:4];
      2'd2:    weight = weights[11:8];
      default: weight = weights[15:12];
    endcase
  end

  always_ff @(posedge clk) begin
    if (!rst_n || clear) begin
      last_q <= 2'd3;
      left_q <= 4'd0;
    end else if (choose && valid) begin
      last_q <= choice;
      if (!wrr)       left_q <= 4'd0;
      else if (go_on) left_q <= left_q - 4'd1;
      else            left_q <= weight - 4'd1;
    end
  end

  // Properties -------------------------------------------------------------------------------------

  // The weights and the mode stay as they were at the last clear.
  logic [15:0] weights_q;
  logic wrr_q;
  always_ff @(posedge clk) begin
    if (!rst_n || clear) begin
      weights_q <= weights;
      wrr_q     <= wrr;
    end
  end

  // For each queue, the choices that passed it over since it became eligible.
  logic [5:0] passed0_q, passed1_q, passed2_q, passed3_q;
  always_ff @(posedge clk) begin
    if (!rst_n || clear || !eligible[0] || (choose && choice == 2'd0)) passed0_q <= 6'd0;
    else if (choose) passed0_q <= passed0_q + 6'd1;
    if (!rst_n || clear || !eligible[1] || (choose && choice == 2'd1)) passed1_q <= 6'd0;
    else if (choose) passed1_q <= passed1_q + 6'd1;
    if (!rst_n || clear || !eligible[2] || (choose && choice == 2'd2)) passed2_q <= 6'd0;
    else if (choose) passed2_q <= passed2_q + 6'd1;
    if (!rst_n || clear || !eligible[3] || (choose && choice == 2'd3)) passed3_q <= 6'd0;
    else if (choose) passed3_q <= passed3_q + 6'd1;
  end

  // The choices of one queue in a row that were made while another queue was eligible. A choice without
  // a rival may begin a new turn of the same queue, so the count starts again after it.
  logic [3:0] others;
  logic [4:0] run_q, run;
  always_comb begin
    case (choice)
      2'd0:    others = {eligible[3:1], 1'b0};
      2'd1:    others = {eligible[3:2], 1'b0, eligible[0]};
      2'd2:    others = {eligible[3], 1'b0, eligible[1:0]};
      default: others = {1'b0, eligible[2:0]};
    endcase
  end
  assign run = others == 4'd0 ? 5'd0 : choice == last_q ? run_q + 5'd1 : 5'd1;
  always_ff @(posedge clk) begin
    if (!rst_n || clear) run_q <= 5'd0;
    else if (choose && valid) run_q <= run;
  end

  // The choices of the present turn so far. A turn goes on over cycles without an eligible queue, and
  // what is left of a turn that ends early is lost.
  logic [4:0] turn_q;
  logic [3:0] last_weight_q;
  logic last_eligible, in_turn;
  assign last_eligible = order[3];
  assign in_turn       = turn_q != 5'd0 && turn_q < {1'b0, last_weight_q} && last_eligible;
  always_ff @(posedge clk) begin
    if (!rst_n || clear) begin
      turn_q        <= 5'd0;
      last_weight_q <= 4'd0;
    end else if (choose && valid) begin
      turn_q        <= in_turn ? turn_q + 5'd1 : 5'd1;
      last_weight_q <= weight;
    end
  end

  // The rule of both modes for a new turn: the first eligible queue after the one chosen last.
  logic [1:0] after1, after2, after3, distance;   // a distance of 0 is a whole round
  logic passed_over;
  assign after1      = last_q + 2'd1;
  assign after2      = last_q + 2'd2;
  assign after3      = last_q + 2'd3;
  assign distance    = choice - last_q;
  assign passed_over = (eligible[after1] && distance != 2'd1) || (eligible[after2] && (distance == 2'd3 || distance == 2'd0))
                     || (eligible[after3] && distance == 2'd0);

  // The choices of a whole turn of each queue, and the choices that may still come before each queue: the rest of
  // the present turn, and one turn of each queue in between.
  logic [5:0] share0, share1, share2, share3, share_last, rest;
  logic [5:0] ahead0, ahead1, ahead2, ahead3;
  assign share0 = wrr_q ? {2'd0, weights_q[3:0]} : 6'd1;
  assign share1 = wrr_q ? {2'd0, weights_q[7:4]} : 6'd1;
  assign share2 = wrr_q ? {2'd0, weights_q[11:8]} : 6'd1;
  assign share3 = wrr_q ? {2'd0, weights_q[15:12]} : 6'd1;
  assign rest   = {2'd0, left_q};
  always_comb begin
    case (last_q)
      2'd0: begin
        share_last = share0;
        ahead0 = share1 + share2 + share3;
        ahead1 = rest;
        ahead2 = rest + share1;
        ahead3 = rest + share1 + share2;
      end
      2'd1: begin
        share_last = share1;
        ahead0 = rest + share2 + share3;
        ahead1 = share0 + share2 + share3;
        ahead2 = rest;
        ahead3 = rest + share2;
      end
      2'd2: begin
        share_last = share2;
        ahead0 = rest + share3;
        ahead1 = rest + share3 + share0;
        ahead2 = share0 + share1 + share3;
        ahead3 = rest;
      end
      default: begin
        share_last = share3;
        ahead0 = rest;
        ahead1 = rest + share0;
        ahead2 = rest + share0 + share1;
        ahead3 = share0 + share1 + share2;
      end
    endcase
  end

  // Nobody has waited too long yet, or will before its turn, and the counts of the present turn fit each other.
  logic sound, sound0, sound1, sound2, sound3, sound_turn;
  assign sound0     = {1'b0, passed0_q} + {1'b0, ahead0} <= {1'b0, share1 + share2 + share3};
  assign sound1     = {1'b0, passed1_q} + {1'b0, ahead1} <= {1'b0, share0 + share2 + share3};
  assign sound2     = {1'b0, passed2_q} + {1'b0, ahead2} <= {1'b0, share0 + share1 + share3};
  assign sound3     = {1'b0, passed3_q} + {1'b0, ahead3} <= {1'b0, share0 + share1 + share2};
  assign sound_turn = turn_q == 5'd0 ? left_q == 4'd0 && run_q == 5'd0 :
                      !wrr_q         ? left_q == 4'd0 :
                      {1'b0, turn_q} + rest == share_last && {2'd0, last_weight_q} == share_last && run_q <= turn_q;
  assign sound      = sound0 && sound1 && sound2 && sound3 && sound_turn;

  // outside the property: kirimasim takes no variable bit select there (G4 in docs/notes/tool-gaps.md)
  logic chosen_eligible;
  assign chosen_eligible = eligible[choice];

  // The same for the limits: with branch coverage, kirimasim takes no ?: in a property (G14)
  logic [5:0] wait_limit;
  logic [4:0] run_limit;
  assign wait_limit = wrr ? 6'd45 : 6'd3;
  assign run_limit = wrr ? {1'b0, weight} : 5'd1;

  am_choose: assume property (@(posedge clk) rst_n && choose |-> valid);
  am_setting: assume property (@(posedge clk) rst_n && choose |-> weights == weights_q && wrr == wrr_q);
  am_weight0: assume property (@(posedge clk) rst_n && choose |-> weights[3:0] != 4'd0);
  am_weight1: assume property (@(posedge clk) rst_n && choose |-> weights[7:4] != 4'd0);
  am_weight2: assume property (@(posedge clk) rst_n && choose |-> weights[11:8] != 4'd0);
  am_weight3: assume property (@(posedge clk) rst_n && choose |-> weights[15:12] != 4'd0);

  ap_eligible: assert property (@(posedge clk) rst_n && valid |-> chosen_eligible);
  ap_next: assert property (@(posedge clk) rst_n && choose && !(wrr && in_turn) |-> !passed_over);
  // Nobody waits for more than one choice of each other queue, or for one turn of each.
  ap_wait0: assert property (@(posedge clk) rst_n && choose |-> passed0_q <= wait_limit);
  ap_wait1: assert property (@(posedge clk) rst_n && choose |-> passed1_q <= wait_limit);
  ap_wait2: assert property (@(posedge clk) rst_n && choose |-> passed2_q <= wait_limit);
  ap_wait3: assert property (@(posedge clk) rst_n && choose |-> passed3_q <= wait_limit);
  ap_turn: assert property (@(posedge clk) rst_n && choose |-> run <= run_limit);
  ap_turn_kept: assert property (@(posedge clk) rst_n && choose && wrr && in_turn |-> choice == last_q);
  ap_first: assert property (@(posedge clk) clear |=> !rst_n || !eligible[0] || choice == 2'd0);

  // A cover counts only after a reset. A sound state may be one that no reset leads to, and a simulation cannot
  // begin in it, so kirimasim-unr could not replay the way to the cover.
  logic from_reset_q = 1'b0;
  always_ff @(posedge clk) if (!rst_n) from_reset_q <= 1'b1;

  cp_go_on: cover property (@(posedge clk) rst_n && from_reset_q && choose && go_on);
  cp_turn_over_idle: cover property (@(posedge clk) rst_n && from_reset_q && !valid && wrr && left_q != 4'd0);
  cp_turn_lost: cover property (@(posedge clk) rst_n && from_reset_q && choose && wrr && left_q != 4'd0 && !order[3]);
  cp_turn_ended: cover property (@(posedge clk) rst_n && from_reset_q && choose && wrr && turn_q != 5'd0 && left_q == 4'd0 && order[3] && choice != last_q);
  cp_all: cover property (@(posedge clk) rst_n && from_reset_q && choose && eligible == 4'hf);
  cp_round_robin: cover property (@(posedge clk) rst_n && from_reset_q && choose && !wrr);
  cp_after0: cover property (@(posedge clk) rst_n && from_reset_q && choose && last_q == 2'd0);
  cp_after1: cover property (@(posedge clk) rst_n && from_reset_q && choose && last_q == 2'd1);
  cp_after2: cover property (@(posedge clk) rst_n && from_reset_q && choose && last_q == 2'd2);
  cp_after3: cover property (@(posedge clk) rst_n && from_reset_q && choose && last_q == 2'd3);
  // A formal checker starts in reset or in any sound state. The ap_sound properties show that a reset gives a sound
  // state and that each cycle keeps it, so what holds here holds after any number of cycles.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_first: assume property (@(posedge clk) !started_q |-> !rst_n || sound);
  ap_sound0: assert property (@(posedge clk) rst_n && started_q |-> sound0);
  ap_sound1: assert property (@(posedge clk) rst_n && started_q |-> sound1);
  ap_sound2: assert property (@(posedge clk) rst_n && started_q |-> sound2);
  ap_sound3: assert property (@(posedge clk) rst_n && started_q |-> sound3);
  ap_sound_turn: assert property (@(posedge clk) rst_n && started_q |-> sound_turn);
endmodule
