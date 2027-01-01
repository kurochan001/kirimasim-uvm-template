// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Between a register model and the agent. The driver fills the response into the same item, so there is no
// separate response item (provides_responses stays 0).
// The strobes are those of the register layer. For the write of a single field, UVM 2020.3.2 enables the bytes
// from the low end of the word up to the field, so a field above bit 7 also writes 0 into the bytes below it.
// For a completer that takes whole words alone, set supports_byte_enable to 0: UVM then writes the whole register.
class apb_reg_adapter extends uvm_reg_adapter;
  `uvm_object_utils(apb_reg_adapter)

  function new(string name = "apb_reg_adapter");
    super.new(name);
    supports_byte_enable = !APB_3;
  endfunction

  function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    automatic apb_item tr = apb_item::type_id::create("tr");
    tr.write = (rw.kind == UVM_WRITE);
    tr.addr  = rw.addr;
    tr.wdata = tr.write ? rw.data : '0;
    // UVM may set unused high enables to one even for a single narrow beat.
    tr.strb  = tr.write ? rw.byte_en[APB_BYTES-1:0] : '0;
    // Check the register layer's original width before the two-state copy truncates it.
    tr.rejected = rw.addr > APB_LAST || (tr.write && rw.data > APB_DATA) || !tr.fits_profile();
    return tr;
  endfunction

  function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    apb_item tr;
    if (!$cast(tr, bus_item)) `uvm_fatal("APB_ADAPTER", "the item is not an apb_item")
    rw.kind    = tr.write ? UVM_WRITE : UVM_READ;
    rw.addr    = tr.addr;
    rw.data    = tr.write ? tr.wdata : tr.rdata;
    rw.byte_en = tr.write ? tr.strb : APB_FULL;
    // A transfer without a response did not reach the register either.
    if (tr.has_unknown) rw.status = UVM_HAS_X;
    else                rw.status = (tr.completed() && !tr.slverr) ? UVM_IS_OK : UVM_NOT_OK;
  endfunction

endclass
