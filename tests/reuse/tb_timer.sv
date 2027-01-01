// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A register test of the timer with the shared parts alone: the APB agent, the generated register model,
// tb_util_pkg and clk_rst_if. Nothing of the example is compiled here.
package timer_test_pkg;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  import timer_reg_pkg::*;
  import tb_util_pkg::*;
  `include "uvm_macros.svh"

  class t_timer_regs extends uvm_test;
    `uvm_component_utils(t_timer_regs)

    virtual clk_rst_if clk_rst;
    apb_cfg            cfg;
    apb_agent          agent;
    timer_reg_block    regs;
    apb_reg_adapter    adapter;
    tb_reg_ops         ops;
    tb_goals           goals;
    uvm_tlm_analysis_fifo #(apb_item) seen;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      cfg = apb_cfg::type_id::create("cfg");
      if (!uvm_config_db#(virtual clk_rst_if)::get(this, "", "clk_rst", clk_rst) || !uvm_config_db#(virtual apb_if)::get(this, "", "apb", cfg.vif))
        `uvm_fatal("CFG", "tb_timer did not give every interface")
      uvm_config_db#(apb_cfg)::set(this, "agent", "cfg", cfg);
      agent = apb_agent::type_id::create("agent", this);
      regs = timer_reg_block::type_id::create("regs");
      regs.build();
      regs.exclude_from_bit_bash();
      adapter = apb_reg_adapter::type_id::create("adapter");
      adapter.supports_byte_enable = 1'b0;
      ops = tb_reg_ops::type_id::create("ops");
      goals = tb_goals::type_id::create("goals");
      seen = new("seen", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      agent.ap.connect(seen.analysis_export);
      regs.default_map.set_sequencer(agent.sequencer, adapter);
      regs.default_map.set_auto_predict(1);
    endfunction

    virtual task run_phase(uvm_phase phase);
      uvm_reg_hw_reset_seq reset_values = uvm_reg_hw_reset_seq::type_id::create("reset_values");
      uvm_reg_bit_bash_seq bits = uvm_reg_bit_bash_seq::type_id::create("bits");
      bit [31:0] periods;
      phase.raise_objection(this);
      goals.need("a write outside the limits is refused"); goals.need("a period has ended"); goals.need("a write of 1 clears EXPIRED");
      clk_rst.reset(4);
      regs.reset();
      reset_values.model = regs; reset_values.start(null);
      bits.model = regs; bits.start(null);
      seen.flush();
      ops.write(regs.CTRL, 0);
      // The limits of PERIOD
      cfg.err_mode = APB_ERR_EXPECTED;
      ops.write(regs.PERIOD, 0, 1'b1);
      cfg.err_mode = APB_ERR_UNEXPECTED;
      ops.write(regs.PERIOD, 10);
      if (regs.PERIOD.get_mirrored_value() !== 10)
        `uvm_error("REG_MIRROR", "successful PERIOD write did not predict 10")
      ops.check(regs.PERIOD, 10);
      ops.write(regs.CTRL, 1);
      cfg.err_mode = APB_ERR_EXPECTED;
      ops.write(regs.PERIOD, 20, 1'b1);
      if (regs.PERIOD.get_mirrored_value() !== 10)
        `uvm_error("REG_MIRROR", "refused PERIOD write changed the mirror")
      cfg.err_mode = APB_ERR_UNEXPECTED;
      goals.hit("a write outside the limits is refused");
      clk_rst.wait_cycles(35);
      ops.write(regs.CTRL, 0);
      ops.read(regs.COUNT, periods);
      goals.hit("a period has ended", periods >= 3);
      ops.check(regs.STATUS, 1);
      ops.write(regs.STATUS, 0);
      ops.check(regs.STATUS, 1);
      ops.write(regs.STATUS, 1);
      ops.check(regs.STATUS, 0);
      goals.hit("a write of 1 clears EXPIRED");
      ops.check(regs.PERIOD, 10);
      phase.drop_objection(this);
    endtask

    virtual function void report_phase(uvm_phase phase);
      apb_item tr;
      int operations = 0, refused = 0;
      while (seen.try_get(tr)) begin
        operations++;
        if (!tr.completed() || tr.strb != (tr.write ? 4'hf : 4'h0))
          `uvm_error("REG_TRANSFER", tr.convert2string())
        if (tr.slverr) begin
          refused++;
          if (!tr.write || tr.addr != regs.PERIOD.get_address() || tr.wdata != (refused == 1 ? 0 : 20))
            `uvm_error("REG_REFUSED", tr.convert2string())
        end
      end
      if (operations != ops.operations || refused != 2)
        `uvm_error("REG_ACCOUNT", $sformatf("observed %0d of %0d operations, %0d refused",
                                          operations, ops.operations, refused))
      ops.report();
      goals.report();
    endfunction
  endclass
endpackage

module tb_timer;
  import uvm_pkg::*;
  import timer_test_pkg::*;

  clk_rst_if clk_rst ();
  wire clk = clk_rst.clk, rst_n = clk_rst.rst_n;
  apb_if apb (.clk, .rst_n);

  timer u_dut (
    .clk, .rst_n, .paddr(apb.paddr[7:0]), .psel(apb.psel), .penable(apb.penable), .pwrite(apb.pwrite), .pwdata(apb.pwdata), .pstrb(apb.pstrb),
    .pready(apb.pready), .prdata(apb.prdata), .pslverr(apb.pslverr), .irq());

  initial begin
    uvm_config_db#(virtual clk_rst_if)::set(null, "uvm_test_top", "clk_rst", clk_rst);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "apb", apb);
    run_test();
  end
endmodule
