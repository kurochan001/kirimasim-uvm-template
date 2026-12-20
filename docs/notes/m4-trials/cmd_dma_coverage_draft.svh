// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Which cases have happened. The scoreboard says what each command was, so a case counts only when its
// command is completed. A combination that the specification makes impossible is in ignore_bins.
//
// The events of a clock edge wait for the negedge of clk after it. The scoreboard has seen all of them by then, in
// whatever order the monitors ran. `history` keeps what the scoreboard knew before each edge, because a burst
// arrives here at its end, and some of its cases belong to its start. The numbers are sections of the specification.
class cmd_dma_coverage extends uvm_subscriber #(cmd_dma_item);
  `uvm_component_utils(cmd_dma_coverage)

  typedef enum {FETCH, DATA_READ, ENTRY, DATA_WRITE} kind_e;
  typedef enum {INDEX_0, INDEX_MIDDLE, INDEX_LAST} index_e;
  typedef enum {BEAT_FIRST, BEAT_MIDDLE, BEAT_LAST, BEAT_SEVERAL, BEAT_ONLY} beat_e;
  typedef enum {BY_WEIGHT, BY_EMPTY, BY_OFF, BY_STOPPED, GOES_ON, GOES_ON_LATER, NO_TURN} turn_e;
  typedef enum {NO_ERROR, ONE_READ, TWO_READS, ONE_WRITE, TWO_WRITES, READ_FIRST, WRITE_FIRST, SAME_CYCLE} errors_e;

  // What the scoreboard knows in one cycle
  typedef struct packed {
    bit       enabled, halted, fetching, has_room;   // has_room: the engine holds fewer than two commands
    bit       timer_ended;                           // the timer of 5.8 has ended, and the scoreboard has not noted it yet
    bit [2:0] reads, writes;                         // data bursts with an accepted address and no end
    bit [3:0] on, stopped, filled;                   // of each submission queue
    bit [3:0] int_status, int_enable;
  } state_t;

  localparam int KEPT = 4096;                        // cycles. No burst of the memory agent takes so long

  cmd_dma_env_cfg    cfg;
  cmd_dma_scoreboard scoreboard;
  uvm_analysis_imp_burst #(axi4_mem_item, cmd_dma_coverage) burst;
  uvm_analysis_imp_irq   #(irq_item, cmd_dma_coverage)      irq;

  // The events since the last look
  protected cmd_dma_item  commands[$];
  protected axi4_mem_item bursts[$];
  protected irq_item      edges[$];

  protected state_t       history[KEPT];             // history[c % KEPT] is the state that the clock edge c samples
  protected int unsigned  now, known_from;           // the next clock edge, and the first one in history
  protected bit           known;                     // something is in history
  protected axi4_mem_item ended_reads[$];            // the last read bursts
  protected cmd_dma_item  previous;                  // the command completed last since the enable
  protected int           chosen, turn_left;         // the queue chosen last since the enable, or -1
  protected int unsigned  idle_from;                 // since the last fetch no queue was eligible in this cycle, or 0
  protected bit [3:0]     fetched;                   // the queues with a fetch since the enable
  protected int           tails[4], count, timeout;
  protected bit           open_coalescing;           // INT_COALESCE was written with completions pending (5.8)
  protected int           read_errors, write_errors; // of the command that is executed
  protected int unsigned  read_error_at, write_error_at;

  // The start of a burst, known at its end: the wait for READY and what else was outstanding then
  covergroup cg_address with function sample(bit write, int waited, int outstanding, bit with_fetch);
    option.per_instance = 1;
    cp_channel: coverpoint write { bins read_address = {0}; bins write_address = {1}; }
    cp_wait:    coverpoint waited { bins none = {0}; bins one = {1}; bins two_to_ten = {[2:10]}; bins more_than_ten = {[11:$]}; }
    // 2.3: the signals of a channel stay until its handshake, on each channel
    x_wait:     cross cp_channel, cp_wait;
    cp_reads:   coverpoint outstanding iff (!write) { bins one = {1}; bins two = {2}; bins three = {3}; bins four = {4}; }
    cp_fetch:   coverpoint with_fetch iff (!write) { bins data_reads_alone = {0}; bins with_a_fetch = {1}; }
    // 2.3: at most 4 read bursts are outstanding, the fetch included
    x_reads:    cross cp_reads, cp_fetch;
    cp_writes:  coverpoint outstanding iff (write) { bins one = {1}; bins two = {2}; }
  endgroup

  // The end of the later one of a fetch and a data read that were outstanding together
  covergroup cg_read_pair with function sample(bit fetch_asked_first, bit asked_first_ends_first, bit mixed);
    option.per_instance = 1;
    cp_asked: coverpoint fetch_asked_first { bins data_read_first = {0}; bins fetch_first = {1}; }
    cp_order: coverpoint asked_first_ends_first { bins overtaken = {0}; bins in_order = {1}; }
    cp_beats: coverpoint mixed { bins one_after_the_other = {0}; bins mixed = {1}; }
    // 2.3: the data of the two IDs may arrive in any order, also interleaved beat by beat
    x_pair:   cross cp_asked, cp_order, cp_beats;
  endgroup

  // The end of a data burst
  covergroup cg_data_burst with function sample(bit write, int beats, bit at_sixteen, bit at_end, bit at_boundary, bit partial);
    option.per_instance = 1;
    cp_direction: coverpoint write { bins read = {0}; bins write = {1}; }
    cp_beats:     coverpoint beats { bins beats[] = {[1:16]}; }
    // 2.3 and 5.5: each burst has 1 to 16 beats, reads from SRC and writes from DST
    x_beats:      cross cp_direction, cp_beats;
    cp_limit:     coverpoint {at_sixteen, at_end, at_boundary} {
      bins boundary = {3'b001}; bins end_of_transfer = {3'b010}; bins end_at_boundary = {3'b011}; bins sixteen = {3'b100};
      bins sixteen_at_boundary = {3'b101}; bins sixteen_at_end = {3'b110}; bins all_three = {3'b111};
    }
    // 5.5: as many beats as these three limits allow, for a transfer from SRC and for one to DST
    x_limit:      cross cp_direction, cp_limit;
    cp_last:      coverpoint partial iff (write && at_end) { bins all_strobes = {0}; bins some_strobes = {1}; }
    cp_last_size: coverpoint beats iff (write && at_end) { bins one_beat = {1}; bins two_to_fifteen = {[2:15]}; bins sixteen = {16}; }
    // 5.5: the last beat of the transfer has the low LEN mod 8 strobes, wherever it is in its burst
    x_last:       cross cp_last, cp_last_size;
  endgroup

  // The end of a fetch without an error
  covergroup cg_fetch with function sample(int queue, int entries, index_e index, bit wrapped);
    option.per_instance = 1;
    cp_queue: coverpoint queue { bins queue[] = {[0:NUM_SQ-1]}; }
    cp_size:  coverpoint entries { bins two = {2}; bins three = {3}; bins middle = {[4:255]}; bins full_256 = {256}; }
    cp_index: coverpoint index { bins first = {INDEX_0}; bins middle = {INDEX_MIDDLE}; bins last = {INDEX_LAST}; }
    // 5.2: queue n is a ring of SQ_SIZE[n].ENTRIES entries, entry i is at SQ_BASE[n] + 32 x i
    x_place:  cross cp_queue, cp_size, cp_index {
      ignore_bins no_middle = binsof(cp_size.two) && binsof(cp_index.middle);      // 5.2: the entries are 0 and 1
    }
    cp_wrap:  coverpoint wrapped { bins from_last_to_0 = {1}; }
    x_wrap:   cross cp_queue, cp_wrap;         // 5.2: the index after ENTRIES - 1 is 0, and each queue has its own size
  endgroup

  // The choice of the arbiter, in the cycle before ARVALID of the fetch. `sure` is 0 when the eligible queues
  // changed in the cycles in which the choice may have been made (5.3), so that nobody can say what it was made from
  covergroup cg_choice with function sample(bit sure, bit weighted, int eligible, int last, turn_e turn, int weight);
    option.per_instance = 1;
    cp_mode:     coverpoint weighted iff (sure && last >= 0) { bins round_robin = {0}; bins weighted = {1}; }
    cp_eligible: coverpoint eligible iff (sure && last >= 0) {
      bins q0 = {1}; bins q1 = {2}; bins q0_q1 = {3}; bins q2 = {4}; bins q0_q2 = {5}; bins q1_q2 = {6}; bins q0_q1_q2 = {7}; bins q3 = {8};
      bins q0_q3 = {9}; bins q1_q3 = {10}; bins q0_q1_q3 = {11}; bins q2_q3 = {12}; bins q0_q2_q3 = {13}; bins q1_q2_q3 = {14}; bins all_four = {15};
      ignore_bins left_out = {[2**NUM_SQ:31]};                                    // 8: NUM_SQ leaves these queues out
    }
    cp_last:     coverpoint last iff (sure) { bins queue[] = {[0:NUM_SQ-1]}; }
    // 5.3: both modes search the eligible queues from the one after the queue chosen last
    x_choice:    cross cp_mode, cp_eligible, cp_last;
    // 5.1: after an enable the search starts with queue 0
    cp_first:    coverpoint weighted iff (sure && last < 0) { bins round_robin = {0}; bins weighted = {1}; }
    cp_turn_end: coverpoint turn { bins by_weight = {BY_WEIGHT}; bins queue_empty = {BY_EMPTY}; bins queue_off = {BY_OFF}; bins queue_stopped = {BY_STOPPED}; }
    cp_weight:   coverpoint weight iff (turn inside {BY_WEIGHT, BY_EMPTY, BY_OFF, BY_STOPPED}) { bins one = {1}; bins two_to_fourteen = {[2:14]}; bins fifteen = {15}; }
    // 5.3: the same queue again until WEIGHT times in a row, or until it is not eligible
    x_turn:      cross cp_weight, cp_turn_end {
      // 5.3: a queue with the weight 1 has had its whole turn with one choice, so its turn cannot end early
      ignore_bins no_early_end = binsof(cp_weight.one) && !binsof(cp_turn_end.by_weight);
    }
    // 5.3: a turn does not end while no queue is eligible, and goes on with what is left
    cp_goes_on:  coverpoint turn { bins at_once = {GOES_ON}; bins after_a_pause = {GOES_ON_LATER}; }
  endgroup

  // A write of SQ_TAIL that moves the tail. `commands` are those in the queue after it
  covergroup cg_doorbell with function sample(int commands, int entries, bit on, bit stopped);
    option.per_instance = 1;
    // 5.2: a queue holds at most ENTRIES - 1 commands. With 2 entries one command fills it
    cp_commands: coverpoint (commands == entries - 1 ? 3 : commands == 1 ? 1 : 2) { bins one = {1}; bins some = {2}; bins full = {3}; }
    // 5.2: SQ_TAIL is accepted while the queue is off. 6.3: a stopped queue keeps its commands
    cp_queue:    coverpoint (!on ? 0 : stopped ? 1 : 2) { bins off = {0}; bins stopped = {1}; bins on = {2}; }
  endgroup

  // A completed command, at the response of its completion entry
  covergroup cg_command with function sample(cmd_dma_item t, bit follows, bit [7:0] earlier, bit [7:0] earlier_status, bit was_held, int crossed,
                                             int entries, index_e index, errors_e errors);
    option.per_instance = 1;
    cp_operation: coverpoint t.opcode { bins nop = {NOP}; bins copy = {COPY}; bins fill = {FILL}; bins crc = {CRC}; bins unknown = {[CRC+1:255]}; }
    cp_status:    coverpoint t.status { bins ok = {OK}; bins invalid_opcode = {INVALID_OPCODE}; bins invalid_length = {INVALID_LENGTH};
                                        bins invalid_address = {INVALID_ADDRESS}; bins read_error = {READ_ERROR}; bins write_error = {WRITE_ERROR}; }
    // 5.4.3: the checks depend on the fields that the operation uses. 5.7: what each status means
    x_status:     cross cp_operation, cp_status {
      ignore_bins unknown_fails_first = binsof(cp_operation.unknown) && !binsof(cp_status.invalid_opcode);          // 5.4.3: check 1 gives the status
      ignore_bins known_opcode = !binsof(cp_operation.unknown) && binsof(cp_status.invalid_opcode);                 // 5.4.3: check 1
      ignore_bins nop_uses_no_field = binsof(cp_operation.nop) && !binsof(cp_status.ok);                            // 5.4.2: no data, and 5.4.3: no check
      ignore_bins fill_reads_nothing = binsof(cp_operation.fill) && binsof(cp_status.read_error);                   // 5.4.2
      ignore_bins crc_writes_nothing = binsof(cp_operation.crc) && binsof(cp_status.write_error);                   // 5.4.2
    }
    // 5.4.3, check 1, with the values beside the limit
    cp_unknown:   coverpoint t.opcode iff (t.status == INVALID_OPCODE) { bins first_after_crc = {CRC+1}; bins middle = {[CRC+2:254]}; bins last = {255}; }

    cp_moves:     coverpoint t.opcode iff (t.status == OK) { bins copy = {COPY}; bins fill = {FILL}; bins crc = {CRC}; }
    cp_length:    coverpoint t.len iff (t.status == OK) { bins one = {1}; bins two_to_seven = {[2:7]}; bins eight = {8}; bins middle = {[9:4095]}; bins longest = {4096}; }
    cp_rest:      coverpoint t.len[2:0] iff (t.status == OK) { bins rest[] = {[0:7]}; }
    // 5.4.1 and 5.5: these three use LEN. One reads and writes, one writes alone, one reads alone
    x_length:     cross cp_moves, cp_length;
    // 5.5: the strobes of the last beat, and the bytes after the end of the source
    x_rest:       cross cp_moves, cp_rest;
    // 5.4.3, check 2, with the values beside the limits
    cp_bad_length: coverpoint t.len iff (t.status == INVALID_LENGTH) { bins zero = {0}; bins first_too_long = {4097}; bins longer = {[4098:8191]}; }

    cp_earlier:   coverpoint earlier iff (follows) { bins nop = {NOP}; bins copy = {COPY}; bins fill = {FILL}; bins crc = {CRC}; bins unknown = {[CRC+1:255]}; }
    // 5.4.4: a command reads the data that all commands before it have written
    x_pair:       cross cp_earlier, cp_operation;
    // 5.3: the engine holds up to two commands
    cp_was_held:  coverpoint was_held iff (follows) { bins fetched_later = {0}; bins held_behind = {1}; }
    // 6.2: the engine executes the next command as usual
    cp_earlier_status: coverpoint earlier_status iff (follows) { bins ok = {OK}; bins invalid = {[INVALID_OPCODE:INVALID_ADDRESS]}; bins read_error = {READ_ERROR}; bins write_error = {WRITE_ERROR}; }

    cp_src:       coverpoint t.src[11:3] iff (t.status == OK && t.opcode == COPY) { bins at_0 = {0}; bins at_8 = {1}; bins middle = {[2:510]}; bins at_4088 = {511}; }
    cp_dst:       coverpoint t.dst[11:3] iff (t.status == OK && t.opcode == COPY) { bins at_0 = {0}; bins at_8 = {1}; bins middle = {[2:510]}; bins at_4088 = {511}; }
    // 5.5: SRC and DST split a COPY into bursts apart from each other
    x_places:     cross cp_src, cp_dst;
    cp_crossed:   coverpoint crossed iff (t.status == OK) { bins none = {0}; bins src_alone = {1}; bins dst_alone = {2}; bins both = {3}; }
    // 5.5: the beats up to the next multiple of 4096 bytes, for the transfers that the operation has
    x_crossed:    cross cp_moves, cp_crossed {
      ignore_bins fill_has_no_src = binsof(cp_moves.fill) && binsof(cp_crossed) intersect {1, 3};                   // 5.4.2
      ignore_bins crc_has_no_dst  = binsof(cp_moves.crc) && binsof(cp_crossed) intersect {2, 3};                    // 5.4.2
    }

    cp_cq_size:   coverpoint entries { bins two = {2}; bins three = {3}; bins middle = {[4:255]}; bins full_256 = {256}; }
    cp_cq_index:  coverpoint index { bins first = {INDEX_0}; bins middle = {INDEX_MIDDLE}; bins last = {INDEX_LAST}; }
    // 5.7: a ring of CQ_SIZE.ENTRIES entries, entry i is at CQ_BASE + 16 x i
    x_cq_place:   cross cp_cq_size, cp_cq_index {
      ignore_bins no_middle = binsof(cp_cq_size.two) && binsof(cp_cq_index.middle);                                 // 5.7: the entries are 0 and 1
    }
    cp_phase:     coverpoint t.phase { bins phase_1 = {1}; bins phase_0 = {0}; }
    // 5.7: the phase bit is inverted each time the index moves to 0
    x_phase:      cross cp_phase, cp_cq_index;
    // 5.7: the engine waits with the entry while the queue is full
    cp_cq_room:   coverpoint t.waited { bins at_once = {0}; bins waited_for_room = {1}; }

    // 6.2: READ_ERROR if a data read had an error, also when a data write had one
    cp_errors:    coverpoint errors { bins one_read = {ONE_READ}; bins several_reads = {TWO_READS}; bins one_write = {ONE_WRITE}; bins several_writes = {TWO_WRITES};
                                      bins read_then_write = {READ_FIRST}; bins write_then_read = {WRITE_FIRST}; bins same_cycle = {SAME_CYCLE}; }
  endgroup

  // A burst with at least one error response, at its end. `others` had an accepted address and no end
  covergroup cg_error with function sample(kind_e kind, bit [1:0] resp, beat_e beat, bit [1:0] second, int others, bit enabled, bit halted, bit queue_on);
    option.per_instance = 1;
    cp_kind:     coverpoint kind { bins fetch = {FETCH}; bins data_read = {DATA_READ}; bins entry = {ENTRY}; bins data_write = {DATA_WRITE}; }
    cp_resp:     coverpoint resp { bins slverr = {SLVERR}; bins decerr = {DECERR}; }
    // 2.3: SLVERR and DECERR are errors. 6.1: each kind of burst has its own handling, and the log keeps the response
    x_resp:      cross cp_kind, cp_resp;
    cp_read:     coverpoint kind iff (kind inside {FETCH, DATA_READ}) { bins fetch = {FETCH}; bins data_read = {DATA_READ}; }
    cp_beat:     coverpoint beat iff (kind inside {FETCH, DATA_READ}) { bins first = {BEAT_FIRST}; bins middle = {BEAT_MIDDLE}; bins last = {BEAT_LAST}; bins several = {BEAT_SEVERAL}; bins only_one = {BEAT_ONLY}; }
    // 6.5: at least one error response makes the error of a burst, which the engine takes at the last beat
    x_beat:      cross cp_read, cp_beat {
      ignore_bins fetch_has_4_beats = binsof(cp_read.fetch) && binsof(cp_beat.only_one);                            // 5.3
    }
    // 6.5: RESP of the log is the response of the first beat with an error
    cp_two:      coverpoint {resp, second} iff (beat == BEAT_SEVERAL) { bins slverr_then_decerr = {{SLVERR, DECERR}}; bins decerr_then_slverr = {{DECERR, SLVERR}}; }
    cp_others:   coverpoint others { bins none = {0}; bins one = {1}; bins several = {[2:$]}; }
    // 6.2: outstanding bursts run to their end. 6.3: the other queues go on. 6.4: an outstanding fetch runs to its end
    x_others:    cross cp_kind, cp_others {
      // 5.4.4 and 5.7: no data burst is outstanding beside an entry. 5.3: at most one fetch is
      ignore_bins entry_beside_one_fetch = binsof(cp_kind.entry) && binsof(cp_others.several);
    }
    cp_engine:   coverpoint (halted ? 2 : enabled ? 0 : 1) { bins enabled = {0}; bins disabled = {1}; bins halted = {2}; }
    // 5.1: after a disable the engine completes the commands that it holds and an outstanding fetch. 6.4: so does a fetch at a halt
    x_engine:    cross cp_kind, cp_engine {
      ignore_bins halted_executes_nothing = binsof(cp_engine.halted) && !binsof(cp_kind.fetch);                     // 6.4
    }
    // 5.2: a fetch that is outstanding goes on when its queue is switched off
    cp_queue:    coverpoint queue_on iff (kind == FETCH && enabled && !halted) { bins switched_off = {0}; bins on = {1}; }
  endgroup

  // An event that sets a bit of INT_STATUS, once for each bit. `together` has the bits that the handshakes of this cycle set
  covergroup cg_interrupt with function sample(int number, bit old, bit enable, bit [3:0] together, bit by_timer, int count, int timeout);
    option.per_instance = 1;
    cp_bit:      coverpoint number { bins cpl = {0}; bins cmd_err = {1}; bins fetch_err = {2}; bins cq_err = {3}; }
    cp_old:      coverpoint old { bins was_0 = {0}; bins was_1 = {1}; }
    cp_enable:   coverpoint enable { bins disabled = {0}; bins enabled = {1}; }
    // 5.8: the engine sets the bits whatever INT_ENABLE is. 4.1: a bit stays 1 until software clears it
    x_bit:       cross cp_bit, cp_old, cp_enable;
    cp_cause:    coverpoint by_timer iff (number == 0) { bins count = {0}; bins timer = {1}; }
    cp_count:    coverpoint count iff (number == 0) { bins one = {1}; bins middle = {[2:254]}; bins most = {255}; }
    cp_timeout:  coverpoint timeout iff (number == 0) { bins no_timer = {0}; bins one = {1}; bins middle = {[2:65534]}; bins longest = {65535}; }
    // 5.8: the count reaches COUNT, or it has not returned to 0 after TIMEOUT cycles
    x_cause:     cross cp_cause, cp_count, cp_timeout {
      ignore_bins timer_is_off = binsof(cp_cause.timer) && binsof(cp_timeout.no_timer);                             // 5.8
      ignore_bins nothing_pending = binsof(cp_cause.timer) && binsof(cp_count.one);                                 // 5.8: each completion sets the count to 0
      // 5.8: the timer ends at most 3 cycles after the first completion, and 2.1: one port B brings one completion in a cycle
      ignore_bins too_many = binsof(cp_cause.count) && binsof(cp_count.most) && binsof(cp_timeout.one);
    }
    // 5.8: the events come from R and B, which can have a handshake in the same cycle
    cp_together: coverpoint together {
      bins cpl_and_cmd_err = {4'b0011, 4'b0111}; bins cpl_and_fetch_err = {4'b0101, 4'b0111}; bins cmd_err_and_fetch_err = {4'b0110, 4'b0111}; bins fetch_err_and_cq_err = {4'b1100};
      // 1.4 and 6.4: an entry with an error completes no command, and 2.1: B brings one response in a cycle
      ignore_bins one_response = {4'b1001, 4'b1010, 4'b1011, 4'b1101, 4'b1110, 4'b1111};
    }
  endgroup

  // An edge of irq
  covergroup cg_irq with function sample(bit level, bit by_enable, bit [3:0] bits);
    option.per_instance = 1;
    // 5.8: irq is 1 while a bit of INT_STATUS and the same bit of INT_ENABLE are 1, so either of them can move it
    cp_edge:   coverpoint {level, by_enable} { bins rises_with_event = {2'b10}; bins rises_with_enable = {2'b11}; bins falls_with_clear = {2'b00}; bins falls_with_enable = {2'b01}; }
    cp_raised: coverpoint bits iff (level) { bins cpl = {1}; bins cmd_err = {2}; bins fetch_err = {4}; bins cq_err = {8}; bins several = {3, [5:7], [9:15]}; }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    burst = new("burst", this);
    irq = new("irq", this);
    cg_address = new(); cg_read_pair = new(); cg_data_burst = new(); cg_fetch = new(); cg_choice = new();
    cg_doorbell = new(); cg_command = new(); cg_error = new(); cg_interrupt = new(); cg_irq = new();
    chosen = -1;
  endfunction

  // A completed command, after the scoreboard has judged it
  virtual function void write(cmd_dma_item t);
    commands.push_back(t);
  endfunction

  // A burst on AXI, after its response
  virtual function void write_burst(axi4_mem_item t);
    bursts.push_back(t);
  endfunction

  // An edge of irq
  virtual function void write_irq(irq_item t);
    edges.push_back(t);
  endfunction

  // 5.5: a range of LEN bytes goes over a multiple of 4096 bytes. The sequences use it too
  static function bit crosses(bit [31:0] address, bit [12:0] len);
    return int'(address[11:0]) + int'(len) > 4096;
  endfunction

  // Each cycle -------------------------------------------------------------------------------------------------

  virtual task run_phase(uvm_phase phase);
    forever begin
      bit in_reset;
      @(posedge cfg.clk_rst.clk);
      in_reset = !cfg.clk_rst.rst_n;      // section 3: a pulse of rst_n between two rising edges is no reset
      @(negedge cfg.clk_rst.clk);
      if (in_reset) forget();
      else look();
      commands.delete(); bursts.delete(); edges.delete();
    end
  endtask

  // A reset drops everything that was on its way (section 3)
  protected function void forget();
    known = 1'b0;
    ended_reads.delete();
    open_coalescing = 1'b0;
    foreach (tails[n]) tails[n] = 0;
    count = 1; timeout = 0;
    read_errors = 0; write_errors = 0;
    start_queues();
  endfunction

  // 5.1: a change of CTRL.ENABLE from 0 to 1 empties the queues, and the arbiter starts with queue 0
  protected function void start_queues();
    previous = null;
    chosen = -1; turn_left = 0; idle_from = 0;
    fetched = '0;
    open_coalescing = 1'b0;
  endfunction

  // The clock edge now - 1 has passed, and the scoreboard has seen its events
  protected function void look();
    state_t was, is;
    now = cfg.clk_rst.cycle;
    is = state();
    if (!known) begin known = 1'b1; known_from = now; was = is; end
    else was = history[(now - 1) % KEPT];
    history[now % KEPT] = is;
    if (is.enabled && !was.enabled) start_queues();

    foreach (bursts[n]) look_at_burst(bursts[n], was);
    foreach (commands[n]) look_at_command(commands[n]);
    look_at_interrupt(was, is);
    foreach (edges[n]) look_at_irq(edges[n], was, is);
    foreach (bursts[n]) if (kind_of(bursts[n]) == ENTRY) begin read_errors = 0; write_errors = 0; end
    look_at_doorbells(was, is);
    if (eligible(is) == 0 && idle_from == 0) idle_from = now;
  endfunction

  protected function state_t state();
    state = '0;
    state.enabled = scoreboard.enabled; state.halted = scoreboard.halted; state.fetching = scoreboard.fetching;
    state.has_room = scoreboard.held.size() < 2;
    state.reads = 3'(scoreboard.reads_open); state.writes = 3'(scoreboard.writes_open);
    state.on = scoreboard.sq_enabled; state.stopped = scoreboard.stopped;
    for (int n = 0; n < NUM_SQ; n++) state.filled[n] = scoreboard.rung(n) > 0;
    state.int_status = scoreboard.int_status; state.int_enable = scoreboard.int_enable;
    state.timer_ended = scoreboard.timeout != 0 && scoreboard.pending > 0 && now > scoreboard.timer_start + scoreboard.timeout;
  endfunction

  protected function bit recorded(int unsigned cycle);
    return known && cycle >= known_from && cycle <= now && now - cycle < KEPT;
  endfunction

  // 5.3: the queues that the arbiter may choose, and whether the engine may start a fetch
  protected static function bit [3:0] eligible(state_t s);
    return s.on & ~s.stopped & s.filled;
  endfunction

  protected static function bit may_fetch(state_t s);
    return s.enabled && !s.halted && eligible(s) != 0 && !s.fetching && s.has_room && s.reads < 4;
  endfunction

  protected static function kind_e kind_of(axi4_mem_item t);
    if (t.write) return t.at.id == 0 ? ENTRY : DATA_WRITE;
    return t.at.id == 0 ? FETCH : DATA_READ;
  endfunction

  protected static function index_e place(int index, int entries);
    return index == 0 ? INDEX_0 : index == entries - 1 ? INDEX_LAST : INDEX_MIDDLE;
  endfunction

  // Bursts -----------------------------------------------------------------------------------------------------

  protected function void look_at_burst(axi4_mem_item t, state_t was);
    kind_e kind = kind_of(t);
    if (recorded(t.valid_cycle)) begin
      state_t s = history[t.valid_cycle % KEPT];      // without this burst, whose address was accepted later
      int others = t.write ? int'(s.writes) : int'(s.reads) + int'(s.fetching);
      cg_address.sample(t.write, int'(t.address_cycle - t.valid_cycle), 1 + others, kind == FETCH || s.fetching);
    end
    if (!t.write) look_at_pairs(t);
    if (kind == FETCH && scoreboard.fetch_sq >= 0) look_at_fetch(t, scoreboard.fetch_sq, was);
    if (kind inside {DATA_READ, DATA_WRITE} && scoreboard.held.size() > 0) look_at_data(t, scoreboard.held[0]);
    if (t.failed()) look_at_error(t, kind, was);
  endfunction

  // The bursts of one ID end in their order, so the other one of a pair has the other ID
  protected function void look_at_pairs(axi4_mem_item t);
    foreach (ended_reads[n]) begin
      axi4_mem_item other = ended_reads[n];
      bit           fetch_first;
      if (other.at.id == t.at.id || other.end_cycle < t.valid_cycle) continue;
      fetch_first = (t.at.id == 0) == (t.valid_cycle < other.valid_cycle);
      // `other` ended first
      cg_read_pair.sample(fetch_first, other.valid_cycle < t.valid_cycle, t.first_cycle < other.end_cycle);
    end
    ended_reads.push_back(t);
    if (ended_reads.size() > 64) void'(ended_reads.pop_front());
  endfunction

  protected function void look_at_data(axi4_mem_item t, cmd_dma_item command);
    bit [32:0] range_end = 33'(t.write ? command.dst : command.src) + 33'((int'(command.len) + 7) / 8 * 8);
    bit [32:0] burst_end = 33'(t.at.addr) + 33'(8 * t.beats());
    cg_data_burst.sample(t.write, t.beats(), t.beats() == 16, burst_end == range_end, burst_end[11:0] == 0, t.write && t.strb[t.beats()-1] != 8'hff);
    if (t.failed() && t.write) begin if (write_errors == 0) write_error_at = t.end_cycle; write_errors++; end
    if (t.failed() && !t.write) begin if (read_errors == 0) read_error_at = t.end_cycle; read_errors++; end
  endfunction

  protected function void look_at_error(axi4_mem_item t, kind_e kind, state_t was);
    beat_e    beat = BEAT_ONLY;
    bit [1:0] resp = OKAY, second = OKAY;         // of the first two beats with an error
    int       failures = 0, others;
    foreach (t.resp[n]) if (t.resp[n] inside {SLVERR, DECERR}) begin
      beat = n == 0 ? BEAT_FIRST : n == t.resp.size() - 1 ? BEAT_LAST : BEAT_MIDDLE;
      if (failures == 0) resp = t.resp[n];
      else if (second == OKAY && t.resp[n] != resp) second = t.resp[n];
      failures++;
    end
    if (t.beats() == 1) beat = BEAT_ONLY;
    else if (failures > 1) beat = BEAT_SEVERAL;
    // The scoreboard counted this burst too, unless it is an entry
    others = int'(was.reads) + int'(was.writes) + int'(was.fetching) - int'(kind != ENTRY);
    cg_error.sample(kind, resp, beat, second, others, was.enabled, was.halted, kind != FETCH || scoreboard.fetch_sq < 0 || was.on[scoreboard.fetch_sq]);
  endfunction

  // Fetches ----------------------------------------------------------------------------------------------------

  protected function void look_at_fetch(axi4_mem_item t, int queue, state_t was);
    int entries = scoreboard.sq_entries[queue];
    int index = int'(t.at.addr - scoreboard.sq_base[queue]) / 32;
    look_at_choice(t, queue);
    chosen = queue;
    idle_from = 0;
    if (t.failed() || was.halted || scoreboard.halted) return;       // the head does not move (6.3 and 6.4)
    cg_fetch.sample(queue, entries, place(index, entries), index == 0 && fetched[queue]);
    fetched[queue] = 1'b1;
  endfunction

  protected function void look_at_choice(axi4_mem_item t, int queue);
    int unsigned at = t.valid_cycle - 1;          // the last cycle in which the choice can have been made
    state_t      s;
    bit          sure = recorded(at);
    turn_e       turn = NO_TURN;
    int          weight = chosen >= 0 ? int'(scoreboard.weight[chosen]) : 0;
    if (sure) begin
      s = history[at % KEPT];
      sure = may_fetch(s) && eligible(s)[queue];
      // Back to the first cycle in which the engine could choose: the eligible queues have to be the same in all of them
      while (sure && recorded(at - 1) && may_fetch(history[(at - 1) % KEPT])) begin
        at--;
        if (eligible(history[at % KEPT]) != eligible(s)) sure = 1'b0;
      end
    end
    if (scoreboard.weighted) begin
      if (chosen == queue && turn_left > 0) begin
        turn = idle_from != 0 && idle_from < t.valid_cycle ? GOES_ON_LATER : GOES_ON;
        turn_left--;
      end else begin
        if (chosen >= 0 && turn_left == 0) turn = BY_WEIGHT;
        else if (chosen >= 0 && sure) begin
          // One reason alone. A queue that is off and empty ended its turn for either of them
          if (s.stopped[chosen]) turn = BY_STOPPED;
          else if (!s.on[chosen] && s.filled[chosen]) turn = BY_OFF;
          else if (s.on[chosen] && !s.filled[chosen]) turn = BY_EMPTY;
        end
        turn_left = int'(scoreboard.weight[queue]) - 1;
      end
    end
    cg_choice.sample(sure, scoreboard.weighted, int'(eligible(s)), chosen, turn, weight);
  endfunction

  // Commands ---------------------------------------------------------------------------------------------------

  protected function void look_at_command(cmd_dma_item t);
    errors_e errors = NO_ERROR;
    int      crossed = int'(t.reads() && crosses(t.src, t.len)) + 2 * int'(t.writes() && crosses(t.dst, t.len));
    bit      follows = previous != null;
    if (read_errors > 0 && write_errors > 0) errors = read_error_at < write_error_at ? READ_FIRST : read_error_at > write_error_at ? WRITE_FIRST : SAME_CYCLE;
    else if (read_errors > 0) errors = read_errors > 1 ? TWO_READS : ONE_READ;
    else if (write_errors > 0) errors = write_errors > 1 ? TWO_WRITES : ONE_WRITE;
    cg_command.sample(t, follows, follows ? previous.opcode : 8'h0, follows ? previous.status : 8'h0, follows && t.fetch_cycle < previous.done_cycle, crossed,
                      scoreboard.cq_entries, place(t.cq_index, scoreboard.cq_entries), errors);
    previous = t;
  endfunction

  // The doorbells show as a tail that moves. One that leaves the tail where it is cannot be seen here
  protected function void look_at_doorbells(state_t was, state_t is);
    for (int n = 0; n < NUM_SQ; n++) begin
      if (scoreboard.sq_tail[n] != tails[n] && was.enabled && is.enabled)
        cg_doorbell.sample(scoreboard.rung(n), scoreboard.sq_entries[n], is.on[n], is.stopped[n]);
      tails[n] = scoreboard.sq_tail[n];
    end
  endfunction

  // Interrupt --------------------------------------------------------------------------------------------------

  protected function void look_at_interrupt(state_t was, state_t is);
    bit [3:0] events = '0, old = was.int_status;
    bit       timer = is.timer_ended && !was.timer_ended;
    // 5.8: a write of INT_COALESCE with completions pending leaves open what they do, until the next enable
    if ((scoreboard.count != count || scoreboard.timeout != timeout) && scoreboard.pending > 0) open_coalescing = 1'b1;
    count = scoreboard.count; timeout = scoreboard.timeout;
    old[0] |= was.timer_ended;
    foreach (commands[n]) begin
      events[0] = scoreboard.pending == 0;         // this completion has reached COUNT
      events[1] = commands[n].status != OK;
    end
    foreach (bursts[n]) if (bursts[n].failed()) case (kind_of(bursts[n]))
      FETCH:   events[2] = 1'b1;
      ENTRY:   events[3] = 1'b1;
      default: ;
    endcase
    for (int n = 0; n < 4; n++) if (events[n] && !(n == 0 && open_coalescing)) cg_interrupt.sample(n, old[n], is.int_enable[n], events, 1'b0, count, timeout);
    if (timer && !open_coalescing) cg_interrupt.sample(0, old[0], is.int_enable[0], events, 1'b1, count, timeout);
  endfunction

  // `was` is the state of the cycle whose level the item reports, and the one before it shows what software changed
  protected function void look_at_irq(irq_item t, state_t was, state_t is);
    state_t   earlier;
    bit [3:0] bits;
    if (t.in_reset || !recorded(t.cycle - 1)) return;
    earlier = history[(t.cycle - 1) % KEPT];
    bits = (was.int_status | {3'b000, was.timer_ended || is.timer_ended}) & was.int_enable;
    cg_irq.sample(t.level, was.int_enable != earlier.int_enable, bits);
  endfunction
endclass
