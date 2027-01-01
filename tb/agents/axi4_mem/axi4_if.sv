// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// An AXI4 bus with the rules of the protocol as assertions. The rules hold for any manager and any
// subordinate. The limits of one design, such as its longest burst, belong to its environment.
//
// Left out: exclusive accesses, QoS, regions, user signals and the low-power signals.
interface axi4_if (input logic clk, input logic rst_n);
  import axi4_pkg::*;

  initial begin
    if (REQUESTED_DATA_W != DATA_W)
      $fatal(1, "AXI4_PROFILE: select 32, 64 or 128 data bits");
  end

  logic [ID_W-1:0]   awid, bid, arid, rid;
  logic [ADDR_W-1:0] awaddr, araddr;
  logic [7:0]        awlen, arlen;
  logic [2:0]        awsize, arsize, awprot, arprot;
  logic [1:0]        awburst, arburst, bresp, rresp;
  logic [3:0]        awcache, arcache;
  logic [DATA_W-1:0] wdata, rdata;
  logic [BYTES-1:0]  wstrb;
  logic              awvalid, awready, wvalid, wready, wlast, bvalid, bready, arvalid, arready, rvalid, rready, rlast;

  bit          manager_bound, memory_bound;
  bit          checks_on = 1'b1;
  cycle_t      cycle = 0;        // rising edges of clk since the start, for the times in items and messages
  always @(posedge clk) cycle <= cycle + 1;

  // Preserve the four-state routing decision before packing a two-state burst.
  logic ar_routable, aw_routable;
  assign ar_routable = !$isunknown({arid, araddr});
  assign aw_routable = !$isunknown({awid, awaddr});

  // Everything is sampled just before the edge. Drivers write to the signals with <= after it.
  clocking cb @(posedge clk);
    default input #1step;
    input rst_n, cycle, ar_routable, aw_routable;
    input awid, awaddr, awlen, awsize, awburst, awcache, awprot, awvalid, awready;
    input wdata, wstrb, wlast, wvalid, wready, bid, bresp, bvalid, bready;
    input arid, araddr, arlen, arsize, arburst, arcache, arprot, arvalid, arready;
    input rid, rdata, rresp, rlast, rvalid, rready;
  endclocking

  // The disable condition looks at rst_n after the edge. At the last edge of a reset it is 1 again, while
  // the values that the rules see are still those of the reset. So the rules also wait for this bit.
  bit after_reset = 1'b1;        // the last edge of clk was in reset
  always @(posedge clk) after_reset <= rst_n !== 1'b1;

  default clocking cb;
  default disable iff (!rst_n || after_reset || !checks_on);

  logic [DATA_W-1:0] strobed;    // WDATA with 0 in the bytes that are not written
  always_comb for (int k = 0; k < BYTES; k++) strobed[8*k +: 8] = wstrb[k] === 1'b0 ? 8'h0 : wdata[8*k +: 8];

  // One channel at a time -----------------------------------------------------------------------------

  ap_reset: assert property (@(posedge clk) disable iff (!checks_on) !rst_n |=> {awvalid, wvalid, arvalid, rvalid, bvalid} === 5'b0)
    else $error("ap_reset: a VALID is not 0 after a clock edge in reset");

  ap_valid_known: assert property (!$isunknown({awvalid, wvalid, arvalid, rvalid, bvalid})) else $error("ap_valid_known: a VALID is X or Z");
  ap_ready_known: assert property (!$isunknown({awready, wready, arready, rready, bready})) else $error("ap_ready_known: a READY is X or Z");

  ap_aw_hold: assert property (awvalid && !awready |=> awvalid && $stable({awid, awaddr, awlen, awsize, awburst, awcache, awprot}))
    else $error("ap_aw_hold: AWVALID or a write address signal changed before the handshake");
  ap_w_hold: assert property (wvalid && !wready |=> wvalid && $stable({wdata, wstrb, wlast}))
    else $error("ap_w_hold: WVALID or a write data signal changed before the handshake");
  ap_b_hold: assert property (bvalid && !bready |=> bvalid && $stable({bid, bresp}))
    else $error("ap_b_hold: BVALID or a write response signal changed before the handshake");
  ap_ar_hold: assert property (arvalid && !arready |=> arvalid && $stable({arid, araddr, arlen, arsize, arburst, arcache, arprot}))
    else $error("ap_ar_hold: ARVALID or a read address signal changed before the handshake");
  ap_r_hold: assert property (rvalid && !rready |=> rvalid && $stable({rid, rdata, rresp, rlast}))
    else $error("ap_r_hold: RVALID or a read data signal changed before the handshake");

  ap_aw_known: assert property (awvalid |-> !$isunknown({awid, awaddr, awlen, awsize, awburst, awcache, awprot}))
    else $error("ap_aw_known: a write address signal is X or Z");
  ap_ar_known: assert property (arvalid |-> !$isunknown({arid, araddr, arlen, arsize, arburst, arcache, arprot}))
    else $error("ap_ar_known: a read address signal is X or Z");
  ap_w_known: assert property (wvalid |-> !$isunknown({wstrb, wlast}) && !$isunknown(strobed)) else $error("ap_w_known: WSTRB, WLAST or a byte with a strobe is X or Z");
  ap_b_known: assert property (bvalid |-> !$isunknown({bid, bresp})) else $error("ap_b_known: a write response signal is X or Z");
  ap_r_known: assert property (rvalid |-> !$isunknown({rid, rresp, rlast})) else $error("ap_r_known: a read data signal besides RDATA is X or Z");

  // The address of a burst -----------------------------------------------------------------------------

  function automatic bit shape_is_legal(logic [1:0] burst, logic [2:0] size, logic [7:0] len, logic [ADDR_W-1:0] addr);
    if (burst === 2'd3 || (1 << size) > BYTES) return 1'b0;
    if (burst == FIXED) return len < 16;
    if (burst == WRAP) return len inside {1, 3, 7, 15} && (addr & ((ADDR_W'(1) << size) - 1)) == 0;
    return 1'b1;
  endfunction

  function automatic bit stays_in_4k(logic [1:0] burst, logic [2:0] size, logic [7:0] len, logic [ADDR_W-1:0] addr);
    logic [ADDR_W-1:0] first = addr & ~((ADDR_W'(1) << size) - 1);
    return burst != INCR || first[11:0] + ((int'(len) + 1) << size) <= 4096;
  endfunction

  // Outside the properties, because kirimasim takes no function call inside one (G6 in docs/notes/tool-gaps.md)
  logic aw_shape, ar_shape, aw_in_4k, ar_in_4k;
  assign aw_shape = shape_is_legal(awburst, awsize, awlen, awaddr);
  assign ar_shape = shape_is_legal(arburst, arsize, arlen, araddr);
  assign aw_in_4k = stays_in_4k(awburst, awsize, awlen, awaddr);
  assign ar_in_4k = stays_in_4k(arburst, arsize, arlen, araddr);

  ap_aw_shape: assert property (awvalid |-> aw_shape) else $error("ap_aw_shape: AWBURST, AWSIZE, AWLEN and AWADDR do not go together");
  ap_ar_shape: assert property (arvalid |-> ar_shape) else $error("ap_ar_shape: ARBURST, ARSIZE, ARLEN and ARADDR do not go together");
  ap_aw_4k: assert property (awvalid |-> aw_in_4k) else $error("ap_aw_4k: a write burst crosses a 4 KiB boundary");
  ap_ar_4k: assert property (arvalid |-> ar_in_4k) else $error("ap_ar_4k: a read burst crosses a 4 KiB boundary");

  ap_aw_cache: assert property (awvalid && awcache[1] === 1'b0 |-> awcache[3:2] === 2'b00) else $error("ap_aw_cache: AWCACHE allows to allocate but not to modify");
  ap_ar_cache: assert property (arvalid && arcache[1] === 1'b0 |-> arcache[3:2] === 2'b00) else $error("ap_ar_cache: ARCACHE allows to allocate but not to modify");

  // Data and responses against their addresses ----------------------------------------------------------

  // Write data carries no ID: its bursts come in the order of the addresses, and may come before them.
  typedef struct packed { logic [BYTES-1:0] strb; logic last; } beat_t;
  typedef struct packed { burst_t at; bit routable; } address_t;
  address_t aw_open[$];
  burst_t ar_open[2**ID_W][$];
  beat_t  w_early[$];
  int     w_beat = 0, r_beat[2**ID_W], b_owed[2**ID_W];

  always @(posedge clk) begin
    automatic burst_t burst;
    if (rst_n !== 1'b1) begin
      aw_open.delete(); w_early.delete();
      w_beat = 0;
      foreach (ar_open[id]) begin ar_open[id].delete(); r_beat[id] = 0; b_owed[id] = 0; end
    end else begin
      // Responses first: one that comes in the cycle of its request is too early.
      if (bvalid === 1'b1 && !$isunknown(bid)) begin
        if (checks_on) ap_b_wanted: assert (b_owed[bid] > 0) else $error("ap_b_wanted: a write response for ID %0d, without a write burst that is complete", bid);
        if (bready === 1'b1 && b_owed[bid] > 0) b_owed[bid]--;
      end
      if (rvalid === 1'b1 && !$isunknown(rid)) begin
        if (checks_on) ap_r_wanted: assert (ar_open[rid].size() > 0) else $error("ap_r_wanted: read data for ID %0d, which no read burst waits for", rid);
        if (ar_open[rid].size() > 0) begin
          burst = ar_open[rid][0];
          if (checks_on) begin
            ap_r_last: assert (rlast === (r_beat[rid] == int'(burst.len))) else $error("ap_r_last: RLAST is %b on beat %0d of %0d", rlast, r_beat[rid] + 1, int'(burst.len) + 1);
            ap_r_data_known: assert (!unknown_in(rdata, beat_lanes(burst, r_beat[rid]))) else $error("ap_r_data_known: a byte of RDATA is X or Z");
          end
          if (rready === 1'b1) begin
            r_beat[rid]++;
            if (rlast === 1'b1 || r_beat[rid] > int'(burst.len)) begin r_beat[rid] = 0; void'(ar_open[rid].pop_front()); end
          end
        end
      end
      if (arvalid === 1'b1 && arready === 1'b1 && ar_routable) ar_open[arid].push_back('{arid, araddr, arlen, arsize, arburst});
      // Even an invalid AW owns its W beats. Keep its place in address order.
      if (awvalid === 1'b1 && awready === 1'b1) begin
        burst = '{awid, awaddr, awlen, awsize, awburst};
        aw_open.push_back('{burst, aw_routable});
      end
      if (wvalid === 1'b1 && wready === 1'b1) w_early.push_back('{wstrb, wlast});
      while (aw_open.size() > 0 && w_early.size() > 0) begin
        automatic beat_t beat = w_early.pop_front();
        burst = aw_open[0].at;
        if (checks_on) begin
          ap_w_last: assert (beat.last === (w_beat == int'(burst.len))) else $error("ap_w_last: WLAST is %b on beat %0d of %0d", beat.last, w_beat + 1, int'(burst.len) + 1);
          if (aw_open[0].routable) ap_w_lanes: assert ((beat.strb & ~beat_lanes(burst, w_beat)) === '0) else $error("ap_w_lanes: WSTRB %b has a byte outside the beat, which may use %b", beat.strb, beat_lanes(burst, w_beat));
        end
        w_beat++;
        if (beat.last === 1'b1 || w_beat > int'(burst.len)) begin
          w_beat = 0;
          if (aw_open[0].routable) b_owed[burst.id]++;
          void'(aw_open.pop_front());
        end
      end
    end
  end

  function automatic bit unknown_in(logic [DATA_W-1:0] data, strb_t lanes);
    for (int k = 0; k < BYTES; k++) if (lanes[k] && $isunknown(data[8*k +: 8])) return 1'b1;
    return 1'b0;
  endfunction
endinterface
