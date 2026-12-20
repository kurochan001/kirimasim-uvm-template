// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Which cases have happened. The scoreboard says what each command was, so a case counts only when its
// command is completed. A combination that the specification makes impossible is in ignore_bins.
class cmd_dma_coverage extends uvm_subscriber #(cmd_dma_item);
  `uvm_component_utils(cmd_dma_coverage)

  typedef enum {FETCH, READ, WRITE, ENTRY} burst_kind_e;

  cmd_dma_env_cfg    cfg;
  cmd_dma_scoreboard scoreboard;
  uvm_analysis_imp_burst #(axi4_mem_item, cmd_dma_coverage) burst;
  uvm_analysis_imp_irq   #(irq_item, cmd_dma_coverage)      irq;

  protected bit [7:0] opcode_before = 8'hff;     // 0xff: there was no command before

  // Operations, lengths and results
  covergroup cg_cmd with function sample(cmd_dma_item t, bit [7:0] previous);
    option.per_instance = 1;
    cp_op: coverpoint t.opcode { bins nop = {NOP}; bins copy = {COPY}; bins fill = {FILL}; bins crc = {CRC}; bins invalid = {[CRC+1:255]}; }
    cp_status: coverpoint t.status { bins ok = {OK}; bins opcode = {INVALID_OPCODE}; bins length = {INVALID_LENGTH}; bins address = {INVALID_ADDRESS};
                                     bins read = {READ_ERROR}; bins write = {WRITE_ERROR}; }
    cp_len: coverpoint int'(t.len) iff (t.status == OK && t.opcode != NOP) {
      bins one = {1}; bins below_a_beat = {[2:7]}; bins beat = {8}; bins some = {[9:63]}; bins sixty_four = {64}; bins many = {[65:4095]}; bins all = {4096}; }
    cp_rest: coverpoint t.len[2:0] iff (t.status == OK && t.opcode != NOP);       // the bytes of the last beat
    cp_data: coverpoint t.opcode iff (t.status == OK) { bins copy = {COPY}; bins fill = {FILL}; bins crc = {CRC}; }
    cp_src_crosses: coverpoint crosses(t.src, t.len) iff (t.status == OK && t.opcode == COPY);
    cp_dst_crosses: coverpoint crosses(t.dst, t.len) iff (t.status == OK && t.opcode == COPY);
    cp_before: coverpoint previous { bins nop = {NOP}; bins copy = {COPY}; bins fill = {FILL}; bins crc = {CRC}; bins invalid = {[CRC+1:254]}; }

    x_op_status: cross cp_op, cp_status {
      ignore_bins nop = binsof(cp_op.nop) && !binsof(cp_status.ok);
      ignore_bins invalid = binsof(cp_op.invalid) && !binsof(cp_status.opcode);
      ignore_bins known = !binsof(cp_op.invalid) && binsof(cp_status.opcode);
      ignore_bins no_read = binsof(cp_op.fill) && binsof(cp_status.read);
      ignore_bins no_write = binsof(cp_op.crc) && binsof(cp_status.write);
    }
    x_op_len: cross cp_data, cp_len;
    x_op_rest: cross cp_data, cp_rest;
    x_boundaries: cross cp_src_crosses, cp_dst_crosses;
    x_pairs: cross cp_before, cp_op;
  endgroup

  // The choice of the arbiter
  covergroup cg_sched(int num_sq) with function sample(cmd_dma_item t);
    option.per_instance = 1;
    cp_sq: coverpoint int'(t.sq) { bins sq[] = {[0:3]}; ignore_bins absent = {[num_sq:4]}; }
    cp_weighted: coverpoint t.weighted;
    cp_rivals: coverpoint t.rivals { bins queues[] = {[1:4]}; ignore_bins absent = {[num_sq+1:5]}; }
    cp_weight: coverpoint t.weight iff (t.weighted) { bins smallest = {1}; bins middle = {[2:14]}; bins largest = {15}; }
    x_sched: cross cp_sq, cp_weighted, cp_rivals;
  endgroup

  // The completion queue
  covergroup cg_cq with function sample(cmd_dma_item t, int size);
    option.per_instance = 1;
    cp_size: coverpoint size { bins two = {2}; bins three = {3}; bins some = {[4:255]}; bins largest = {256}; }
    cp_index: coverpoint (t.cq_index == 0 ? 0 : t.cq_index == size - 1 ? 2 : 1) { bins first = {0}; bins middle = {1}; bins last = {2}; }
    cp_phase: coverpoint t.phase;
    cp_waited: coverpoint t.waited;
    cp_status: coverpoint t.status { bins status[] = {[OK:WRITE_ERROR]}; }
    x_index: cross cp_size, cp_index { ignore_bins two = binsof(cp_size.two) && binsof(cp_index.middle); }
    x_phase: cross cp_phase, cp_index;
    x_waited: cross cp_size, cp_waited;
  endgroup

  // The interrupt: each rising edge, with what the registers say
  covergroup cg_irq with function sample(bit [3:0] raised, bit by_timer, int count, int timeout);
    option.per_instance = 1;
    cp_raised: coverpoint raised { bins cpl = {4'b0001}; bins cmd_err = {4'b0010}; bins fetch_err = {4'b0100}; bins cq_err = {4'b1000}; bins both = {4'b0011}; }
    cp_cause: coverpoint by_timer iff (raised[0]) { bins count = {0}; bins timer = {1}; }
    cp_count: coverpoint count iff (raised[0]) { bins one = {1}; bins some = {[2:254]}; bins largest = {255}; }
    cp_timeout: coverpoint timeout iff (raised[0]) { bins off = {0}; bins one = {1}; bins some = {[2:65534]}; bins largest = {65535}; }
    x_cause: cross cp_cause, cp_count, cp_timeout { ignore_bins off = binsof(cp_cause.timer) && binsof(cp_timeout.off); ignore_bins never = binsof(cp_cause.timer) && binsof(cp_count.one); }
  endgroup

  // The bursts
  covergroup cg_axi with function sample(burst_kind_e kind, int beats, bit [7:0] last_strobe, bit [1:0] resp, int waited);
    option.per_instance = 1;
    cp_kind: coverpoint kind;
    cp_data: coverpoint kind { bins read = {READ}; bins write = {WRITE}; }
    cp_beats: coverpoint beats iff (kind inside {READ, WRITE}) { bins beats[] = {[1:16]}; }
    cp_strobe: coverpoint last_strobe iff (kind == WRITE) { bins bytes[] = {8'h01, 8'h03, 8'h07, 8'h0f, 8'h1f, 8'h3f, 8'h7f, 8'hff}; }
    cp_resp: coverpoint resp { bins okay = {OKAY}; bins exokay = {EXOKAY}; bins slverr = {SLVERR}; bins decerr = {DECERR}; }
    cp_waited: coverpoint waited { bins none = {0}; bins one = {1}; bins few = {[2:10]}; bins many = {[11:$]}; }   // of the address
    x_beats: cross cp_data, cp_beats;
    x_resp: cross cp_kind, cp_resp;
    x_waited: cross cp_kind, cp_waited;
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    burst = new("burst", this);
    irq = new("irq", this);
    cg_cmd = new();
    cg_sched = new(NUM_SQ);
    cg_cq = new();
    cg_irq = new();
    cg_axi = new();
  endfunction

  static function bit crosses(bit [31:0] address, bit [12:0] len);
    return int'(address[11:0]) + int'(len) > 4096;
  endfunction

  virtual function void write(cmd_dma_item t);
    cg_cmd.sample(t, opcode_before);
    opcode_before = t.opcode;
    cg_sched.sample(t);
    cg_cq.sample(t, scoreboard.cq_entries);
  endfunction

  virtual function void write_burst(axi4_mem_item t);
    burst_kind_e kind = t.write ? (t.at.id == 0 ? ENTRY : WRITE) : (t.at.id == 0 ? FETCH : READ);
    cg_axi.sample(kind, t.beats(), t.write ? t.strb[t.strb.size()-1] : 8'h00, t.worst(), int'(t.address_cycle - t.valid_cycle));
  endfunction

  // The edge comes at most 2 cycles after its event, and the scoreboard has seen the event by then
  virtual function void write_irq(irq_item t);
    bit by_timer;
    if (!t.level || t.in_reset) return;
    by_timer = scoreboard.timeout != 0 && scoreboard.pending > 0 && t.cycle > scoreboard.timer_start + scoreboard.timeout;
    cg_irq.sample((scoreboard.int_status | 4'(by_timer)) & scoreboard.int_enable, by_timer, scoreboard.count, scoreboard.timeout);
  endfunction
endclass
