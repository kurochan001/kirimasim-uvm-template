// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Generated from rtl/regs/cmd_dma_regs.toml by scripts/gen_regs.py. Do not edit.
package cmd_dma_reg_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  class cmd_dma_id_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_id_reg)
    rand uvm_reg_field DEVICE, MAJOR, MINOR;
    function new(string name = "cmd_dma_id_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      DEVICE = uvm_reg_field::type_id::create("DEVICE");
      DEVICE.configure(this, 16, 16, "RO", 0, 16'hcda0, 1, 0, 0);
      MAJOR = uvm_reg_field::type_id::create("MAJOR");
      MAJOR.configure(this, 8, 8, "RO", 0, 8'h1, 1, 0, 0);
      MINOR = uvm_reg_field::type_id::create("MINOR");
      MINOR.configure(this, 8, 0, "RO", 0, 8'h2, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_ctrl_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_ctrl_reg)
    rand uvm_reg_field ENABLE;
    function new(string name = "cmd_dma_ctrl_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      ENABLE = uvm_reg_field::type_id::create("ENABLE");
      ENABLE.configure(this, 1, 0, "RW", 0, 1'h0, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_status_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_status_reg)
    rand uvm_reg_field BUSY, CQ_FULL, HALTED;
    function new(string name = "cmd_dma_status_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      BUSY = uvm_reg_field::type_id::create("BUSY");
      BUSY.configure(this, 1, 0, "RO", 1, 1'h0, 1, 0, 0);
      CQ_FULL = uvm_reg_field::type_id::create("CQ_FULL");
      CQ_FULL.configure(this, 1, 1, "RO", 1, 1'h0, 1, 0, 0);
      HALTED = uvm_reg_field::type_id::create("HALTED");
      HALTED.configure(this, 1, 2, "RO", 1, 1'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_arb_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_arb_reg)
    rand uvm_reg_field MODE;
    function new(string name = "cmd_dma_arb_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      MODE = uvm_reg_field::type_id::create("MODE");
      MODE.configure(this, 1, 0, "RW", 0, 1'h0, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_int_status_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_int_status_reg)
    rand uvm_reg_field CPL, CMD_ERR, FETCH_ERR, CQ_ERR;
    function new(string name = "cmd_dma_int_status_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      CPL = uvm_reg_field::type_id::create("CPL");
      CPL.configure(this, 1, 0, "W1C", 1, 1'h0, 1, 0, 0);
      CMD_ERR = uvm_reg_field::type_id::create("CMD_ERR");
      CMD_ERR.configure(this, 1, 1, "W1C", 1, 1'h0, 1, 0, 0);
      FETCH_ERR = uvm_reg_field::type_id::create("FETCH_ERR");
      FETCH_ERR.configure(this, 1, 2, "W1C", 1, 1'h0, 1, 0, 0);
      CQ_ERR = uvm_reg_field::type_id::create("CQ_ERR");
      CQ_ERR.configure(this, 1, 3, "W1C", 1, 1'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_int_enable_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_int_enable_reg)
    rand uvm_reg_field CPL, CMD_ERR, FETCH_ERR, CQ_ERR;
    function new(string name = "cmd_dma_int_enable_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      CPL = uvm_reg_field::type_id::create("CPL");
      CPL.configure(this, 1, 0, "RW", 0, 1'h0, 1, 1, 0);
      CMD_ERR = uvm_reg_field::type_id::create("CMD_ERR");
      CMD_ERR.configure(this, 1, 1, "RW", 0, 1'h0, 1, 1, 0);
      FETCH_ERR = uvm_reg_field::type_id::create("FETCH_ERR");
      FETCH_ERR.configure(this, 1, 2, "RW", 0, 1'h0, 1, 1, 0);
      CQ_ERR = uvm_reg_field::type_id::create("CQ_ERR");
      CQ_ERR.configure(this, 1, 3, "RW", 0, 1'h0, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_int_coalesce_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_int_coalesce_reg)
    rand uvm_reg_field COUNT, TIMEOUT;
    constraint legal_count { COUNT.value inside {[1:255]}; }
    function new(string name = "cmd_dma_int_coalesce_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      COUNT = uvm_reg_field::type_id::create("COUNT");
      COUNT.configure(this, 8, 0, "RW", 0, 8'h1, 1, 1, 0);
      TIMEOUT = uvm_reg_field::type_id::create("TIMEOUT");
      TIMEOUT.configure(this, 16, 16, "RW", 0, 16'h0, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_err_info_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_err_info_reg)
    rand uvm_reg_field VALID, OVERFLOW, PLACE, RESP, SQ;
    function new(string name = "cmd_dma_err_info_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      VALID = uvm_reg_field::type_id::create("VALID");
      VALID.configure(this, 1, 0, "W1C", 1, 1'h0, 1, 0, 0);
      OVERFLOW = uvm_reg_field::type_id::create("OVERFLOW");
      OVERFLOW.configure(this, 1, 1, "W1C", 1, 1'h0, 1, 0, 0);
      PLACE = uvm_reg_field::type_id::create("PLACE");
      PLACE.configure(this, 2, 4, "RO", 1, 2'h0, 1, 0, 0);
      RESP = uvm_reg_field::type_id::create("RESP");
      RESP.configure(this, 2, 8, "RO", 1, 2'h0, 1, 0, 0);
      SQ = uvm_reg_field::type_id::create("SQ");
      SQ.configure(this, 2, 12, "RO", 1, 2'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_err_addr_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_err_addr_reg)
    rand uvm_reg_field ADDR;
    function new(string name = "cmd_dma_err_addr_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      ADDR = uvm_reg_field::type_id::create("ADDR");
      ADDR.configure(this, 32, 0, "RO", 1, 32'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_stat_cpl_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_stat_cpl_reg)
    rand uvm_reg_field COUNT;
    function new(string name = "cmd_dma_stat_cpl_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      COUNT = uvm_reg_field::type_id::create("COUNT");
      COUNT.configure(this, 32, 0, "RO", 1, 32'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_stat_bytes_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_stat_bytes_reg)
    rand uvm_reg_field COUNT;
    function new(string name = "cmd_dma_stat_bytes_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      COUNT = uvm_reg_field::type_id::create("COUNT");
      COUNT.configure(this, 32, 0, "RO", 1, 32'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_stat_cycles_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_stat_cycles_reg)
    rand uvm_reg_field COUNT;
    function new(string name = "cmd_dma_stat_cycles_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      COUNT = uvm_reg_field::type_id::create("COUNT");
      COUNT.configure(this, 32, 0, "RO", 1, 32'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_stat_clear_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_stat_clear_reg)
    rand uvm_reg_field CLEAR;
    function new(string name = "cmd_dma_stat_clear_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      CLEAR = uvm_reg_field::type_id::create("CLEAR");
      CLEAR.configure(this, 1, 0, "WO", 0, 1'h0, 0, 1, 0);
    endfunction
  endclass

  class cmd_dma_cq_base_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_cq_base_reg)
    rand uvm_reg_field ADDR;
    function new(string name = "cmd_dma_cq_base_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      ADDR = uvm_reg_field::type_id::create("ADDR");
      ADDR.configure(this, 28, 4, "RW", 0, 28'h0, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_cq_size_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_cq_size_reg)
    rand uvm_reg_field ENTRIES;
    constraint legal_entries { ENTRIES.value inside {[2:256]}; }
    function new(string name = "cmd_dma_cq_size_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      ENTRIES = uvm_reg_field::type_id::create("ENTRIES");
      ENTRIES.configure(this, 9, 0, "RW", 0, 9'h2, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_cq_head_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_cq_head_reg)
    rand uvm_reg_field INDEX;
    function new(string name = "cmd_dma_cq_head_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      INDEX = uvm_reg_field::type_id::create("INDEX");
      INDEX.configure(this, 8, 0, "WO", 0, 8'h0, 0, 1, 0);
    endfunction
  endclass

  class cmd_dma_cq_tail_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_cq_tail_reg)
    rand uvm_reg_field INDEX;
    function new(string name = "cmd_dma_cq_tail_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      INDEX = uvm_reg_field::type_id::create("INDEX");
      INDEX.configure(this, 8, 0, "RO", 1, 8'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_sq_base_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_sq_base_reg)
    rand uvm_reg_field ADDR;
    function new(string name = "cmd_dma_sq_base_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      ADDR = uvm_reg_field::type_id::create("ADDR");
      ADDR.configure(this, 27, 5, "RW", 0, 27'h0, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_sq_size_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_sq_size_reg)
    rand uvm_reg_field ENTRIES;
    constraint legal_entries { ENTRIES.value inside {[2:256]}; }
    function new(string name = "cmd_dma_sq_size_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      ENTRIES = uvm_reg_field::type_id::create("ENTRIES");
      ENTRIES.configure(this, 9, 0, "RW", 0, 9'h2, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_sq_ctrl_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_sq_ctrl_reg)
    rand uvm_reg_field ENABLE;
    function new(string name = "cmd_dma_sq_ctrl_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      ENABLE = uvm_reg_field::type_id::create("ENABLE");
      ENABLE.configure(this, 1, 0, "RW", 0, 1'h0, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_sq_weight_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_sq_weight_reg)
    rand uvm_reg_field WEIGHT;
    constraint legal_weight { WEIGHT.value inside {[1:15]}; }
    function new(string name = "cmd_dma_sq_weight_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      WEIGHT = uvm_reg_field::type_id::create("WEIGHT");
      WEIGHT.configure(this, 4, 0, "RW", 0, 4'h1, 1, 1, 0);
    endfunction
  endclass

  class cmd_dma_sq_tail_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_sq_tail_reg)
    rand uvm_reg_field INDEX;
    function new(string name = "cmd_dma_sq_tail_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      INDEX = uvm_reg_field::type_id::create("INDEX");
      INDEX.configure(this, 8, 0, "WO", 0, 8'h0, 0, 1, 0);
    endfunction
  endclass

  class cmd_dma_sq_head_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_sq_head_reg)
    rand uvm_reg_field INDEX;
    function new(string name = "cmd_dma_sq_head_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      INDEX = uvm_reg_field::type_id::create("INDEX");
      INDEX.configure(this, 8, 0, "RO", 1, 8'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_sq_status_reg extends uvm_reg;
    `uvm_object_utils(cmd_dma_sq_status_reg)
    rand uvm_reg_field STOPPED;
    function new(string name = "cmd_dma_sq_status_reg");
      super.new(name, 32, UVM_NO_COVERAGE);
    endfunction
    virtual function void build();
      STOPPED = uvm_reg_field::type_id::create("STOPPED");
      STOPPED.configure(this, 1, 0, "RO", 1, 1'h0, 1, 0, 0);
    endfunction
  endclass

  class cmd_dma_reg_block extends uvm_reg_block;
    `uvm_object_utils(cmd_dma_reg_block)
    int unsigned num_sq = 2;  // set it before build()
    rand cmd_dma_id_reg ID;
    rand cmd_dma_ctrl_reg CTRL;
    rand cmd_dma_status_reg STATUS;
    rand cmd_dma_arb_reg ARB;
    rand cmd_dma_int_status_reg INT_STATUS;
    rand cmd_dma_int_enable_reg INT_ENABLE;
    rand cmd_dma_int_coalesce_reg INT_COALESCE;
    rand cmd_dma_err_info_reg ERR_INFO;
    rand cmd_dma_err_addr_reg ERR_ADDR;
    rand cmd_dma_stat_cpl_reg STAT_CPL;
    rand cmd_dma_stat_bytes_reg STAT_BYTES;
    rand cmd_dma_stat_cycles_reg STAT_CYCLES;
    rand cmd_dma_stat_clear_reg STAT_CLEAR;
    rand cmd_dma_cq_base_reg CQ_BASE;
    rand cmd_dma_cq_size_reg CQ_SIZE;
    rand cmd_dma_cq_head_reg CQ_HEAD;
    rand cmd_dma_cq_tail_reg CQ_TAIL;
    rand cmd_dma_sq_base_reg SQ_BASE[];
    rand cmd_dma_sq_size_reg SQ_SIZE[];
    rand cmd_dma_sq_ctrl_reg SQ_CTRL[];
    rand cmd_dma_sq_weight_reg SQ_WEIGHT[];
    rand cmd_dma_sq_tail_reg SQ_TAIL[];
    rand cmd_dma_sq_head_reg SQ_HEAD[];
    rand cmd_dma_sq_status_reg SQ_STATUS[];
    function new(string name = "cmd_dma_reg_block");
      super.new(name, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
      default_map = create_map("map", 0, 4, UVM_LITTLE_ENDIAN);
      ID = cmd_dma_id_reg::type_id::create("ID");
      ID.configure(this);
      ID.build();
      default_map.add_reg(ID, 'h0, "RO");
      CTRL = cmd_dma_ctrl_reg::type_id::create("CTRL");
      CTRL.configure(this);
      CTRL.build();
      default_map.add_reg(CTRL, 'h4, "RW");
      STATUS = cmd_dma_status_reg::type_id::create("STATUS");
      STATUS.configure(this);
      STATUS.build();
      default_map.add_reg(STATUS, 'h8, "RO");
      ARB = cmd_dma_arb_reg::type_id::create("ARB");
      ARB.configure(this);
      ARB.build();
      default_map.add_reg(ARB, 'hc, "RW");
      INT_STATUS = cmd_dma_int_status_reg::type_id::create("INT_STATUS");
      INT_STATUS.configure(this);
      INT_STATUS.build();
      default_map.add_reg(INT_STATUS, 'h10, "RW");
      INT_ENABLE = cmd_dma_int_enable_reg::type_id::create("INT_ENABLE");
      INT_ENABLE.configure(this);
      INT_ENABLE.build();
      default_map.add_reg(INT_ENABLE, 'h14, "RW");
      INT_COALESCE = cmd_dma_int_coalesce_reg::type_id::create("INT_COALESCE");
      INT_COALESCE.configure(this);
      INT_COALESCE.build();
      default_map.add_reg(INT_COALESCE, 'h18, "RW");
      ERR_INFO = cmd_dma_err_info_reg::type_id::create("ERR_INFO");
      ERR_INFO.configure(this);
      ERR_INFO.build();
      default_map.add_reg(ERR_INFO, 'h20, "RW");
      ERR_ADDR = cmd_dma_err_addr_reg::type_id::create("ERR_ADDR");
      ERR_ADDR.configure(this);
      ERR_ADDR.build();
      default_map.add_reg(ERR_ADDR, 'h24, "RO");
      STAT_CPL = cmd_dma_stat_cpl_reg::type_id::create("STAT_CPL");
      STAT_CPL.configure(this);
      STAT_CPL.build();
      default_map.add_reg(STAT_CPL, 'h30, "RO");
      STAT_BYTES = cmd_dma_stat_bytes_reg::type_id::create("STAT_BYTES");
      STAT_BYTES.configure(this);
      STAT_BYTES.build();
      default_map.add_reg(STAT_BYTES, 'h34, "RO");
      STAT_CYCLES = cmd_dma_stat_cycles_reg::type_id::create("STAT_CYCLES");
      STAT_CYCLES.configure(this);
      STAT_CYCLES.build();
      default_map.add_reg(STAT_CYCLES, 'h38, "RO");
      STAT_CLEAR = cmd_dma_stat_clear_reg::type_id::create("STAT_CLEAR");
      STAT_CLEAR.configure(this);
      STAT_CLEAR.build();
      default_map.add_reg(STAT_CLEAR, 'h3c, "WO");
      CQ_BASE = cmd_dma_cq_base_reg::type_id::create("CQ_BASE");
      CQ_BASE.configure(this);
      CQ_BASE.build();
      default_map.add_reg(CQ_BASE, 'h40, "RW");
      CQ_SIZE = cmd_dma_cq_size_reg::type_id::create("CQ_SIZE");
      CQ_SIZE.configure(this);
      CQ_SIZE.build();
      default_map.add_reg(CQ_SIZE, 'h44, "RW");
      CQ_HEAD = cmd_dma_cq_head_reg::type_id::create("CQ_HEAD");
      CQ_HEAD.configure(this);
      CQ_HEAD.build();
      default_map.add_reg(CQ_HEAD, 'h48, "WO");
      CQ_TAIL = cmd_dma_cq_tail_reg::type_id::create("CQ_TAIL");
      CQ_TAIL.configure(this);
      CQ_TAIL.build();
      default_map.add_reg(CQ_TAIL, 'h4c, "RO");
      SQ_BASE = new[num_sq];
      foreach (SQ_BASE[n]) begin
        SQ_BASE[n] = cmd_dma_sq_base_reg::type_id::create($sformatf("SQ_BASE[%0d]", n));
        SQ_BASE[n].configure(this);
        SQ_BASE[n].build();
        default_map.add_reg(SQ_BASE[n], 'h100 + 'h20 * n, "RW");
      end
      SQ_SIZE = new[num_sq];
      foreach (SQ_SIZE[n]) begin
        SQ_SIZE[n] = cmd_dma_sq_size_reg::type_id::create($sformatf("SQ_SIZE[%0d]", n));
        SQ_SIZE[n].configure(this);
        SQ_SIZE[n].build();
        default_map.add_reg(SQ_SIZE[n], 'h104 + 'h20 * n, "RW");
      end
      SQ_CTRL = new[num_sq];
      foreach (SQ_CTRL[n]) begin
        SQ_CTRL[n] = cmd_dma_sq_ctrl_reg::type_id::create($sformatf("SQ_CTRL[%0d]", n));
        SQ_CTRL[n].configure(this);
        SQ_CTRL[n].build();
        default_map.add_reg(SQ_CTRL[n], 'h108 + 'h20 * n, "RW");
      end
      SQ_WEIGHT = new[num_sq];
      foreach (SQ_WEIGHT[n]) begin
        SQ_WEIGHT[n] = cmd_dma_sq_weight_reg::type_id::create($sformatf("SQ_WEIGHT[%0d]", n));
        SQ_WEIGHT[n].configure(this);
        SQ_WEIGHT[n].build();
        default_map.add_reg(SQ_WEIGHT[n], 'h10c + 'h20 * n, "RW");
      end
      SQ_TAIL = new[num_sq];
      foreach (SQ_TAIL[n]) begin
        SQ_TAIL[n] = cmd_dma_sq_tail_reg::type_id::create($sformatf("SQ_TAIL[%0d]", n));
        SQ_TAIL[n].configure(this);
        SQ_TAIL[n].build();
        default_map.add_reg(SQ_TAIL[n], 'h110 + 'h20 * n, "WO");
      end
      SQ_HEAD = new[num_sq];
      foreach (SQ_HEAD[n]) begin
        SQ_HEAD[n] = cmd_dma_sq_head_reg::type_id::create($sformatf("SQ_HEAD[%0d]", n));
        SQ_HEAD[n].configure(this);
        SQ_HEAD[n].build();
        default_map.add_reg(SQ_HEAD[n], 'h114 + 'h20 * n, "RO");
      end
      SQ_STATUS = new[num_sq];
      foreach (SQ_STATUS[n]) begin
        SQ_STATUS[n] = cmd_dma_sq_status_reg::type_id::create($sformatf("SQ_STATUS[%0d]", n));
        SQ_STATUS[n].configure(this);
        SQ_STATUS[n].build();
        default_map.add_reg(SQ_STATUS[n], 'h118 + 'h20 * n, "RO");
      end
      lock_model();
    endfunction

    // UVM's bit-bash sequence writes any value, and these registers do not accept every value or
    // act on it. Call this after build(), when the model has its full name.
    virtual function void exclude_from_bit_bash();
      exclude(CTRL);
      exclude(INT_COALESCE);
      exclude(STAT_CLEAR);
      exclude(CQ_SIZE);
      exclude(CQ_HEAD);
      foreach (SQ_SIZE[n]) exclude(SQ_SIZE[n]);
      foreach (SQ_WEIGHT[n]) exclude(SQ_WEIGHT[n]);
      foreach (SQ_TAIL[n]) exclude(SQ_TAIL[n]);
    endfunction

    local function void exclude(uvm_reg rg);
      uvm_resource_db#(bit)::set({"REG::", rg.get_full_name()}, "NO_REG_BIT_BASH_TEST", 1, this);
    endfunction
  endclass
endpackage
