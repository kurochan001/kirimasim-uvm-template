// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Generated from tests/reuse/timer_regs.toml by scripts/gen_regs.py. Do not edit.
package timer_reg_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class timer_id_reg extends uvm_reg;
    `uvm_object_utils(timer_id_reg)
    rand uvm_reg_field VALUE;
    function new(string name = "timer_id_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      VALUE = uvm_reg_field::type_id::create("VALUE");
      VALUE.configure(this, 32, 0, "RO", 0, 32'h71ae0001, 1, 0, 0);
    endfunction
  endclass

  class timer_ctrl_reg extends uvm_reg;
    `uvm_object_utils(timer_ctrl_reg)
    rand uvm_reg_field ENABLE;
    function new(string name = "timer_ctrl_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      ENABLE = uvm_reg_field::type_id::create("ENABLE");
      ENABLE.configure(this, 1, 0, "RW", 0, 1'h0, 1, 1, 0);
    endfunction
  endclass

  class timer_period_reg extends uvm_reg;
    `uvm_object_utils(timer_period_reg)
    rand uvm_reg_field CYCLES;
    constraint legal_cycles { CYCLES.value inside {[1:65535]}; }
    function new(string name = "timer_period_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      CYCLES = uvm_reg_field::type_id::create("CYCLES");
      CYCLES.configure(this, 16, 0, "RW", 0, 16'h64, 1, 1, 0);
    endfunction
  endclass

  class timer_status_reg extends uvm_reg;
    `uvm_object_utils(timer_status_reg)
    rand uvm_reg_field EXPIRED;
    function new(string name = "timer_status_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      EXPIRED = uvm_reg_field::type_id::create("EXPIRED");
      EXPIRED.configure(this, 1, 0, "W1C", 1, 1'h0, 1, 0, 0);
    endfunction
  endclass

  class timer_count_reg extends uvm_reg;
    `uvm_object_utils(timer_count_reg)
    rand uvm_reg_field PERIODS;
    function new(string name = "timer_count_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      PERIODS = uvm_reg_field::type_id::create("PERIODS");
      PERIODS.configure(this, 32, 0, "RO", 1, 32'h0, 1, 0, 0);
    endfunction
  endclass

  class timer_reg_block extends uvm_reg_block;
    `uvm_object_utils(timer_reg_block)
    rand timer_id_reg ID;
    rand timer_ctrl_reg CTRL;
    rand timer_period_reg PERIOD;
    rand timer_status_reg STATUS;
    rand timer_count_reg COUNT;
    function new(string name = "timer_reg_block");
      super.new(name, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
      default_map = create_map("map", 0, 4, UVM_LITTLE_ENDIAN);
      ID = timer_id_reg::type_id::create("ID");
      ID.configure(this);
      ID.build();
      default_map.add_reg(ID, 'h0, "RO");
      CTRL = timer_ctrl_reg::type_id::create("CTRL");
      CTRL.configure(this);
      CTRL.build();
      default_map.add_reg(CTRL, 'h4, "RW");
      PERIOD = timer_period_reg::type_id::create("PERIOD");
      PERIOD.configure(this);
      PERIOD.build();
      default_map.add_reg(PERIOD, 'h8, "RW");
      STATUS = timer_status_reg::type_id::create("STATUS");
      STATUS.configure(this);
      STATUS.build();
      default_map.add_reg(STATUS, 'hc, "RW");
      COUNT = timer_count_reg::type_id::create("COUNT");
      COUNT.configure(this);
      COUNT.build();
      default_map.add_reg(COUNT, 'h10, "RO");
      lock_model();
    endfunction

    // UVM's bit-bash sequence writes any value, and these registers do not accept every value or
    // act on it. Call this after build(), when the model has its full name.
    virtual function void exclude_from_bit_bash();
      exclude(PERIOD);
    endfunction

    local function void exclude(uvm_reg rg);
      uvm_resource_db#(bit)::set({"REG::", rg.get_full_name()}, "NO_REG_BIT_BASH_TEST", 1, this);
    endfunction
  endclass
endpackage
