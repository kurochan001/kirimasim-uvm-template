// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The error log (section 6.5 of the specification). VALID and OVERFLOW are bits of the registers,
// where a set wins over a clear. This block sets them, and keeps the rest of the log.

module cmd_dma_log (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        valid,        // ERR_INFO.VALID
  input  logic        valid_clear,  // software clears it in this cycle
  input  logic [1:0]  sq,           // the queue of the command that is executed
  input  logic        fetch_error,  // a read that ends with an error: a fetch, or data
  input  logic [1:0]  fetch_resp,
  input  logic [1:0]  fetch_sq,
  input  logic [31:0] fetch_addr,
  input  logic        rd_error,
  input  logic [1:0]  rd_resp,
  input  logic [31:0] rd_addr,
  input  logic        wr_error,     // a write that ends with an error: data, or an entry
  input  logic [31:0] wr_addr,
  input  logic        entry_error,
  input  logic [31:0] entry_addr,
  input  logic [1:0]  bresp,        // the response of either write
  output logic        valid_set,
  output logic        overflow_set,
  output logic [1:0]  place,
  output logic [1:0]  resp,
  output logic [1:0]  log_sq,
  output logic [31:0] addr
);

  localparam logic [1:0] PLACE_FETCH = 2'd0, PLACE_READ = 2'd1, PLACE_WRITE = 2'd2, PLACE_ENTRY = 2'd3;

  // At most one read and one write end with an error in a cycle, and the read goes first.
  logic read_error, write_error, open;
  logic [1:0] place_q, resp_q, sq_q;
  logic [31:0] addr_q;

  assign read_error   = fetch_error || rd_error;
  assign write_error  = wr_error || entry_error;
  assign open         = !valid || valid_clear;
  assign valid_set    = read_error || write_error;
  assign overflow_set = (valid_set && !open) || (read_error && write_error);
  assign place        = place_q;
  assign resp         = resp_q;
  assign log_sq       = sq_q;
  assign addr         = addr_q;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      place_q <= 2'd0;
      resp_q  <= 2'd0;
      sq_q    <= 2'd0;
      addr_q  <= 32'd0;
    end else if (open && fetch_error) begin
      place_q <= PLACE_FETCH;
      resp_q  <= fetch_resp;
      sq_q    <= fetch_sq;
      addr_q  <= fetch_addr;
    end else if (open && rd_error) begin
      place_q <= PLACE_READ;
      resp_q  <= rd_resp;
      sq_q    <= sq;
      addr_q  <= rd_addr;
    end else if (open && write_error) begin
      place_q <= wr_error ? PLACE_WRITE : PLACE_ENTRY;
      resp_q  <= bresp;
      sq_q    <= sq;
      addr_q  <= wr_error ? wr_addr : entry_addr;
    end
  end

  // Properties -------------------------------------------------------------------------------------

  // A log that takes the events of a cycle one after the other: the clear, the read, the write. An
  // entry is {PLACE, RESP, SQ, address}.
  logic [37:0] of_read, of_write, after_read, after_write, model_q;
  logic valid_0, valid_1, valid_2, lost_1, lost_2, valid_model_q;
  assign of_read     = fetch_error ? {PLACE_FETCH, fetch_resp, fetch_sq, fetch_addr} : {PLACE_READ, rd_resp, sq, rd_addr};
  assign of_write    = entry_error ? {PLACE_ENTRY, bresp, sq, entry_addr} : {PLACE_WRITE, bresp, sq, wr_addr};
  assign valid_0     = valid_model_q && !valid_clear;
  assign after_read  = read_error && !valid_0 ? of_read : model_q;
  assign lost_1      = read_error && valid_0;
  assign valid_1     = valid_0 || read_error;
  assign after_write = write_error && !valid_1 ? of_write : after_read;
  assign lost_2      = write_error && valid_1;
  assign valid_2     = valid_1 || write_error;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      model_q       <= 38'd0;
      valid_model_q <= 1'b0;
    end else begin
      model_q       <= after_write;
      valid_model_q <= valid_2;
    end
  end

  am_valid: assume property (@(posedge clk) rst_n |-> valid == valid_model_q);  // the bit in the registers
  am_one_read: assume property (@(posedge clk) rst_n |-> !(fetch_error && rd_error));
  am_one_write: assume property (@(posedge clk) rst_n |-> !(wr_error && entry_error));

  ap_log: assert property (@(posedge clk) rst_n |-> {place_q, resp_q, sq_q, addr_q} == model_q);
  ap_valid: assert property (@(posedge clk) rst_n |-> (valid_set || (valid && !valid_clear)) == valid_2);
  ap_overflow: assert property (@(posedge clk) rst_n |-> overflow_set == (lost_1 || lost_2));

  cp_all: cover property (@(posedge clk) rst_n && valid && valid_clear && read_error && write_error);
  cp_both: cover property (@(posedge clk) rst_n && !valid && read_error && write_error);
  cp_kept: cover property (@(posedge clk) rst_n && valid && !valid_clear && valid_set);
  cp_logged_at_clear: cover property (@(posedge clk) rst_n && valid && valid_clear && write_error && !read_error);
  // A formal checker starts from any state, so the first sample has to be in reset.
  logic started_q = 1'b0;
  always_ff @(posedge clk) started_q <= 1'b1;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
endmodule
