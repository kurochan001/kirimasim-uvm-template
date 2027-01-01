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
  int unsigned canceled;

  function new(string name = "ahb_transfer_seq");
    super.new(name);
  endfunction

  function void add(bit [31:0] addr, bit write = 0, ahb_data_t data = 0, bit [2:0] size = 2);
    automatic ahb_item t = ahb_item::type_id::create("request");
    t.addr = addr;
    t.write = write;
    t.data = data;
    t.size = size;
    requests.push_back(t);
  endfunction

  // Append only complete legal bursts. Fill request data and any busy_before
  // settings on the resulting items before starting the sequence.
  function bit add_burst(bit [31:0] first, bit [2:0] burst, bit [2:0] size, bit write, int unsigned beats);
    automatic int unsigned expected = ahb_length(burst);
    automatic bit [31:0] addr = first;
    if (beats == 0 || (expected && beats != expected) || ahb_lanes(first, size) == 0) return 0;
    if (burst[0] && (longint'(first[9:0]) + (longint'(beats) << size)) > 1024) return 0;
    for (int i = 0; i < beats; i++) begin
      add(addr, write, 0, size);
      requests[$].trans = i == 0 ? 2 : 3;
      requests[$].burst = burst;
      addr = ahb_next(addr, size, burst);
    end
    return 1;
  endfunction

  // Validate a complete burst list before the sequencer releases any of it.
  // Individual raw sequence items still go through the driver's pin checks.
  function bit valid_bursts();
    ahb_chain_t state;
    ahb_item t;
    ahb_lanes_t lanes;
    state = '0;
    foreach (requests[i]) begin
      t = requests[i];
      lanes = ahb_lanes(t.addr, t.size);
      if (t.invalid || t.locked !== 0 || lanes == 0 || $isunknown({t.burst, t.trans, t.prot, t.write}) ||
          (t.write && $isunknown(t.data & ahb_mask(lanes)))) return 0;
      if (t.trans == 2) begin
        if ((state.open && state.left != 0) || t.busy_before || ahb_crosses(t.addr, t.size, t.burst)) return 0;
      end else if (t.trans != 3 || !ahb_matches(state, t.addr, t.size, t.burst, t.write, t.prot) ||
                   state.page != t.addr[31:10]) return 0;
      state = ahb_step(state, t.trans, t.addr, t.size, t.burst, t.write, t.prot);
    end
    return !state.open || state.left == 0;
  endfunction

  task body();
    ahb_item t;
    int issued;
    bit exclusive;
    issued = 0;
    canceled = 0;
    responses.delete();
    exclusive = 0;
    foreach (requests[i]) if (requests[i].burst != 0) exclusive = 1;
    if (exclusive && !valid_bursts()) begin
      canceled = requests.size();
      `uvm_error("AHB_REQUEST", "invalid burst list, no address issued")
      return;
    end
    if (exclusive) lock();
    set_response_queue_depth(requests.size() + 1);
    foreach (requests[i]) begin
      t = requests[i];
      start_item(t);
      finish_item(t);
      issued++;
      if (t.was_reset) break;
    end
    if (exclusive) unlock();
    canceled = requests.size() - issued;
    for (int i = 0; i < issued; i++) begin
      get_response(t, requests[i].get_transaction_id());
      responses.push_back(t);
    end
  endtask
endclass
