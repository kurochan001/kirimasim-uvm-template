// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The generated register block of cmd_dma, without UVM: the access types, the limits on writes and PSLVERR.
module tb;
  localparam int NUM_SQ = 2;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  logic [11:0] paddr = '0;
  logic psel = 1'b0, penable = 1'b0, pwrite = 1'b0, pready, pslverr;
  logic [31:0] pwdata = '0, prdata;
  logic [3:0] pstrb = '0;
  logic busy = 1'b0;
  logic [3:0] events = '0;       // what sets the bits of INT_STATUS
  logic [1:0] log_events = '0;   // and those of ERR_INFO
  logic ctrl_enable, enable_rise, int_cpl, cpl_clear, stat_clear_we, cq_head_we;
  logic [7:0] cq_head, sq_tail, count;
  logic [15:0] timeout;
  logic [NUM_SQ-1:0] sq_tail_we, sq_rise;
  logic [NUM_SQ-1:0][8:0] sq_size;
  logic [NUM_SQ-1:0][7:0] sq_head;
  assign sq_head = {8'h5a, 8'h03};

  cmd_dma_regs #(.NUM_SQ(NUM_SQ)) dut (
      .clk, .rst_n, .paddr, .psel, .penable, .pwrite, .pwdata, .pstrb, .pready, .prdata, .pslverr,
      .ctrl_enable_o(ctrl_enable), .ctrl_enable_rise_o(enable_rise), .status_busy_i(busy), .status_cq_full_i(1'b0), .status_halted_i(1'b1), .arb_mode_o(),
      .int_status_cpl_set_i(events[0]), .int_status_cpl_o(int_cpl), .int_status_cpl_clear_o(cpl_clear), .int_status_cmd_err_set_i(events[1]), .int_status_cmd_err_o(), .int_status_cmd_err_clear_o(),
      .int_status_fetch_err_set_i(events[2]), .int_status_fetch_err_o(), .int_status_fetch_err_clear_o(), .int_status_cq_err_set_i(events[3]), .int_status_cq_err_o(), .int_status_cq_err_clear_o(),
      .int_enable_cpl_o(), .int_enable_cmd_err_o(), .int_enable_fetch_err_o(), .int_enable_cq_err_o(),
      .int_coalesce_count_o(count), .int_coalesce_timeout_o(timeout),
      .err_info_valid_set_i(log_events[0]), .err_info_valid_o(), .err_info_valid_clear_o(), .err_info_overflow_set_i(log_events[1]), .err_info_overflow_o(), .err_info_overflow_clear_o(),
      .err_info_place_i(2'd2), .err_info_resp_i(2'd3), .err_info_sq_i(2'd1), .err_addr_addr_i(32'hdead_bee0),
      .stat_cpl_count_i(32'd7), .stat_bytes_count_i(32'd8), .stat_cycles_count_i(32'd9),
      .stat_clear_clear_o(), .stat_clear_clear_we_o(stat_clear_we), .cq_base_addr_o(), .cq_size_entries_o(),
      .cq_head_index_o(cq_head), .cq_head_index_we_o(cq_head_we), .cq_tail_index_i(8'h11),
      .sq_base_addr_o(), .sq_size_entries_o(sq_size), .sq_ctrl_enable_o(), .sq_ctrl_enable_rise_o(sq_rise), .sq_weight_weight_o(),
      .sq_tail_index_o(sq_tail), .sq_tail_index_we_o(sq_tail_we), .sq_head_index_i(sq_head), .sq_status_stopped_i(2'b10));

  int checks = 0, strobes = 0, clears = 0, rises = 0, sq_rises = 0;
  logic [7:0] rung;
  logic [NUM_SQ-1:0] rung_sq;
  always @(posedge clk) if (|sq_tail_we) begin strobes++; rung <= sq_tail; rung_sq <= sq_tail_we; end
  always @(posedge clk) if (cpl_clear) clears++;
  always @(posedge clk) if (enable_rise) begin rises++; check("a rise comes before the change", 32'(ctrl_enable), 32'd0); end
  always @(posedge clk) if (sq_rise == 2'b10) sq_rises++;

  task automatic check(string what, logic [31:0] got, logic [31:0] expected);
    checks++;
    if (got !== expected) $error("%s: got %h, expected %h", what, got, expected);
  endtask

  task automatic access(input logic write, input logic [11:0] address, input logic [31:0] data, input logic [3:0] strobe,
                        output logic [31:0] read, output logic failed);
    @(negedge clk);
    psel = 1'b1; penable = 1'b0; pwrite = write; paddr = address; pwdata = data; pstrb = strobe;
    #1 check("PSLVERR in the setup phase", 32'(pslverr), 32'd0);
    @(negedge clk);
    penable = 1'b1;
    #1 read = prdata; failed = pslverr;
    check("PREADY", 32'(pready), 32'd1);
    @(negedge clk);
    psel = 1'b0; penable = 1'b0;
    #1 check("PRDATA when idle", prdata, 32'd0);
  endtask

  task automatic put(string what, logic [11:0] address, logic [31:0] data, logic refused = 1'b0, logic [3:0] strobe = 4'hf);
    logic [31:0] read;
    logic failed;
    access(1'b1, address, data, strobe, read, failed);
    check({what, ": PSLVERR"}, 32'(failed), 32'(refused));
  endtask

  task automatic see(string what, logic [11:0] address, logic [31:0] expected, logic refused = 1'b0);
    logic [31:0] read;
    logic failed;
    access(1'b0, address, 32'h0, 4'h0, read, failed);
    check(what, read, expected);
    check({what, ": PSLVERR"}, 32'(failed), 32'(refused));
  endtask

  initial begin
    repeat (2) @(negedge clk);
    rst_n = 1'b1;
    // Reset values, constants, inputs, and reserved bits that read as 0
    see("ID", 12'h000, 32'hcda0_0100);
    see("CTRL after reset", 12'h004, 32'h0);
    see("STATUS", 12'h008, 32'h4);
    see("INT_COALESCE after reset", 12'h018, 32'h1);
    see("ERR_INFO", 12'h020, 32'h0000_1320);
    see("ERR_ADDR", 12'h024, 32'hdead_bee0);
    see("SQ_HEAD[0]", 12'h114, 32'h03);
    see("SQ_HEAD[1]", 12'h134, 32'h5a);
    see("SQ_STATUS[1]", 12'h138, 32'h1);
    // A write to an RO register and to reserved bits is ignored without an error
    put("write of ID", 12'h000, 32'hffff_ffff);
    see("ID after a write", 12'h000, 32'hcda0_0100);
    put("ARB", 12'h00c, 32'hffff_ffff);
    see("ARB after a write", 12'h00c, 32'h1);
    // Limits on values
    put("INT_COALESCE", 12'h018, 32'h1234_00ff);
    check("COUNT", 32'(count), 32'hff);
    check("TIMEOUT", 32'(timeout), 32'h1234);
    put("COUNT 0", 12'h018, 32'h4321_0000, 1'b1);
    see("INT_COALESCE after a refused write", 12'h018, 32'h1234_00ff);
    put("SQ_SIZE[0]", 12'h104, 32'd256);
    put("SQ_SIZE[1]", 12'h124, 32'd8);
    put("SQ_SIZE of 1", 12'h104, 32'd1, 1'b1);
    put("SQ_SIZE of 257", 12'h104, 32'd257, 1'b1);
    check("SQ_SIZE", 32'({sq_size[1], sq_size[0]}), 32'({9'd8, 9'd256}));
    // Refused accesses: no register, not aligned, a queue that does not exist, not every byte
    see("offset 0x01C", 12'h01c, 32'h0, 1'b1);
    see("offset 0x002", 12'h002, 32'h0, 1'b1);
    see("SQ_BASE[2]", 12'h140, 32'h0, 1'b1);
    put("SQ_BASE[2]", 12'h140, 32'h0, 1'b1);
    put("a write of two bytes", 12'h014, 32'hf, 1'b1, 4'h3);
    see("INT_ENABLE after it", 12'h014, 32'h0);
    // Doorbells while the engine is off
    put("SQ_TAIL while off", 12'h110, 32'd1, 1'b1);
    put("CQ_HEAD while off", 12'h048, 32'd1, 1'b1);
    check("no strobe", 32'(strobes), 32'd0);
    // The enable: from 0 to 1 only when BUSY is 0
    busy = 1'b1;
    put("ENABLE while busy", 12'h004, 32'h1, 1'b1);
    put("CQ_HEAD while busy", 12'h048, 32'd1);
    busy = 1'b0;
    put("ENABLE", 12'h004, 32'h1);
    busy = 1'b1;
    put("ENABLE again while busy", 12'h004, 32'h1);
    see("CTRL", 12'h004, 32'h1);
    check("one rise, and none for the refused write and the second 1", 32'(rises), 32'd1);
    put("SQ_CTRL[1]", 12'h128, 32'h1);
    put("SQ_CTRL[1] again", 12'h128, 32'h1);
    put("SQ_CTRL[1] to 0", 12'h128, 32'h0);
    put("SQ_CTRL[1] to 1", 12'h128, 32'h1);
    check("the rises of a queue", 32'(sq_rises), 32'd2);
    put("SQ_SIZE while on", 12'h104, 32'd16, 1'b1);
    // A doorbell: one strobe with its value, and the limit of its own queue
    put("SQ_TAIL[1]", 12'h130, 32'd7);
    check("strobes", 32'(strobes), 32'd1);
    check("the value", 32'(rung), 32'd7);
    check("the queue", 32'(rung_sq), 32'd2);
    put("SQ_TAIL[1] of its size", 12'h130, 32'd8, 1'b1);
    put("SQ_TAIL[0]", 12'h110, 32'd8);
    check("strobes after a refused one", 32'(strobes), 32'd2);
    see("a doorbell reads as 0", 12'h110, 32'h0);
    // W1C: set, kept by a write of 0, cleared by a write of 1, and a set wins
    @(negedge clk) events[0] = 1'b1;
    @(negedge clk) events[0] = 1'b0;
    see("INT_STATUS", 12'h010, 32'h1);
    put("INT_STATUS with 0", 12'h010, 32'h0);
    see("INT_STATUS kept", 12'h010, 32'h1);
    check("no clear so far", 32'(clears), 32'd0);
    put("INT_STATUS with 1", 12'h010, 32'h1);
    check("one clear", 32'(clears), 32'd1);
    see("INT_STATUS cleared", 12'h010, 32'h0);
    events[0] = 1'b1;
    put("INT_STATUS with 1 during a set", 12'h010, 32'h1);
    check("the set wins", 32'(int_cpl), 32'd1);
    check("the clear is seen", 32'(clears), 32'd2);
    events[0] = 1'b0;
    put("INT_STATUS with 1 again", 12'h010, 32'h1);
    for (int n = 0; n < 4; n++) begin
      @(negedge clk) events = 4'hf;
      @(negedge clk) events = 4'h0;
      put("INT_STATUS, one bit", 12'h010, 32'd1 << n);
      see("INT_STATUS: the other bits stay", 12'h010, 32'hf & ~(32'd1 << n));
      put("INT_STATUS, all bits", 12'h010, 32'hf);
      events[n] = 1'b1;
      put("INT_STATUS, all bits during one set", 12'h010, 32'hf);
      events[n] = 1'b0;
      see("INT_STATUS: the set wins for each bit", 12'h010, 32'd1 << n);
      put("INT_STATUS, all bits again", 12'h010, 32'hf);
    end
    for (int n = 0; n < 2; n++) begin
      @(negedge clk) log_events = 2'h3;
      @(negedge clk) log_events = 2'h0;
      put("ERR_INFO, one bit", 12'h020, 32'd1 << n);
      see("ERR_INFO: the other bit stays", 12'h020, 32'h0000_1320 | (32'h3 & ~(32'd1 << n)));
      log_events[n] = 1'b1;
      put("ERR_INFO, both bits during one set", 12'h020, 32'h3);
      log_events[n] = 1'b0;
      see("ERR_INFO: the set wins for each bit", 12'h020, 32'h0000_1320 | 32'd1 << n);
      put("ERR_INFO, both bits", 12'h020, 32'h3);
    end
    // A reset puts everything back
    @(negedge clk) rst_n = 1'b0;
    @(negedge clk) rst_n = 1'b1;
    busy = 1'b0;
    see("CTRL after a second reset", 12'h004, 32'h0);
    see("SQ_SIZE[1] after a second reset", 12'h124, 32'h2);
    $display("CHECKS %0d", checks);
    $finish;
  end
endmodule
