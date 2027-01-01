// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
class axi4_manager_sequencer extends uvm_sequencer #(axi4_manager_item);
  `uvm_component_utils(axi4_manager_sequencer)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass

// Submit an independent batch. Insert a separate sequence boundary when
// a read must observe a preceding write. Collect by UVM ID, not bus ID.
class axi4_manager_seq extends uvm_sequence #(axi4_manager_item);
  `uvm_object_utils(axi4_manager_seq)
  axi4_manager_item requests[$], responses[$];

  function new(string name = "axi4_manager_seq");
    super.new(name);
  endfunction

  function bit add_burst(bit write, addr_t addr, id_t id, int count, int size, int kind);
    axi4_manager_item t;
    if (count < 1 || count > 256 || size < 0 || size > $clog2(BYTES) || kind < 0 || kind > 2)
      return 0;
    t = axi4_manager_item::type_id::create("request");
    t.write = write;
    t.at = '{id, addr, 8'(count-1), 3'(size), 2'(kind)};
    if (!t.valid_shape()) return 0;
    if (write) begin
      t.data = new[count];
      t.strb = new[count];
      foreach (t.strb[n]) t.strb[n] = beat_lanes(t.at, n);
    end
    requests.push_back(t);
    return 1;
  endfunction

  function bit add_read(addr_t addr, id_t id = 0, int size = $clog2(BYTES));
    return add_burst(0, addr, id, 1, size, INCR);
  endfunction

  function bit add_write(addr_t addr, data_t data, id_t id = 0, int size = $clog2(BYTES));
    if (!add_burst(1, addr, id, 1, size, INCR)) return 0;
    requests[$].data[0] = data;
    return 1;
  endfunction

  task body();
    axi4_manager_item t;
    responses.delete();
    set_response_queue_depth(requests.size() + 1);
    foreach (requests[i]) begin
      start_item(requests[i]);
      finish_item(requests[i]);
    end
    foreach (requests[i]) begin
      get_response(t, requests[i].get_transaction_id());
      responses.push_back(t);
    end
  endtask
endclass
