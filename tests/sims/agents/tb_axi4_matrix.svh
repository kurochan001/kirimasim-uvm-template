// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Included in tb_axi4_mem.sv. Reuse its handwritten pin manager and byte walk.
// EXOKAY injection runs alone. This bus has no exclusive access pins.
class t_axi4_injection extends t_axi4_mem;
  `uvm_component_utils(t_axi4_injection)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    repeat (3) @(posedge clk);
    rst_n <= 1;
    start_part("diagnostic response injection");
    cfg.answer('h5000, 'h5007, EXOKAY);
    cfg.answer('h5008, 'h500f, DECERR, 1, 0);
    send(0, 0, 'h5000, 1);
    send(0, 0, 'h5000, 2);
    drain();
    same("EXOKAY", response_of(done_reads[0]), EXOKAY);
    same("EXOKAY and DECERR", {done_reads[1].resp[0], done_reads[1].resp[1]}, {EXOKAY, DECERR});
    send(1, 0, 'h5000, 1);
    drain();
    same("write EXOKAY", response_of(done_writes[0]), EXOKAY);
    same("injection is observable", seen.used(), 3);
    same("passive injection count", seen_too.used(), 3);
    phase.drop_objection(this);
  endtask
endclass
