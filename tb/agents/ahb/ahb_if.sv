// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Choose one pin width for the whole build. Addresses are byte addresses.
package ahb_profile_pkg;
`ifdef KIRIMA_AHB64
  localparam int AHB_DW = 64;
`else
  localparam int AHB_DW = 32;
`endif
  localparam int AHB_BYTES = AHB_DW / 8;
  localparam int AHB_MAX_SIZE = $clog2(AHB_BYTES);
  typedef logic [AHB_DW-1:0] ahb_data_t;
  typedef bit [AHB_BYTES-1:0] ahb_lanes_t;

  function automatic ahb_lanes_t ahb_lanes(logic [31:0] address, logic [2:0] size);
    if ($isunknown({address, size}) || size > AHB_MAX_SIZE) return 0;
    if ((address & ((1 << size) - 1)) != 0) return 0;
    return ((1 << (1 << size)) - 1) << (address % AHB_BYTES);
  endfunction

  function automatic ahb_data_t ahb_mask(ahb_lanes_t enables);
    for (int i = 0; i < AHB_BYTES; i++) ahb_mask[8*i +: 8] = {8{enables[i]}};
  endfunction

  // A zero length denotes INCR. All other lengths include the first beat.
  function automatic int unsigned ahb_length(bit [2:0] burst);
    case (burst)
      0: return 1;
      1: return 0;
      2, 3: return 4;
      4, 5: return 8;
      default: return 16;
    endcase
  endfunction

  function automatic bit [31:0] ahb_next(bit [31:0] addr, bit [2:0] size, bit [2:0] burst);
    automatic bit [31:0] next_addr = addr + (1 << size);
    automatic bit [31:0] mask = (ahb_length(burst) << size) - 1;
    if (burst == 0 || burst[0]) return next_addr;
    return (addr & ~mask) | (next_addr & mask);
  endfunction

  function automatic bit ahb_crosses(bit [31:0] addr, bit [2:0] size, bit [2:0] burst);
    return burst[0] && burst != 1 && (addr[9:0] + (ahb_length(burst) << size) > 1024);
  endfunction

  typedef struct packed {
    bit open;
    bit [4:0] left;
    bit [31:0] next_addr;
    bit [21:0] page;
    bit [2:0] size, burst;
    bit write;
    bit [3:0] prot;
  } ahb_chain_t;

  function automatic bit ahb_matches(ahb_chain_t state, logic [31:0] addr, logic [2:0] size,
                                     logic [2:0] burst, logic wr, logic [3:0] prot);
    return state.open && {addr, size, burst, wr, prot} ===
                         {state.next_addr, state.size, state.burst, state.write, state.prot};
  endfunction

  // Call only on a ready edge. Neither BUSY nor an ordinary wait consumes a beat.
  function automatic ahb_chain_t ahb_step(ahb_chain_t state, bit [1:0] trans, bit [31:0] addr,
                                         bit [2:0] size, bit [2:0] burst, bit wr, bit [3:0] prot);
    if (trans == 0 || burst == 0) return '0;
    if (trans == 1) return state;
    if (trans == 2) begin
      state.open = 1;
      state.left = burst == 1 ? 0 : ahb_length(burst) - 1;
      state.page = addr[31:10];
      state.size = size;
      state.burst = burst;
      state.write = wr;
      state.prot = prot;
    end else if (state.left != 0) begin
      state.left--;
      if (state.left == 0) state.open = 0;
    end
    state.next_addr = ahb_next(addr, size, burst);
    return state;
  endfunction
endpackage

// AHB-Lite, single transfers or bursts. At a subordinate port hready is the combined bus
// value. The local hresp and hreadyout belong to the saved data phase.
interface ahb_if (input logic clk, input logic rst_n);
  import ahb_profile_pkg::*;
  logic        hsel;
  logic [31:0] haddr;
  logic [1:0]  htrans;
  logic        hwrite;
  logic [2:0]  hsize;
  logic [2:0]  hburst;
  logic [3:0]  hprot;
  logic        hmastlock;
  ahb_data_t   hwdata;
  logic        hready;
  logic        hreadyout;
  logic        hresp;
  ahb_data_t   hrdata;

  bit bursts = 0;
  bit manager_bound = 0;
  bit responder_bound = 0;
  bit checks_on = 1;
  bit bus_view = 0;   // only a combined port sees the ERROR that permits a cancellation
  longint unsigned cycle = 0;

  bit active, writing, error_first, live, reset_seen;
  ahb_chain_t chain;
  wire enabled_beat = htrans === 2'b10 || (bursts && htrans === 2'b11);
  wire continuation = htrans == 1 || htrans == 3;
  wire expected_control = ahb_matches(chain, haddr, hsize, hburst, hwrite, hprot);
  wire crosses = (htrans == 2 && ahb_crosses(haddr, hsize, hburst)) ||
                 (continuation && expected_control && chain.page != haddr[31:10]);
  wire cut_short = bus_view && chain.open && chain.left != 0 && !continuation &&
                   !(htrans == 0 && error_first && hresp && hreadyout);
  wire bad_burst = bursts && ((continuation && !expected_control) || crosses || cut_short);

  default clocking cb @(posedge clk);
    default input #1step;
    input rst_n, hsel, haddr, htrans, hwrite, hsize, hburst, hprot, hmastlock;
    input hwdata, hready, hreadyout, hresp, hrdata, cycle, enabled_beat, bad_burst;
  endclocking

  function automatic ahb_lanes_t lanes(logic [31:0] address, logic [2:0] size);
    return ahb_lanes(address, size);
  endfunction

  // Keep only what assertions need. A later address must not change these bits
  // until the current data phase finishes, including a change of HSEL.
  ahb_lanes_t selected;
  wire [AHB_DW-1:0] mask = ahb_mask(selected);
  always @(posedge clk) begin
    cycle <= cycle + 1;
    live <= rst_n === 1'b1;
    reset_seen <= rst_n === 1'b0;
    if (rst_n !== 1'b1) begin
      chain <= '0;
      active <= 0;
      error_first <= 0;
    end else begin
      error_first <= active && hreadyout === 1'b0 && hresp === 1'b1;
      if (hready === 1'b1) begin
        active <= hsel === 1'b1 && enabled_beat;
        if (bursts && hsel === 1'b1) chain <= ahb_step(chain, htrans, haddr, hsize, hburst, hwrite, hprot);
        else chain <= '0;
        writing <= hwrite === 1'b1;
        selected <= lanes(haddr, hsize);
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
  ap_profile: assert property (hsel && htrans != 0 |-> !hmastlock && (bursts || (htrans == 2'b10 && hburst == 0)))
    else $error("ap_profile: locked transfer or burst outside the configured profile");
  ap_burst_next: assert property (bursts && hready && hsel && continuation |-> expected_control)
    else $error("ap_burst_next: missing burst or unexpected next address or control");
  ap_burst_end: assert property (bursts && hready |-> !cut_short)
    else $error("ap_burst_end: fixed-length burst stopped before the last beat");
  ap_boundary: assert property (bursts && hready && hsel |-> !crosses)
    else $error("ap_boundary: incrementing burst crosses a 1 KiB boundary");
  ap_busy_hold: assert property (bursts && bus_view && htrans == 1 && hburst > 1 && !hready && !hresp
    |=> (htrans == 1 || htrans == 3) && $stable({haddr, hwrite, hsize, hburst, hprot, hmastlock}))
    else $error("ap_busy_hold: address or control changed during a fixed burst BUSY");
  ap_size: assert property (hsel && enabled_beat && !$isunknown({haddr,hsize}) |-> lanes(haddr, hsize) != 0)
    else $error("ap_size: misaligned address or unsupported transfer size");
  ap_addr_hold: assert property (bus_view && enabled_beat && !hready && !hresp
    |=> $stable({htrans, haddr, hwrite, hsize, hburst, hprot, hmastlock}))
    else $error("ap_addr_hold: transfer address or control changed during an ordinary wait");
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
