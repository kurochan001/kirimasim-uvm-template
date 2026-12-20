// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Decides the answer to each burst. The driver calls it in the clock edge that completes the request,
// so an answer can start in the next cycle. A sequencer between them could not promise that, and so the
// agent has none. A test that needs another answer extends this class and overrides it in the factory.
class axi4_mem_responder extends uvm_object;
  axi4_mem_cfg cfg;
  axi4_memory  memory;

  `uvm_object_utils(axi4_mem_responder)

  function new(string name = "axi4_mem_responder");
    super.new(name);
  endfunction

  virtual function void respond(axi4_mem_item t);
    choose_responses(t);
    choose_delays(t);
    if (t.write) store(t);
    else load(t);
  endfunction

  virtual function void choose_responses(axi4_mem_item t);
    bit [1:0] resp;
    t.resp = new[t.write ? 1 : t.beats()];
    for (int n = 0; n < t.beats(); n++) begin
      resp = cfg.response_at(beat_address(t.at, n), t.write);
      if (!t.write) t.resp[n] = resp;
      else if (resp > t.resp[0]) t.resp[0] = resp;
    end
  endfunction

  virtual function void choose_delays(axi4_mem_item t);
    t.wait_before = new[t.write ? 1 : t.beats()];
    foreach (t.wait_before[n])
      t.wait_before[n] = t.write ? between(cfg.b_delay_min, cfg.b_delay_max) : n == 0 ? between(cfg.r_delay_min, cfg.r_delay_max) : between(cfg.r_gap_min, cfg.r_gap_max);
  endfunction

  // A write with an error leaves the memory as it was
  virtual function void store(axi4_mem_item t);
    addr_t line;
    if (t.failed()) return;
    foreach (t.data[n]) begin
      line = beat_address(t.at, n) & ~addr_t'(BYTES - 1);
      for (int k = 0; k < BYTES; k++) if (t.strb[n][k]) memory.write(line + addr_t'(k), t.data[n][8*k +: 8]);
    end
  endfunction

  // The whole line, also for a narrow beat. A beat with an error has wrong data, so that its use shows
  virtual function void load(axi4_mem_item t);
    addr_t line;
    t.data = new[t.beats()];
    foreach (t.data[n]) begin
      line = beat_address(t.at, n) & ~addr_t'(BYTES - 1);
      for (int k = 0; k < BYTES; k++) t.data[n][8*k +: 8] = memory.read(line + addr_t'(k));
      if (t.resp[n] inside {SLVERR, DECERR}) t.data[n] = ~t.data[n];
    end
  endfunction

  protected function int unsigned between(int unsigned low, int unsigned high);
    return low >= high ? low : $urandom_range(high, low);
  endfunction
endclass
