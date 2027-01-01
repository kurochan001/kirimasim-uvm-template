// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Included by tb_ahb_manager.sv. Only one prediction path is enabled per run.
  class predictor_count extends uvm_reg_cbs;
    int updates;
    function new();
      super.new("predictor_count");
    endfunction
    function void post_predict(input uvm_reg_field fld, input uvm_reg_data_t previous,
                               inout uvm_reg_data_t value, input uvm_predict_e kind,
                               input uvm_door_e path, input uvm_reg_map map);
      updates++;
    endfunction
  endclass

  class data_reg extends uvm_reg;
    uvm_reg_field field;
    predictor_count predictions;
    function new(string name, int width = 32);
      super.new(name, width, UVM_NO_COVERAGE);
      field = new("field");
      field.configure(this, width, 0, "RW", 0, 0, 1, 1, 1);
      predictions = new();
      uvm_reg_field_cb::add(field, predictions);
    endfunction
  endclass

  class word_block extends uvm_reg_block;
    data_reg value_reg, upper_reg, byte_reg;
    function new(string name);
      super.new(name, UVM_NO_COVERAGE);
      default_map = create_map("map", 0, 4, UVM_LITTLE_ENDIAN);
      value_reg = new("value_reg");
      value_reg.configure(this);
      default_map.add_reg(value_reg, 'h50, "RW");
      upper_reg = new("upper_reg", 16);
      upper_reg.configure(this);
      default_map.add_reg(upper_reg, 'h56, "RW");
      byte_reg = new("byte_reg", 8);
      byte_reg.configure(this);
      default_map.add_reg(byte_reg, 'h59, "RW");
      lock_model();
    endfunction
  endclass

  class t_ahb_auto extends t_ahb_manager;
    `uvm_component_utils(t_ahb_auto)
    word_block block;
    ahb_reg_adapter adapter;
    ahb_reg_predictor predictor;
    int ops;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    virtual function bit explicit_prediction();
      return 0;
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      block = new("block");
      adapter = new();
      if (explicit_prediction()) predictor = ahb_reg_predictor::type_id::create("predictor", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);
      block.default_map.set_sequencer(manager.sequencer, adapter);
      block.default_map.set_auto_predict(!explicit_prediction());
      if (predictor != null) begin
        predictor.map = block.default_map;
        predictor.adapter = adapter;
        manager.ap.connect(predictor.bus_in);
      end
    endfunction

    task verify(uvm_status_e status, uvm_status_e wanted, bit wr, int updates, bit [31:0] mirror,
                bit [31:0] physical, bit reset_now = 0);
      ahb_item seen;
      @(negedge clk);
      ops++;
      require_ok(status == wanted, $sformatf("operation %0d status=%s expected=%s", ops, status.name(), wanted.name()));
      require_ok(block.value_reg.get_mirrored_value() == mirror &&
                 block.value_reg.predictions.updates == updates, $sformatf("operation %0d mirror=%h predictions=%0d",
                 ops, block.value_reg.get_mirrored_value(), block.value_reg.predictions.updates));
      require_ok(peek('h50) == physical, $sformatf("operation %0d memory=%h", ops, peek('h50)));
      require_ok(accepted == ops && items.used() == 1 && trace_addr[ops-1] == 'h50, "one operation per address");
      if (items.try_get(seen)) begin
        require_ok(seen.accepted && seen.was_reset == reset_now && seen.write == wr && seen.lanes == 4'hf &&
                   seen.okay() == (wanted == UVM_IS_OK) && seen.completed() == !reset_now,
                   {"observation: ", seen.convert2string()});
      end
    endtask

    task run_phase(uvm_phase phase);
      uvm_status_e status;
      uvm_reg_data_t data;
      data_reg reg0;
      phase.raise_objection(this);
      $display("PART register success and error:");
      repeat (3) @(negedge clk);
      rst_n = 1;
      reg0 = block.value_reg;
      policy_addr = 'h50;
      requested_waits = 2;
      require_ok(adapter.provides_responses && !adapter.supports_byte_enable, "adapter capabilities");
      reg0.write(status, 'h1234_5678);
      verify(status, UVM_IS_OK, 1, 1, 'h1234_5678, 'h1234_5678);
      reg0.write(status, 'h1234_5678);
      verify(status, UVM_IS_OK, 1, 2, 'h1234_5678, 'h1234_5678);
      inject_error = 1;
      reg0.write(status, 'hdeaf_beef);
      verify(status, UVM_NOT_OK, 1, 2, 'h1234_5678, 'h1234_5678);
      words['h50] = 'h90ab_cdef;
      reg0.read(status, data);
      verify(status, UVM_NOT_OK, 0, 2, 'h1234_5678, 'h90ab_cdef);
      inject_error = 0;
      reg0.read(status, data);
      verify(status, UVM_IS_OK, 0, 3, 'h90ab_cdef, 'h90ab_cdef);
      require_ok(data == 'h90ab_cdef && writes == 2, "successful readback after error");

      $display("PART register reset and recovery:");
      requested_waits = 4;
      fork
        reg0.write(status, 'haabb_1234);
        begin
          do @(negedge clk); while (!busy);
          @(negedge clk);
          rst_n = 0;
          repeat (2) @(negedge clk);
          rst_n = 1;
        end
      join
      verify(status, UVM_NOT_OK, 1, 3, 'h90ab_cdef, 'h90ab_cdef, 1);
      requested_waits = 0;
      reg0.read(status, data);
      verify(status, UVM_IS_OK, 0, 4, 'h90ab_cdef, 'h90ab_cdef);
      require_ok(data == 'h90ab_cdef && writes == 2 && completed == 6, "successful readback after reset");
      $display("PART narrow register lanes:");
      words['h54] = 'h1234_abcd;
      words['h58] = 'h8765_4321;
      block.upper_reg.write(status, 'h55aa);
      @(negedge clk);
      require_ok(status == UVM_IS_OK && peek('h54) == 'h55aa_abcd && block.upper_reg.get_mirrored_value() == 'h55aa,
                 $sformatf("upper write %s actual %h mirror %h", status.name(), peek('h54), block.upper_reg.get_mirrored_value()));
      block.byte_reg.write(status, 'hce);
      @(negedge clk);
      require_ok(status == UVM_IS_OK && peek('h58) == 'h8765_ce21 && block.byte_reg.get_mirrored_value() == 'hce,
                 $sformatf("byte write %s actual %h mirror %h", status.name(), peek('h58), block.byte_reg.get_mirrored_value()));
      words['h54] = 'h6789_abcd;
      words['h58] = 'h8765_9821;
      block.upper_reg.read(status, data);
      @(negedge clk);
      require_ok(status == UVM_IS_OK && data == 'h6789 && block.upper_reg.get_mirrored_value() == 'h6789 &&
                 block.upper_reg.predictions.updates == 2, "upper halfword readback");
      block.byte_reg.read(status, data);
      @(negedge clk);
      require_ok(status == UVM_IS_OK && data == 'h98 && block.byte_reg.get_mirrored_value() == 'h98 &&
                 block.byte_reg.predictions.updates == 2, "byte readback");
      require_ok(reports.invalid == 0 && reports.stalled == 0 && items.used() == 4, "unexpected register diagnostic");
      $display("CHECKS %0d", checks);
      phase.drop_objection(this);
    endtask
  endclass

  class t_ahb_explicit extends t_ahb_auto;
    `uvm_component_utils(t_ahb_explicit)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function bit explicit_prediction();
      return 1;
    endfunction
  endclass
