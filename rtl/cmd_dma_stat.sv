// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The three counters of the statistics (section 5.9 of the specification).

module cmd_dma_stat (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        clear,        // STAT_CLEAR is written. What happens in this cycle is not counted
  input  logic        cpl,          // a command is completed
  input  logic        with_bytes,   // it has the status OK and is not a NOP
  input  logic [12:0] len,
  input  logic        busy,
  output logic [31:0] cpl_count,
  output logic [31:0] bytes_count,
  output logic [31:0] cycles_count
);

  logic [31:0] cpl_q, bytes_q, cycles_q;

  assign cpl_count    = cpl_q;
  assign bytes_count  = bytes_q;
  assign cycles_count = cycles_q;

  always_ff @(posedge clk) begin
    if (!rst_n || clear) begin
      cpl_q    <= 32'd0;
      bytes_q  <= 32'd0;
      cycles_q <= 32'd0;
    end else begin
      if (cpl) cpl_q <= cpl_q + 32'd1;
      if (cpl && with_bytes) bytes_q <= bytes_q + {19'd0, len};
      if (busy) cycles_q <= cycles_q + 32'd1;
    end
  end

  // Properties -------------------------------------------------------------------------------------

  // What each counter has to be in the next cycle. The sums have 33 bits, so that bit 32 shows a wrap.
  logic [32:0] cpl_sum, bytes_sum, cycles_sum;
  assign cpl_sum    = {1'b0, cpl_q} + {32'd0, cpl};
  assign bytes_sum  = {1'b0, bytes_q} + (cpl && with_bytes ? {20'd0, len} : 33'd0);
  assign cycles_sum = {1'b0, cycles_q} + {32'd0, busy};

  // These hold from any state, and each looks at two samples alone. So this block has no am_reset: a
  // checker tries every value of the counters, and not only those near 0.
  ap_zero: assert property (@(posedge clk) !rst_n || clear |=> cpl_q == 32'd0 && bytes_q == 32'd0 && cycles_q == 32'd0);
  ap_cpl: assert property (@(posedge clk) rst_n && !clear |=> cpl_q == $past(cpl_sum[31:0]));
  ap_bytes: assert property (@(posedge clk) rst_n && !clear |=> bytes_q == $past(bytes_sum[31:0]));
  ap_cycles: assert property (@(posedge clk) rst_n && !clear |=> cycles_q == $past(cycles_sum[31:0]));

  cp_cpl_wraps: cover property (@(posedge clk) rst_n && !clear && cpl_q == 32'hffff_ffff && cpl_sum[32] ##1 cpl_q == 32'd0);
  cp_bytes_wraps: cover property (@(posedge clk) rst_n && !clear && len == 13'd4096 && bytes_sum[32] ##1 bytes_q != 32'd0);
  cp_cycles_wraps: cover property (@(posedge clk) rst_n && !clear && cycles_q == 32'hffff_ffff && cycles_sum[32] ##1 cycles_q == 32'd0);
endmodule
