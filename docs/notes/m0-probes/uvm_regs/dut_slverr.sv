// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Planted bug: the second write to thr answers PSLVERR once, although the value is stored.
module regs (
  input  logic        pclk, presetn, psel, penable, pwrite,
  input  logic [7:0]  paddr,
  input  logic [31:0] pwdata,
  output logic [31:0] prdata,
  output logic        pready, pslverr
);
  logic [31:0] ctrl;
  logic [15:0] thr;
  logic [1:0]  writes;  // writes to thr, saturating
  wire access = psel && penable;
  wire hit_thr = access && paddr == 8'h04;
  assign pready  = 1'b1;
  assign pslverr = (access && !(paddr inside {8'h00, 8'h04})) || (hit_thr && pwrite && writes == 2'd1);
  always_ff @(posedge pclk)
    if (!presetn) begin
      ctrl <= 32'h0000_0001;
      thr  <= 16'h0010;
      writes <= '0;
    end else begin
      if (access && pwrite && paddr == 8'h00) ctrl <= pwdata;
      if (hit_thr && pwrite) begin
        thr <= pwdata[15:0];
        if (writes != 2'd3) writes <= writes + 2'd1;
      end
    end
  always_comb
    case (paddr)
      8'h00:   prdata = ctrl;
      8'h04:   prdata = {16'h0, thr};
      default: prdata = '0;
    endcase
endmodule
