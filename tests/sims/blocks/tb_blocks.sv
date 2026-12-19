// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The formal targets of cmd_dma, each alone, with random inputs that keep to its assumptions. The
// checks are the properties inside the blocks. The stimulus is drawn so that rare coincidences come
// often: short timeouts, small queues, a clear in any cycle.
module tb;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  function automatic bit chance(int percent);
    return int'($urandom_range(99)) < percent;
  endfunction

  // sync_fifo --------------------------------------------------------------------------------------
  logic f_clear = 1'b0, f_push = 1'b0, f_pop = 1'b0, f_empty, f_full;
  logic [7:0] f_in = '0, f_out;
  logic [2:0] f_count;
  sync_fifo #(.WIDTH(8), .DEPTH(4)) u_fifo (
      .clk, .rst_n, .clear(f_clear), .push(f_push), .wdata(f_in), .pop(f_pop), .rdata(f_out), .count(f_count), .empty(f_empty), .full(f_full));
  int f_bias = 50;
  always @(negedge clk) begin
    if (chance(2)) f_bias = chance(50) ? 80 : 20;
    f_clear = chance(2);
    f_push  = !f_full && chance(f_bias);
    f_pop   = !f_empty && chance(100 - f_bias);
    f_in    = 8'($urandom);
  end

  // cmd_dma_burst ----------------------------------------------------------------------------------
  logic b_start = 1'b0, b_stop = 1'b0, b_next = 1'b0, b_valid, b_last;
  logic [28:0] b_from = '0, b_addr;
  logic [9:0] b_total = 10'd1;
  logic [4:0] b_beats;
  cmd_dma_burst u_burst (
      .clk, .rst_n, .start(b_start), .start_addr(b_from), .start_beats(b_total), .stop(b_stop), .next(b_next),
      .valid(b_valid), .addr(b_addr), .beats(b_beats), .last(b_last));
  always @(negedge clk) begin
    b_start = !b_valid && chance(50);
    b_from  = {20'($urandom), chance(50) ? 9'(512 - $urandom_range(20, 1)) : 9'($urandom)};
    b_total = chance(50) ? 10'($urandom_range(20, 1)) : 10'($urandom_range(512, 1));
    b_stop  = !b_start && chance(1);
    b_next  = b_valid && chance(70);
  end

  // cmd_dma_arb ------------------------------------------------------------------------------------
  logic a_clear = 1'b0, a_wrr = 1'b0, a_choose = 1'b0, a_valid;
  logic [15:0] a_weights = 16'h1111;
  logic [3:0] a_eligible = '0;
  logic [1:0] a_choice;
  cmd_dma_arb u_arb (
      .clk, .rst_n, .clear(a_clear), .wrr(a_wrr), .weights(a_weights), .eligible(a_eligible), .choose(a_choose), .valid(a_valid), .choice(a_choice));
  int a_busy = 50;
  always @(negedge clk) begin
    a_clear = !rst_n || chance(1);
    if (a_clear) begin
      a_wrr  = chance(70);
      a_busy = chance(50) ? 95 : 50;
      for (int n = 0; n < 4; n++) a_weights[4*n +: 4] = 4'(chance(50) ? $urandom_range(3, 1) : $urandom_range(15, 1));
    end
    for (int n = 0; n < 4; n++) if (chance(10)) a_eligible[n] = chance(a_busy);
    #1 a_choose = a_valid && !a_clear && chance(80);
  end

  // cmd_dma_irq ------------------------------------------------------------------------------------
  logic i_clear = 1'b0, i_cpl = 1'b0, i_set;
  logic [7:0] i_count = 8'd1, i_pending;
  logic [15:0] i_timeout = '0;
  cmd_dma_irq u_irq (.clk, .rst_n, .clear(i_clear), .cpl(i_cpl), .count(i_count), .timeout(i_timeout), .set(i_set), .pending(i_pending));
  always @(negedge clk) begin
    i_clear = !rst_n || chance(3);
    i_cpl   = !i_clear && chance(20);
    if (i_pending == 8'd0 && chance(5)) begin
      i_count   = chance(80) ? 8'($urandom_range(5, 1)) : 8'($urandom_range(255, 1));
      i_timeout = chance(80) ? 16'($urandom_range(8)) : 16'($urandom_range(60));
    end
  end

  // cmd_dma_cq -------------------------------------------------------------------------------------
  logic c_clear = 1'b0, c_head_we = 1'b0, c_req = 1'b0, c_done, c_fail, c_waits, c_active, c_halted;
  logic c_awvalid, c_awready = 1'b0, c_wvalid, c_wready = 1'b0, c_wlast, c_bvalid = 1'b0, c_berror = 1'b0;
  logic [27:0] c_base = 28'h100;
  logic [8:0] c_entries = 9'd2;
  logic [7:0] c_head = '0, c_tail, c_status = '0, c_sq_head = '0;
  logic [1:0] c_sq = '0;
  logic [15:0] c_cid = '0;
  logic [31:0] c_awaddr, c_crc = '0;
  logic [63:0] c_wdata;
  bit c_aw_seen = 1'b0, c_w_seen = 1'b0;
  int c_used = 0, c_at = 0;   // entries that software has not freed, and the one that it reads next
  cmd_dma_cq u_cq (
      .clk, .rst_n, .clear(c_clear), .base(c_base), .entries(c_entries), .head_we(c_head_we), .head(c_head), .req(c_req),
      .sq(c_sq), .sq_head(c_sq_head), .cid(c_cid), .status(c_status), .crc(c_crc), .done(c_done), .fail(c_fail), .waits(c_waits),
      .active(c_active), .halted(c_halted), .tail(c_tail), .awvalid(c_awvalid), .awready(c_awready), .awaddr(c_awaddr),
      .wvalid(c_wvalid), .wready(c_wready), .wdata(c_wdata), .wlast(c_wlast), .bvalid(c_bvalid), .berror(c_berror));
  always @(posedge clk) begin
    if (c_awvalid && c_awready) c_aw_seen = 1'b1;
    if (c_wvalid && c_wready && c_wlast) c_w_seen = 1'b1;
    if (c_done) c_used++;
    if (c_done || c_fail) begin c_req = 1'b0; c_aw_seen = 1'b0; c_w_seen = 1'b0; end
  end
  always @(negedge clk) begin
    c_head_we = 1'b0;
    c_bvalid  = c_aw_seen && c_w_seen && chance(50);
    c_berror  = chance(10);
    c_awready = chance(50);
    c_wready  = chance(50);
    c_clear   = !rst_n || (!c_req && chance(c_halted ? 30 : 1));
    if (c_clear) begin
      c_base    = 28'($urandom);
      c_entries = chance(80) ? 9'($urandom_range(5, 2)) : 9'd256;
      c_used = 0; c_at = 0;
    end else begin
      if (!c_req && !c_halted && chance(60)) begin
        c_req = 1'b1;
        {c_sq, c_sq_head, c_cid, c_status, c_crc} = 66'({$urandom, $urandom, $urandom});
      end
      if (c_used > 0 && chance(15)) begin
        automatic int count = int'($urandom_range(c_used, 1));
        c_at      = (c_at + count) % int'(c_entries);
        c_used   -= count;
        c_head_we = 1'b1;
        c_head    = 8'(c_at);
      end
    end
  end

  // The entry as it goes out, against its definition in section 5.7 of the specification
  int c_index = 0;
  bit c_phase = 1'b1, c_beat = 1'b0;
  int checks = 0;
  always @(posedge clk) begin
    if (rst_n && c_tail !== 8'(c_index)) $error("CQ_TAIL: %0d, expected %0d", c_tail, c_index);
    if (!rst_n || c_clear) begin c_index = 0; c_phase = 1'b1; end
    if (rst_n && c_awvalid) begin
      checks++;
      if (c_awaddr !== 32'({c_base, 4'd0} + 16 * c_index)) $error("CQ_PLACE: %h for entry %0d at %h", c_awaddr, c_index, {c_base, 4'd0});
    end
    if (rst_n && c_wvalid) begin
      automatic bit [63:0] want = c_beat ? {c_status, 7'd0, c_phase, c_cid, 14'd0, c_sq, 8'd0, c_sq_head} : {32'd0, c_crc};
      checks++;
      if (c_wdata !== want || c_wlast !== c_beat) $error("CQ_ENTRY: %h, expected %h", c_wdata, want);
      if (c_wready) c_beat = !c_beat;
    end
    if (rst_n && c_done) begin
      c_index = c_index + 1 == int'(c_entries) ? 0 : c_index + 1;
      if (c_index == 0) c_phase = !c_phase;
    end
  end

  // crc32c -----------------------------------------------------------------------------------------
  logic [31:0] r_in = '0, r_matrix, r_steps;
  logic [63:0] r_data = '0;
  crc32c_x64 u_matrix (.crc_in(r_in), .data(r_data), .crc_out(r_matrix));
  crc32c_ref u_steps (.crc_in(r_in), .data(r_data), .crc_out(r_steps));
  // Zero and each of the 96 input bits alone come first. Both forms are built from XOR alone
  // (tests/test_crc.py reads them), so forms that agree on these 97 inputs agree on every input.
  int r_next = 0;
  always @(negedge clk) begin
    if (r_next < 96) {r_in, r_data} = 96'd1 << r_next;
    else begin r_in = $urandom; r_data = {$urandom, $urandom}; end
    r_next++;
  end
  always @(posedge clk) begin
    checks++;
    if (r_matrix !== r_steps) $error("CRC_EQUAL: %h after %h and %h, expected %h", r_matrix, r_in, r_data, r_steps);
  end

  initial begin
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    repeat (20000) @(negedge clk);
    $display("CHECKS %0d", checks);
    $finish;
  end
endmodule
