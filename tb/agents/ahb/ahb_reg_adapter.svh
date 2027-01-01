// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A little-endian register access must fit one naturally aligned bus beat.
// Keep byte enables disabled. Never split a sparse write into device accesses.
class ahb_reg_adapter extends uvm_reg_adapter;
  `uvm_object_utils(ahb_reg_adapter)

  function new(string name = "ahb_reg_adapter");
    super.new(name);
    supports_byte_enable = 0;
    provides_responses = 1;
  endfunction

  function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    automatic ahb_item t = ahb_item::type_id::create("request");
    t.write = rw.kind == UVM_WRITE;
    t.addr = rw.addr;
    t.invalid = rw.addr > 64'hffff_ffff;
    case (rw.n_bits)
      8:  t.size = 0;
      16: t.size = 1;
      32: t.size = 2;
      64: t.size = 3;
      default: t.invalid = 1;
    endcase
    t.lanes = ahb_lanes(t.addr, t.size);
    if (t.lanes == 0) t.invalid = 1;
    if (t.write) begin
      // Register enables are relative to the access. For example, a
      // halfword at offset 2 has byte_en=3 and uses physical lanes 2 and 3.
      if (rw.byte_en != '1 && rw.byte_en != ((1 << (1 << t.size)) - 1)) t.invalid = 1;
      if ((rw.data >> rw.n_bits) != 0) t.invalid = 1;
      t.data = rw.data << (8*(t.addr % AHB_BYTES));
    end
    return t;
  endfunction

  function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    ahb_item t;
    if (!$cast(t, bus_item)) `uvm_fatal("AHB_ADAPTER", "the item is not an ahb_item")
    rw.kind = t.write ? UVM_WRITE : UVM_READ;
    rw.addr = t.addr;
    rw.n_bits = 8 << t.size;
    rw.byte_en = t.lanes >> (t.addr % AHB_BYTES);
    rw.data = t.data >> (8*(t.addr % AHB_BYTES));
    rw.status = t.okay() ? UVM_IS_OK : UVM_NOT_OK;
  endfunction
endclass

class ahb_reg_predictor extends uvm_reg_predictor #(ahb_item);
  `uvm_component_utils(ahb_reg_predictor)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void write(ahb_item tr);
    if (tr.okay()) super.write(tr);
  endfunction
endclass
