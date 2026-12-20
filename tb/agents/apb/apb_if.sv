// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// APB4 between one requester and one completer, with the rules of the protocol.
// A narrower design connects the low bits. Tie unused high bits of prdata to 0: unknown ones break ap_prdata_known.
interface apb_if (input logic clk, input logic rst_n);

  logic [31:0] paddr;
  logic        psel;
  logic        penable;
  logic        pwrite;
  logic [31:0] pwdata;
  logic [3:0]  pstrb;
  logic [2:0]  pprot;
  logic        pready;
  logic [31:0] prdata;
  logic        pslverr;

  bit          checks_on = 1'b1;   // 0 turns every assertion off

  // One count of clock edges, so that the driver and the monitor name the same cycle alike.
  int unsigned cycle = 0;
  always @(posedge clk) cycle <= cycle + 1;

  // The only clocking block. It has no outputs: the driver assigns the signals after @(cb).
  default clocking cb @(posedge clk);
    default input #1step;
    input rst_n, paddr, psel, penable, pwrite, pwdata, pstrb, pprot, pready, prdata, pslverr, cycle;
  endclocking

  // The edge that sees the reset already counts as reset, and an unknown rst_n counts as reset too.
  // rst_n alone would not do: in a reset of one cycle it is high again when the assertions are evaluated.
  logic live = 1'b0;
  always @(posedge clk) live <= (rst_n === 1'b1);

  default disable iff (!checks_on || !live);

  // Only the byte lanes that are written need a known value. The loop stands here because an assertion
  // cannot select a lane with a variable.
  logic wdata_unknown;
  always_comb begin
    wdata_unknown = 1'b0;
    for (int i = 0; i < 4; i++)
      if (pstrb[i] === 1'b1 && $isunknown(pwdata[8*i+:8])) wdata_unknown = 1'b1;
  end

  // Known values

  ap_psel_known: assert property (!$isunknown(psel))
    else $error("ap_psel_known: psel is X or Z");

  ap_control_known: assert property (psel |-> !$isunknown({penable, pwrite, paddr, pstrb, pprot}))
    else $error("ap_control_known: a control signal is X or Z in a transfer");

  ap_pwdata_known: assert property (psel && pwrite |-> !wdata_unknown)
    else $error("ap_pwdata_known: a byte lane that is written is X or Z");

  ap_pready_known: assert property (psel && penable |-> !$isunknown(pready))
    else $error("ap_pready_known: pready is X or Z in the access phase");

  ap_pslverr_known: assert property (psel && penable && pready |-> !$isunknown(pslverr))
    else $error("ap_pslverr_known: pslverr is X or Z at the completion");

  // The data of a read that ends with an error has no meaning, so it may be unknown.
  ap_prdata_known: assert property (psel && penable && pready && !pwrite && !pslverr |-> !$isunknown(prdata))
    else $error("ap_prdata_known: prdata is X or Z at the completion of a read");

  // Phases. An unknown penable is left to ap_control_known, so these compare with 1.

  ap_setup_first: assert property ($rose(psel) |-> penable !== 1'b1)
    else $error("ap_setup_first: a transfer starts without a setup phase");

  ap_setup_one_cycle: assert property (psel && !penable |=> psel && penable)
    else $error("ap_setup_one_cycle: no access phase follows the setup phase");

  ap_access_hold: assert property (psel && penable && !pready |=> psel && penable)
    else $error("ap_access_hold: the access phase ends before pready");

  ap_access_ends: assert property (psel && penable && pready |=> penable !== 1'b1)
    else $error("ap_access_ends: penable stays high after the completion");

  // No rule about penable without psel: on a bus with more completers it belongs to another one.

  // Stable signals, from the setup phase to the completion

  ap_control_stable: assert property (psel && !(penable && pready) |=> $stable({pwrite, paddr, pstrb, pprot}))
    else $error("ap_control_stable: pwrite, paddr, pstrb or pprot changes in a transfer");

  ap_pwdata_stable: assert property (psel && pwrite && !(penable && pready) |=> $stable(pwdata))
    else $error("ap_pwdata_stable: pwdata changes in a write");

  // Values

  ap_read_strobes: assert property (psel && !pwrite |-> pstrb === 4'b0000 || $isunknown(pstrb))
    else $error("ap_read_strobes: pstrb is not 0 in a read");

  // APB does not say this in so many words: a requester of this template is idle in a reset.
  // The rule looks at the reset itself, so only checks_on turns it off.
  ap_reset_idle: assert property (disable iff (!checks_on) rst_n === 1'b0 |=> psel === 1'b0 && penable === 1'b0)
    else $error("ap_reset_idle: psel or penable is not 0 after a clock edge in reset");

endinterface
