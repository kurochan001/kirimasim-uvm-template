// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A directed check of cmd_dma_top without UVM, so that the RTL can be trusted enough to build the
// environment on it. The UVM environment of M3 and M4 replaces most of it.
//
// What each command must do comes from the C++ reference model. Every byte that the engine writes is
// compared as it goes out, and so is every completion entry. The data at an address that nobody wrote
// is a function of the address, so the expected side never looks into the memory.
`ifndef NUM_SQ
`define NUM_SQ 2
`endif
module tb;
  import cmd_dma_model_pkg::*;
  localparam int NUM_SQ = `NUM_SQ;
  // The queues; SQ n is at SQ_AT + n * 64 KiB. No base address is a multiple of the size of its queue
  localparam bit [31:0] CQ_AT = 32'h0010_0010, SQ_AT = 32'h0020_0020;
  localparam bit [11:0] CTRL = 12'h004, STATUS = 12'h008, ARB = 12'h00c, INT_STATUS = 12'h010, INT_ENABLE = 12'h014,
      INT_COALESCE = 12'h018, ERR_INFO = 12'h020, ERR_ADDR = 12'h024, STAT_CPL = 12'h030, STAT_BYTES = 12'h034,
      STAT_CYCLES = 12'h038, STAT_CLEAR = 12'h03c, CQ_BASE = 12'h040, CQ_SIZE = 12'h044, CQ_HEAD = 12'h048, CQ_TAIL = 12'h04c;
  localparam bit [11:0] SQ_BASE = 12'h100, SQ_SIZE = 12'h104, SQ_CTRL = 12'h108, SQ_WEIGHT = 12'h10c, SQ_TAIL = 12'h110,
      SQ_HEAD = 12'h114, SQ_STATUS = 12'h118;
  localparam int NOP = 0, COPY = 1, FILL = 2, CRC = 3;
  localparam int READ_ERROR = 4, WRITE_ERROR = 5;

  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  logic [11:0] paddr = '0;
  logic psel = 1'b0, penable = 1'b0, pwrite = 1'b0, pready, pslverr, irq;
  logic [31:0] pwdata = '0, prdata;
  logic [3:0] pstrb = '0;
  logic m_axi_arid, m_axi_arvalid, m_axi_rid, m_axi_rlast, m_axi_rready, m_axi_awid, m_axi_awvalid, m_axi_wlast, m_axi_wvalid, m_axi_bid, m_axi_bready;
  logic m_axi_arready = 1'b1, m_axi_awready = 1'b1, m_axi_wready = 1'b1, m_axi_rvalid = 1'b0, m_axi_bvalid = 1'b0;
  logic [31:0] m_axi_araddr, m_axi_awaddr;
  logic [7:0] m_axi_arlen, m_axi_awlen, m_axi_wstrb;
  logic [2:0] m_axi_arsize, m_axi_arprot, m_axi_awsize, m_axi_awprot;
  logic [1:0] m_axi_arburst, m_axi_rresp, m_axi_awburst, m_axi_bresp;
  logic [3:0] m_axi_arcache, m_axi_awcache;
  logic [63:0] m_axi_rdata, m_axi_wdata;

  cmd_dma_top #(.NUM_SQ(NUM_SQ)) dut (.*);

  int checks = 0, cycle = 0;
  string phase = "start";
  always @(posedge clk) cycle <= cycle + 1;

  function automatic void check(string what, longint got, longint expected);
    checks++;
    if (got !== expected) $error("[%s] %s: got %0h, expected %0h", phase, what, got, expected);
  endfunction

  function automatic void limit(string what, longint got, longint low, longint high);
    checks++;
    if (got < low || got > high) $error("[%s] %s: got %0d, expected %0d to %0d", phase, what, got, low, high);
  endfunction

  // Memory -----------------------------------------------------------------------------------------

  bit [7:0] memory[bit [31:0]];

  function automatic bit [7:0] untouched(bit [31:0] address);
    bit [31:0] mixed = (address ^ (address >> 7)) * 32'h9e37_79b1;
    return mixed[31:24];
  endfunction

  function automatic bit [7:0] byte_at(bit [31:0] address);
    return memory.exists(address) ? memory[address] : untouched(address);
  endfunction

  // Settings of the AXI subordinate: 0 everywhere gives the memory of section 7.1 of the specification
  int stall = 0;          // percent of the cycles in which each ready is 0
  int latency = 0;        // the most cycles that a response waits
  int aw_stall = 0;       // the same as stall, for write addresses alone
  bit mix = 1'b0;         // read data of the two IDs is interleaved and reordered
  bit [1:0] read_fault[bit [31:0]], write_fault[bit [31:0]];  // responses by the address of a beat, or of a write burst

  typedef struct { bit id; bit [31:0] address; int beats; int due; } burst_t;
  burst_t reads[$], writes[$], answers[$];
  bit [1:0] answer_resp[$];
  typedef struct { bit [63:0] data; bit [7:0] strobe; bit last; } beat_t;
  beat_t beats[$];
  int complete = 0;       // the bursts whose write data has all come
  int most_reads = 0, most_writes = 0;

  function automatic int later();
    return latency == 0 ? 0 : int'($urandom_range(latency));
  endfunction

  function automatic int oldest(bit id);
    foreach (reads[k]) if (reads[k].id == id) return k;
    return -1;
  endfunction

  always @(posedge clk) begin
    automatic int chosen = -1;
    if (!rst_n) begin
      reads.delete(); writes.delete(); answers.delete(); answer_resp.delete(); beats.delete();
      complete = 0;
      m_axi_rvalid <= 1'b0;
      m_axi_bvalid <= 1'b0;
    end else begin
      // Read addresses, then at most one beat of data for the next cycle
      if (m_axi_arvalid && m_axi_arready) reads.push_back('{m_axi_arid, m_axi_araddr, int'(m_axi_arlen) + 1, cycle + later()});
      if (!m_axi_rvalid || m_axi_rready) begin
        m_axi_rvalid <= 1'b0;
        if (mix) begin
          automatic bit first = 1'($urandom);
          chosen = oldest(first);
          if (chosen < 0 || reads[chosen].due > cycle) chosen = oldest(!first);
        end else if (reads.size() > 0) chosen = 0;
        if (chosen >= 0 && reads[chosen].due <= cycle && (stall == 0 || $urandom_range(99) >= stall)) begin
          automatic bit [63:0] data;
          for (int k = 0; k < 8; k++) data[8*k +: 8] = byte_at(reads[chosen].address + k);
          m_axi_rvalid <= 1'b1;
          m_axi_rid    <= reads[chosen].id;
          m_axi_rdata  <= data;
          m_axi_rresp  <= read_fault.exists(reads[chosen].address) ? read_fault[reads[chosen].address] : 2'($urandom_range(1));
          m_axi_rlast  <= reads[chosen].beats == 1;
          reads[chosen].address += 8;
          reads[chosen].beats -= 1;
          if (reads[chosen].beats == 0) reads.delete(chosen);
        end
      end
      // Write addresses and data in any order, then the response
      if (m_axi_awvalid && m_axi_awready) writes.push_back('{m_axi_awid, m_axi_awaddr, int'(m_axi_awlen) + 1, 0});
      if (m_axi_wvalid && m_axi_wready) begin
        beats.push_back('{m_axi_wdata, m_axi_wstrb, m_axi_wlast});
        if (m_axi_wlast) complete++;
      end
      while (complete > 0 && writes.size() > 0) begin
        automatic burst_t burst = writes.pop_front();
        take_write(burst);
        complete--;
        burst.due = cycle + later();
        answers.push_back(burst);
        answer_resp.push_back(write_fault.exists(burst.address) ? write_fault[burst.address] : 2'($urandom_range(1)));
      end
      if (!m_axi_bvalid || m_axi_bready) begin
        m_axi_bvalid <= 1'b0;
        if (answers.size() > 0 && answers[0].due <= cycle) begin
          automatic burst_t burst = answers.pop_front();
          m_axi_bvalid <= 1'b1;
          m_axi_bid    <= burst.id;
          m_axi_bresp  <= answer_resp.pop_front();
        end
      end
    end
    m_axi_arready <= stall == 0 || $urandom_range(99) >= stall;
    m_axi_awready <= (stall == 0 || $urandom_range(99) >= stall) && (aw_stall == 0 || $urandom_range(99) >= aw_stall);
    m_axi_wready  <= stall == 0 || $urandom_range(99) >= stall;
  end

  // What the engine must write ---------------------------------------------------------------------

  // packed, because kirimasim refuses an array of queues of unpacked structures (G3 in docs/notes/tool-gaps.md)
  typedef struct packed { int cid; int status; int unsigned crc; int sq_head; int unsigned bytes; } expected_t;
  expected_t expected[NUM_SQ][$];
  bit [7:0] to_write[bit [31:0]];      // each byte once, until it is written
  bit loose[bit [31:0]];               // bytes of a command with an error: any value, or none
  int entries_done = 0, cq_index = 0, cq_entries = 2, order[$];
  bit cq_phase = 1'b1;
  int unsigned sum_bytes = 0;

  function automatic void take_write(burst_t burst);
    bit bad = write_fault.exists(burst.address) && write_fault[burst.address][1];
    for (int n = 0; n < burst.beats; n++) begin
      automatic beat_t beat = beats.pop_front();
      check("WLAST", beat.last, n == burst.beats - 1);
      if (burst.id == 1'b0) begin
        check("an entry has all strobes", beat.strobe, 8'hff);
        if (n == 0) check_entry(burst, beat.data, beats[0].data, bad);
      end
      for (int k = 0; k < 8; k++) begin
        automatic bit [31:0] address = burst.address + 8 * n + k;
        if (!beat.strobe[k]) continue;
        if (burst.id == 1'b1) begin
          if (to_write.exists(address)) begin
            check($sformatf("byte at %h", address), beat.data[8*k +: 8], to_write[address]);
            to_write.delete(address);
          end else if (!loose.exists(address)) $error("[%s] a byte at %h that no command writes", phase, address);
        end
        if (!bad) memory[address] = beat.data[8*k +: 8];
      end
    end
  endfunction

  function automatic void check_entry(burst_t burst, bit [63:0] low, bit [63:0] high, bit bad);
    automatic int sq = int'(high[17:16]);
    automatic expected_t want;
    check("place of the entry", burst.address, CQ_AT + 16 * cq_index);
    check("beats of the entry", burst.beats, 2);
    if (sq >= NUM_SQ || expected[sq].size() == 0) begin
      $error("[%s] an entry of queue %0d that nobody expects", phase, sq);
      return;
    end
    want = expected[sq][0];
    for (int word = 0; word < 4; word++) begin
      automatic bit [127:0] entry = {high, low};
      check($sformatf("word %0d of the entry of CID %h", word, want.cid), entry[32*word +: 32],
            cmd_dma_model_entry_word(word, want.crc, want.sq_head, sq, want.cid, 32'(cq_phase), want.status));
    end
    if (bad) return;   // the engine halts and drops what it holds
    void'(expected[sq].pop_front());
    order.push_back(sq);
    entries_done++;
    sum_bytes += want.status == 0 ? want.bytes : 0;
    cq_index = cq_index + 1 == cq_entries ? 0 : cq_index + 1;
    if (cq_index == 0) cq_phase = !cq_phase;
  endfunction

  // Rules of the channels and the limits of section 2.3 ---------------------------------------------

  logic ar_wait = 1'b0, aw_wait = 1'b0, w_wait = 1'b0;
  logic [40:0] ar_was, aw_was;
  logic [72:0] w_was;
  int open_reads = 0, open_writes = 0, w_behind = 0, fetches = 0;
  int ar_at[$], b_at[$], r_at = 0, fetch_at = 0, entry_at = 0, doorbell_at = 0;
  wire ar_new = m_axi_arvalid && !ar_wait, aw_new = m_axi_awvalid && !aw_wait;

  always @(posedge clk) begin
    if (!rst_n) begin
      ar_wait <= 1'b0; aw_wait <= 1'b0; w_wait <= 1'b0;
      open_reads = 0; open_writes = 0; w_behind = 0;
    end else begin
      if ($isunknown({m_axi_arvalid, m_axi_awvalid, m_axi_wvalid, irq, pslverr, prdata})) $error("[%s] X on an output", phase);
      if (ar_wait && (!m_axi_arvalid || {m_axi_arid, m_axi_araddr, m_axi_arlen} != ar_was)) $error("[%s] the read address changed before its handshake", phase);
      if (aw_wait && (!m_axi_awvalid || {m_axi_awid, m_axi_awaddr, m_axi_awlen} != aw_was)) $error("[%s] the write address changed before its handshake", phase);
      if (w_wait && (!m_axi_wvalid || {m_axi_wdata, m_axi_wstrb, m_axi_wlast} != w_was)) $error("[%s] the write data changed before its handshake", phase);
      ar_wait <= m_axi_arvalid && !m_axi_arready; ar_was <= {m_axi_arid, m_axi_araddr, m_axi_arlen};
      aw_wait <= m_axi_awvalid && !m_axi_awready; aw_was <= {m_axi_awid, m_axi_awaddr, m_axi_awlen};
      w_wait  <= m_axi_wvalid && !m_axi_wready;   w_was  <= {m_axi_wdata, m_axi_wstrb, m_axi_wlast};
      // outstanding from the cycle of VALID to the cycle of the last handshake, both included
      if (ar_new) open_reads++;
      if (aw_new) begin open_writes++; w_behind++; end
      if (open_reads > most_reads) most_reads = open_reads;
      if (open_writes > most_writes) most_writes = open_writes;
      if (open_reads > 4 || open_writes > 2) $error("[%s] %0d reads and %0d writes are outstanding", phase, open_reads, open_writes);
      if (m_axi_wvalid && w_behind == 0) $error("[%s] WVALID before the AWVALID of its burst", phase);
      if (m_axi_wvalid && m_axi_wready && m_axi_wlast) w_behind--;
      if (m_axi_rvalid && m_axi_rready && m_axi_rlast) open_reads--;
      if (m_axi_bvalid && m_axi_bready) open_writes--;
      if (ar_new) burst_rules("read", m_axi_araddr, m_axi_arlen, {m_axi_arsize, m_axi_arburst, m_axi_arcache, m_axi_arprot});
      if (aw_new) burst_rules("write", m_axi_awaddr, m_axi_awlen, {m_axi_awsize, m_axi_awburst, m_axi_awcache, m_axi_awprot});
      // times, as section 7.2 counts them
      if (psel && penable && pwrite && paddr == SQ_TAIL) doorbell_at = cycle;
      if (m_axi_arvalid && m_axi_arready && !m_axi_arid) begin fetches++; fetch_at = fetches == 1 ? cycle : fetch_at; end
      if (m_axi_arvalid && m_axi_arready && m_axi_arid) ar_at.push_back(cycle);
      if (m_axi_bvalid && m_axi_bready && m_axi_bid) b_at.push_back(cycle);
      if (m_axi_bvalid && m_axi_bready && !m_axi_bid) entry_at = cycle;
    end
  end

  function automatic void burst_rules(string what, bit [31:0] address, bit [7:0] len, bit [11:0] fixed);
    check({what, " burst: fixed signals"}, fixed, {3'd3, 2'd1, 4'd3, 3'd2});
    if (address[2:0] != 0 || len > 15 || int'(address[11:3]) + int'(len) + 1 > 512)
      $error("[%s] a %s burst at %h with %0d beats", phase, what, address, int'(len) + 1);
  endfunction

  // Software ---------------------------------------------------------------------------------------

  task automatic access(bit write, bit [11:0] address, bit [31:0] data, output logic [31:0] read, output logic refused);
    @(negedge clk);
    psel = 1'b1; penable = 1'b0; pwrite = write; paddr = address; pwdata = data; pstrb = write ? 4'hf : 4'h0;
    @(negedge clk);
    penable = 1'b1;
    #1 read = prdata; refused = pslverr;
    @(negedge clk);
    psel = 1'b0; penable = 1'b0;
  endtask

  task automatic put(bit [11:0] address, bit [31:0] data, bit refused = 1'b0);
    logic [31:0] read;
    logic failed;
    access(1'b1, address, data, read, failed);
    check($sformatf("PSLVERR of a write to %h", address), failed, refused);
  endtask

  task automatic get(bit [11:0] address, output logic [31:0] read);
    logic failed;
    access(1'b0, address, 32'd0, read, failed);
    check($sformatf("PSLVERR of a read of %h", address), failed, 1'b0);
  endtask

  task automatic see(string what, bit [11:0] address, bit [31:0] value);
    logic [31:0] read;
    get(address, read);
    check(what, read, value);
  endtask

  function automatic bit [11:0] of(bit [11:0] register, int sq);
    return register + 12'(32 * sq);
  endfunction

  int tail[NUM_SQ], sq_entries[NUM_SQ];
  int next_cid = 1;

  task automatic setup(int sqs, int cqs, bit wrr = 1'b0, int count = 1, int timeout = 0, bit all_queues = 1'b1);
    put(CQ_BASE, CQ_AT);
    put(CQ_SIZE, cqs);
    put(ARB, wrr);
    put(INT_COALESCE, {16'(timeout), 8'd0, 8'(count)});
    for (int n = 0; n < NUM_SQ; n++) begin
      put(of(SQ_BASE, n), SQ_AT + 32'(n) * 32'h1_0000);
      put(of(SQ_SIZE, n), sqs);
      put(of(SQ_CTRL, n), all_queues);
      sq_entries[n] = sqs;
      tail[n] = 0;
      expected[n].delete();
    end
    cq_entries = cqs; cq_index = 0; cq_phase = 1'b1;
    order.delete();
    put(CTRL, 1);
  endtask

  // status -1: what the model says. Another one: the test has put a fault in the way of the command
  task automatic submit(int sq, int opcode, int len = 0, bit [31:0] src = 0, bit [31:0] dst = 0, bit [63:0] pattern = 0, int status = -1);
    automatic int unsigned words[8];
    automatic byte unsigned source[4096], written[4096];
    automatic int unsigned size, model_status, crc, bytes;
    automatic expected_t want;
    words = '{{16'(next_cid), 8'($urandom), 8'(opcode)}, {19'($urandom), 13'(len)}, src, $urandom, dst, $urandom, pattern[31:0], pattern[63:32]};
    foreach (words[w]) for (int k = 0; k < 4; k++) memory[SQ_AT + 32'(sq) * 32'h1_0000 + 32 * tail[sq] + 4 * w + k] = words[w][8*k +: 8];
    foreach (source[k]) source[k] = untouched(src + k);
    cmd_dma_model_execute(words, source, written, size, model_status, crc, bytes);
    tail[sq] = tail[sq] + 1 == sq_entries[sq] ? 0 : tail[sq] + 1;
    want = '{next_cid, status < 0 ? int'(model_status) : status, status < 0 ? crc : 0, tail[sq], bytes};
    expected[sq].push_back(want);
    for (int k = 0; k < size; k++) if (status < 0) to_write[dst + k] = written[k]; else loose[dst + k] = 1'b1;
    next_cid++;
  endtask

  task automatic ring(int sq);
    put(of(SQ_TAIL, sq), tail[sq]);
  endtask

  task automatic settle(int most = 20000);
    automatic int left = most;
    automatic int open;
    logic [31:0] status;
    do begin
      @(negedge clk);
      left--;
      open = 0;
      foreach (expected[n]) open += expected[n].size();
    end while (open > 0 && left > 0);
    check("every command is completed", open, 0);
    do begin get(STATUS, status); left--; end while (status[0] && left > 0);
    check("BUSY goes to 0", status[0], 1'b0);
    check("every byte is written", to_write.num(), 0);
    check("CQ_FULL is 0", status[1], 1'b0);
    put(CQ_HEAD, cq_index);
    see("CQ_TAIL", CQ_TAIL, cq_index);
    foreach (tail[n]) see("SQ_HEAD", of(SQ_HEAD, n), tail[n]);
    to_write.delete();
  endtask

  task automatic disable_engine();
    automatic logic [31:0] status;
    put(CTRL, 0);
    do get(STATUS, status); while (status[0]);
  endtask

  // Places for data, so that no two commands share a byte
  bit [31:0] free_at = 32'h1000_0000;
  function automatic bit [31:0] place(int offset);
    free_at += 32'h2000;
    return free_at + offset;
  endfunction

  // The checks -------------------------------------------------------------------------------------

  task automatic basic();
    static int lengths[] = '{1, 2, 3, 4, 5, 6, 7, 8, 9, 15, 16, 17, 127, 128, 129, 1000, 4095, 4096};
    phase = "basic";
    setup(256, 256);
    put(INT_ENABLE, 32'hf);
    submit(0, NOP);
    ring(0);
    settle();
    limit("latency of a NOP", entry_at - doorbell_at, 1, 40);
    check("irq", irq, 1'b1);
    see("INT_STATUS", INT_STATUS, 32'h1);
    put(INT_STATUS, 32'h1);
    check("irq after the clear", irq, 1'b0);
    foreach (lengths[k]) begin
      submit(k % NUM_SQ, COPY, lengths[k], place(8 * (k % 5)), place(4096 - 8 * k));
      submit(k % NUM_SQ, FILL, lengths[k], 32'h3, place(4096 - 16 * k), {$urandom, $urandom});
      submit(k % NUM_SQ, CRC, lengths[k], place(4096 - 8 * k), 32'h5);
    end
    submit(0, CRC, 8, 32'hffff_fff8);
    submit(0, FILL, 4096, 0, 32'hffff_f000, 64'h0123_4567_89ab_cdef);
    for (int n = 0; n < NUM_SQ; n++) ring(n);
    settle();
    see("no error in the log", ERR_INFO, 32'h0);
    see("STAT_CPL", STAT_CPL, entries_done);
    see("STAT_BYTES", STAT_BYTES, sum_bytes);
  endtask

  task automatic invalid();
    phase = "invalid";
    submit(0, 4, 8);
    submit(0, 255, 0, 1, 1);
    submit(0, COPY, 0);
    submit(0, CRC, 4097);
    submit(0, COPY, 8, 4, 0);
    submit(0, FILL, 8, 0, 32'h101);
    submit(0, FILL, 9, 0, 32'hffff_fff8);
    submit(0, COPY, 4096, 32'hffff_f008, 32'h0);
    submit(0, COPY, 64, place(0), place(0));
    put(INT_STATUS, 32'hf);
    ring(0);
    settle();
    see("INT_STATUS has CMD_ERR and CPL", INT_STATUS, 32'h3);
    put(INT_STATUS, 32'h1);
    see("INT_STATUS keeps CMD_ERR", INT_STATUS, 32'h2);
    see("no error in the log", ERR_INFO, 32'h0);
    see("STAT_CPL", STAT_CPL, entries_done);
    see("STAT_BYTES", STAT_BYTES, sum_bytes);
  endtask

  task automatic performance();
    logic [31:0] cycles_then, cycles_now;
    phase = "performance";
    disable_engine();
    setup(256, 256);
    ar_at.delete(); b_at.delete();
    submit(0, COPY, 4096, 32'h2000_0000, 32'h2001_0000);
    ring(0);
    settle();
    limit("a COPY of 4096 bytes", b_at[$] - ar_at[0], 512, 640);
    $display("MEASURED copy of 4096 bytes: %0d cycles, limit 640", b_at[$] - ar_at[0]);
    for (int k = 0; k < 64; k++) submit(0, COPY, 512, 32'h2100_0000 + 32'(k) * 512, 32'h2200_0000 + 32'(k) * 512);
    fetches = 0;
    get(STAT_CYCLES, cycles_then);
    ring(0);
    settle();
    get(STAT_CYCLES, cycles_now);
    limit("64 COPY of 512 bytes", entry_at - fetch_at, 4096, 7168);
    $display("MEASURED 64 copies of 512 bytes: %0d cycles, limit 7168", entry_at - fetch_at);
    // busy from the edge of the doorbell to the last response
    check("STAT_CYCLES", cycles_now - cycles_then, entry_at - doorbell_at);
    submit(0, NOP);
    ring(0);
    settle();
    $display("MEASURED one NOP: %0d cycles, limit 40", entry_at - doorbell_at);
  endtask

  // The same four commands in each queue. The order of the completions is that of the fetches
  task automatic arbitration(bit wrr);
    automatic int other = NUM_SQ - 1;
    automatic int first;
    phase = wrr ? "weighted round robin" : "round robin";
    if (NUM_SQ == 1) return;
    disable_engine();
    put(of(SQ_WEIGHT, 0), 3);
    put(of(SQ_WEIGHT, other), 2);
    setup(64, 64, wrr, 1, 0, 1'b0);
    for (int k = 0; k < 12; k++) begin submit(0, NOP); submit(other, NOP); end
    ring(0); ring(other);
    put(of(SQ_CTRL, 0), 1); put(of(SQ_CTRL, other), 1);
    settle();
    // the first commands of queue 0 may go before the other queue is on
    first = 0;
    while (order[first] == 0) first++;
    for (int k = first; k < (wrr ? first + 10 : first + 12); k++)
      check($sformatf("choice %0d", k), order[k], (wrr ? (k - first) % 5 < 2 : (k - first) % 2 == 0) ? other : 0);
  endtask

  task automatic full_queue();
    logic [31:0] status;
    phase = "full completion queue";
    disable_engine();
    setup(16, 3);
    for (int k = 0; k < 7; k++) submit(0, NOP);
    ring(0);
    for (int k = 0; k < 7; k++) begin
      if (k % 2 == 0) begin
        automatic int expect_done = k + 2 > 7 ? 7 : k + 2;
        automatic int left = expected[0].size();
        repeat (100) @(negedge clk);
        get(STATUS, status);
        check("CQ_FULL", status[1], k + 2 < 7);
        check("completed so far", 7 - expected[0].size(), expect_done);
        if (k + 2 < 7) begin put(CQ_HEAD, cq_index); get(STATUS, status); end
      end
    end
    settle();
    // The queue becomes full, and no entry waits: settle() sees that CQ_FULL is 0
    submit(0, NOP); submit(0, NOP);
    ring(0);
    settle();
  endtask

  // Data that is ready long before the subordinate takes the next address
  task automatic slow_addresses();
    phase = "slow write addresses";
    aw_stall = 97;
    submit(0, FILL, 4096, 0, place(0), 64'h1234_5678_9abc_def0);
    submit(0, COPY, 1024, place(0), place(8));
    ring(0);
    settle();
    aw_stall = 0;
  endtask

  task automatic coalescing();
    automatic int start;
    phase = "coalescing";
    disable_engine();
    setup(64, 64, 1'b0, 3, 200);
    put(INT_STATUS, 32'hf);
    put(INT_ENABLE, 32'h1);
    for (int k = 0; k < 3; k++) submit(0, NOP);
    ring(0);
    @(posedge irq);
    check("the count raises irq", entries_done >= 3, 1'b1);
    limit("cycles from the completion to irq", cycle - entry_at, 0, 2);
    put(INT_STATUS, 32'h1);
    settle();
    submit(0, NOP);
    ring(0);
    @(posedge irq);
    // the first rising edge that samples irq at 1 is the next one
    limit("cycles of the timeout", cycle - entry_at, 200, 202);
    put(INT_STATUS, 32'h1);
    settle();
    repeat (300) @(negedge clk);
    check("no second interrupt", irq, 1'b0);
  endtask

  task automatic data_errors();
    automatic bit [31:0] from = place(0), to = place(8);
    phase = "data errors";
    disable_engine();
    setup(64, 64);
    put(INT_STATUS, 32'hf);
    read_fault[from + 32'h108] = 2'd2;       // the 34th beat: in the third burst
    submit(0, COPY, 4096, from, to, 0, READ_ERROR);
    submit(0, COPY, 100, place(0), place(0));
    ring(0);
    settle();
    see("INT_STATUS", INT_STATUS, 32'h3);
    see("ERR_INFO", ERR_INFO, 32'h0000_0211);
    see("ERR_ADDR", ERR_ADDR, from + 32'h100);
    write_fault[to + 32'h78] = 2'd3;         // the second burst of a FILL that starts 8 bytes after a boundary
    submit(0, FILL, 4000, 0, to, 64'h55, WRITE_ERROR);
    write_fault.delete(to + 32'h78);
    write_fault[to + 32'h80] = 2'd3;
    ring(0);
    settle();
    see("ERR_INFO with OVERFLOW", ERR_INFO, 32'h0000_0213);
    see("ERR_ADDR stays", ERR_ADDR, from + 32'h100);
    put(ERR_INFO, 32'h3);
    submit(0, FILL, 4000, 0, to, 64'h55, WRITE_ERROR);
    ring(0);
    settle();
    see("ERR_INFO of a write", ERR_INFO, 32'h0000_0321);
    see("ERR_ADDR of a write", ERR_ADDR, to + 32'h80);
    put(ERR_INFO, 32'h3);
    read_fault.delete(); write_fault.delete();
    // A read error that follows a write error decides the status, and the log keeps the first
    from = place(0); to = place(0);
    write_fault[to] = 2'd2;
    read_fault[from + 32'h110] = 2'd3;       // the third burst
    submit(0, COPY, 4096, from, to, 0, READ_ERROR);
    ring(0);
    settle();
    see("ERR_INFO of a write before a read", ERR_INFO, 32'h0000_0223);
    see("ERR_ADDR of a write before a read", ERR_ADDR, to);
    put(ERR_INFO, 32'h3);
    read_fault.delete(); write_fault.delete(); loose.delete();
    submit(0, COPY, 4096, place(0), place(0));
    ring(0);
    settle();
  endtask

  task automatic fetch_error();
    automatic int sq = NUM_SQ - 1;
    logic [31:0] status;
    phase = "fetch error";
    disable_engine();
    setup(8, 64);
    put(INT_STATUS, 32'hf);
    read_fault[SQ_AT + 32'(sq) * 32'h1_0000 + 32 + 16] = 2'd3;
    submit(sq, NOP);
    submit(sq, FILL, 20, 0, place(0), 64'h1);
    ring(sq);
    repeat (200) @(negedge clk);
    check("one command is left", expected[sq].size(), 1);
    see("SQ_STATUS", of(SQ_STATUS, sq), 32'h1);
    see("SQ_HEAD stays", of(SQ_HEAD, sq), 32'h1);
    see("INT_STATUS", INT_STATUS, 32'h5);
    see("ERR_INFO", ERR_INFO, 32'h0000_0301 | 32'(sq) << 12);
    see("ERR_ADDR", ERR_ADDR, SQ_AT + 32'(sq) * 32'h1_0000 + 32);
    get(STATUS, status);
    check("not busy", status[0], 1'b0);
    read_fault.delete();
    put(ERR_INFO, 32'h3);
    put(of(SQ_CTRL, sq), 0);
    see("STOPPED stays", of(SQ_STATUS, sq), 32'h1);
    put(of(SQ_CTRL, sq), 1);
    see("STOPPED is 0", of(SQ_STATUS, sq), 32'h0);
    settle();
  endtask

  task automatic entry_error();
    automatic int done;
    phase = "entry error";
    disable_engine();
    setup(8, 4);
    put(INT_STATUS, 32'hf);
    write_fault[CQ_AT + 16] = 2'd2;
    for (int k = 0; k < 5; k++) submit(0, NOP);
    ring(0);
    repeat (200) @(negedge clk);
    done = entries_done;
    check("one command is completed", 5 - expected[0].size(), 1);
    see("STATUS has HALTED alone", STATUS, 32'h4);
    see("CQ_TAIL stays", CQ_TAIL, 32'h1);
    see("INT_STATUS", INT_STATUS, 32'h9);
    see("ERR_INFO", ERR_INFO, 32'h0000_0231);
    see("ERR_ADDR", ERR_ADDR, CQ_AT + 16);
    put(ERR_INFO, 32'h3);
    write_fault.delete();
    disable_engine();
    see("HALTED stays after the disable", STATUS, 32'h4);
    setup(8, 4);
    see("HALTED is 0 after the enable", STATUS, 32'h0);
    see("SQ_HEAD", SQ_HEAD, 32'h0);
    submit(0, COPY, 24, place(0), place(0));
    ring(0);
    settle();
  endtask

  // Chapter 3: one edge with the reset drops everything, and the engine writes nothing more for it
  task automatic reset_in_traffic();
    phase = "reset in traffic";
    disable_engine();
    setup(32, 32);
    stall = 20; latency = 10;
    for (int k = 0; k < 6; k++) submit(0, k % 2 == 0 ? COPY : FILL, 4096, place(0), place(64 * k), 64'h77);
    ring(0);
    for (int k = 0; k < 4; k++) begin
      repeat ($urandom_range(400, 20)) @(negedge clk);
      rst_n = 1'b0;
      @(negedge clk);
      rst_n = 1'b1;
      #1 check("outputs after the reset", {m_axi_arvalid, m_axi_awvalid, m_axi_wvalid, irq, pslverr, pready}, 6'b000001);
      foreach (expected[n]) expected[n].delete();
      to_write.delete();
      entries_done = 0; sum_bytes = 0;
      see("STATUS", STATUS, 32'h0);
      see("CTRL", CTRL, 32'h0);
      see("SQ_HEAD", SQ_HEAD, 32'h0);
      see("CQ_TAIL", CQ_TAIL, 32'h0);
      see("STAT_CYCLES", STAT_CYCLES, 32'h0);
      repeat (50) @(negedge clk);
      setup(32, 32);
      for (int n = 0; n < NUM_SQ; n++) begin
        submit(n, COPY, 3000, place(8), place(16));
        submit(n, CRC, 77, place(8));
        ring(n);
      end
      settle();
      submit(0, COPY, 4096, place(8), place(16));
      ring(0);
    end
    settle();
    stall = 0; latency = 0;
  endtask

  task automatic random_traffic();
    phase = "random traffic";
    disable_engine();
    setup(32, 17, 1'b1, 4, 100);
    stall = 40; latency = 30; mix = 1'b1;
    repeat (12) begin
      for (int k = 0; k < 4; k++) for (int n = 0; n < NUM_SQ; n++) begin
        automatic int len = $urandom_range(3) == 0 ? int'($urandom_range(4096, 1)) : int'($urandom_range(80, 1));
        submit(n, int'($urandom_range(3)), len, place(8 * $urandom_range(512)), place(8 * $urandom_range(512)), {$urandom, $urandom});
        if ($urandom_range(1) == 1) ring(n);
      end
      for (int n = 0; n < NUM_SQ; n++) ring(n);
      settle(60000);
    end
    stall = 0; latency = 0; mix = 1'b0;
    see("STAT_CPL", STAT_CPL, entries_done);
    see("STAT_BYTES", STAT_BYTES, sum_bytes);
    put(STAT_CLEAR, 1);
    see("STAT_CPL after the clear", STAT_CPL, 0);
    see("STAT_BYTES after the clear", STAT_BYTES, 0);
    see("STAT_CYCLES after the clear", STAT_CYCLES, 0);
  endtask

  initial begin
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    basic();
    invalid();
    performance();
    arbitration(1'b0);
    arbitration(1'b1);
    full_queue();
    slow_addresses();
    coalescing();
    data_errors();
    fetch_error();
    entry_error();
    reset_in_traffic();
    random_traffic();
    check("the engine used 4 outstanding reads", most_reads, 4);
    check("the engine used 2 outstanding writes", most_writes, 2);
    $display("CHECKS %0d", checks);
    $finish;
  end
endmodule
