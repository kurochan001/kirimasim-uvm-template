// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Simulation model for one asynchronous level sampled by the destination clock.
// Hold the chosen delay through every reset. This does not model metastability.
module dv_sync_bit #(
  parameter string SYNC_ID = ""  // Optional unique stable name in place of the hierarchical path
) (
  input  logic clk,
  input  logic rst_n,
  input  logic async_i,
  output logic sync_o
);
  int unsigned stages;
  logic [2:0] samples;

  // Hash the instance key (FNV-1a), then mix in every seed bit before taking
  // the remainder. No call to the simulator's or the test's random stream.
  function automatic int unsigned choose(string key, longint unsigned seed);
    int unsigned h;
    h = 32'h811c9dc5;
    for (int i = 0; i < key.len(); i++)
      h = (h ^ {24'b0, key.getc(i)}) * 32'h01000193;
    h ^= seed[63:32];
    h = (h ^ (h >> 16)) * 32'h85ebca6b;
    h ^= seed[31:0];
    h = (h ^ (h >> 13)) * 32'hc2b2ae35;
    h ^= h >> 16;
    return 1 + h % 3;
  endfunction

  initial begin
    string key, decimal_seed;
    longint unsigned seed;
    stages = 2;
    if ($test$plusargs("DV_SYNC_RANDOM")) begin
      if (!$value$plusargs("DV_SYNC_SEED=%s", decimal_seed))
        $fatal(1, "DV_SYNC_RANDOM requires +DV_SYNC_SEED=<seed>");
      if (!$value$plusargs("DV_SYNC_SEED=%d", seed) || $sformatf("%0d", seed) != decimal_seed)
        $fatal(1, "DV_SYNC_SEED must be an unsigned 64-bit decimal without leading zeros");
      key = SYNC_ID == "" ? $sformatf("%m") : SYNC_ID;
      stages = choose(key, seed);
      $display("DV_SYNC id=%s seed=%0d stages=%0d", key, seed, stages);
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n) samples <= '0;
    else samples <= {samples[1:0], async_i};
  end

  assign sync_o = samples[stages - 1];
endmodule
