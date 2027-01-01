// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Use when only a successful transfer has an effect on the register model.
// Set auto prediction off and connect the monitor's analysis port to bus_in.
class apb_reg_predictor extends uvm_reg_predictor #(apb_item);
  `uvm_component_utils(apb_reg_predictor)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  virtual function void write(apb_item tr);
    if (tr.completed() && !tr.slverr) super.write(tr);
  endfunction
endclass
