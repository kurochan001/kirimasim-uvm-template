// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// STAT-04: puts values into the three counters of the statistics, because no test can count up to their upper bits.
// cmd_dma_bind.sv attaches this module. A sequence sets cpl, bytes and cycles and changes go, half a cycle away from
// the clock edge and while the engine is idle. The counts of cmd_dma_state_checker follow. The properties of
// cmd_dma_stat say how a counter goes from one edge to the next, so the step that breaks them on purpose is left out.
module cmd_dma_stat_setter;
  logic [31:0] cpl, bytes, cycles;
  bit          go;

  always @(go) begin
    $assertkill(0, u_stat);
    force u_stat.cpl_q = cpl; force u_stat.bytes_q = bytes; force u_stat.cycles_q = cycles;
    force u_state_checker.m_cpl = cpl; force u_state_checker.m_bytes = bytes;
    release u_stat.cpl_q; release u_stat.bytes_q; release u_stat.cycles_q;
    release u_state_checker.m_cpl; release u_state_checker.m_bytes;
    $asserton(0, u_stat);
  end
endmodule
