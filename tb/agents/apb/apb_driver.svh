// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Drives the requester's signals and fills the response into the item of the sequence.
// Every finished item, also one that a reset ended, goes to rsp_port as well.
class apb_driver extends uvm_driver #(apb_item);
  `uvm_component_utils(apb_driver)

  apb_cfg             cfg;
  virtual apb_if         vif;
  protected realtime     last_edge = -1;   // the time of the last clock edge that this driver waited for

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    vif = cfg.vif;
    clear_bus();
    forever begin
      seq_item_port.get_next_item(req);
      // An item that is ready at the edge of the last completion starts there, without an idle cycle.
      // Any other waits for the next edge, so that every change of a signal follows a clock edge.
      if ($realtime != last_edge) next_edge();
      drive(req);
      seq_item_port.item_done();
      rsp_port.write(req);
    end
  endtask

  protected task next_edge();
    @(vif.cb);
    last_edge = $realtime;
  endtask

  protected function bit in_reset();
    return vif.cb.rst_n !== 1'b1;
  endfunction

  protected task clear_bus();
    vif.psel    <= 1'b0;
    vif.penable <= 1'b0;
    vif.pwrite  <= 1'b0;
    vif.paddr   <= '0;
    vif.pwdata  <= '0;
`ifndef KIRIMA_APB3
    vif.pstrb   <= '0;
    vif.pprot   <= '0;
`endif
  endtask

  protected task drive(apb_item tr);
    automatic int unsigned gap = tr.idle;
    tr.rdata       = '0;
    tr.slverr      = 1'b0;
    tr.wait_states = 0;
    tr.was_reset   = 1'b0;
    tr.timed_out   = 1'b0;
    tr.has_unknown = 1'b0;

    if (tr.rejected || !tr.fits_profile()) begin
      tr.rejected = 1;
      tr.setup_cycle = 0;
      tr.end_cycle = 0;
      `uvm_error("APB_PROFILE", {"request does not fit the APB pins: ", tr.convert2string()})
      return;
    end

    // A reset here only delays the transfer: nothing of it is on the bus yet.
    while (in_reset() || gap != 0) begin
      if (!in_reset()) gap--;
      next_edge();
    end

    `uvm_info("APB_DRIVE", tr.convert2string(), UVM_HIGH)
    vif.psel   <= 1'b1;
    vif.pwrite <= tr.write;
    vif.paddr  <= tr.addr[APB_AW-1:0];
    vif.pwdata <= tr.wdata[APB_DW-1:0];
`ifndef KIRIMA_APB3
    vif.pstrb  <= tr.strb[APB_BYTES-1:0];
    vif.pprot  <= tr.prot;
`endif
    next_edge();
    tr.setup_cycle = vif.cb.cycle;

    if (!in_reset()) begin
      vif.penable <= 1'b1;
      access(tr);
    end
    tr.end_cycle = vif.cb.cycle;

    if (in_reset()) begin
      tr.was_reset = 1'b1;
      clear_bus();
    end
    else if (tr.timed_out) give_up(tr);
    else begin
      // The other signals keep their values: they have no meaning without psel.
      vif.psel    <= 1'b0;
      vif.penable <= 1'b0;
    end
  endtask

  // Waits for pready, for a reset, or for the limit.
  protected task access(apb_item tr);
    forever begin
      next_edge();
      if (in_reset()) return;
      if (vif.cb.pready === 1'b1) begin
        tr.slverr      = vif.cb.pslverr;
        tr.rdata       = tr.write ? '0 : vif.cb.prdata;
        tr.has_unknown = $isunknown(vif.cb.pslverr) ||
                         (!tr.write && vif.cb.pslverr === 1'b0 && $isunknown(vif.cb.prdata));
        return;
      end
      tr.wait_states++;   // an unknown pready counts as a wait state; the monitor reports it
      if (tr.wait_states > cfg.max_wait_states) begin
        tr.timed_out = 1'b1;
        return;
      end
    end
  endtask

  // APB has no way to end a transfer without pready, so this breaks the protocol, and the next item can go on.
  // The assertions are off for that one cycle: the error is reported here already.
  protected task give_up(apb_item tr);
    automatic bit checks_on = vif.checks_on;
    `uvm_error("APB_LIMIT", $sformatf("gave up after %0d wait states: %s", tr.wait_states, tr.convert2string()))
    vif.checks_on = 1'b0;
    clear_bus();
    next_edge();
    vif.checks_on = checks_on;
  endtask

endclass
