// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One deliberate fault per part. Each EDGE describes only the next rising edge.
module tb;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  ahb_if bus (.clk, .rst_n);
  int edges;

  task tick(string label = "");
    $display("EDGE %0d: %s", edges, label);
    edges++;
    @(negedge clk);
  endtask

  task start_part(string name, string label = "");
    $display("PART %s: %s", name, label);
    rst_n = 0;
    bus.bus_view = 1;
    bus.bursts = 0;
    bus.hsel = 1;
    bus.haddr = 0;
    bus.htrans = 0;
    bus.hwrite = 0;
    bus.hsize = 2;
    bus.hburst = 0;
    bus.hprot = 3;
    bus.hmastlock = 0;
    bus.hready = 1;
    bus.hreadyout = 1;
    bus.hresp = 0;
    bus.hwdata = 32'h1234_5678;
    bus.hrdata = 32'h89ab_cdef;
    tick();
    tick();
    rst_n = 1;
    tick();
  endtask

  task request(bit write = 0);
    bus.htrans = 2;
    bus.hwrite = write;
    tick();
    bus.htrans = 0;
  endtask

  task stall(bit error = 0);
    bus.hready = 0;
    bus.hreadyout = 0;
    bus.hresp = error;
    tick();
  endtask

  task finish_response(bit error = 0, string label = "");
    bus.hready = 1;
    bus.hreadyout = 1;
    bus.hresp = error;
    tick(label);
  endtask

  initial begin
    start_part("unselected port");
    bus.bus_view = 0;
    bus.hsel = 0;
    request();
    bus.hrdata = 'x;
    tick();

    start_part("held write and new read");
    request(1);
    bus.htrans = 2;
    bus.hwrite = 0;
    bus.haddr = 32'h104;
    stall();
    finish_response();
    bus.htrans = 0;
    tick();

    start_part("error permits cancellation");
    request();
    bus.hrdata = 'x;
    bus.htrans = 2;
    stall(1);
    bus.htrans = 0;
    bus.haddr = 4;
    finish_response(1);

    start_part("unused write lanes may change");
    bus.hsize = 0;
    request(1);
    stall();
    bus.hwdata = 32'hzzxx_0078;
    finish_response();

    start_part("reset output", "ap_reset");
    rst_n = 0;
    tick();
    bus.hreadyout = 0;
    tick("ap_reset");

    start_part("unknown reset", "ap_reset_known");
    rst_n = 'x;
    tick("ap_reset_known");

    start_part("unknown select", "ap_bus_known");
    bus.hsel = 'x;
    tick("ap_bus_known");

    start_part("unknown protection", "ap_control_known");
    bus.htrans = 2;
    bus.hprot = 'z;
    tick("ap_control_known");

    start_part("burst outside profile", "ap_profile");
    bus.htrans = 2;
    bus.hburst = 1;
    tick("ap_profile");

    start_part("locked transfer outside profile", "ap_profile");
    bus.htrans = 2;
    bus.hmastlock = 1;
    tick("ap_profile");

    start_part("BUSY outside profile", "ap_profile");
    bus.htrans = 1;
    tick("ap_profile");

    start_part("misaligned halfword", "ap_size");
    bus.haddr = 1;
    bus.hsize = 1;
    bus.htrans = 2;
    tick("ap_size");

    start_part("oversized beat", "ap_size");
    bus.hsize = $clog2($bits(bus.hwdata)/8) + 1;
    bus.htrans = 2;
    tick("ap_size");

    start_part("address changes in a wait", "ap_addr_hold");
    request();
    bus.htrans = 2;
    stall();
    bus.haddr = 4;
    finish_response(0, "ap_addr_hold");

    start_part("direction changes in a wait", "ap_addr_hold");
    request();
    bus.htrans = 2;
    stall();
    bus.hwrite = 1;
    finish_response(0, "ap_addr_hold");

    start_part("ready routed from next target", "ap_route");
    bus.bus_view = 0;
    request();
    bus.hsel = 0;
    bus.hreadyout = 0;
    tick("ap_route");

    start_part("wait without a data owner", "ap_idle");
    bus.hready = 0;
    bus.hreadyout = 0;
    tick("ap_idle");

    start_part("one cycle error", "ap_error_start");
    request();
    finish_response(1, "ap_error_start");

    start_part("missing error completion", "ap_error_end");
    request();
    stall(1);
    finish_response(0, "ap_error_end");

    start_part("extended error", "ap_error_end");
    request();
    stall(1);
    tick("ap_error_end");

    start_part("unknown active write byte", "ap_write_known");
    request(1);
    bus.hwdata = 32'h1234_xx78;
    tick("ap_write_known");

    start_part("unstable active write byte", "ap_write_hold");
    request(1);
    stall();
    bus.hwdata = 32'h1234_5679;
    finish_response(0, "ap_write_hold");

    start_part("unknown successful read byte", "ap_read_known");
    request();
    bus.hrdata = 32'h89ab_zzef;
    tick("ap_read_known");

    start_part("INCR may end after BUSY");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 1;
    tick();
    bus.htrans = 1;
    bus.haddr = 4;
    tick();
    bus.htrans = 0;
    tick();

    start_part("fixed burst BUSY can become SEQ");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 3;
    tick();
    bus.htrans = 1;
    bus.haddr = 4;
    stall();
    bus.htrans = 3;
    finish_response();
    bus.haddr = 8;
    tick();
    bus.haddr = 12;
    tick();
    bus.htrans = 0;
    tick();

    start_part("fixed burst can be canceled on ERROR");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 3;
    tick();
    bus.htrans = 3;
    bus.haddr = 4;
    stall(1);
    bus.htrans = 0;
    finish_response(1);
    finish_response(0);

    start_part("orphan SEQ", "ap_burst_next");
    bus.bursts = 1;
    bus.htrans = 3;
    bus.hburst = 1;
    tick("ap_burst_next");

    start_part("wrong WRAP4 address", "ap_burst_next");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 2;
    bus.haddr = 12;
    tick();
    bus.htrans = 3;
    bus.haddr = 16;
    tick("ap_burst_next");

    start_part("change direction within INCR", "ap_burst_next");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 1;
    tick();
    bus.htrans = 3;
    bus.haddr = 4;
    bus.hwrite = 1;
    tick("ap_burst_next");

    start_part("end fixed burst on BUSY", "ap_burst_end");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 5;
    tick();
    bus.htrans = 1;
    bus.haddr = 4;
    tick();
    bus.htrans = 0;
    tick("ap_burst_end");

    start_part("replace an unfinished fixed burst", "ap_burst_end");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 7;
    tick();
    bus.hburst = 0;
    tick("ap_burst_end");

    start_part("INCR4 would cross 1 KiB", "ap_boundary");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 3;
    bus.haddr = 'h3f4;
    tick("ap_boundary");

    start_part("INCR actually crosses 1 KiB", "ap_boundary");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 1;
    bus.haddr = 'h3fc;
    tick();
    bus.htrans = 3;
    bus.haddr = 'h400;
    tick("ap_boundary");

    start_part("BUSY changed during fixed burst wait", "ap_busy_hold");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 3;
    tick();
    bus.htrans = 1;
    bus.haddr = 4;
    stall();
    bus.haddr = 8;
    tick("ap_busy_hold");

    start_part("SEQ changed during a wait", "ap_addr_hold");
    bus.bursts = 1;
    bus.htrans = 2;
    bus.hburst = 3;
    tick();
    bus.htrans = 3;
    bus.haddr = 4;
    stall();
    bus.haddr = 8;
    tick("ap_addr_hold");

    start_part("final idle");
    $finish;
  end
endmodule
