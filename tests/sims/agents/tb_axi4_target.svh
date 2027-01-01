// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One transaction per direction at a time. This pin-level target shares
// only the widths and wire encodings with the manager. No agent state.
module axi4_target(axi4_if bus);
  import axi4_pkg::*;
  bit [7:0] contents[addr_t];
  bit writing, reading, corrupt_id;
  addr_t wa, ra;
  int wleft, rleft, wbytes, rbytes, wspan, rspan;
  bit [1:0] wkind, rkind;
  id_t wid, rid;
  bit werror;

  function automatic addr_t advance(addr_t current, int bytes, int span, int kind);
    addr_t next_addr = (current / bytes + 1) * bytes;
    if (kind == 0) return current;
    if (kind == 2 && next_addr % span == 0) return next_addr - span;
    return next_addr;
  endfunction

  function automatic data_t line(addr_t addr);
    data_t value;
    addr_t base = addr - addr % BYTES;
    for (int j = 0; j < BYTES; j++)
      if (contents.exists(base+j)) value[8*j +: 8] = contents[base+j];
    return value;
  endfunction

  assign bus.awready = bus.rst_n && !writing && !bus.bvalid;
  assign bus.wready = bus.rst_n && writing;
  assign bus.arready = bus.rst_n && !reading && !bus.rvalid;
  always @(posedge bus.clk) begin
    if (!bus.rst_n) begin
      writing <= 0;
      reading <= 0;
      bus.bvalid <= 0;
      bus.rvalid <= 0;
      corrupt_id <= $test$plusargs("BAD_ID");
    end else begin
      if (bus.awvalid && bus.awready) begin
        writing <= 1;
        wa <= bus.awaddr;
        wid <= bus.awid;
        wleft <= int'(bus.awlen) + 1;
        wbytes <= 1 << bus.awsize;
        wspan <= (int'(bus.awlen)+1) << bus.awsize;
        wkind <= bus.awburst;
        werror <= bus.awaddr == 'he00;
      end
      if (bus.wvalid && bus.wready) begin
        for (int j = 0; j < BYTES; j++)
          if (bus.wstrb[j] && !werror) contents[wa - wa%BYTES + j] = bus.wdata[8*j +: 8];
        wa <= advance(wa, wbytes, wspan, wkind);
        wleft <= wleft-1;
        if (wleft == 1) begin
          writing <= 0;
          bus.bvalid <= 1;
          bus.bid <= wid;
          bus.bresp <= werror ? SLVERR : OKAY;
        end
      end
      if (bus.bvalid && bus.bready) bus.bvalid <= 0;

      if (bus.arvalid && bus.arready) begin
        reading <= 1;
        ra <= bus.araddr;
        rid <= bus.arid;
        rleft <= int'(bus.arlen) + 1;
        rbytes <= 1 << bus.arsize;
        rspan <= (int'(bus.arlen)+1) << bus.arsize;
        rkind <= bus.arburst;
      end
      if (reading && !bus.rvalid) begin
        bus.rvalid <= 1;
        bus.rid <= corrupt_id ? rid ^ id_t'(1) : rid;
        bus.rdata <= line(ra) ^ data_t'($test$plusargs("BAD_BYTE") ? 1 : 0);
        bus.rresp <= ra == 'he00 ? SLVERR : OKAY;
        bus.rlast <= rleft == 1;
      end
      if (bus.rvalid && bus.rready) begin
        // After one stray ID return the real beat so a timeout cannot pass
        // for detection of the injected fault.
        if (corrupt_id) begin
          bus.rid <= rid;
          corrupt_id <= 0;
        end else begin
          bus.rvalid <= 0;
          ra <= advance(ra, rbytes, rspan, rkind);
          rleft <= rleft-1;
          if (rleft == 1) reading <= 0;
        end
      end
    end
  end
endmodule
