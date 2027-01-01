// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Rebuilds each transfer from the bus alone and publishes it on ap when it has ended.
// A transfer that a reset or the limit of wait states ended is published as well, with its mark.
class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  apb_cfg                    cfg;
  virtual apb_if                vif;
  uvm_analysis_port #(apb_item) ap;

  protected apb_item     tr;     // the open transfer, or null
  protected int unsigned idle;   // idle cycles since the last transfer or reset

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  task run_phase(uvm_phase phase);
    vif = cfg.vif;
    forever begin
      @(vif.cb);
      if (vif.cb.rst_n !== 1'b1) reset_edge();
      else begin
        if (tr != null) access_edge();
        else            idle_edge();
      end
    end
  endtask

  // Reports X or Z, and marks the item, whose two-state copy shows 0 there.
  protected function void unknown(string what);
    if (tr != null) tr.has_unknown = 1'b1;
    if (cfg.checks_on) `uvm_error("APB_UNKNOWN", $sformatf("%s is X or Z in cycle %0d", what, vif.cb.cycle))
  endfunction

  protected function void publish();
    `uvm_info("APB_SEEN", tr.convert2string(), UVM_HIGH)
    ap.write(tr);
    tr   = null;
    idle = 0;
  endfunction

  protected function void reset_edge();
    idle = 0;
    if (tr == null) return;
    tr.was_reset = 1'b1;
    tr.end_cycle = vif.cb.cycle;
    publish();
  endfunction

  // No transfer is open: this edge sees an idle cycle or a setup phase.
  protected function void idle_edge();
    if ($isunknown(vif.cb.psel)) unknown("psel");
    if (vif.cb.psel !== 1'b1) begin
      idle++;
      return;
    end

    tr = apb_item::type_id::create("tr");
    tr.idle        = idle;
    tr.setup_cycle = vif.cb.cycle;
    if ($isunknown(vif.cb.penable)) unknown("penable");
    if ($isunknown(vif.cb.pwrite))  unknown("pwrite");
    if ($isunknown(vif.cb.paddr))   unknown("paddr");
    if ($isunknown(vif.cb.pstrb))   unknown("pstrb");
    if ($isunknown(vif.cb.pprot))   unknown("pprot");
    for (int i = 0; i < APB_BYTES; i++)
      if (vif.cb.pwrite === 1'b1 && vif.cb.pstrb[i] === 1'b1 && $isunknown(vif.cb.pwdata[8*i+:8]))
        unknown($sformatf("byte lane %0d of pwdata", i));
    tr.write = vif.cb.pwrite;
    tr.addr  = vif.cb.paddr;
    tr.strb  = vif.cb.pstrb;
    tr.prot  = vif.cb.pprot;
    tr.wdata = tr.write ? vif.cb.pwdata : '0;
  endfunction

  // A transfer is open: this edge sees its access phase.
  protected function void access_edge();
    if (vif.cb.psel !== 1'b1 || vif.cb.penable !== 1'b1) begin
      broken_off();
      return;
    end
    tr.end_cycle = vif.cb.cycle;

    if (vif.cb.pready === 1'b1) begin
      if ($isunknown(vif.cb.pslverr)) unknown("pslverr");
      // After an error response the data has no meaning.
      if (!tr.write && vif.cb.pslverr === 1'b0 && $isunknown(vif.cb.prdata)) unknown("prdata");
      tr.slverr = vif.cb.pslverr;
      tr.rdata  = tr.write ? '0 : vif.cb.prdata;
      if (cfg.checks_on && !tr.has_unknown) check_response();
      publish();
      return;
    end

    if ($isunknown(vif.cb.pready)) unknown("pready");
    tr.wait_states++;
    if (tr.wait_states > cfg.max_wait_states && !tr.timed_out) begin
      tr.timed_out = 1'b1;
      // An active requester reports its own limit and gives up.
      if (cfg.checks_on && (cfg.is_active == UVM_PASSIVE || cfg.role == APB_COMPLETER))
        `uvm_error("APB_LIMIT", $sformatf("more than %0d wait states: %s", cfg.max_wait_states, tr.convert2string()))
    end
  endfunction

  // The requester ended the transfer itself. After the limit that is the driver giving up.
  protected function void broken_off();
    if (tr.timed_out) publish();
    else begin
      if (cfg.checks_on)
        `uvm_error("APB_BROKEN", $sformatf("ended in cycle %0d without pready: %s", vif.cb.cycle, tr.convert2string()))
      tr   = null;
      idle = 0;
    end
    idle_edge();   // the same edge may see the next setup phase
  endfunction

  protected function void check_response();
    if (tr.slverr && cfg.err_mode == APB_ERR_UNEXPECTED)
      `uvm_error("APB_RESPONSE", {"unexpected error response: ", tr.convert2string()})
    if (!tr.slverr && cfg.err_mode == APB_ERR_EXPECTED)
      `uvm_error("APB_RESPONSE", {"no error response where one is expected: ", tr.convert2string()})
  endfunction

  function void check_phase(uvm_phase phase);
    if (tr != null && cfg.checks_on) `uvm_error("APB_OPEN", {"the test ended in a transfer: ", tr.convert2string()})
  endfunction

endclass
