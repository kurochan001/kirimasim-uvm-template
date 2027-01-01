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

class t_axi4_matrix extends t_axi4_mem;
  `uvm_component_utils(t_axi4_matrix)
  int cases;
  bit [3:0] read_codes, write_codes;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // Check both directions. Only walk() determines the bytes available for
  // each strobe. Read back the full enclosing lines to catch adjacent writes.
  task pair(addr_t addr, int beats, int size, int kind, int pattern = 0);
    addr_t bytes[$], base;
    int beat_of[$];
    sent_t x;
    bit [7:0] expected;
    addr_t literal[4];
    cases++;
    send(1, 0, addr, beats, size, kind);
    x = aw_todo[$];
    walk(x.at, bytes, beat_of);
    if (addr == 'h1018 && kind == WRAP && beats == 4 && size == 3) begin
      literal = '{'h1018, 'h1000, 'h1008, 'h1010};
      foreach (literal[k]) same("literal WRAP4 address", bytes[k*8], literal[k]);
    end
    foreach (x.strb[n]) begin
      if (pattern == 1) x.strb[n] = 0;
      if (pattern == 2)
        for (int lane = 0; lane < BYTES; lane++) if ((lane+n)%2) x.strb[n][lane] = 0;
    end
    compare();
    for (int i = 0; i < bytes.size(); i++) begin
      if (i > 0 && bytes[i]/BYTES == bytes[i-1]/BYTES) continue;
      base = (bytes[i] / BYTES) * BYTES;
      for (int j = 0; j < BYTES; j++) begin
        expected = shadow.exists(base+j) ? shadow[base+j] : agent.memory.untouched(base+j);
        same($sformatf("case %0d byte %h", cases, base+j), agent.memory.read(base+j), expected);
        same("written flag", agent.memory.written(base+j), shadow.exists(base+j));
      end
    end
    send(0, 0, addr, beats, size, kind);
    compare();
  endtask

  task shapes();
    int lengths[5] = '{1, 16, 17, 255, 256};
    pair('h1018, 4, 3, WRAP);
    pair('h1801, 256, 3, INCR);
    for (int size = 0; size <= 3; size++) begin
      pair('h2000, 1, size, FIXED);
      pair('h2040, 16, size, FIXED);
      foreach (lengths[i]) pair('h2800, lengths[i], size, INCR);
      for (int count = 2; count <= 16; count *= 2)
        for (int offset = 0; offset < count; offset++)
          pair('h3400 + (offset << size), count, size, WRAP);
      for (int offset = 0; offset < BYTES; offset++) begin
        pair('h3800 + offset, 2, size, INCR);
        pair('h3900 + offset, 2, size, FIXED);
      end
    end
    pair('h3a00, 2, 3, INCR, 1);
    pair('h3b00, 2, 3, INCR, 2);
    pair('h3b03, 2, 3, INCR, 2);
    same("shape pairs", cases, 217);
  endtask

  task check_one(bit wr, addr_t addr, bit [1:0] expected, int count = 1);
    axi4_mem_item active, passive, request;
    sent_t x;
    send(wr, 1, addr, count);
    drain();
    same("one request", requests.used(), 1);
    same("one active report", seen.used(), 1);
    same("one passive report", seen_too.used(), 1);
    same("one completion", done_writes.size() + done_reads.size(), 1);
    if (!requests.try_get(request) || !seen.try_get(active) || !seen_too.try_get(passive)) return;
    if (wr) x = done_writes.pop_front();
    else x = done_reads.pop_front();
    compare_item(x, active);
    compare_item(x, passive);
    same("response count", x.resp.size(), wr ? 1 : count);
    same("worst response", active.worst(), expected);
    same("expected response", response_of(x), expected);
    if (wr) write_codes[expected] = 1;
    else begin
      read_codes[expected] = 1;
      for (int n = 0; n < count; n++) begin
        bit [1:0] want = count == 1 ? expected : n == 1 ? SLVERR : n == 2 ? DECERR : OKAY;
        data_t original = agent.memory.read_line(addr + n*BYTES);
        same("individual read response", x.resp[n], want);
        same("read error data policy", x.data[n], want == OKAY ? original : ~original);
      end
    end
    if (wr && expected == OKAY) same("successful neighbor", agent.memory.read_line(addr), x.data[0]);
  endtask

  task matrix();
    data_t before_lines[3];
    for (int i = 0; i < 3; i++) begin
      before_lines[i] = 'h1010 + i;
      agent.memory.write_line('h4000 + i*BYTES, before_lines[i]);
    end
    cfg.answer('h4008, 'h400f, DECERR, 0, 1);
    check_one(1, 'h4000, DECERR, 3);
    for (int i = 0; i < 3; i++)
      same("rejected burst changed a byte", agent.memory.read_line('h4000 + i*BYTES), before_lines[i]);
    check_one(0, 'h4008, OKAY);
    check_one(1, 'h4010, OKAY);
    check_one(0, 'h4010, OKAY);
    cfg.answer('h4000, 'h4007, SLVERR);
    check_one(1, 'h4000, SLVERR);
    same("failed write left memory unchanged", agent.memory.read_line('h4000), before_lines[0]);
    check_one(0, 'h4000, SLVERR);
    cfg.answer('h4108, 'h410f, SLVERR, 1, 0);
    cfg.answer('h4110, 'h4117, DECERR, 1, 0);
    check_one(0, 'h4100, DECERR, 4);
    same("normal response matrix", {read_codes, write_codes}, 8'hdd);
  endtask

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    repeat (3) @(posedge clk);
    rst_n <= 1;
    start_part("directed shapes and strobes");
    shapes();
    start_part("six normal responses and mixed read");
    matrix();
    $display("MATRIX pairs=%0d read=%h write=%h", cases, read_codes, write_codes);
    phase.drop_objection(this);
  endtask
endclass
