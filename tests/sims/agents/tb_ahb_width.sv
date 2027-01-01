// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Connect the two active roles. A byte model and literal burst addresses
// supply the expected results independently of the agents.
module tb;
  import uvm_pkg::*;
  import ahb_agent_pkg::*;
  `include "uvm_macros.svh"
`ifdef KIRIMA_AHB64
  localparam int DW = 64;
`else
  localparam int DW = 32;
`endif
  localparam int BYTES = DW/8;
  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  ahb_if bus (.clk, .rst_n);
  ahb_if port_bus (.clk, .rst_n);

  assign bus.hsel = 1;
  assign bus.hready = port_bus.hreadyout;
  assign bus.hreadyout = bus.hready;
  assign bus.hresp = port_bus.hresp;
  assign bus.hrdata = port_bus.hrdata;
  assign port_bus.hsel = 1;
  assign port_bus.hready = bus.hready;
  assign port_bus.haddr = bus.haddr;
  assign port_bus.htrans = bus.htrans;
  assign port_bus.hwrite = bus.hwrite;
  assign port_bus.hsize = bus.hsize;
  assign port_bus.hburst = bus.hburst;
  assign port_bus.hprot = bus.hprot;
  assign port_bus.hmastlock = bus.hmastlock;
  assign port_bus.hwdata = bus.hwdata;

  ahb_cfg target_config;
  int stress;
  int fault_addr;
  always @(negedge clk) begin
    if (stress != 0 && target_config != null) begin
      target_config.wait_states = bus.haddr != fault_addr ? 0 : stress == 3 ? 4 : 2;
      target_config.force_error = bus.haddr == fault_addr && stress == 2;
    end
  end

  int handshakes, pauses;
  bit [31:0] accepted_addr[$];
  bit [1:0] accepted_type[$];
  bit [2:0] accepted_burst[$];
  always @(posedge clk) begin
    if (rst_n && bus.hready && bus.htrans[1]) begin
      handshakes++;
      accepted_addr.push_back(bus.haddr);
      accepted_type.push_back(bus.htrans);
      accepted_burst.push_back(bus.hburst);
    end
    if (rst_n && bus.hready && bus.htrans == 1) pauses++;
  end

  class t_ahb_width extends uvm_test;
    `uvm_component_utils(t_ahb_width)
    ahb_agent source, sink;
    ahb_cfg src, dst;
    uvm_tlm_analysis_fifo #(ahb_item) requests, responses;
    int checks, writes, observed;
    bit [7:0] shadow[bit [31:0]];

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      src = new("src");
      dst = new("dst");
      target_config = dst;
      src.vif = bus;
      src.bus_view = 1;
      src.bursts = 1;
      dst.bursts = 1;
      src.role = AHB_MANAGER;
      src.is_active = UVM_ACTIVE;
      dst.vif = port_bus;
      dst.is_active = UVM_ACTIVE;
      dst.size_bytes = 8192;
      uvm_config_db #(ahb_cfg)::set(this, "source", "cfg", src);
      uvm_config_db #(ahb_cfg)::set(this, "sink", "cfg", dst);
      source = ahb_agent::type_id::create("source", this);
      sink = ahb_agent::type_id::create("sink", this);
      requests = new("requests", this);
      responses = new("responses", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      source.ap.connect(requests.analysis_export);
      sink.ap.connect(responses.analysis_export);
    endfunction

    function void require_ok(bit ok, string why);
      checks++;
      if (!ok) `uvm_error("AHB_WIDTH_TEST", $sformatf("cycle %0d: %s", bus.cycle, why))
    endfunction

    function bit [DW-1:0] model(int addr);
      bit [DW-1:0] word;
      int key;
      word = 0;
      for (int i = 0; i < BYTES; i++) begin
        key = addr - (addr % BYTES) + i;
        if (shadow.exists(key)) word[8*i +: 8] = shadow[key];
      end
      return word;
    endfunction

    function void verify(ahb_item r, bit [31:0] addr, bit wr, int size, bit [DW-1:0] value, int delay_count,
                         bit err = 0, bit reset_now = 0);
      ahb_item a, b;
      bit [DW-1:0] wanted;
      bit [BYTES-1:0] mask;
      int lane;
      mask = 0;
      wanted = 0;
      for (int byte_no = 0; byte_no < 2**size; byte_no++) begin
        lane = (addr + byte_no) % BYTES;
        mask[lane] = 1;
        if (wr && !err && !reset_now) shadow[addr+byte_no] = value[8*lane +: 8];
        if (shadow.exists(addr+byte_no)) wanted[8*lane +: 8] = shadow[addr+byte_no];
      end
      if (wr && !err && !reset_now) writes++;
      if (!requests.try_get(a) || !responses.try_get(b)) begin
        require_ok(0, "missing observation");
        return;
      end
      observed++;
      require_ok(r.addr == addr && a.addr == addr && b.addr == addr && a.write == wr && b.write == wr &&
                 a.lanes == mask && b.lanes == mask && r.lanes == mask, $sformatf("wrong owner or lanes at %h", addr));
      require_ok(a.completed() == !reset_now && b.completed() == !reset_now &&
                 r.start_cycle == a.start_cycle && a.start_cycle == b.start_cycle &&
                 r.end_cycle == a.end_cycle && a.end_cycle == b.end_cycle &&
                 r.end_cycle - r.start_cycle == delay_count + 1 + err, "completion edge");
      require_ok(r.accepted && r.was_reset == reset_now && a.was_reset == reset_now && b.was_reset == reset_now &&
                 r.completed() == !reset_now && r.okay() == (!reset_now && !err) && r.okay() == a.okay() &&
                 r.okay() == b.okay() && r.wait_states == delay_count && a.wait_states == delay_count &&
                 b.wait_states == delay_count, {"wrong outcome: ", r.convert2string()});
      if (!err && !reset_now)
        require_ok(a.data === wanted && b.data === wanted && r.data === wanted,
                   $sformatf("lane data at %h expected %h got %h/%h/%h", addr, wanted, a.data, b.data, r.data));
    endfunction

    task lanes();
      ahb_transfer_seq seq;
      ahb_reg_adapter adapter;
      uvm_reg_bus_op rw;
      ahb_item item;
      int addr, cases;
      bit [DW-1:0] pattern;
      adapter = new();
      cases = 0;
      dst.wait_states = 1;
      require_ok($bits(bus.hwdata) == DW && $bits(bus.hrdata) == DW, "wrong pin width");
      for (int size = 0; size <= $clog2(BYTES); size++)
        for (int i = 0; i < BYTES; i += 2**size) begin
          cases++;
          addr = 'h100 + i;
          pattern = 64'h0123_4567_89ab_cdef ^ (64'h1111_1111_1111_1111 * cases);
          seq = new();
          seq.add(addr, 1, pattern, size);
          seq.add(addr, 0, 0, size);
          seq.start(source.sequencer);
          @(negedge clk);
          require_ok(seq.responses.size() == 2, "two responses per lane");
          verify(seq.responses[0], addr, 1, size, pattern, 1);
          verify(seq.responses[1], addr, 0, size, 0, 1);
          require_ok(sink.responder.memory.read_word(addr) === model(addr), "lane changed its neighbor");
          rw.addr = addr;
          rw.kind = UVM_WRITE;
          rw.n_bits = 8 << size;
          rw.data = 'h95;
          rw.byte_en = (1 << (1 << size)) - 1;
          require_ok($cast(item, adapter.reg2bus(rw)), "register adapter type");
          require_ok(!item.invalid && item.data === (64'h95 << (8*i)) && item.lanes == seq.responses[0].lanes,
                     "register lane shift");
          adapter.bus2reg(seq.responses[1], rw);
          require_ok(rw.data == (seq.responses[1].data >> (8*i)) && rw.status == UVM_IS_OK &&
                     rw.byte_en == (1 << (1 << size)) - 1, "register response packing");
        end
      require_ok(cases == 2*BYTES-1, "missing lane");
    endtask

    // Expected addresses use division and remainder, independent of the
    // generator. Check the boundary examples against literal addresses too.
    function bit [31:0] expected_addr(int first, int kind, int bytes, int length, int k);
      automatic int span_bytes = length * bytes;
      automatic int start_of_wrap = (first / span_bytes) * span_bytes;
      if (kind == 0 || kind % 2 == 1) return first + k*bytes;
      return start_of_wrap + (first + k*bytes) % span_bytes;
    endfunction

    // mode 0 is normal, 1 adds waits, 2 adds waits and ERROR, 3 resets
    // while the selected beat is waiting. Earlier writes must survive.
    task burst(int first, int kind, int size, int length, bit wr, int mode, int selected);
      automatic ahb_transfer_seq seq = new();
      automatic int count = mode == 3 ? selected+1 : length;
      automatic int initial_beats = handshakes;
      automatic int initial_busy = pauses;
      automatic int bytes = 2**size;
      int a;
      bit [DW-1:0] payload;
      bit [31:0] literal[4];
      literal = '{'h3fc, 'h3f0, 'h3f4, 'h3f8};
      if (!seq.add_burst(first, kind, size, wr, length)) begin
        require_ok(0, $sformatf("failed to construct burst %0d at %h", kind, first));
        return;
      end
      for (int k = 0; k < length; k++) begin
        a = expected_addr(first, kind, bytes, length, k);
        if (first == 'h3fc && kind == 2 && size == 2) require_ok(a == literal[k], "WRAP4 fixture");
        if (first == 'h3f0 && kind == 3 && size == 2) require_ok(a == 'h3f0 + k*4, "INCR4 fixture");
        payload = {$urandom(), $urandom()};
        seq.requests[k].data = payload;
        if (k == 1) seq.requests[k].busy_before = 1;
      end
      fault_addr = expected_addr(first, kind, bytes, length, selected);
      stress = mode;
      if (mode == 3) begin
        fork
          seq.start(source.sequencer);
          begin
            do @(negedge clk); while (handshakes < initial_beats + count);
            @(negedge clk);
            rst_n = 0;
            repeat (2) @(negedge clk);
            rst_n = 1;
            @(negedge clk);
          end
        join
      end else seq.start(source.sequencer);
      @(negedge clk);
      stress = 0;
      dst.wait_states = 0;
      dst.force_error = 0;
      if (handshakes - initial_beats != count || seq.responses.size() < count) begin
        require_ok(0, $sformatf("burst %0d at %h expected %0d, got %0d handshakes and %0d responses",
                               kind, first, count, handshakes-initial_beats, seq.responses.size()));
        return;
      end
      require_ok(pauses - initial_busy == (count > 1), "BUSY counted as a beat or omitted");
      require_ok(seq.responses.size() == count + (count < length) &&
                 seq.canceled == length - seq.responses.size(), "reset did not cancel the unissued suffix");
      if (count < length)
        require_ok(seq.responses[count].was_reset && !seq.responses[count].accepted, "offered address on reset");
      for (int k = 0; k < count; k++) begin
        a = expected_addr(first, kind, bytes, length, k);
        require_ok(accepted_addr[initial_beats+k] == a && accepted_type[initial_beats+k] == (k == 0 ? 2 : 3) &&
                   accepted_burst[initial_beats+k] == kind,
                   $sformatf("burst %0d beat %0d expected %h got %h", kind, k, a, accepted_addr[initial_beats+k]));
        verify(seq.responses[k], a, wr, size, seq.requests[k].data,
               k != selected || mode == 0 ? 0 : mode == 3 ? 1 : 2,
               mode == 2 && k == selected, mode == 3 && k == selected);
      end
      for (int k = 0; k < length; k++) begin
        a = expected_addr(first, kind, bytes, length, k);
        require_ok(sink.responder.memory.read_word(a) === model(a), $sformatf("byte model mismatch at %h", a));
      end
      require_ok(sink.responder.memory.write_count() == writes && !requests.used() && !responses.used(),
                 "early write or surplus observation");
    endtask

    task exercise_bursts();
      int lengths[8] = '{1, 5, 4, 4, 8, 8, 16, 16};
      int first, count, position;
      automatic ahb_transfer_seq bad = new();
      require_ok(!bad.add_burst('h3f4, 3, 2, 1, 4), "INCR4 crosses 1 KiB");
      require_ok(!bad.add_burst('h3fc, 1, 2, 0, 2), "INCR crosses 1 KiB");
      require_ok(!bad.add_burst(1, 2, 1, 1, 4), "misaligned WRAP4");
      require_ok(!bad.add_burst(0, 0, $clog2(BYTES)+1, 0, 1), "oversized beat");
      require_ok(!bad.add_burst(0, 5, 2, 0, 7), "short INCR8");
      require_ok(!bad.add_burst(0, 1, 2, 0, 0) && !bad.requests.size(), "rejected burst leaked requests");
      require_ok(bad.add_burst(0, 3, 2, 1, 4), "prepare broken burst");
      bad.requests[3].addr = 16;
      require_ok(!bad.valid_bursts(), "nonconsecutive burst accepted");
      first = handshakes;
      $display("PART invalid sequence before any address: AHB_REQUEST");
      bad.start(source.sequencer);
      @(negedge clk);
      require_ok(handshakes == first && bad.responses.size() == 0 && bad.canceled == 4, "emitted bad prefix");
      $display("PART address and byte model:");
      burst('h3f0, 3, 2, 4, 1, 0, 0);
      burst('h3fc, 2, 2, 4, 0, 0, 0);
      for (int kind = 0; kind < 8; kind++) begin
        count = lengths[kind];
        for (int size = 0; size <= $clog2(BYTES); size++) begin
          first = 'h800 + ($urandom_range(63) * (2**size));
          burst(first, kind, size, count, 1, 0, 0);
          burst(first, kind, size, count, 0, 0, 0);
        end
        for (int slot = 0; slot < (kind == 0 ? 1 : 3); slot++) begin
          position = slot == 0 ? 0 : slot == 1 ? count/2 : count-1;
          for (int mode = 1; mode <= 3; mode++) begin
            first = 'hc3c;
            burst(first, kind, 2, count, 1, mode, position);
            burst(first, kind, 2, count, 0, mode, position);
          end
        end
      end
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      $display("PART every lane with neighboring bytes:");
      repeat (3) @(negedge clk);
      rst_n = 1;
      lanes();
      $display("PART burst lengths waits errors and reset:");
      dst.wait_states = 0;
      exercise_bursts();
      require_ok(handshakes == observed && !requests.used() && !responses.used() &&
                 sink.responder.memory.write_count() == writes, "unbalanced transfers");
      $display("WIDTH %0d accepted=%0d writes=%0d", DW, handshakes, writes);
      $display("CHECKS %0d", checks);
      phase.drop_objection(this);
    endtask
  endclass
  initial run_test();
endmodule
