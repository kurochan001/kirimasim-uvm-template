// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// AHB-Lite, single transfers. At a subordinate port hready is the combined bus
// value. The local hresp and hreadyout belong to the saved data phase.
interface ahb_if (input logic clk, input logic rst_n);
  logic        hsel;
  logic [31:0] haddr;
  logic [1:0]  htrans;
  logic        hwrite;
  logic [2:0]  hsize;
  logic [2:0]  hburst;
  logic [3:0]  hprot;
  logic        hmastlock;
  logic [31:0] hwdata;
  logic        hready;
  logic        hreadyout;
  logic        hresp;
  logic [31:0] hrdata;

  bit manager_bound = 0;
  bit responder_bound = 0;
  bit checks_on = 1;
  bit bus_view = 0;   // only a combined port sees the ERROR that permits a cancellation
  longint unsigned cycle = 0;

  default clocking cb @(posedge clk);
    default input #1step;
    input rst_n, hsel, haddr, htrans, hwrite, hsize, hburst, hprot, hmastlock;
    input hwdata, hready, hreadyout, hresp, hrdata, cycle;
  endclocking

  function automatic bit [3:0] lanes(logic [1:0] offset, logic [2:0] size);
    if ($isunknown({offset, size})) return 0;
    case (size)
      0: return 4'b0001 << offset;
      1: return offset[0] ? 0 : (4'b0011 << offset);
      2: return offset == 0 ? 4'hf : 0;
      default: return 0;
    endcase
  endfunction

  // Keep only what assertions need. A later address must not change these bits
  // until the current data phase finishes, including a change of HSEL.
  bit active, writing, error_first, live, reset_seen;
  bit [3:0] selected;
  wire [31:0] mask = {{8{selected[3]}}, {8{selected[2]}}, {8{selected[1]}}, {8{selected[0]}}};
  always @(posedge clk) begin
    cycle <= cycle + 1;
    live <= rst_n === 1'b1;
    reset_seen <= rst_n === 1'b0;
    if (rst_n !== 1'b1) begin
      active <= 0;
      error_first <= 0;
    end else begin
      error_first <= active && hreadyout === 1'b0 && hresp === 1'b1;
      if (hready === 1'b1) begin
        active <= hsel === 1'b1 && htrans === 2'b10;
        writing <= hwrite === 1'b1;
        selected <= lanes(haddr[1:0], hsize);
      end
    end
  end

  default disable iff (!checks_on || !live);

  ap_reset: assert property (disable iff (!checks_on)
    reset_seen && rst_n === 1'b0 |-> htrans === 2'b00 && hreadyout === 1'b1)
    else $error("ap_reset: expected IDLE and ready during reset");
  ap_reset_known: assert property (disable iff (!checks_on) !$isunknown(rst_n))
    else $error("ap_reset_known: reset is unknown");
  ap_bus_known: assert property (!$isunknown({hsel, haddr, htrans, hmastlock, hready, hreadyout, hresp}))
    else $error("ap_bus_known: an address or response signal is unknown");
  ap_control_known: assert property (htrans != 0 |-> !$isunknown({hwrite, hsize, hburst, hprot}))
    else $error("ap_control_known: transfer control is unknown");
  ap_profile: assert property (hsel && htrans != 0 |-> htrans == 2'b10 && hburst == 0 && !hmastlock)
    else $error("ap_profile: only unlocked NONSEQ SINGLE transfers are supported");
  ap_size: assert property (hsel && htrans == 2'b10 && !$isunknown({haddr,hsize}) |-> lanes(haddr[1:0], hsize) != 0)
    else $error("ap_size: misaligned address or unsupported transfer size");
  ap_addr_hold: assert property (bus_view && htrans == 2'b10 && !hready && !hresp
    |=> $stable({htrans, haddr, hwrite, hsize, hburst, hprot, hmastlock}))
    else $error("ap_addr_hold: NONSEQ address or control changed during an ordinary wait");
  ap_route: assert property (active && !$isunknown({hready,hreadyout}) |-> hready == hreadyout)
    else $error("ap_route: bus ready differs from the current data owner");
  ap_idle: assert property (bus_view && !active |-> hready && !hresp)
    else $error("ap_idle: expected ready and OKAY with no active transfer");
  ap_error_start: assert property (active && hresp && !error_first |-> !hreadyout)
    else $error("ap_error_start: first ERROR cycle must extend the transfer");
  ap_error_end: assert property (error_first |-> hresp && hreadyout)
    else $error("ap_error_end: second ERROR cycle must complete the transfer");
  ap_write_known: assert property (active && writing |-> !$isunknown(hwdata & mask))
    else $error("ap_write_known: unknown active write byte");
  ap_write_hold: assert property (active && writing && !hready |=> $stable(hwdata & mask))
    else $error("ap_write_hold: active write byte changed during a wait");
  ap_read_known: assert property (active && !writing && hready && !hresp |-> !$isunknown(hrdata & mask))
    else $error("ap_read_known: unknown active read byte on success");

endinterface
