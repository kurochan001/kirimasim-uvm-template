// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One request or its separate response. Data is always in physical lanes.
class axi4_manager_item extends uvm_sequence_item;
  `uvm_object_utils(axi4_manager_item)
  bit write;
  burst_t at;
  bit [3:0] cache;
  bit [2:0] prot;
  data_t data[];
  strb_t strb[];

  bit [1:0] resp[];
  bit invalid, was_reset, address_accepted, finished;
  int unsigned transferred;
  cycle_t address_cycle, first_cycle, last_cycle, end_cycle;

  function new(string name = "axi4_manager_item");
    super.new(name);
  endfunction

  function int beats();
    return int'(at.len) + 1;
  endfunction

  function bit valid_shape();
    int bytes = 1 << at.size;
    int start = int'(at.addr[11:0]);
    if (bytes > BYTES || (!cache[1] && cache[3:2] != 0)) return 0;
    case (at.burst)
      FIXED: return beats() <= 16;
      INCR:  return (start / bytes + beats()) * bytes <= 4096;
      WRAP:  return (beats() inside {2, 4, 8, 16}) && start % bytes == 0;
      default: return 0;
    endcase
  endfunction

  function bit valid_request();
    if (!valid_shape()) return 0;
    if (!write) return data.size() == 0 && strb.size() == 0;
    if (data.size() != beats() || strb.size() != beats()) return 0;
    foreach (strb[i]) if ((strb[i] & ~beat_lanes(at, i)) != 0) return 0;
    return 1;
  endfunction

  function bit completed();
    return finished && !was_reset && !invalid;
  endfunction

  function bit okay();
    if (!completed()) return 0;
    foreach (resp[i]) if (resp[i] != OKAY) return 0;
    return 1;
  endfunction

  virtual function string convert2string();
    return $sformatf("%s id=%0d addr=%h beats=%0d transferred=%0d reset=%b invalid=%b",
                     write ? "write" : "read", at.id, at.addr, beats(), transferred, was_reset, invalid);
  endfunction
endclass
