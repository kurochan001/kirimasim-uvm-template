// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Included in tb_apb.sv. Use the same memory and monitors with one prediction path per run.
  class t_apb_auto extends apb_test_base;
    `uvm_component_utils(t_apb_auto)
    word_block block;
    apb_reg_adapter adapter;
    apb_reg_predictor predictor;
    int operations;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual function bit explicit_prediction();
      return 0;
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      block = word_block::type_id::create("block");
      block.build();
      adapter = apb_reg_adapter::type_id::create("adapter");
      if (explicit_prediction()) predictor = apb_reg_predictor::type_id::create("predictor", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);
      block.default_map.set_sequencer(agent.sequencer, adapter);
      block.default_map.set_auto_predict(!explicit_prediction());
      if (predictor != null) begin
        predictor.map = block.default_map;
        predictor.adapter = adapter;
        agent.ap.connect(predictor.bus_in);
      end
    endfunction

    // Compare each return with the monitor and memory before the next request.
    task result_of(word_reg rg, uvm_status_e status, uvm_status_e wanted, bit write,
                   bit [3:0] mask, bit [31:0] mirror, int updates);
      @(negedge clk);
      operations++;
      expect_that(status == wanted, $sformatf("%s status %s, expected %s", rg.get_name(), status.name(), wanted.name()));
      expect_that(rg.get_mirrored_value() == mirror, $sformatf("%s mirror %h, expected %h",
                  rg.get_name(), rg.get_mirrored_value(), mirror));
      expect_that(rg.predictions.count == updates, $sformatf("%s predicted %0d times, expected %0d",
                  rg.get_name(), rg.predictions.count, updates));
      expect_that(mem.log.size() == operations && driven.items.size() == operations &&
                  seen.items.size() == operations && seen_passive.items.size() == operations,
                  "one request, response and observation per register operation");
      if (mem.log.size() == operations) begin
        automatic record_t r = mem.log[$];
        expect_that(r.addr == rg.get_address() && r.write == write && r.strb == mask,
                    $sformatf("%s bus address %h, direction %b, strobes %h", rg.get_name(), r.addr, r.write, r.strb));
      end
    endtask

    task run_phase(uvm_phase phase);
      uvm_status_e status;
      uvm_reg_data_t value;
      // The driver trusts the final value after an unknown wait. The monitor marks the item.
      automatic int ready_update = explicit_prediction() ? 0 : 1;
      phase.raise_objection(this);
      repeat (3) @(negedge clk);
      rst_n = 1;
      mem.force_waits = 0;
      block.reset();

      start_part("one prediction per successful access");
      block.inside_reg.write(status, 32'h0102_0304);
      result_of(block.inside_reg, status, UVM_IS_OK, 1, 4'hf, 32'h0102_0304, 1);
      block.inside_reg.read(status, value);
      result_of(block.inside_reg, status, UVM_IS_OK, 0, 0, 32'h0102_0304, 2);
      expect_that(value == 32'h0102_0304, "memory reads back the written word");
      end_part();

      start_part("unknown ready followed by success");
      mem.words[2] = 32'hb1c2_d3e4;
      mem.force_waits = 1;
      bus.checks_on = 0;
      mem.unknown = READY;
      errors.due["APB_UNKNOWN"] = 2;
      block.inside_reg.read(status, value);
      result_of(block.inside_reg, status, UVM_IS_OK, 0, 0,
                explicit_prediction() ? 32'h0102_0304 : 32'hb1c2_d3e4, 2 + ready_update);
      expect_that(value == 32'hb1c2_d3e4 && driven.items[$].completed() && driven.items[$].wait_states == 1,
                  "driver returns the known final data after one wait");
      expect_that(seen.items[$].has_unknown && !seen.items[$].completed() && seen_passive.items[$].has_unknown,
                  "both monitors retain the invalid ready sample");
      mem.unknown = NOTHING;
      bus.checks_on = 1;
      end_part();

      start_part("known response restores agreement");
      block.inside_reg.read(status, value);
      result_of(block.inside_reg, status, UVM_IS_OK, 0, 0, 32'hb1c2_d3e4, 3 + ready_update);
      expect_that(value == 32'hb1c2_d3e4, "clean read recovers the changed value");
      end_part();

      start_part("refused write");
      block.outside_reg.write(status, 32'h7654_3210);
      result_of(block.outside_reg, status, UVM_NOT_OK, 1, 4'hf, 0, 0);
      expect_that(seen.items[$].completed() && seen.items[$].slverr, "known error response");
      end_part();

      start_part("abandoned write");
      cfg.max_wait_states = 1;
      passive_cfg.max_wait_states = 1;
      mem.force_waits = 2;
      errors.due["APB_LIMIT"] = 2;
      block.inside_reg.write(status, 32'h4567_1234);
      result_of(block.inside_reg, status, UVM_NOT_OK, 1, 4'hf, 32'hb1c2_d3e4, 3 + ready_update);
      expect_that(seen.items[$].timed_out && mem.words[2] == 32'hb1c2_d3e4, "timeout has no write effect");
      cfg.max_wait_states = 64;
      passive_cfg.max_wait_states = 64;
      end_part();

      start_part("write interrupted by reset");
      fork
        block.inside_reg.write(status, 32'h0123_0123);
        begin
          do @(posedge clk); while (!(bus.psel && bus.penable));
          pulse_reset(1);
        end
      join
      result_of(block.inside_reg, status, UVM_NOT_OK, 1, 4'hf, 32'hb1c2_d3e4, 3 + ready_update);
      expect_that(seen.items[$].was_reset && mem.words[2] == 32'hb1c2_d3e4, "reset aborts the write");
      end_part();

      start_part("unknown read data");
      bus.checks_on = 0;
      mem.force_waits = 0;
      mem.unknown = DATA;
      errors.due["APB_UNKNOWN"] = 2;
      block.inside_reg.read(status, value);
      result_of(block.inside_reg, status, UVM_HAS_X, 0, 0, 32'hb1c2_d3e4, 3 + ready_update);
      expect_that(seen.items[$].has_unknown && driven.items[$].has_unknown, "both paths reject unknown data");
      mem.unknown = NOTHING;
      bus.checks_on = 1;
      end_part();

      start_part("readback after failures");
      block.inside_reg.read(status, value);
      result_of(block.inside_reg, status, UVM_IS_OK, 0, 0, 32'hb1c2_d3e4, 4 + ready_update);
      expect_that(value == 32'hb1c2_d3e4, "failed transfers did not change the word");
      end_part();

      // The memory accepted this write, but the requester cannot tell from PSLVERR.
      start_part("write with an unknown error response");
      bus.checks_on = 0;
      mem.unknown = ERROR;
      errors.due["APB_UNKNOWN"] = 2;
      block.inside_reg.write(status, 32'h7766_5544);
      result_of(block.inside_reg, status, UVM_HAS_X, 1, 4'hf, 32'hb1c2_d3e4, 4 + ready_update);
      expect_that(seen.items[$].has_unknown && driven.items[$].has_unknown, "both paths reject unknown error");
      expect_that(mem.words[2] == 32'h7766_5544, "memory effect independent of register status");
      mem.unknown = NOTHING;
      bus.checks_on = 1;
      end_part();

      start_part("resynchronize after the ambiguous write");
      block.inside_reg.read(status, value);
      result_of(block.inside_reg, status, UVM_IS_OK, 0, 0, 32'h7766_5544, 5 + ready_update);
      expect_that(value == 32'h7766_5544, "readback discovers the side effect");
      end_part();

      // UVM 2020.3.2 enables both low bytes when writing this field at bits 15:8.
      start_part("upper field with byte enables");
      mem.words[4] = 32'hdead_beef;
      adapter.supports_byte_enable = 1;
      block.upper_reg.field.write(status, 8'h5a);
      result_of(block.upper_reg, status, UVM_IS_OK, 1, 4'h3, 32'h5a00, 1);
      expect_that(mem.words[4] == 32'hdead_5a00, "upper half preserved, low neighbor overwritten");
      end_part();

      start_part("upper field without byte enables");
      mem.words[4] = 32'hdead_beef;
      adapter.supports_byte_enable = 0;
      block.upper_reg.field.write(status, 8'h96);
      result_of(block.upper_reg, status, UVM_IS_OK, 1, 4'hf, 32'h9600, 2);
      expect_that(mem.words[4] == 32'h0000_9600, "whole word written");
      end_part();
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      $display("CHECKS %0d", checks);
    endfunction
  endclass

  class t_apb_explicit extends t_apb_auto;
    `uvm_component_utils(t_apb_explicit)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    virtual function bit explicit_prediction();
      return 1;
    endfunction
  endclass
