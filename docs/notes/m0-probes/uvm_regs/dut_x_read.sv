// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Planted bug: the third read of thr returns X in its upper byte, once.
module regs (
  input  logic        pclk, presetn, psel, penable, pwrite,
  input  logic [7:0]  paddr,
  input  logic [31:0] pwdata,
  output logic [31:0] prdata,
  output logic        pready, pslverr
);
  logic [31:0] ctrl;
  logic [15:0] thr;
  logic [1:0]  reads;  // reads of thr, saturating
  wire access = psel && penable;
  wire hit_thr = access && paddr == 8'h04;
  assign pready  = 1'b1;
  assign pslverr = access && !(paddr inside {8'h00, 8'h04});
  always_ff @(posedge pclk)
    if (!presetn) begin
      ctrl <= 32'h0000_0001;
      thr  <= 16'h0010;
      reads <= '0;
    end else begin
      if (access && pwrite && paddr == 8'h00) ctrl <= pwdata;
      if (hit_thr && pwrite) thr <= pwdata[15:0];
      if (hit_thr && !pwrite && reads != 2'd3) reads <= reads + 2'd1;
    end
  always_comb
    case (paddr)
      8'h00:   prdata = ctrl;
      8'h04:   prdata = (reads == 2'd2) ? {16'h0, 8'hxx, thr[7:0]} : {16'h0, thr};
      default: prdata = '0;
    endcase
endmodule
