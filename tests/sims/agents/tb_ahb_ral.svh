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
    data_reg value_reg, upper_reg, byte_reg, high_word;
    function new(string name);
      super.new(name, UVM_NO_COVERAGE);
      default_map = create_map("map", 0, BYTES, UVM_LITTLE_ENDIAN);
      value_reg = new("value_reg", DW);
      value_reg.configure(this);
      default_map.add_reg(value_reg, 'h50, "RW");
      upper_reg = new("upper_reg", 16);
      upper_reg.configure(this);
      default_map.add_reg(upper_reg, DW == 64 ? 'h5e : 'h56, "RW");
      byte_reg = new("byte_reg", 8);
      byte_reg.configure(this);
      default_map.add_reg(byte_reg, DW == 64 ? 'h67 : 'h59, "RW");
      if (DW == 64) begin
        high_word = new("high_word", 32);
        high_word.configure(this);
        default_map.add_reg(high_word, 'h6c, "RW");
      end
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

    task verify(uvm_status_e status, uvm_status_e wanted, bit wr, int updates, word_t mirror,
                word_t physical, bit reset_now = 0);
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
        require_ok(seen.accepted && seen.was_reset == reset_now && seen.write == wr && seen.size == $clog2(BYTES) && seen.lanes == '1 &&
                   seen.okay() == (wanted == UVM_IS_OK) && seen.completed() == !reset_now,
                   {"observation: ", seen.convert2string()});
      end
    endtask

    // Use literal bytes here so an error in the adapter's lane calculation
    // cannot also move the expected result. Change the device before reading.
    task narrow(data_reg reg0, bit [31:0] address, int width, bit [BYTES-1:0] lanes,
                word_t initial_value, word_t write_data, word_t after_write,
                word_t device_value, word_t read_data);
      uvm_status_e status;
      uvm_reg_data_t data;
      ahb_item seen;
      int base;
      base = address - (address % BYTES);
      words[base] = initial_value;
      for (int i = 0; i < 2; i++) begin
        if (i == 0) reg0.write(status, write_data);
        else begin
          words[base] = device_value;
          reg0.read(status, data);
        end
        @(negedge clk);
        ops++;
        require_ok(status == UVM_IS_OK && (i == 0 || data == read_data),
                   $sformatf("operation %0d status=%s read=%h", ops, status.name(), data));
        require_ok(reg0.get_mirrored_value() == (i == 0 ? write_data : read_data) &&
                   reg0.predictions.updates == i + 1, $sformatf("operation %0d mirror=%h predictions=%0d",
                   ops, reg0.get_mirrored_value(), reg0.predictions.updates));
        require_ok(peek(address) == (i == 0 ? after_write : device_value),
                   $sformatf("operation %0d memory=%h", ops, peek(address)));
        require_ok(accepted == ops && items.used() == 1 && trace_addr[ops-1] == address, "one narrow transfer");
        if (items.try_get(seen))
          require_ok(seen.okay() && seen.write == (i == 0) && seen.addr == address &&
                     seen.lanes == lanes && (8 << seen.size) == width, {"narrow transfer: ", seen.convert2string()});
      end
    endtask

    task run_phase(uvm_phase phase);
      uvm_status_e status;
      uvm_reg_data_t data;
      data_reg reg0;
      word_t first_value, changed_value;
      first_value = word_t'(64'hfedc_ba98_1234_5678);
      changed_value = word_t'(64'h8543_210f_90ab_cdef);
      phase.raise_objection(this);
      $display("PART register success and error:");
      repeat (3) @(negedge clk);
      rst_n = 1;
      reg0 = block.value_reg;
      policy_addr = 'h50;
      requested_waits = 2;
      require_ok(adapter.provides_responses && !adapter.supports_byte_enable, "adapter capabilities");
      reg0.write(status, first_value);
      verify(status, UVM_IS_OK, 1, 1, first_value, first_value);
      reg0.write(status, first_value);
      verify(status, UVM_IS_OK, 1, 2, first_value, first_value);
      inject_error = 1;
      reg0.write(status, 'hdeaf_beef);
      verify(status, UVM_NOT_OK, 1, 2, first_value, first_value);
      words['h50] = changed_value;
      reg0.read(status, data);
      verify(status, UVM_NOT_OK, 0, 2, first_value, changed_value);
      inject_error = 0;
      reg0.read(status, data);
      verify(status, UVM_IS_OK, 0, 3, changed_value, changed_value);
      require_ok(data == changed_value && writes == 2, "successful readback after error");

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
      verify(status, UVM_NOT_OK, 1, 3, changed_value, changed_value, 1);
      requested_waits = 0;
      reg0.read(status, data);
      verify(status, UVM_IS_OK, 0, 4, changed_value, changed_value);
      require_ok(data == changed_value && writes == 2 && completed == 6, "successful readback after reset");
      $display("PART narrow register lanes:");
      if (DW == 64) begin
        narrow(block.upper_reg, 'h5e, 16, 'hc0, 64'h1234_abcd_7654_3210, 'h55aa, 64'h55aa_abcd_7654_3210,
               64'h6789_abcd_7654_3210, 'h6789);
        narrow(block.byte_reg, 'h67, 8, 'h80, 64'h8765_4321_89ab_cdef, 'hce, 64'hce65_4321_89ab_cdef,
               64'h9865_4321_89ab_cdef, 'h98);
        narrow(block.high_word, 'h6c, 32, 'hf0, 64'h0123_4567_fedc_ba98, 'h89ab_cdef, 64'h89ab_cdef_fedc_ba98,
               64'h7654_3210_fedc_ba98, 'h7654_3210);
      end else begin
        narrow(block.upper_reg, 'h56, 16, 'hc, 'h1234_abcd, 'h55aa, 'h55aa_abcd, 'h6789_abcd, 'h6789);
        narrow(block.byte_reg, 'h59, 8, 'h2, 'h8765_4321, 'hce, 'h8765_ce21, 'h8765_9821, 'h98);
      end
      require_ok(reports.invalid == 0 && reports.stalled == 0 && !items.used() &&
                 writes == (DW == 64 ? 5 : 4) && completed == ops - 1, "unexpected register diagnostic or totals");
      $display("RAL %0d explicit=%0d transfers=%0d writes=%0d", DW, explicit_prediction(), accepted, writes);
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
