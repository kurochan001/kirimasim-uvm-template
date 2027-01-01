// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Profile checks use a handwritten completer. The expected widths and external
// pins are independent of the constants in apb_profile_pkg.
module tb;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  `include "uvm_macros.svh"
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  apb_if bus (.clk, .rst_n);

`ifdef KIRIMA_APB4_8
  localparam int AW = 16, DW = 8;
`elsif KIRIMA_APB4_16
  localparam int AW = 16, DW = 16;
`else
  localparam int AW = 32, DW = 32;
`endif
  localparam int BYTES = DW / 8;
  localparam bit [31:0] LAST = AW == 16 ? 32'hffff : 32'hffff_ffff;
  localparam bit [31:0] TOP = LAST - BYTES + 1;
  localparam bit [31:0] DATA = DW == 8 ? 32'hff : DW == 16 ? 32'hffff : 32'hffff_ffff;
  localparam bit [3:0] FULL = DW == 8 ? 4'h1 : DW == 16 ? 4'h3 : 4'hf;
`ifdef KIRIMA_APB3
  localparam bit LEGACY = 1;
  // No PSTRB or PPROT connection to this completer.
  wire [BYTES-1:0] enables = bus.pwrite ? '1 : '0;
`else
  localparam bit LEGACY = 0;
  wire [BYTES-1:0] enables = bus.pstrb;
`endif

  bit [7:0] memory [bit [31:0]];
  int setups, completions, ordinary_waits = 1, remaining;
  bit inject_error;
  int abort_after = -1;
  always @(negedge clk) begin
    if (abort_after != -1 && bus.psel && bus.penable) begin
      if (abort_after == 0) rst_n = 0;
      abort_after--;
    end else if (!rst_n && setups > 0) rst_n = 1;
  end
  bit [31:0] addresses[$];

  initial begin
    bus.pready = 0;
    bus.prdata = 0;
    bus.pslverr = 0;
    repeat (3) @(negedge clk);
    rst_n = 1;
    forever begin
      @(posedge clk);
      if (!rst_n || !bus.psel) begin
        bus.pready <= 0;
        bus.pslverr <= 0;
      end else if (!bus.penable) begin
        remaining = ordinary_waits;
        bus.pready <= remaining == 0;
        bus.pslverr <= inject_error;
        setups++;
        addresses.push_back(bus.paddr);
        for (int i = 0; i < BYTES; i++)
          bus.prdata[8*i +: 8] <= memory.exists(bus.paddr+i) ? memory[bus.paddr+i] : 0;
      end else begin
        if (bus.pready) begin
          completions++;
          if (bus.pwrite && !bus.pslverr)
            for (int i = 0; i < BYTES; i++)
              if (enables[i]) memory[bus.paddr+i] = bus.pwdata[8*i +: 8];
          bus.pready <= 0;
        end else begin
          remaining--;
          bus.pready <= remaining == 0;
        end
      end
    end
  end

  class reject_report extends uvm_report_catcher;
    int count, limits;
    function new();
      super.new("reject_report");
    endfunction
    function action_e catch();
      if (get_id() == "APB_PROFILE" && get_severity() == UVM_ERROR) begin
        count++;
        set_severity(UVM_INFO);
      end
      if (get_id() == "APB_LIMIT" && get_severity() == UVM_ERROR) begin
        limits++;
        set_severity(UVM_INFO);
      end
      return THROW;
    endfunction
  endclass

  class fixed_access extends apb_base_seq;
    apb_item tr;
    function new();
      super.new("fixed_access");
      tr = new("tr");
    endfunction
    task body();
      start_item(tr);
      finish_item(tr);
    endtask
  endclass

  class wide_reg extends uvm_reg;
    uvm_reg_field value_field;
    function new(string name);
      super.new(name, 32, UVM_NO_COVERAGE);
      value_field = new("value_field");
      value_field.configure(this, 32, 0, "RW", 0, 0, 1, 1, 1);
    endfunction
  endclass

  class wide_block extends uvm_reg_block;
    wide_reg word_reg;
    function new(string name);
      super.new(name, UVM_NO_COVERAGE);
      default_map = create_map("map", 0, BYTES, UVM_LITTLE_ENDIAN);
      word_reg = new("word_reg");
      word_reg.configure(this);
      default_map.add_reg(word_reg, 'h40, "RW");
      lock_model();
    endfunction
  endclass

  class t_apb_profiles extends uvm_test;
    `uvm_component_utils(t_apb_profiles)
    apb_agent agent;
    apb_cfg cfg;
    uvm_tlm_analysis_fifo #(apb_item) events;
    wide_block blk;
    apb_reg_adapter adapter;
    reject_report reports;
    int checks, observations;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      cfg = new("cfg");
      cfg.vif = bus;
      uvm_config_db #(apb_cfg)::set(this, "agent", "cfg", cfg);
      agent = apb_agent::type_id::create("agent", this);
      events = new("events", this);
      blk = new("blk");
      adapter = new("adapter");
      reports = new();
    endfunction

    function void connect_phase(uvm_phase phase);
      agent.ap.connect(events.analysis_export);
      blk.default_map.set_sequencer(agent.sequencer, adapter);
      blk.default_map.set_auto_predict(1);
      uvm_report_cb::add(agent.driver, reports);
    endfunction

    function void require_ok(bit ok, string reason);
      checks++;
      if (!ok) `uvm_error("PROFILE_TEST", reason)
    endfunction

    function void observe(bit wr, bit [31:0] addr, bit [31:0] data, bit [3:0] mask);
      apb_item t;
      if (!events.try_get(t)) begin
        require_ok(0, $sformatf("missing observation for %h", addr));
        return;
      end
      observations++;
      require_ok(t.completed() && !t.slverr && t.wait_states == 1 && t.write == wr && t.addr == addr,
                 {"control: ", t.convert2string()});
      require_ok(t.strb == mask && (!LEGACY || t.prot == 0) &&
                 (wr ? t.wdata : t.rdata) == data, $sformatf("wanted %h mask %h, got %s", data, mask, t.convert2string()));
    endfunction

    task write_one(bit [31:0] addr, bit [31:0] data, bit [3:0] mask, bit reject = 0);
      automatic int count = setups, errors = reports.count;
      automatic apb_write_seq seq = new();
      seq.addr = addr;
      seq.data = data;
      seq.strb = mask;
      seq.start(agent.sequencer);
      @(negedge clk);
      if (reject) begin
        require_ok(!seq.tr.completed() && seq.tr.rejected, {"not rejected: ", seq.tr.convert2string()});
        require_ok(reports.count == errors + 1 && count == setups && events.used() == 0, "rejected write reached pins");
      end else begin
        require_ok(seq.tr.completed() && setups == count + 1 && reports.count == errors, "missing write");
        observe(1, addr, data, mask);
      end
    endtask

    task read_one(bit [31:0] addr, bit [31:0] want);
      automatic apb_read_seq seq = new();
      seq.addr = addr;
      seq.start(agent.sequencer);
      @(negedge clk);
      require_ok(seq.tr.completed() && seq.data == want, $sformatf("read %h = %h, expected %h", addr, seq.data, want));
      observe(0, addr, want, 0);
    endtask

    task register_access();
      uvm_status_e status;
      uvm_reg_data_t data;
      uvm_reg_bus_op rw;
      apb_item tr;
      automatic bit [31:0] pattern = 32'h81a7_36de;
      automatic int first = setups;
      require_ok(adapter.supports_byte_enable == !LEGACY, "byte enable capability");
      blk.word_reg.write(status, pattern);
      @(negedge clk);
      require_ok(status == UVM_IS_OK && blk.word_reg.get_mirrored_value() == pattern, "register write and mirror");
      blk.word_reg.read(status, data);
      @(negedge clk);
      require_ok(status == UVM_IS_OK && data == pattern && blk.word_reg.get_mirrored_value() == pattern,
                 $sformatf("register read %h status %s", data, status.name()));
      require_ok(setups == first + 8/BYTES, "register beat count");
      for (int dir = 0; dir < 2; dir++)
        for (int offset = 0; offset < 4; offset += BYTES) begin
          require_ok(addresses[first++] == 'h40 + offset, "register map stride");
          observe(dir == 0, 'h40 + offset, (pattern >> (8*offset)) & DATA, dir == 0 ? FULL : 0);
        end
      rw.kind = UVM_WRITE;
      rw.addr = 64'h1_0000_0000;
      rw.data = 1;
      rw.byte_en = '1;
      require_ok($cast(tr, adapter.reg2bus(rw)), "adapter type");
      adapter.bus2reg(tr, rw);
      require_ok(tr.rejected && rw.status == UVM_NOT_OK, "register address truncated");
    endtask

    // Consecutive sequence starts exercise every idle and wait bin in both
    // directions. The last response is an error for each direction.
    task timing();
      fixed_access seq;
      apb_item t;
      int delays[4] = '{0, 1, 3, 8};
      cfg.err_mode = APB_ERR_TO_SEQ;
      for (int wr = 0; wr < 2; wr++) begin
        for (int k = 0; k < 8; k++) begin
          seq = new();
          seq.tr.addr = 'h80;
          seq.tr.write = wr;
          seq.tr.strb = wr ? FULL : 0;
          seq.tr.prot = LEGACY ? 0 : k;
          seq.tr.idle = k % 3;
          ordinary_waits = delays[k%4];
          inject_error = k == 7;
          seq.start(agent.sequencer);
          require_ok(seq.tr.completed() && seq.tr.wait_states == ordinary_waits && seq.tr.slverr == inject_error,
                     {"response timing: ", seq.tr.convert2string()});
        end
        @(negedge clk);
        for (int k = 0; k < 8; k++) begin
          if (!events.try_get(t)) begin
            require_ok(0, "missing timed transfer");
            return;
          end
          observations++;
          require_ok(t.write == wr && t.completed() && t.slverr == (k == 7) && t.wait_states == delays[k%4] &&
                     t.prot == (LEGACY ? 0 : k) && (!k || t.idle == k%3), {"observed timing: ", t.convert2string()});
        end
      end
      inject_error = 0;
      cfg.err_mode = APB_ERR_UNEXPECTED;
    endtask

    task interruptions();
      fixed_access seq;
      apb_item t;
      ordinary_waits = 4;
      for (int k = 0; k < 3; k++) begin
        seq = new();
        seq.tr.addr = 'h84;
        seq.tr.write = 1;
        seq.tr.strb = FULL;
        seq.tr.wdata = 'hcc;
        if (k == 2) cfg.max_wait_states = 1;
        else abort_after = k;
        seq.start(agent.sequencer);
        @(negedge clk);
        require_ok(!seq.tr.completed() && seq.tr.was_reset == (k < 2) && seq.tr.timed_out == (k == 2),
                   {"driver interruption: ", seq.tr.convert2string()});
        if (!events.try_get(t)) begin
          require_ok(0, "missing interrupted transfer");
          return;
        end
        observations++;
        require_ok(!t.completed() && t.was_reset == (k < 2) && t.timed_out == (k == 2) && t.wait_states == k,
                   {"observed interruption: ", t.convert2string()});
      end
      require_ok(reports.limits == 1, "one timeout");
      cfg.max_wait_states = 64;
      ordinary_waits = 1;
      read_one('h84, 0);
    endtask

    task run_phase(uvm_phase phase);
      apb_random_seq series;
      apb_item t;
      bit [31:0] expected, data;
      phase.raise_objection(this);
      $display("PART width and lanes:");
      require_ok($bits(bus.paddr) == AW && $bits(bus.pwdata) == DW && $bits(bus.prdata) == DW &&
                 $bits(bus.pstrb) == BYTES, "pin widths");
      expected = 32'h1234_5678 & DATA;
      write_one(TOP, expected, FULL);
      read_one(TOP, expected);
      if (!LEGACY) begin
        for (int mask = 0; mask <= FULL; mask++) begin
          data = (32'hd5e2_79b4 ^ (32'h1111_1111 * mask)) & DATA;
          write_one(TOP, data, mask);
          for (int i = 0; i < BYTES; i++)
            if (mask[i]) expected[8*i +: 8] = data[8*i +: 8];
          read_one(TOP, expected);
        end
      end
      $display("PART no silent truncation:");
      if (AW == 16) begin
        write_one(32'h10000, 1, FULL, 1);
        write_one(0, DATA + 1, FULL, 1);
        write_one(0, 0, FULL + 1, 1);
      end
      if (LEGACY) write_one(0, 32'h1234_5678, 4'h1, 1);
      read_one(0, 0);
      $display("PART register address stride:");
      register_access();
      $display("PART random sequence:");
      series = new();
      series.count = 20;
      series.start(agent.sequencer);
      @(negedge clk);
      require_ok(events.used() == series.count, "missing random transfers");
      while (events.try_get(t)) begin
        observations++;
        require_ok(t.completed() && t.addr <= LAST && t.addr % BYTES == 0 && t.wdata <= DATA &&
                   t.strb <= FULL && (!LEGACY || (t.prot == 0 && t.strb == (t.write ? FULL : 0))),
                   {"random transfer: ", t.convert2string()});
      end
      $display("PART timing and error:");
      timing();
      $display("PART reset and timeout:");
      interruptions();
      require_ok(setups == completions + 3 && observations == setups && !events.used(), "unbalanced transfer counts");
      $display("PROFILE aw=%0d dw=%0d apb3=%0d observations=%0d rejects=%0d", AW, DW, LEGACY, observations, reports.count);
      $display("CHECKS %0d", checks);
      phase.drop_objection(this);
    endtask
  endclass
  initial run_test();
endmodule
