// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// What the tests of any design share. scripts/verdict.py reads the lines REGISTERS and GOALS.
package tb_util_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Register accesses through the register model, each with a look at its status. An access that ends
  // as the caller did not expect is an error and counts as failed.
  class tb_reg_ops extends uvm_object;
    int unsigned operations, failed;

    `uvm_object_utils(tb_reg_ops)

    function new(string name = "tb_reg_ops");
      super.new(name);
    endfunction

    // refused: the design has to answer with an error
    task write(uvm_reg rg, uvm_reg_data_t value, bit refused = 1'b0);
      uvm_status_e status;
      rg.write(status, value);
      judge(rg, $sformatf("write of %h", value), status, refused);
    endtask

    task read(uvm_reg rg, output bit [31:0] value, input bit refused = 1'b0);
      uvm_status_e   status;
      uvm_reg_data_t data;
      rg.read(status, data);
      value = data[31:0];
      judge(rg, "read", status, refused);
    endtask

    // Reads the register and compares the bits of the mask
    task check(uvm_reg rg, bit [31:0] expected, bit [31:0] mask = '1);
      bit [31:0] value;
      read(rg, value);
      if ((value & mask) !== (expected & mask))
        `uvm_error("REG_VALUE", $sformatf("%s is %h, and %h is expected in the bits %h", rg.get_name(), value, expected & mask, mask))
    endtask

    protected function void judge(uvm_reg rg, string what, uvm_status_e status, bit refused);
      operations++;
      if (status == (refused ? UVM_NOT_OK : UVM_IS_OK)) return;
      failed++;
      `uvm_error("REG_STATUS", $sformatf("%s of %s ended with %s", what, rg.get_name(), status.name()))
    endfunction

    function void report();
      `uvm_info("REGISTERS", $sformatf("REGISTERS: operations %0d failed %0d", operations, failed), UVM_NONE)
    endfunction
  endclass

  // What must have happened for a pass to count: the column To cover of the item table. A test names its
  // goals at the start and marks each one that it has seen. A goal that stays open fails the test.
  class tb_goals extends uvm_object;
    protected bit reached[string];

    `uvm_object_utils(tb_goals)

    function new(string name = "tb_goals");
      super.new(name);
    endfunction

    function void need(string goal);
      if (!reached.exists(goal)) reached[goal] = 1'b0;
    endfunction

    // A goal that nobody named would never be missed, so it is an error of the test
    function void hit(string goal, bit happened = 1'b1);
      if (!reached.exists(goal)) `uvm_error("GOAL_UNKNOWN", {"the test did not name this goal: ", goal})
      else if (happened) reached[goal] = 1'b1;
    endfunction

    function void report();
      int done = 0;
      foreach (reached[goal])
        if (reached[goal]) done++;
        else `uvm_error("GOAL_OPEN", {"this did not happen: ", goal})
      `uvm_info("GOALS", $sformatf("GOALS: named %0d reached %0d", reached.num(), done), UVM_NONE)
    endfunction
  endclass
endpackage
