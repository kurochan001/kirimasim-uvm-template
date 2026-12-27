// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Check rising and falling levels, then assert reset with a full pipeline.
module tb #(parameter bit STANDALONE = 1) (output bit done);
  logic clk = 1'b0, rst_n = 1'b0, async_i = 1'b0;
  int cycle, checks[12];
  always #5 clk = ~clk;

  for (genvar i = 0; i < 12; i++) begin : g_sync
    logic sync_o;
    dv_sync_bit #(.SYNC_ID(i == 0 ? "request" : "")) u_sync (.clk, .rst_n, .async_i, .sync_o);

    int unsigned depth;
    logic expected;
    always @(negedge clk) if (!done) begin
      if (checks[i] == 0) begin
        depth = u_sync.stages;
        if (depth < 1 || depth > 3 || (!$test$plusargs("DV_SYNC_RANDOM") && depth != 2))
          $fatal(1, "unexpected depth %0d in %m", depth);
      end
      if (u_sync.stages != depth) $error("depth changed in %m at cycle %0d", cycle);
      // After the reset edge, the first high, low and high samples are at cycles 1, 5 and 9.
      expected = (cycle >= depth && cycle < 4 + depth) || cycle >= 8 + depth;
      if (sync_o !== expected)
        $error("%m at cycle %0d with depth %0d gave %b, expected %b", cycle, depth, sync_o, expected);
      checks[i]++;
    end
  end

  initial begin
    int total;
    repeat (2) begin
      for (cycle = 0; cycle <= 12; cycle++) begin
        #2;
        rst_n = cycle != 0;
        async_i = cycle < 5 || cycle >= 9;
        @(negedge clk);
        #1;
      end
    end
    foreach (checks[i]) begin
      if (checks[i] != 13 * 2) $error("incomplete checks for synchronizer %0d: %0d", i, checks[i]);
      total += checks[i];
    end
    $display("CHECKS %0d", total);
    if (STANDALONE) $finish;
    else done = 1;
  end
endmodule
