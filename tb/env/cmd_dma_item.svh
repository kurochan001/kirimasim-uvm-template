// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// One command: what software writes into a submission queue, and what the scoreboard notes about it.
class cmd_dma_item extends uvm_sequence_item;
  // Chosen by the solver. A test that wants one command sets the fields itself
  rand bit [1:0]  sq;
  rand bit [7:0]  opcode;
  rand bit [12:0] len;
  rand bit [8:0]  src_line, dst_line;      // the place of SRC and DST in a block of 4 KiB, in units of 8 bytes

  bit [31:0]    src, dst;
  bit [15:0]    cid;
  bit [63:0]    pattern;
  bit [90:0]    reserved;                  // every reserved bit of the command. The engine has to ignore them
  byte unsigned source[];                  // what software wrote at SRC. Empty: an earlier command writes it

  // From the scoreboard
  bit [7:0]    status;
  bit [31:0]   crc;
  bit [7:0]    sq_head;                    // the index after the entry of this command
  bit          overlap;                    // a COPY onto its own source: the data and the CRC are free
  bit          read_error, write_error;
  int unsigned error_cycle;                // the end of the first burst with an error
  int          open_reads, open_writes;    // the other data bursts that were outstanding then
  string       wrong_data;                 // the first wrong data that was written, see data_burst() of the scoreboard
  int unsigned fetch_cycle, done_cycle;    // the last beat of the fetch, and the response of the completion entry
  int          rivals;                     // the queues with a command at the start of the fetch, this one included
  bit          weighted;                   // ARB.MODE at the fetch
  bit [3:0]    weight;
  int          cq_index;
  bit          phase;
  bit          waited;                     // its entry waited for room in the completion queue

  // Legal commands, with the lengths at which something changes more often than the others
  constraint c_opcode { soft opcode inside {[NOP:CRC]}; }
  constraint c_len    { soft len dist {1 := 2, [2:7] :/ 3, 8 := 2, [9:63] :/ 3, 64 := 1, [65:4095] :/ 3, 4096 := 1}; }
  constraint c_lines  { soft src_line dist {0 := 1, [1:510] :/ 3, 511 := 1}; soft dst_line dist {0 := 1, [1:510] :/ 3, 511 := 1}; }

  `uvm_object_utils(cmd_dma_item)

  function new(string name = "cmd_dma_item");
    super.new(name);
  endfunction

  // The rest of the command needs no solver
  function void post_randomize();
    cid      = 16'($urandom);
    pattern  = {$urandom, $urandom};
    reserved = 91'({$urandom, $urandom, $urandom});
  endfunction

  function bit reads();
    return opcode inside {COPY, CRC};
  endfunction

  function bit writes();
    return opcode inside {COPY, FILL};
  endfunction

  // Section 5.4.1 of the specification
  function void pack_words(output int unsigned words[8]);
    words = '{{cid, reserved[7:0], opcode}, {reserved[26:8], len}, src, reserved[58:27], dst, reserved[90:59], pattern[31:0], pattern[63:32]};
  endfunction

  // The strobes of a beat with so many bytes left
  static function bit [7:0] strobes(int left);
    return left >= 8 ? 8'hff : left <= 0 ? 8'h00 : 8'((1 << left) - 1);
  endfunction

  // Puts the source into a memory: that of the agent, or the one that the scoreboard keeps for itself
  function void store_source(axi4_memory memory);
    if (src[2:0] != 0) foreach (source[k]) memory.write(src + 32'(k), source[k]);
    else for (int at = 0; at < source.size(); at += 8) begin
      bit [63:0] line = '0;
      for (int k = 0; k < 8 && at + k < source.size(); k++) line[8*k +: 8] = source[at + k];
      memory.write_line(src + 32'(at), line, strobes(source.size() - at));
    end
  endfunction

  virtual function string convert2string();
    // Triage needs the prefix to recognize a CID such as eabe as a number.
    return $sformatf("SQ %0d CID 0x%h opcode %0d LEN %0d SRC %h DST %h", sq, cid, opcode, len, src, dst);
  endfunction
endclass
