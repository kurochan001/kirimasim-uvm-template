// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
class ahb_sequencer extends uvm_sequencer #(ahb_item);
  `uvm_component_utils(ahb_sequencer)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass

// One request or a pipeline of requests. Supply write data in the selected
// lanes of each item. Responses include requests rejected before acceptance.
class ahb_transfer_seq extends uvm_sequence #(ahb_item);
  `uvm_object_utils(ahb_transfer_seq)
  ahb_item requests[$], responses[$];

  function new(string name = "ahb_transfer_seq");
    super.new(name);
  endfunction

  function void add(bit [31:0] addr, bit write = 0, bit [31:0] data = 0, bit [2:0] size = 2);
    automatic ahb_item t = ahb_item::type_id::create("request");
    t.addr = addr;
    t.write = write;
    t.data = data;
    t.size = size;
    requests.push_back(t);
  endfunction

  task body();
    ahb_item t;
    responses.delete();
    set_response_queue_depth(requests.size() + 1);
    foreach (requests[i]) begin
      t = requests[i];
      start_item(t);
      finish_item(t);
    end
    foreach (requests[i]) begin
      get_response(t, requests[i].get_transaction_id());
      responses.push_back(t);
    end
  endtask
endclass
