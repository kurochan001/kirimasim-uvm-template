// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The coalescing of completions by count and by time (section 5.8 of the specification).

module cmd_dma_irq (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        clear,        // the pending completions are dropped
  input  logic        cpl,          // a command is completed
  input  logic [7:0]  count,        // the completions that set the bit, 1 to 255
  input  logic [15:0] timeout,      // in cycles, 0 for no timeout
  output logic        set,          // the bit INT_STATUS.CPL is to be set
  output logic [7:0]  pending
);

  logic [7:0] pending_q;
  logic [15:0] timer_q;   // the cycles that are left
  logic by_time, by_count;

  assign by_time  = pending_q != 8'd0 && timeout != 16'd0 && timer_q <= 16'd1;
  assign by_count = cpl && {1'b0, pending_q} + 9'd1 >= {1'b0, count};
  assign set      = by_time | by_count;
  assign pending  = pending_q;

  always_ff @(posedge clk) begin
    if (!rst_n || clear) pending_q <= 8'd0;
    else if (by_time)    pending_q <= cpl ? 8'd1 : 8'd0;  // a completion of this cycle is the next one to wait
    else if (by_count)   pending_q <= 8'd0;
    else if (cpl)        pending_q <= pending_q + 8'd1;
  end

  always_ff @(posedge clk) begin
    if (!rst_n)                                     timer_q <= 16'd0;
    else if (cpl && (pending_q == 8'd0 || by_time)) timer_q <= timeout;
    else if (timer_q != 16'd0)                      timer_q <= timer_q - 16'd1;
  end

  // Properties -------------------------------------------------------------------------------------

  // The cycles since the completion that started the wait, and the settings of that moment.
  logic [16:0] age_q;
  logic [15:0] timeout_q;
  logic [7:0] count_q;
  always_ff @(posedge clk) begin
    if (!rst_n) age_q <= 17'd0;
    else if (cpl && (pending_q == 8'd0 || by_time)) age_q <= 17'd1;
    else age_q <= age_q + 17'd1;
    timeout_q <= timeout;
    count_q   <= count;
  end
  logic settled_q;   // the settings did not change while completions were pending
  always_ff @(posedge clk) begin
    if (!rst_n || clear || pending_q == 8'd0) settled_q <= 1'b1;
    else settled_q <= settled_q && timeout == timeout_q && count == count_q;
  end

  // While completions wait, the time that has passed and the time that is left add up to the timeout.
  logic sound;
  assign sound = !settled_q || pending_q == 8'd0
              || (pending_q < count_q && (timeout_q == 16'd0 || (timer_q != 16'd0 && {1'b0, age_q} + {2'd0, timer_q} == {2'd0, timeout_q} + 18'd1)));

  am_count: assume property (@(posedge clk) rst_n && cpl |-> count != 8'd0);

  ap_below: assert property (@(posedge clk) rst_n && settled_q && timeout == timeout_q && count == count_q && pending_q != 8'd0
                             |-> pending_q < count);
  // The block takes exactly the timeout. The specification leaves it up to 2 cycles more, so these two
  // are stricter than the specification.
  ap_in_time: assert property (@(posedge clk) rst_n && settled_q && timeout == timeout_q && pending_q != 8'd0 && timeout != 16'd0
                               |-> age_q <= {1'b0, timeout});
  ap_not_early: assert property (@(posedge clk) rst_n && settled_q && timeout == timeout_q && set && !by_count
                                 |-> age_q == {1'b0, timeout});
  ap_at_time: assert property (@(posedge clk) rst_n && settled_q && timeout == timeout_q && pending_q != 8'd0 && timeout != 16'd0
                               && age_q == {1'b0, timeout} |-> set);   // a clear in the same cycle does not hide it
  ap_cleared: assert property (@(posedge clk) !rst_n || clear |=> pending_q == 8'd0);
  ap_no_timeout: assert property (@(posedge clk) rst_n && timeout == 16'd0 && set |-> cpl);
  ap_kept: assert property (@(posedge clk) rst_n && !clear && cpl && by_time |=> !rst_n || pending_q == 8'd1);

  // A cover counts only after a reset. A sound state may be one that no reset leads to, and a simulation cannot
  // begin in it, so kirimasim-unr could not replay the way to the cover.
  logic from_reset_q = 1'b0;
  always_ff @(posedge clk) if (!rst_n) from_reset_q <= 1'b1;

  cp_by_count: cover property (@(posedge clk) rst_n && from_reset_q && by_count && !by_time);
  cp_by_time: cover property (@(posedge clk) rst_n && from_reset_q && by_time && !cpl);
  cp_both: cover property (@(posedge clk) rst_n && from_reset_q && by_time && cpl);
  cp_count_before_time: cover property (@(posedge clk) rst_n && from_reset_q && by_count && !by_time && pending_q != 8'd0 && timeout != 16'd0 && timer_q == 16'd2);
  cp_time_at_clear: cover property (@(posedge clk) rst_n && from_reset_q && by_time && clear);
  // A formal checker starts in reset or in any sound state. ap_sound shows that a reset gives a sound state and that
  // each cycle keeps it, so what holds here holds after any number of cycles.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_first: assume property (@(posedge clk) !started_q |-> !rst_n || sound);
  ap_sound: assert property (@(posedge clk) rst_n && started_q |-> sound);
endmodule
