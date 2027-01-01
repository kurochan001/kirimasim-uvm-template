// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The rules of axi4_if, without UVM. Legal traffic breaks none of them. After it each part breaks one
// rule. "PART <name>: <labels>" says which labels must be reported until the next PART line.
module tb;
  import axi4_pkg::*;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;
  axi4_if v (.clk, .rst_n);

  task tick(int n = 1);
    repeat (n) @(posedge clk);
  endtask

  task quiet();
    v.awvalid <= 1'b0; v.wvalid <= 1'b0; v.arvalid <= 1'b0; v.rvalid <= 1'b0; v.bvalid <= 1'b0;
    v.awready <= 1'b1; v.wready <= 1'b1; v.arready <= 1'b1; v.rready <= 1'b1; v.bready <= 1'b1;
    v.awid <= '0; v.awaddr <= '0; v.awlen <= '0; v.awsize <= 3'd3; v.awburst <= INCR; v.awcache <= '0; v.awprot <= '0;
    v.arid <= '0; v.araddr <= '0; v.arlen <= '0; v.arsize <= 3'd3; v.arburst <= INCR; v.arcache <= '0; v.arprot <= '0;
    v.wdata <= '0; v.wstrb <= '1; v.wlast <= 1'b0; v.rid <= '0; v.rdata <= '0; v.rresp <= '0; v.rlast <= 1'b0; v.bid <= '0; v.bresp <= '0;
  endtask

  // Every part starts from a reset, so nothing is left of the part before it. The line is printed
  // between two clock edges, after the last report of that part.
  task part(string name, string labels = "");
    tick(2);
    quiet(); rst_n <= 1'b0;
    tick(2);
    @(negedge clk) $display("PART %s: %s", name, labels);
    tick();
    rst_n <= 1'b1;
    tick();
  endtask

  task aw(bit [3:0] id, bit [31:0] addr, int beats, bit [2:0] size = 3, bit [1:0] burst = INCR);
    v.awvalid <= 1'b1; v.awid <= id; v.awaddr <= addr; v.awlen <= 8'(beats - 1); v.awsize <= size; v.awburst <= burst;
    tick(); v.awvalid <= 1'b0;
  endtask
  task ar(bit [3:0] id, bit [31:0] addr, int beats, bit [2:0] size = 3, bit [1:0] burst = INCR);
    v.arvalid <= 1'b1; v.arid <= id; v.araddr <= addr; v.arlen <= 8'(beats - 1); v.arsize <= size; v.arburst <= burst;
    tick(); v.arvalid <= 1'b0;
  endtask
  task w(bit last, logic [7:0] strb = 8'hff, logic [63:0] data = 64'h1122_3344_5566_7788);
    v.wvalid <= 1'b1; v.wlast <= last; v.wstrb <= strb; v.wdata <= data;
    tick(); v.wvalid <= 1'b0;
  endtask
  task b(bit [3:0] id, logic [1:0] resp = 0);
    v.bvalid <= 1'b1; v.bid <= id; v.bresp <= resp;
    tick(); v.bvalid <= 1'b0;
  endtask
  task r(bit [3:0] id, bit last, logic [63:0] data = 64'h99aa_bbcc_ddee_ff00, logic [1:0] resp = 0);
    v.rvalid <= 1'b1; v.rid <= id; v.rlast <= last; v.rdata <= data; v.rresp <= resp;
    tick(); v.rvalid <= 1'b0;
  endtask

  initial begin
    quiet();
    part("legal");
    aw(1, 32'h1000, 2); w(0); w(1); b(1);
    w(0); w(1); aw(2, 32'h1ff0, 2); b(2, 2);                                // data before its address, up to the 4 KiB boundary
    fork aw(3, 32'h2000, 1); w(1); join
    aw(4, 32'h2000, 1); w(1); b(4); b(3);                                   // responses of two IDs in another order
    aw(3, 32'h3000, 1); aw(3, 32'h3008, 1); w(1); b(3); w(1); b(3);         // the response of the first while the second is open
    aw(0, 32'h3003, 2); w(0, 8'hf8); w(1, 8'h7f); b(0);                     // an unaligned first beat
    aw(0, 32'h3006, 2, 1); w(0, 8'hc0); w(1, 8'h03); b(0);                  // beats of 2 bytes that move through the lanes
    aw(0, 32'h3001, 2, 0); w(0, 8'h02, 64'hxxxx_xxxx_xxxx_55xx); w(1, 8'h00, 'x); b(0);  // X where no byte is written
    ar(1, 32'h4000, 3); ar(2, 32'h5000, 2);
    r(1, 0); r(2, 0); r(1, 0); r(2, 1); r(1, 1);                            // beats of two bursts mixed
    ar(5, 32'h6ff8, 4, 3, FIXED); repeat (3) r(5, 0); r(5, 1);              // the same address, so no boundary
    ar(6, 32'h6ff0, 4, 3, WRAP); repeat (3) r(6, 0); r(6, 1);
    ar(7, 32'h7000, 256); repeat (255) r(7, 0); r(7, 1);
    ar(0, 32'h7004, 1, 2); r(0, 1, 64'h1234_5678_xxxx_xxxx);                // X in a lane that the beat does not use
    ar(0, 32'h7004, 1, 2); r(0, 1, '0, 3);
    v.arready <= 1'b0; v.arvalid <= 1'b1; v.araddr <= 32'h8000; v.arlen <= 0; tick(3); v.arready <= 1'b1; tick(); v.arvalid <= 1'b0;
    v.rready <= 1'b0; v.rvalid <= 1'b1; v.rid <= 0; v.rlast <= 1'b1; tick(3); v.rready <= 1'b1; tick(); v.rvalid <= 1'b0;

    part("short_reset");                                                     // one edge, in the middle of every channel
    ar(0, 32'h1000, 2); aw(0, 32'h1000, 1); w(1); v.rready <= 1'b0; v.bready <= 1'b0; r(0, 0); v.rvalid <= 1'b1;
    v.bvalid <= 1'b1; v.awready <= 1'b0; v.awvalid <= 1'b1; v.arready <= 1'b0; v.arvalid <= 1'b1; v.wready <= 1'b0; v.wvalid <= 1'b1; tick(2);
    rst_n <= 1'b0; tick(); rst_n <= 1'b1; quiet(); tick(3);
    ar(1, 32'h1000, 1); r(1, 1); aw(1, 32'h1000, 1); w(1); b(1);

    part("reset", "ap_reset ap_reset");           v.awready <= 1'b0; v.awvalid <= 1'b1; tick(2); rst_n <= 1'b0; tick(3); v.awvalid <= 1'b0; tick();
    part("valid_known", "ap_valid_known"); v.arvalid <= 1'bx; tick(); v.arvalid <= 1'b0;
    part("ready_known", "ap_ready_known"); v.wready <= 1'bz; tick(); v.wready <= 1'b1;

    part("aw_changes", "ap_aw_hold");    v.awready <= 1'b0; aw(0, 32'h1000, 1); v.awvalid <= 1'b1; v.awaddr <= 32'h1008; tick(); v.awready <= 1'b1; tick(); v.awvalid <= 1'b0;
    part("aw_drops", "ap_aw_hold");      v.awready <= 1'b0; aw(0, 32'h1000, 1);
    part("aw_cache_changes", "ap_aw_hold"); v.awready <= 1'b0; aw(0, 32'h1000, 1); v.awvalid <= 1'b1; v.awcache <= 4'h3; tick(); v.awready <= 1'b1; tick(); v.awvalid <= 1'b0;
    part("w_changes", "ap_w_hold");      v.wready <= 1'b0; w(1, 8'h0f); v.wvalid <= 1'b1; v.wstrb <= 8'h1f; tick(); v.wready <= 1'b1; tick(); v.wvalid <= 1'b0;
    part("w_drops", "ap_w_hold");        v.wready <= 1'b0; w(1);
    part("b_changes", "ap_b_hold");      aw(0, 32'h1000, 1); w(1); v.bready <= 1'b0; b(0); v.bvalid <= 1'b1; v.bresp <= 2'd2; tick(); v.bready <= 1'b1; tick(); v.bvalid <= 1'b0;
    part("b_drops", "ap_b_hold");        aw(0, 32'h1000, 1); w(1); v.bready <= 1'b0; b(0);
    part("ar_changes", "ap_ar_hold");    v.arready <= 1'b0; ar(0, 32'h1000, 1); v.arvalid <= 1'b1; v.arid <= 4'd1; tick(); v.arready <= 1'b1; tick(); v.arvalid <= 1'b0;
    part("ar_drops", "ap_ar_hold");      v.arready <= 1'b0; ar(0, 32'h1000, 1);
    part("r_changes", "ap_r_hold");      ar(0, 32'h1000, 1); v.rready <= 1'b0; r(0, 1); v.rvalid <= 1'b1; v.rdata <= 64'h5; tick(); v.rready <= 1'b1; tick(); v.rvalid <= 1'b0;
    part("r_drops", "ap_r_hold");        ar(0, 32'h1000, 1); v.rready <= 1'b0; r(0, 1);

    part("aw_known", "ap_aw_known");     v.awprot <= 3'bx; aw(0, 32'h1000, 1);
    part("ar_known", "ap_ar_known");     v.arcache <= 4'b00z0; ar(0, 32'h1000, 1);
    part("w_strobe_known", "ap_w_known"); aw(0, 32'h1000, 1, 0); w(1, 8'b0000_000x);
    part("w_data_known", "ap_w_known");  aw(0, 32'h1000, 1); w(1, 8'hff, 64'h0000_0000_0000_00x0);
    part("b_known", "ap_b_known");       aw(0, 32'h1000, 1); w(1); b(0, 2'bx0);
    part("r_known", "ap_r_known");       ar(0, 32'h1000, 1); r(0, 1, '0, 2'b0x);
    part("r_data_known", "ap_r_data_known"); ar(0, 32'h1004, 1, 2); r(0, 1, 64'h000x_0000_0000_0000);

    part("aw_reserved", "ap_aw_shape");  aw(0, 32'h1000, 1, 3, 2'd3);
    part("aw_too_wide", "ap_aw_shape");  aw(0, 32'h1000, 1, 4);
    part("aw_fixed_17", "ap_aw_shape");  aw(0, 32'h1000, 17, 3, FIXED);
    part("ar_wrap_3", "ap_ar_shape");    ar(0, 32'h1000, 3, 3, WRAP);
    part("ar_wrap_unaligned", "ap_ar_shape"); ar(0, 32'h1004, 4, 3, WRAP);
    part("ar_fixed_17", "ap_ar_shape");  ar(0, 32'h1000, 17, 3, FIXED);
    part("aw_wrap_3", "ap_aw_shape");    aw(0, 32'h1000, 3, 3, WRAP);
    part("aw_wrap_unaligned", "ap_aw_shape"); aw(0, 32'h1004, 4, 3, WRAP);
    part("aw_4k_short", "ap_aw_4k");     aw(0, 32'h1ff8, 2);
    // The first unaligned beat from 0x1801 uses seven bytes. The last byte is 0x1fff.
    part("aw_4k_legal");                 aw(0, 32'h1801, 256);
    part("aw_4k", "ap_aw_4k");           aw(0, 32'h1808, 256);
    part("ar_4k_legal");                 ar(0, 32'h1801, 256);
    part("ar_4k", "ap_ar_4k");           ar(0, 32'h1808, 256);

    part("cache_legal");                 v.awcache <= 4'hf; aw(0, 32'h1000, 1); w(1); b(0); v.arcache <= 4'h6; ar(0, 32'h1000, 1); r(0, 1); v.arcache <= 4'h1; ar(0, 32'h1000, 1); r(0, 1);
    part("aw_cache", "ap_aw_cache");     v.awcache <= 4'h4; aw(0, 32'h1000, 1);
    part("ar_cache", "ap_ar_cache");     v.arcache <= 4'h9; ar(0, 32'h1000, 1);

    part("b_without_write", "ap_b_wanted"); b(0);
    part("b_before_last_data", "ap_b_wanted"); aw(0, 32'h1000, 2); w(0); b(0); w(1);
    part("b_with_last_data", "ap_b_wanted"); aw(0, 32'h1000, 1); fork w(1); b(0); join
    part("b_before_address", "ap_b_wanted"); w(1); b(0); aw(0, 32'h1000, 1);
    part("b_other_id", "ap_b_wanted");   aw(1, 32'h1000, 1); w(1); b(2);
    part("b_twice", "ap_b_wanted");      aw(1, 32'h1000, 1); w(1); b(1); b(1);
    part("r_without_read", "ap_r_wanted"); r(0, 1);
    part("r_with_address", "ap_r_wanted"); fork ar(0, 32'h1000, 1); r(0, 1); join
    part("r_other_id", "ap_r_wanted");   ar(1, 32'h1000, 1); r(3, 1);
    part("r_one_beat_more", "ap_r_wanted"); ar(1, 32'h1000, 1); r(1, 1); r(1, 1);
    part("r_last_early", "ap_r_last");   ar(0, 32'h1000, 3); r(0, 0); r(0, 1);
    part("r_last_missing", "ap_r_last"); ar(0, 32'h1000, 2); r(0, 0); r(0, 0);
    part("w_last_early", "ap_w_last");   aw(0, 32'h1000, 3); w(0); w(1);
    part("w_last_missing", "ap_w_last"); aw(0, 32'h1000, 2); w(0); w(0);
    part("w_last_before_address", "ap_w_last"); w(0); w(1); aw(0, 32'h1000, 3);
    part("w_lane_narrow", "ap_w_lanes"); aw(0, 32'h1002, 1, 1); w(1, 8'h0e);
    part("w_lane_unaligned", "ap_w_lanes"); aw(0, 32'h1003, 1); w(1, 8'hfc);

    part("switched_off");                v.checks_on = 1'b0; r(0, 1); b(0); aw(0, 32'h1ff8, 2); v.arvalid <= 1'bx; tick(2); v.arvalid <= 1'b0; tick(); v.checks_on = 1'b1;
    part("end");
    tick(2);
    $finish;
  end
endmodule
