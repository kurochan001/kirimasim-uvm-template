// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Handwritten target with a single data owner, independent of ahb_responder.
module tb;
  import uvm_pkg::*;
  import ahb_agent_pkg::*;
  `include "uvm_macros.svh"
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  ahb_if bus (.clk, .rst_n);
  assign bus.hsel = 1;
  assign bus.hreadyout = bus.hready;

`ifdef KIRIMA_AHB64
  localparam int DW = 64;
`else
  localparam int DW = 32;
`endif
  localparam int BYTES = DW / 8;
  typedef bit [DW-1:0] word_t;
  word_t words[bit [31:0]];
  bit busy, writing, fail;
  int waits, requested_waits;
  bit inject_error;
  bit [31:0] policy_addr;
  bit [31:0] addr;
  int size, accepted, completed, writes;
  longint unsigned cycles[$];
  bit [31:0] trace_addr[$];

  function automatic word_t peek(bit [31:0] a);
    automatic bit [31:0] base = a - (a % BYTES);
    return words.exists(base) ? words[base] : 0;
  endfunction

  always @(posedge clk) begin
    if (rst_n !== 1) begin
      busy = 0;
      bus.hready <= 1;
      bus.hresp <= 0;
      bus.hrdata <= 0;
    end else if (bus.hready) begin
      if (busy) begin
        completed++;
        if (writing && !fail) begin
          word_t merged;
          merged = peek(addr);
          for (int lane = 0; lane < BYTES; lane++)
            if (lane >= addr % BYTES && lane < addr % BYTES + (1 << size))
              merged[8*lane +: 8] = bus.hwdata[8*lane +: 8];
          words[addr - (addr % BYTES)] = merged;
          writes++;
        end
      end
      busy = bus.htrans == 2;
      if (busy) begin
        accepted++;
        cycles.push_back(bus.cycle);
        trace_addr.push_back(bus.haddr);
        addr = bus.haddr;
        writing = bus.hwrite;
        size = bus.hsize;
        waits = addr == policy_addr ? requested_waits : 0;
        fail = addr == policy_addr && inject_error;
        bus.hready <= waits == 0 && !fail;
        bus.hresp <= waits == 0 && fail;
        bus.hrdata <= peek(addr);
      end else begin
        bus.hready <= 1;
        bus.hresp <= 0;
      end
    end else if (waits != 0) begin
      waits--;
      bus.hready <= waits == 0 && !fail;
      bus.hresp <= waits == 0 && fail;
    end else begin
      bus.hready <= 1;
      bus.hresp <= 1;
    end
  end

  class expected_reports extends uvm_report_catcher;
    int invalid, stalled;
    function new();
      super.new("expected_reports");
    endfunction
    function action_e catch();
      if (get_severity() == UVM_ERROR) begin
        case (get_id())
          "AHB_REQUEST": begin invalid++; set_severity(UVM_INFO); end
          "AHB_STALL":   begin stalled++; set_severity(UVM_INFO); end
        endcase
      end
      return THROW;
    endfunction
  endclass

  class t_ahb_manager extends uvm_test;
    `uvm_component_utils(t_ahb_manager)
    ahb_agent manager;
    ahb_cfg cfg;
    uvm_tlm_analysis_fifo #(ahb_item) items;
    expected_reports reports;
    int checks, observed;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      cfg = new();
      cfg.vif = bus;
      cfg.is_active = UVM_ACTIVE;
      cfg.role = AHB_MANAGER;
      cfg.bus_view = 1;
      uvm_config_db #(ahb_cfg)::set(this, "manager", "cfg", cfg);
      manager = ahb_agent::type_id::create("manager", this);
      items = new("items", this);
      reports = new();
    endfunction

    function void connect_phase(uvm_phase phase);
      manager.ap.connect(items.analysis_export);
      uvm_report_cb::add(manager.driver, reports);
    endfunction

    function void require_ok(bit ok, string why);
      checks++;
      if (!ok) `uvm_error("AHB_MANAGER_TEST", $sformatf("cycle %0d: %s", bus.cycle, why))
    endfunction

    function void outcome(ahb_transfer_seq seq, int n, int index, int delay_count, bit err, bit [31:0] want);
      ahb_item seen, rsp, req;
      if (seq.responses.size() <= n || !items.try_get(seen)) begin
        require_ok(0, "missing driver response or observation");
        return;
      end
      observed++;
      req = seq.requests[n];
      rsp = seq.responses[n];
      require_ok(req.addr == trace_addr[index] && rsp.get_transaction_id() == req.get_transaction_id() &&
                 rsp.addr === req.addr && rsp.write === req.write && rsp.size === req.size, "wrong response ID");
      require_ok(rsp.accepted && rsp.completed() && rsp.okay() == !err && rsp.resp === err &&
                 rsp.start_cycle == cycles[index] && rsp.end_cycle == cycles[index] + 1 + delay_count + err &&
                 rsp.wait_states == delay_count, {"timing or status: ", rsp.convert2string()});
      require_ok(seen.completed() && seen.addr === req.addr && seen.write === req.write &&
                 seen.start_cycle == rsp.start_cycle && seen.end_cycle == rsp.end_cycle &&
                 seen.wait_states == delay_count && seen.resp === err, {"monitor: ", seen.convert2string()});
      if (!err) require_ok(rsp.data === want && seen.data === want, $sformatf("data expected %h got %h/%h",
                                                                           want, rsp.data, seen.data));
    endfunction

    task stream();
      automatic ahb_transfer_seq seq = new();
      automatic int first = accepted;
      seq.add('h10, 1, 'h1234_5678);
      seq.add('h10);
      seq.add('h410, 1, 'h8765_4321);
      seq.add('h13, 1, 'h9900_0000, 0);
      seq.add('h12, 1, 'h55aa_0000, 1);
      seq.add('h410);
      seq.add('h10);
      seq.start(manager.sequencer);
      @(negedge clk);
      require_ok(accepted == first + 7 && seq.responses.size() == 7 && items.used() == 7, "seven transfers");
      for (int k = 1; k < 7; k++) require_ok(cycles[first+k] == cycles[first+k-1]+1, "pipeline bubble");
      outcome(seq, 0, first,   0, 0, 'h1234_5678);
      outcome(seq, 1, first+1, 0, 0, 'h1234_5678);
      outcome(seq, 2, first+2, 0, 0, 'h8765_4321);
      outcome(seq, 3, first+3, 0, 0, 'h9900_0000);
      outcome(seq, 4, first+4, 0, 0, 'h55aa_0000);
      outcome(seq, 5, first+5, 0, 0, 'h8765_4321);
      outcome(seq, 6, first+6, 0, 0, 'h55aa_5678);
    endtask

    task matrix(bit bank);
      int delays[3] = '{0, 1, 4};
      int first, old_writes, delay_count;
      bit [31:0] expected, next_data, value, follow;
      ahb_transfer_seq seq;
      policy_addr = bank ? 'h420 : 'h20;
      follow = bank ? 'h10 : 'h410;
      expected = bank ? 32'h4422_1177 : 32'h3366_8899;
      words[policy_addr] = expected;
      next_data = bank ? 'h55aa_5678 : 'h8765_4321;
      for (int wr = 0; wr < 2; wr++) for (int k = 0; k < 3; k++) for (int e = 0; e < 2; e++) begin
        delay_count = delays[k];
        requested_waits = delay_count;
        inject_error = e;
        first = accepted;
        old_writes = writes;
        value = 'haabb_0000 + k*2 + e;
        seq = new();
        seq.add(policy_addr, wr, value);
        seq.add(follow);
        seq.start(manager.sequencer);
        @(negedge clk);
        if (wr && !e) expected = value;
        require_ok(accepted == first + 2 && seq.responses.size() == 2 && items.used() == 2, "two outcomes");
        require_ok(cycles[first+1] == cycles[first] + delay_count + 1 + e, "wrong acceptance after a stall");
        require_ok(peek(policy_addr) == expected && writes == old_writes + (wr && !e), "bad memory effect");
        outcome(seq, 0, first, delay_count, e, expected);
        outcome(seq, 1, first+1, 0, 0, next_data);
      end
      inject_error = 0;
      requested_waits = 0;
    endtask

    task abort_pair(bit during_error);
      ahb_item t;
      automatic ahb_transfer_seq seq = new();
      automatic int first = accepted;
      automatic int old_writes = writes;
      policy_addr = 'h30;
      requested_waits = during_error ? 0 : 8;
      inject_error = during_error;
      cfg.max_stall_cycles = 1;
      seq.add('h30, 1, 'hdeaf_1234);
      seq.add('h430, 1, 'hbbbb_5555);
      fork
        seq.start(manager.sequencer);
        begin
          do @(negedge clk); while (!busy || addr != 'h30);
          repeat (during_error ? 1 : 2) @(negedge clk);
          require_ok(bus.haddr == 'h430 && bus.htrans == 2 && writes == old_writes && !items.used(),
                     "watchdog must leave both phases pending");
          rst_n = 0;
          repeat (2) @(negedge clk);
          rst_n = 1;
          @(negedge clk);
        end
      join
      require_ok(accepted == first + 1 && writes == old_writes && seq.responses.size() == 2, "reset accounting");
      for (int i = 0; i < seq.responses.size(); i++) begin
        t = seq.responses[i];
        require_ok(t.accepted == (i == 0) && t.was_reset && !t.completed() && t.addr == seq.requests[i].addr,
                   {"aborted response: ", t.convert2string()});
      end
      require_ok(items.used() == 1, "observer must see only the accepted request");
      if (items.try_get(t)) begin
        observed++;
        require_ok(t.was_reset && t.accepted && !t.completed() && t.addr == 'h30 &&
                   t.wait_states == (during_error ? 0 : 2), {"monitor reset: ", t.convert2string()});
      end
      require_ok(reports.stalled == 1, "one watchdog diagnostic");
      cfg.max_stall_cycles = 0;
      requested_waits = 0;
      inject_error = 0;
      seq = new();
      seq.add('h30);
      seq.start(manager.sequencer);
      @(negedge clk);
      outcome(seq, 0, first+1, 0, 0, 0);
    endtask

    task rejected();
      uvm_reg_bus_op rw;
      ahb_item item;
      automatic ahb_reg_adapter adapter = new();
      automatic ahb_transfer_seq seq = new();
      automatic int first = accepted;
      seq.add(1, 1, 32'h11, 1);
      seq.add(0, 1, 32'h22, 3);
      seq.add(0, 1, 32'h33);
      seq.requests[2].locked = 1;
      seq.add(0, 1, 32'h44);
      seq.requests[3].data[31] = 'x;
      rw.kind = UVM_WRITE;
      rw.n_bits = 32;
      rw.addr = 'h40;
      rw.byte_en = 'h5;
      rw.data = 'h55;
      require_ok($cast(item, adapter.reg2bus(rw)), "adapter type");
      seq.requests.push_back(item);
      rw.byte_en = '1;
      rw.addr = 64'h1_0000_0040;
      require_ok($cast(item, adapter.reg2bus(rw)), "adapter type");
      seq.requests.push_back(item);
      seq.start(manager.sequencer);
      @(negedge clk);
      require_ok(accepted == first && reports.invalid == 6 && seq.responses.size() == 6 && !items.used(),
                 "rejected requests must not reach the bus");
      foreach (seq.responses[i]) begin
        item = seq.responses[i];
        adapter.bus2reg(item, rw);
        require_ok(item.invalid && !item.accepted && !item.completed() && rw.status == UVM_NOT_OK,
                   {"invalid response: ", item.convert2string()});
      end
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      $display("PART consecutive addresses:");
      repeat (3) @(negedge clk);
      rst_n = 1;
      stream();
      $display("PART both targets and every response:");
      matrix(0);
      matrix(1);
      $display("PART reset with a pending and offered transfer:");
      abort_pair(0);
      abort_pair(1);
      $display("PART reject unrepresentable requests:");
      rejected();
      require_ok(accepted == 59 && completed == 57 && observed == accepted && !items.used() && !busy,
                 $sformatf("accepted=%0d completed=%0d observed=%0d", accepted, completed, observed));
      $display("CHECKS %0d", checks);
      phase.drop_objection(this);
    endtask
  endclass

  `include "tb_ahb_ral.svh"
  initial run_test();
endmodule
