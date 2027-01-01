// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Self-test of the APB agent. The completer below writes its own record of the bus, and the test compares
// the record with the items of two monitors and of the driver. An error that a part provokes is caught and
// counted, so every error in the log is a failure.

package apb_record_pkg;

  typedef struct {
    bit          write;
    bit [31:0]   addr;
    bit [31:0]   wdata;
    bit [3:0]    strb;
    bit [2:0]    prot;
    bit [31:0]   rdata;
    bit          slverr;
    int unsigned wait_states;
    bit          was_reset;
    bit          abandoned;
    int unsigned setup_cycle;
    int unsigned end_cycle;
    int unsigned idle;          // idle cycles since the last transfer or reset
    bit          after_reset;   // a reset came since the last transfer
  } record_t;

  typedef enum {NOTHING, DATA, READY, ERROR} unknown_e;   // which part of the response is X

endpackage

// A memory of 16 words with byte strobes. An address outside gives an error response.
module apb_memory (apb_if bus);
  import apb_record_pkg::*;

  int          force_waits = -1;     // wait states of each transfer, or -1 for random ones
  unknown_e    unknown = NOTHING;

  bit [31:0]   words[16];
  record_t     log[$];
  record_t     now;                  // the open transfer
  bit          open = 1'b0;
  int          left;                 // wait states still to give
  int unsigned cycle = 0;            // its own count, not that of the interface
  int unsigned idle = 0;
  bit          after_reset = 1'b1;

  function automatic void take_request();
    now.write = bus.pwrite;
    now.addr  = bus.paddr;
    now.wdata = bus.pwrite ? bus.pwdata : 32'h0;
    now.strb  = bus.pstrb;
    now.prot  = bus.pprot;
  endfunction

  // The response is unknown except in the cycle where it counts, so that an early or late sample shows.
  task respond();
    bus.pready <= (left == 0) ? 1'b1 : (unknown == READY) ? 1'bx : 1'b0;
    if (left == 0) begin
      now.slverr = (now.addr >= 64);
      now.rdata  = (now.write || now.slverr) ? 32'h0 : words[now.addr[5:2]];
      if (unknown != ERROR) bus.pslverr <= now.slverr;
      if (!now.write && !now.slverr && unknown != DATA) bus.prdata <= now.rdata;
    end
  endtask

  function automatic void close();
    if (now.was_reset || now.abandoned) begin   // the response was prepared and not taken
      now.slverr = 1'b0;
      now.rdata  = 32'h0;
    end
    log.push_back(now);
    open        = 1'b0;
    idle        = 0;
    after_reset = 1'b0;
  endfunction

  always @(posedge bus.clk) begin
    bus.pready  <= 1'bx;
    bus.prdata  <= 32'hx;
    bus.pslverr <= 1'bx;

    if (bus.rst_n !== 1'b1) begin
      if (open) begin
        now.was_reset = 1'b1;
        now.end_cycle = cycle;
        close();
      end
      idle        = 0;
      after_reset = 1'b1;
    end
    else begin
      if (!open && bus.psel !== 1'b1) idle++;
      if (open) begin
        if (bus.psel !== 1'b1 || bus.penable !== 1'b1) begin
          now.abandoned = 1'b1;
          close();
          if (bus.psel !== 1'b1) idle++;
        end
        else begin
          now.end_cycle = cycle;
          if (bus.pready === 1'b1) begin
            // The monitor takes the request in the setup phase, the memory here: they agree if it was stable.
            take_request();
            if (now.write && !now.slverr)
              for (int i = 0; i < 4; i++) if (now.strb[i]) words[now.addr[5:2]][8*i+:8] = now.wdata[8*i+:8];
            close();
          end
          else begin
            now.wait_states++;
            left--;
            respond();
          end
        end
      end
      if (!open && bus.psel === 1'b1 && bus.penable !== 1'b1) begin
        now = '{default: 0};
        take_request();
        now.setup_cycle = cycle;
        now.idle        = idle;
        now.after_reset = after_reset;
        open = 1'b1;
        if (force_waits >= 0)           left = force_waits;
        else if ($urandom_range(2) == 0) left = $urandom_range(10, 1);
        else                            left = 0;
        respond();
      end
    end
    cycle++;
  end

endmodule

module tb;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import apb_agent_pkg::*;
  import apb_record_pkg::*;

  logic clk   = 1'b0;
  logic rst_n = 1'b0;
  int   checks = 0;
  always #5 clk = ~clk;

  apb_if     bus (.clk, .rst_n);
  apb_if     silent (.clk, .rst_n);   // nobody drives it, so everything on it is X
  apb_memory mem (.bus);

  // Keeps every item of one source.
  class apb_listener extends uvm_subscriber #(apb_item);
    `uvm_component_utils(apb_listener)
    apb_item items[$];
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void write(apb_item t);
      items.push_back(t);
    endfunction
  endclass

  // Turns the errors that a part provokes into notes, and counts them.
  class expected_errors extends uvm_report_catcher;
    int due[string];
    function new(string name = "expected_errors");
      super.new(name);
    endfunction
    function action_e catch();
      if (get_severity() == UVM_ERROR && due.exists(get_id()) && due[get_id()] > 0) begin
        due[get_id()]--;
        set_severity(UVM_INFO);
        set_message({"(expected error) ", get_message()});
      end
      return THROW;
    endfunction
  endclass

  // Count actual field predictions, including repeated writes of the same value.
  class prediction_log extends uvm_reg_cbs;
    int unsigned count;
    function new();
      super.new("prediction_log");
    endfunction

    virtual function void post_predict(input uvm_reg_field fld, input uvm_reg_data_t previous,
                                       inout uvm_reg_data_t value, input uvm_predict_e kind,
                                       input uvm_door_e path, input uvm_reg_map map);
      count++;
    endfunction
  endclass

  class word_reg extends uvm_reg;
    `uvm_object_utils(word_reg)
    rand uvm_reg_field field;
    int unsigned       width = 32;
    int unsigned       lsb = 0;
    prediction_log predictions;

    function new(string name = "word_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      field = uvm_reg_field::type_id::create("field");
      field.configure(this, width, lsb, "RW", 0, 0, 1, 1, 1);
      predictions = new();
      uvm_reg_field_cb::add(field, predictions);
    endfunction
  endclass

  class word_block extends uvm_reg_block;
    `uvm_object_utils(word_block)
    rand word_reg inside_reg, byte_reg, outside_reg, upper_reg;
    function new(string name = "word_block");
      super.new(name, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      default_map = create_map("map", 0, 4, UVM_LITTLE_ENDIAN);
      inside_reg  = word_reg::type_id::create("inside_reg");
      byte_reg    = word_reg::type_id::create("byte_reg");
      outside_reg = word_reg::type_id::create("outside_reg");
      byte_reg.width = 8;
      upper_reg = word_reg::type_id::create("upper_reg");
      upper_reg.width = 8;
      upper_reg.lsb = 8;
      upper_reg.configure(this);
      upper_reg.build();
      default_map.add_reg(upper_reg, 32'h10);
      inside_reg.configure(this);
      byte_reg.configure(this);
      outside_reg.configure(this);
      inside_reg.build();
      byte_reg.build();
      outside_reg.build();
      default_map.add_reg(inside_reg, 32'h8);
      default_map.add_reg(byte_reg, 32'hc);
      default_map.add_reg(outside_reg, 32'h100);
      lock_model();
    endfunction
  endclass

  virtual class apb_test_base extends uvm_test;
    apb_cfg         cfg, passive_cfg, silent_cfg;
    apb_agent       agent, passive, unchecked;
    apb_listener    seen, seen_passive, driven;
    expected_errors errors;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      cfg = apb_cfg::type_id::create("cfg");
      cfg.vif = bus;
      cfg.err_mode = APB_ERR_TO_SEQ;
      passive_cfg = apb_cfg::type_id::create("passive_cfg");
      passive_cfg.vif = bus;
      passive_cfg.is_active = UVM_PASSIVE;
      passive_cfg.coverage_on = 1'b0;
      passive_cfg.err_mode = APB_ERR_TO_SEQ;
      uvm_config_db #(apb_cfg)::set(this, "agent", "cfg", cfg);
      uvm_config_db #(apb_cfg)::set(this, "passive", "cfg", passive_cfg);
      silent_cfg = apb_cfg::type_id::create("silent_cfg");
      silent_cfg.vif = silent;
      silent_cfg.is_active = UVM_PASSIVE;
      silent_cfg.checks_on = 1'b0;   // neither the monitor nor the assertions may report the X
      uvm_config_db #(apb_cfg)::set(this, "unchecked", "cfg", silent_cfg);
      unchecked    = apb_agent::type_id::create("unchecked", this);
      agent        = apb_agent::type_id::create("agent", this);
      passive      = apb_agent::type_id::create("passive", this);
      seen         = apb_listener::type_id::create("seen", this);
      seen_passive = apb_listener::type_id::create("seen_passive", this);
      driven       = apb_listener::type_id::create("driven", this);
      errors       = new();
      uvm_report_cb::add(null, errors);
      uvm_root::get().set_timeout(900us);   // a hang ends here, before the limit of the simulator
    endfunction

    function void connect_phase(uvm_phase phase);
      agent.ap.connect(seen.analysis_export);
      passive.ap.connect(seen_passive.analysis_export);
      agent.driver.rsp_port.connect(driven.analysis_export);
    endfunction

    function void expect_that(bit ok, string what);
      checks++;
      if (!ok) `uvm_error("SELF_TEST", {"not so: ", what})
    endfunction

    function void start_part(string name);
      $display("PART %s:", name);
    endfunction

    // The errors due must have come by the end of the part that provokes them.
    task end_part();
      repeat (2) @(bus.cb);
      foreach (errors.due[id])
        expect_that(errors.due[id] == 0, $sformatf("every expected error %s came (%0d missing)", id, errors.due[id]));
      errors.due.delete();
    endtask

    task write_word(bit [31:0] addr, bit [31:0] data, output apb_item tr, input bit [3:0] strb = 4'hf);
      automatic apb_write_seq seq = apb_write_seq::type_id::create("seq");
      seq.addr = addr;
      seq.data = data;
      seq.strb = strb;
      seq.start(agent.sequencer);
      tr = seq.tr;
    endtask

    task read_word(bit [31:0] addr, output apb_item tr);
      automatic apb_read_seq seq = apb_read_seq::type_id::create("seq");
      seq.addr = addr;
      seq.start(agent.sequencer);
      tr = seq.tr;
      expect_that(seq.data == tr.rdata, "the read sequence returns the data of its item");
    endtask

    task pulse_reset(int cycles);
      rst_n <= 1'b0;
      repeat (cycles) @(posedge clk);
      rst_n <= 1'b1;
    endtask
  endclass

  class t_apb extends apb_test_base;
    `uvm_component_utils(t_apb)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task series(int unsigned count, bit [31:0] last_addr, int unsigned max_idle = 4);
      automatic apb_random_seq seq = apb_random_seq::type_id::create("seq");
      seq.count     = count;
      seq.last_addr = last_addr;
      seq.max_idle  = max_idle;
      seq.start(agent.sequencer);
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      fork
        begin   // the reset is the test's, so the first item must wait for its end
          repeat (3) @(posedge clk);
          rst_n <= 1'b1;
        end
      join_none
      words();
      random_series();
      no_idle_cycles();
      resets();
      limit();
      responses();
      unknown_responses();
      unknown_requests();
      broken_off();
      registers();
      byte_effects();
      rollover();
      open_end();
      phase.drop_objection(this);
    endtask

    task words();
      apb_item tr;
      start_part("words and strobes");
      for (int i = 0; i < 16; i++) write_word(4 * i, 32'h1111_1111 * i, tr);
      expect_that(mem.log[0].setup_cycle > 3, "the first transfer waited for the end of the reset");
      for (int i = 0; i < 16; i++) begin
        read_word(4 * i, tr);
        expect_that(tr.completed() && !tr.slverr && tr.rdata == 32'h1111_1111 * i, "each word reads back");
      end
      write_word(32'h3c, 32'haabb_ccdd, tr, 4'b0110);
      read_word(32'h3c, tr);
      expect_that(tr.rdata == 32'hffbb_ccff, "only the bytes with a strobe change");
      read_word(32'h40, tr);
      expect_that(tr.slverr, "an address outside gives an error response");
      end_part();
    endtask

    task random_series();
      automatic int errors_seen = 0, waited = 0, first = mem.log.size();
      start_part("random series");
      series(300, 32'h4f);
      for (int i = first; i < mem.log.size(); i++) begin
        errors_seen += mem.log[i].slverr;
        waited      += (mem.log[i].wait_states != 0);
      end
      expect_that(mem.log.size() - first == 300, "the memory saw 300 transfers");
      expect_that(errors_seen > 10 && waited > 10 && waited < 290, "the series has errors, waits and no waits");
      end_part();
    endtask

    task no_idle_cycles();
      automatic int first = mem.log.size();
      start_part("no idle cycles");
      mem.force_waits = 0;
      series(20, 32'h3f, 0);
      expect_that(mem.log.size() - first == 20, "the memory saw 20 transfers");
      for (int i = first + 1; i < mem.log.size(); i++)
        expect_that(mem.log[i].setup_cycle == mem.log[i-1].end_cycle + 1, "a transfer follows without an idle cycle");
      mem.force_waits = -1;
      end_part();
    endtask

    // Each reset strikes another moment: a wait state, the setup phase, the first edge of the setup phase, idle.
    task resets();
      automatic int first = mem.log.size(), in_wait = 0, in_setup = 0, resets_seen = 0, driven_resets = 0;
      automatic int first_driven = driven.items.size();
      start_part("resets");
      mem.force_waits = 5;
      fork
        series(12, 32'h3f);
        begin
          for (int length = 1; length <= 4; length += 3) begin   // one cycle, then four
            do @(posedge clk); while (!(bus.psel && bus.penable && bus.pready === 1'b0));
            pulse_reset(length);
            do @(posedge clk); while (!(bus.psel && !bus.penable));
            pulse_reset(length);
            @(posedge clk);
            @(posedge bus.psel);   // just after an edge, so the next edge sees the setup phase and the reset
            pulse_reset(length);
          end
        end
      join
      pulse_reset(2);   // idle
      mem.force_waits = -1;
      for (int i = first; i < mem.log.size(); i++) if (mem.log[i].was_reset) begin
        resets_seen++;
        if (mem.log[i].wait_states != 0) in_wait++;
        else                             in_setup++;
      end
      for (int i = first_driven; i < driven.items.size(); i++) driven_resets += driven.items[i].was_reset;
      expect_that(in_wait == 2 && in_setup == 2, "the memory saw two resets in a wait and two after the setup phase");
      expect_that(driven_resets == 6, "the driver marked six items, two of them with a reset at the setup edge");
      expect_that(driven.items.size() - first_driven == 12, "the series came to its end");
      end_part();
    endtask

    task limit();
      apb_item tr;
      start_part("limit of wait states");
      cfg.max_wait_states         = 4;
      passive_cfg.max_wait_states = 4;
      mem.force_waits = 4;
      read_word(32'h4, tr);
      expect_that(tr.completed() && tr.wait_states == 4, "four wait states are allowed");
      @(bus.cb);
      mem.force_waits = 5;
      errors.due["APB_LIMIT"] = 2;   // one from the driver, one from the passive monitor
      read_word(32'h4, tr);
      expect_that(tr.timed_out && !tr.completed(), "the fifth wait state ends the transfer");
      expect_that(bus.checks_on, "the assertions are on again");
      mem.force_waits = 0;
      read_word(32'h4, tr);
      expect_that(tr.completed(), "the next transfer completes");
      cfg.max_wait_states         = 64;
      passive_cfg.max_wait_states = 64;
      mem.force_waits = -1;
      end_part();
    endtask

    task responses();
      apb_item tr;
      start_part("expected and unexpected error responses");
      cfg.err_mode         = APB_ERR_UNEXPECTED;
      passive_cfg.err_mode = APB_ERR_UNEXPECTED;
      write_word(32'h0, 32'h1, tr);
      errors.due["APB_RESPONSE"] = 2;   // one from each monitor
      write_word(32'h80, 32'h1, tr);
      end_part();
      cfg.err_mode         = APB_ERR_EXPECTED;
      passive_cfg.err_mode = APB_ERR_EXPECTED;
      write_word(32'h80, 32'h1, tr);
      errors.due["APB_RESPONSE"] = 2;
      write_word(32'h0, 32'h1, tr);
      end_part();
      cfg.err_mode         = APB_ERR_TO_SEQ;
      passive_cfg.err_mode = APB_ERR_TO_SEQ;
    endtask

    // The assertions are off in these parts, because their errors cannot be caught. The rule test shows them.
    task unknown_responses();
      apb_item tr;
      start_part("unknown responses");
      bus.checks_on = 1'b0;
      for (unknown_e u = DATA; u != NOTHING; u = u.next()) begin
        mem.unknown     = u;
        mem.force_waits = (u == READY) ? 1 : 0;   // the X of pready stands in the wait state
        errors.due["APB_UNKNOWN"] = 2;
        read_word(32'h4, tr);
        expect_that(tr.has_unknown == (u != READY), "the driver marks an unknown response");
        repeat (2) @(bus.cb);
        expect_that(errors.due["APB_UNKNOWN"] == 0, $sformatf("both monitors report the unknown response %s", u.name()));
        expect_that(seen.items[$].has_unknown, "the monitor marks an unknown response");
      end
      mem.unknown     = NOTHING;
      mem.force_waits = -1;
      bus.checks_on   = 1'b1;
      end_part();
    endtask

    // One signal of the requester is X from the middle of the setup phase. The items hold 0 there, which is
    // also what a two-state copy of X holds, so the comparison at the end still fits.
    task unknown_requests();
      start_part("unknown requests");
      bus.checks_on = 1'b0;
      for (int i = 0; i < 7; i++) begin
        automatic apb_item tr = apb_item::type_id::create("tr");
        tr.write = (i == 5);
        tr.strb  = (i == 5) ? 4'b0010 : 4'b0000;
        errors.due["APB_UNKNOWN"] = 2;
        fork
          if (i != 6) agent.sequencer.execute_item(tr);
          begin
            if (i == 6) @(negedge clk);
            else do @(negedge clk); while (!bus.psel);
            case (i)
              0: bus.penable = 1'bx;
              1: bus.pwrite  = 1'bx;
              2: bus.paddr   = 32'hx;
              3: bus.pstrb   = 4'hx;
              4: bus.pprot   = 3'bx;
              5: bus.pwdata  = 32'hx;   // one lane has its strobe, so one lane is reported
              6: begin bus.psel = 1'bx; @(negedge clk); bus.psel = 1'b0; end
            endcase
          end
        join
        repeat (2) @(bus.cb);
        expect_that(errors.due["APB_UNKNOWN"] == 0, $sformatf("both monitors report the unknown request %0d", i));
      end
      bus.checks_on = 1'b1;
      end_part();
    endtask

    // The requester drops a transfer in a wait state. The driver never does, so the test drives the bus itself.
    // The monitors publish no item for it, so it also leaves the record of the memory.
    task broken_off();
      start_part("broken off");
      bus.checks_on   = 1'b0;
      mem.force_waits = 5;
      errors.due["APB_BROKEN"] = 2;
      bus.pwrite <= 1'b0; bus.paddr <= '0; bus.pwdata <= '0; bus.pstrb <= '0; bus.pprot <= '0;
      bus.psel <= 1'b1; bus.penable <= 1'b0;
      @(posedge clk) bus.penable <= 1'b1;
      repeat (2) @(posedge clk);
      bus.psel <= 1'b0; bus.penable <= 1'b0;
      repeat (2) @(posedge clk);
      expect_that(mem.log[mem.log.size()-1].abandoned, "the memory saw the transfer end without pready");
      void'(mem.log.pop_back());
      mem.force_waits = -1;
      bus.checks_on   = 1'b1;
      end_part();
    endtask

    task registers();
      apb_item       tr;
      uvm_status_e   status;
      uvm_reg_data_t value;
      automatic word_block      block   = word_block::type_id::create("block");
      automatic apb_reg_adapter adapter = apb_reg_adapter::type_id::create("adapter");
      start_part("register adapter");
      block.build();
      block.default_map.set_sequencer(agent.sequencer, adapter);
      block.default_map.set_auto_predict(1);
      block.inside_reg.write(status, 32'h0102_0304);
      expect_that(status == UVM_IS_OK && mem.words[2] == 32'h0102_0304, "a register write reaches the memory");
      block.inside_reg.read(status, value);
      expect_that(status == UVM_IS_OK && value == 32'h0102_0304, "a register read returns the memory's word");
      write_word(32'hc, 32'h1111_1111, tr);
      block.byte_reg.field.write(status, 8'h5a);
      expect_that(status == UVM_IS_OK && mem.words[3] == 32'h1111_115a, "a field write changes its byte alone");
      expect_that(mem.log[mem.log.size()-1].strb == 4'b0001, "a field write has one strobe");
      block.outside_reg.write(status, 32'h1);
      expect_that(status == UVM_NOT_OK, "an error response gives UVM_NOT_OK in a write");
      block.outside_reg.read(status, value);
      expect_that(status == UVM_NOT_OK, "an error response gives UVM_NOT_OK in a read");

      mem.force_waits = 5;
      fork
        block.inside_reg.read(status, value);
        begin
          do @(posedge clk); while (!(bus.psel && bus.penable));
          pulse_reset(1);
        end
      join
      expect_that(status == UVM_NOT_OK, "a reset in a register read gives UVM_NOT_OK");

      bus.checks_on   = 1'b0;
      mem.force_waits = 0;
      mem.unknown     = DATA;
      errors.due["APB_UNKNOWN"] = 2;
      block.inside_reg.read(status, value);
      expect_that(status == UVM_HAS_X, "unknown data gives UVM_HAS_X in a read");
      repeat (2) @(bus.cb);
      mem.force_waits = -1;
      mem.unknown     = NOTHING;
      bus.checks_on   = 1'b1;
      end_part();
    endtask

    // Fix every input so that the reference needs neither the monitor nor the driver's response.
    task transfer(bit write, bit [31:0] addr, bit [31:0] data, bit [3:0] mask, bit [2:0] prot,
                  int waits, output apb_item tr);
      automatic int first = mem.log.size();
      tr = apb_item::type_id::create("tr");
      tr.write = write;
      tr.addr  = addr;
      tr.wdata = data;
      tr.strb  = mask;
      tr.prot  = prot;
      tr.idle  = 0;
      mem.force_waits = waits;
      agent.sequencer.execute_item(tr);
      expect_that(tr.completed() && !tr.slverr, "directed transfer completes successfully");
      expect_that(tr.wait_states == waits && tr.end_cycle - tr.setup_cycle == waits + 1,
                  $sformatf("completion follows exactly %0d waits", waits));
      expect_that(mem.log.size() == first + 1, "one memory completion per request");
      if (mem.log.size() == first + 1) begin
        automatic record_t r = mem.log[first];
        expect_that(r.addr == addr && r.write == write && r.strb == mask && r.prot == prot &&
                    (!write || r.wdata == data), "address, direction, strobes, protection and data reach the memory");
      end
    endtask

    task byte_effects();
      apb_item tr;
      bit [31:0] lanes, expected;
      int waits;
      start_part("every byte mask and protection value");
      for (int i = 0; i < 16; i++) begin
        case (i % 6)
          0: waits = 0;
          1: waits = 1;
          2: waits = 2;
          3: waits = 7;
          4: waits = 8;
          5: waits = 64;
        endcase
        // Re-seed the word each time. All old and new bytes are distinct.
        transfer(1, 32'h3c, 32'h0123_4567, 4'hf, 0, 0, tr);
        lanes = {{8{i[3]}}, {8{i[2]}}, {8{i[1]}}, {8{i[0]}}};
        expected = (32'h0123_4567 & ~lanes) | (32'h89ab_cdef & lanes);
        transfer(1, 32'h3c, 32'h89ab_cdef, i[3:0], i[2:0], waits, tr);
        transfer(0, 32'h3c, 0, 0, i[2:0], waits, tr);
        expect_that(tr.rdata == expected, $sformatf("mask %h reads %h, expected %h", i[3:0], tr.rdata, expected));
      end
      mem.force_waits = -1;
      end_part();
    endtask

    task rollover();
      apb_item tr, next_tr;
      start_part("response after cycle count rollover");
      // Advance both independent edge counters while the bus is idle.
      @(negedge clk);
      bus.cycle = 32'hffff_fffc;
      mem.cycle = 32'hffff_fffc;
      transfer(1, 32'h14, 32'h89ab_cdef, 4'hf, 0, 4, tr);
      expect_that(tr.setup_cycle > tr.end_cycle, "the wait crossed the counter boundary");
      transfer(0, 32'h14, 0, 0, 0, 0, next_tr);
      expect_that(next_tr.setup_cycle == tr.end_cycle + 1 && next_tr.rdata == 32'h89ab_cdef,
                  "the next transfer follows immediately and sees the write");
      mem.force_waits = -1;
      end_part();
    endtask

    // The test ends in a transfer, which nobody has completed. The monitors say so after this phase.
    task open_end();
      start_part("open at the end");
      mem.force_waits = 50;
      errors.due["APB_OPEN"] = 2;
      fork begin automatic apb_item tr; read_word(32'h4, tr); end join_none
      do @(posedge clk); while (!(bus.psel && bus.penable));
      repeat (3) @(posedge clk);
    endtask

    // Compares the items of one source with the record of the memory, field by field.
    function void compare(string source, apb_item items[$], input bit is_driver = 1'b0);
      expect_that(items.size() == mem.log.size(),
        $sformatf("%s has as many transfers as the memory: %0d and %0d", source, items.size(), mem.log.size()));
      foreach (items[i]) if (i < mem.log.size()) begin
        automatic record_t r  = mem.log[i];
        automatic apb_item tr = items[i];
        automatic bit same = tr.write == r.write && tr.addr == r.addr && tr.strb == r.strb && tr.prot == r.prot
          && tr.was_reset == r.was_reset && tr.timed_out == r.abandoned && tr.wait_states == r.wait_states
          && tr.setup_cycle == r.setup_cycle && tr.end_cycle == r.end_cycle;
        if (r.write) same = same && tr.wdata == r.wdata;
        if (!tr.has_unknown) same = same && tr.rdata == r.rdata && tr.slverr == r.slverr;
        // The driver has the idle cycles that the sequence asked for, and adds more when an item comes late.
        // A reset may take some of them away.
        if (is_driver) same = same && (r.after_reset || tr.idle <= r.idle);
        else           same = same && tr.idle == r.idle;
        checks++;
        if (!same)
          `uvm_error("COMPARE", $sformatf("%s, transfer %0d: %s\n  the memory has %p", source, i, tr.convert2string(), r))
      end
    endfunction

    function void check_phase(uvm_phase phase);
      apb_item on_bus[$];
      expect_that(errors.due["APB_OPEN"] == 0, "both monitors report the open transfer");
      // A reset at the setup edge: the memory, in reset too, never saw the transfer.
      foreach (driven.items[i])
        if (driven.items[i].setup_cycle != driven.items[i].end_cycle) on_bus.push_back(driven.items[i]);
      compare("the active monitor", seen.items);
      compare("the passive monitor", seen_passive.items);
      compare("the driver", on_bus, 1'b1);
      expect_that(passive.driver == null && passive.sequencer == null && passive.coverage == null, "a passive agent has the monitor alone");
      expect_that(agent.coverage.transfers.get_inst_coverage() > 80.0, "the coverage has collected the transfers");
      expect_that(agent.coverage.endings.get_inst_coverage() == 100.0, "the coverage has every end of a transfer");
    endfunction

    function void report_phase(uvm_phase phase);
      $display("CHECKS %0d", checks);
      `uvm_info("SELF_TEST", $sformatf("coverage: transfers %0.1f%%, endings %0.1f%%",
        agent.coverage.transfers.get_inst_coverage(), agent.coverage.endings.get_inst_coverage()), UVM_LOW)
    endfunction

  endclass

  `include "tb_apb_ral.svh"

  initial run_test();
endmodule
