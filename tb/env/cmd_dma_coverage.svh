// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Which cases have happened. The scoreboard says what each command was, so a case counts only when its
// command is completed. A combination that the specification makes impossible is in ignore_bins.
class cmd_dma_coverage extends uvm_subscriber #(cmd_dma_item);
  `uvm_component_utils(cmd_dma_coverage)

  typedef enum {FETCH, READ, WRITE, ENTRY} burst_kind_e;
  typedef enum {NO_REGISTER, RO, RW, W1C, WO} access_e;               // the type of a register, as chapter 4 names it
  typedef enum {ACCEPTED, NOT_LISTED, NOT_ALIGNED, LEFT_OUT, STROBE, BELOW, ABOVE, WRONG_TIME} reason_e;     // of a refusal
  typedef enum {FIRST, MIDDLE, LAST, SEVERAL, ONLY} place_e;         // of an entry in its queue, or of a wrong beat in its burst

  cmd_dma_env_cfg    cfg;
  cmd_dma_scoreboard scoreboard;
  uvm_analysis_imp_burst #(axi4_mem_item, cmd_dma_coverage) burst;
  uvm_analysis_imp_irq   #(irq_item, cmd_dma_coverage)      irq;
  uvm_analysis_imp_apb   #(apb_item, cmd_dma_coverage)      apb;

  protected bit [7:0]     opcode_before = 8'hff;     // 0xff: there was no command before
  protected cmd_dma_item  last_done;                 // the command that was completed last
  protected axi4_mem_item ended_reads[$];            // the last ones, fetches and data reads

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

  // The values beside a limit, and the places of SRC and DST in a block of 4 KiB
  covergroup cg_limits with function sample(cmd_dma_item t);
    option.per_instance = 1;
    cp_opcode: coverpoint t.opcode iff (t.status == INVALID_OPCODE) { bins first = {CRC+1}; bins middle = {[CRC+2:254]}; bins last = {255}; }
    cp_length: coverpoint t.len iff (t.status == INVALID_LENGTH) { bins zero = {0}; bins first = {4097}; bins longer = {[4098:8191]}; }
    cp_src: coverpoint t.src[11:3] iff (t.status == OK && t.opcode == COPY) { bins at_0 = {0}; bins at_8 = {1}; bins middle = {[2:510]}; bins at_4088 = {511}; }
    cp_dst: coverpoint t.dst[11:3] iff (t.status == OK && t.opcode == COPY) { bins at_0 = {0}; bins at_8 = {1}; bins middle = {[2:510]}; bins at_4088 = {511}; }
    x_places: cross cp_src, cp_dst;
  endgroup

  // The place of a command in its submission queue
  covergroup cg_sq(int num_sq) with function sample(int sq, int size, place_e place);
    option.per_instance = 1;
    cp_sq: coverpoint sq { bins sq[] = {[0:3]}; ignore_bins absent = {[num_sq:4]}; }
    cp_size: coverpoint size { bins two = {2}; bins three = {3}; bins some = {[4:255]}; bins largest = {256}; }
    cp_place: coverpoint place { bins first = {FIRST}; bins middle = {MIDDLE}; bins last = {LAST}; }
    x_place: cross cp_sq, cp_size, cp_place { ignore_bins two = binsof(cp_size.two) && binsof(cp_place.middle); }
  endgroup

  // A command and the one before it: the engine goes on after an error, and may hold a command already
  covergroup cg_next with function sample(bit [7:0] status, bit held);
    option.per_instance = 1;
    cp_after: coverpoint status { bins ok = {OK}; bins invalid = {[INVALID_OPCODE:INVALID_ADDRESS]}; bins read = {READ_ERROR}; bins write = {WRITE_ERROR}; }
    cp_held: coverpoint held { bins fetched_later = {0}; bins held = {1}; }
    x_next: cross cp_after, cp_held;
  endgroup

  // A command with an error in its data: which bursts failed, and how many others were outstanding at the first of them
  covergroup cg_failed with function sample(bit read, bit write, int others);
    option.per_instance = 1;
    cp_failed: coverpoint {write, read} { bins read = {1}; bins write = {2}; bins both = {3}; }
    cp_others: coverpoint others { bins none = {0}; bins one = {1}; bins several = {[2:$]}; }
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
    x_cause: cross cp_cause, cp_count, cp_timeout {
      ignore_bins off = binsof(cp_cause.timer) && binsof(cp_timeout.off);
      ignore_bins never = binsof(cp_cause.timer) && binsof(cp_count.one);
      // The timer of 1 cycle ends at most 3 cycles after the first completion, and the next one needs at least 4. A person
      // decides on this reason in docs/reviews/rtl-2026-12-23.md
      ignore_bins too_short = binsof(cp_cause.count) && !binsof(cp_count.one) && binsof(cp_timeout.one);
    }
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

  // A burst with an error: which beat, and what the engine was doing. A halted engine only waits for its fetch
  covergroup cg_error with function sample(burst_kind_e kind, place_e beat, bit [1:0] first, bit [1:0] second, bit enabled, bit halted);
    option.per_instance = 1;
    cp_kind: coverpoint kind;
    cp_read: coverpoint kind { bins fetch = {FETCH}; bins read = {READ}; }
    cp_beat: coverpoint beat iff (kind inside {FETCH, READ});
    cp_order: coverpoint {first, second} { bins slverr_first = {{SLVERR, DECERR}}; bins decerr_first = {{DECERR, SLVERR}}; }
    cp_engine: coverpoint {halted, enabled} { bins enabled = {1}; bins disabled = {0}; bins halted = {2, 3}; }
    x_beat: cross cp_read, cp_beat { ignore_bins four_beats = binsof(cp_read.fetch) && binsof(cp_beat) intersect {ONLY}; }
    x_engine: cross cp_kind, cp_engine { ignore_bins waits = binsof(cp_engine.halted) && !binsof(cp_kind) intersect {FETCH}; }
  endgroup

  // A fetch and a data read that were outstanding together. Their IDs differ, so they may end in any order
  covergroup cg_together with function sample(bit fetch_first, bit in_order, bit mixed);
    option.per_instance = 1;
    cp_first: coverpoint fetch_first { bins read = {0}; bins fetch = {1}; }
    cp_order: coverpoint in_order { bins overtaken = {0}; bins in_order = {1}; }
    cp_beats: coverpoint mixed { bins apart = {0}; bins mixed = {1}; }
    x_together: cross cp_first, cp_order, cp_beats;
  endgroup

  // The limit of section 5.5 that set the length of a data burst, when it was one alone
  covergroup cg_split with function sample(bit write, bit sixteen, bit to_4k, bit to_end);
    option.per_instance = 1;
    cp_write: coverpoint write { bins read = {0}; bins write = {1}; }
    cp_limit: coverpoint {sixteen, to_4k, to_end} { bins sixteen_beats = {3'b100}; bins boundary = {3'b010}; bins end_of_transfer = {3'b001}; }
    x_limit: cross cp_write, cp_limit;
  endgroup

  // The register accesses and the reasons of their refusals (section 4.1)
  covergroup cg_access(int absent) with function sample(bit write, access_e kind, reason_e reason);
    option.per_instance = 1;
    cp_write: coverpoint write { bins read = {0}; bins write = {1}; }
    cp_type: coverpoint kind { bins none = {NO_REGISTER}; bins ro = {RO}; bins rw = {RW}; bins w1c = {W1C}; bins wo = {WO}; }
    cp_reason: coverpoint int'(reason) {
      bins accepted = {ACCEPTED}; bins not_listed = {NOT_LISTED}; bins not_aligned = {NOT_ALIGNED}; bins left_out = {LEFT_OUT};
      bins strobe = {STROBE}; bins below = {BELOW}; bins above = {ABOVE}; bins wrong_time = {WRONG_TIME};
      ignore_bins no_such_queue = {absent};          // with four queues none is left out
    }
    x_access: cross cp_write, cp_type, cp_reason {
      ignore_bins no_register = binsof(cp_type.none) && !binsof(cp_reason) intersect {NOT_LISTED, NOT_ALIGNED, LEFT_OUT};
      ignore_bins a_register = !binsof(cp_type.none) && binsof(cp_reason) intersect {NOT_LISTED, NOT_ALIGNED, LEFT_OUT};
      ignore_bins of_writes = binsof(cp_write.read) && binsof(cp_reason) intersect {[STROBE:WRONG_TIME]};
      ignore_bins any_value = (binsof(cp_type.ro) || binsof(cp_type.w1c)) && binsof(cp_reason) intersect {[BELOW:WRONG_TIME]};
      ignore_bins index = binsof(cp_type.wo) && binsof(cp_reason.below);
    }
  endgroup

  // The commands in a queue after a doorbell
  covergroup cg_doorbell with function sample(int commands, int size);
    option.per_instance = 1;
    cp_commands: coverpoint (commands == 0 ? 0 : commands == size - 1 ? 3 : commands == 1 ? 1 : 2) { bins none = {0}; bins one = {1}; bins some = {2}; bins full = {3}; }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    burst = new("burst", this);
    irq = new("irq", this);
    apb = new("apb", this);
    cg_cmd = new();
    cg_sched = new(NUM_SQ);
    cg_cq = new();
    cg_irq = new();
    cg_axi = new();
    cg_limits = new();
    cg_sq = new(NUM_SQ);
    cg_next = new();
    cg_failed = new();
    cg_error = new();
    cg_together = new();
    cg_split = new();
    cg_access = new(NUM_SQ == 4 ? int'(LEFT_OUT) : -1);
    cg_doorbell = new();
  endfunction

  protected static function place_e place(int index, int size);
    return index == 0 ? FIRST : index == size - 1 ? LAST : MIDDLE;
  endfunction

  static function bit crosses(bit [31:0] address, bit [12:0] len);
    return int'(address[11:0]) + int'(len) > 4096;
  endfunction

  virtual function void write(cmd_dma_item t);
    int size;
    cg_cmd.sample(t, opcode_before);
    opcode_before = t.opcode;
    cg_sched.sample(t);
    cg_cq.sample(t, scoreboard.cq_entries);
    cg_limits.sample(t);
    size = scoreboard.sq_entries[t.sq];
    cg_sq.sample(int'(t.sq), size, place((int'(t.sq_head) + size - 1) % size, size));     // sq_head is the index after the command
    if (scoreboard.in_a_row > 1) cg_next.sample(last_done.status, t.fetch_cycle < last_done.done_cycle);
    if (t.read_error || t.write_error) cg_failed.sample(t.read_error, t.write_error, t.open_reads + t.open_writes);
    last_done = t;
  endfunction

  virtual function void write_burst(axi4_mem_item t);
    burst_kind_e kind = t.write ? (t.at.id == 0 ? ENTRY : WRITE) : (t.at.id == 0 ? FETCH : READ);
    cg_axi.sample(kind, t.beats(), t.write ? t.strb[t.strb.size()-1] : 8'h00, t.worst(), int'(t.address_cycle - t.valid_cycle));
    if (t.failed()) sample_error(t, kind);
    if (!t.write) sample_together(t);
    if (kind inside {READ, WRITE} && scoreboard.held.size() > 0) begin
      cmd_dma_item command = scoreboard.held[0];
      bit [32:0]   after = {1'b0, t.at.addr} + 33'(8 * t.beats());
      cg_split.sample(t.write, t.beats() == 16, after[11:0] == 0, after >= {1'b0, t.write ? command.dst : command.src} + 33'(command.len));
    end
  endfunction

  // Register accesses. The scoreboard has seen the access before
  virtual function void write_apb(apb_item t);
    access_e kind;
    reason_e reason;
    int      value, lowest = 0, highest = 32'h7fff_ffff, n = int'(t.addr[6:5]);
    if (!t.completed()) return;
    kind = access_type(t.addr[11:0]);
    case (t.addr[11:0]) inside
      12'h018:                            begin value = int'(t.wdata[7:0]); lowest = 1; end                        // COUNT
      12'h044:                            begin value = int'(t.wdata[8:0]); lowest = 2; highest = 256; end         // CQ_SIZE
      12'h048:                            begin value = int'(t.wdata[7:0]); highest = scoreboard.cq_entries - 1; end
      12'h104, 12'h124, 12'h144, 12'h164: begin value = int'(t.wdata[8:0]); lowest = 2; highest = 256; end         // SQ_SIZE
      12'h10c, 12'h12c, 12'h14c, 12'h16c: begin value = int'(t.wdata[3:0]); lowest = 1; end                        // SQ_WEIGHT
      12'h110, 12'h130, 12'h150, 12'h170: begin value = int'(t.wdata[7:0]); highest = scoreboard.sq_entries[n] - 1; end
      default: ;
    endcase
    if (!t.slverr) reason = ACCEPTED;
    else if (t.addr[1:0] != 0) reason = NOT_ALIGNED;
    else if (kind == NO_REGISTER) reason = t.addr[11:7] == 5'b00010 && t.addr[4:0] != 5'h1c && n >= NUM_SQ ? LEFT_OUT : NOT_LISTED;
    else if (t.strb != 4'hf) reason = STROBE;
    else if (value < lowest) reason = BELOW;
    else if (value > highest) reason = ABOVE;
    else reason = WRONG_TIME;
    cg_access.sample(t.write, kind, reason);
    if (t.write && !t.slverr && t.addr[11:7] == 5'b00010 && t.addr[4:0] == 5'h10) cg_doorbell.sample(scoreboard.rung(n), scoreboard.sq_entries[n]);
  endfunction

  protected static function access_e access_type(bit [11:0] offset);
    case (offset) inside
      12'h000, 12'h008, 12'h024, 12'h030, 12'h034, 12'h038, 12'h04c: return RO;
      12'h004, 12'h00c, 12'h014, 12'h018, 12'h040, 12'h044:          return RW;
      12'h010, 12'h020:                                              return W1C;
      12'h03c, 12'h048:                                              return WO;
      default: if (offset[11:7] != 5'b00010 || int'(offset[6:5]) >= NUM_SQ) return NO_REGISTER;
    endcase
    case (offset[4:0])
      5'h00, 5'h04, 5'h08, 5'h0c: return RW;
      5'h10:                      return WO;
      5'h14, 5'h18:               return RO;
      default:                    return NO_REGISTER;
    endcase
  endfunction

  protected function void sample_error(axi4_mem_item t, burst_kind_e kind);
    place_e   beat;
    bit [1:0] first = OKAY, second = OKAY;
    int       wrong = 0;
    foreach (t.resp[n]) if (t.resp[n] inside {SLVERR, DECERR}) begin
      wrong++;
      beat = place(n, t.resp.size());
      if (first == OKAY) first = t.resp[n];
      else if (second == OKAY && t.resp[n] != first) second = t.resp[n];
    end
    if (wrong > 1) beat = SEVERAL;
    if (t.beats() == 1) beat = ONLY;
    // An entry with an error halts the engine, so it was not halted before
    cg_error.sample(kind, beat, first, second, scoreboard.enabled, scoreboard.halted && kind != ENTRY);
  endfunction

  // Each read of the other kind that ended while this one was outstanding. Bursts with the same ID keep their order
  protected function void sample_together(axi4_mem_item t);
    foreach (ended_reads[n]) begin
      axi4_mem_item other = ended_reads[n];
      if (other.at.id != t.at.id && other.end_cycle >= t.valid_cycle)
        cg_together.sample((t.at.id == 0) == (t.valid_cycle < other.valid_cycle), other.valid_cycle < t.valid_cycle, t.first_cycle < other.end_cycle);
    end
    ended_reads.push_back(t);
    if (ended_reads.size() > 64) void'(ended_reads.pop_front());
  endfunction

  // The edge comes at most 2 cycles after its event. The scoreboard has seen a completion by then. It notes the end of
  // the timer at its next event, which may have come already or not
  virtual function void write_irq(irq_item t);
    bit by_timer;
    if (!t.level || t.in_reset) return;
    by_timer = scoreboard.timeout != 0 && scoreboard.pending > 0 && t.cycle > scoreboard.timer_start + scoreboard.timeout;
    cg_irq.sample((scoreboard.int_status | 4'(by_timer)) & scoreboard.int_enable, by_timer || scoreboard.cpl_by_timer, scoreboard.count, scoreboard.timeout);
  endfunction
endclass
