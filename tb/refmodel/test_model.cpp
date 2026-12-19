// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Unit tests of the reference model of cmd_dma. The expected values come from the specification, as
// literals or computed in another way than in the model.
#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <string>
#include <type_traits>
#include <vector>

#include "cmd_dma_model.h"

namespace {

using cmd_dma::Command;
using cmd_dma::Result;
using cmd_dma::Status;
using Bytes = std::vector<std::uint8_t>;

int checks = 0;
int failures = 0;

template <typename T>
unsigned long long number(T value) {
  if constexpr (std::is_enum_v<T>) {
    return static_cast<unsigned long long>(static_cast<std::underlying_type_t<T>>(value));
  } else {
    return static_cast<unsigned long long>(value);
  }
}

template <typename Got, typename Want>
void expect(const std::string& what, Got got, Want want) {
  ++checks;
  if (number(got) != number(want)) {
    ++failures;
    std::printf("FAIL %s: got 0x%llx, expected 0x%llx\n", what.c_str(), number(got), number(want));
  }
}

void expect_bytes(const std::string& what, const Bytes& got, const Bytes& want) {
  ++checks;
  if (got == want) {
    return;
  }
  ++failures;
  std::size_t at = 0;
  while (at < got.size() && at < want.size() && got[at] == want[at]) {
    ++at;
  }
  std::printf("FAIL %s: %zu bytes, expected %zu, first difference at byte %zu\n", what.c_str(), got.size(),
              want.size(), at);
}

Command make(unsigned opcode, std::uint32_t len, std::uint32_t src, std::uint32_t dst, std::uint64_t pattern = 0) {
  Command command;
  command.opcode = static_cast<std::uint8_t>(opcode);
  command.cid = 0x1234;
  command.len = len;
  command.src = src;
  command.dst = dst;
  command.pattern = pattern;
  return command;
}

std::string describe(const Command& c) {
  char text[96];
  std::snprintf(text, sizeof text, "opcode 0x%02x len %u src 0x%08x dst 0x%08x", static_cast<unsigned>(c.opcode),
                static_cast<unsigned>(c.len), static_cast<unsigned>(c.src), static_cast<unsigned>(c.dst));
  return text;
}

Bytes noise(std::size_t size, std::uint32_t seed) {
  Bytes bytes(size);
  for (std::uint8_t& byte : bytes) {
    seed = seed * 1664525u + 1013904223u;
    byte = static_cast<std::uint8_t>(seed >> 24);
  }
  return bytes;
}

// The CRC of section 5.6 as a division of polynomials, bit by bit and without a reflected register: the
// initial value inverts the first 32 bits of the message with 32 zeros behind it, and the remainder is
// reflected and inverted.
std::uint32_t crc_by_division(const Bytes& data) {
  std::vector<int> bits;
  for (std::uint8_t byte : data) {
    for (int bit = 0; bit < 8; ++bit) {
      bits.push_back((byte >> bit) & 1);
    }
  }
  bits.insert(bits.end(), 32, 0);
  for (int i = 0; i < 32; ++i) {
    bits[i] ^= 1;
  }
  const std::uint64_t divisor = 0x11EDC6F41ull;
  for (std::size_t at = 0; at + 32 < bits.size(); ++at) {
    if (bits[at] != 0) {
      for (int i = 0; i <= 32; ++i) {
        bits[at + i] ^= static_cast<int>((divisor >> (32 - i)) & 1);
      }
    }
  }
  // The first bit of the remainder is the coefficient of x^31. Reflected, it is bit 0 of the result.
  std::uint32_t result = 0;
  for (int i = 0; i < 32; ++i) {
    result |= static_cast<std::uint32_t>(bits[bits.size() - 32 + i]) << i;
  }
  return ~result;
}

// Section 5.4.1: each of the 256 bits alone, against the rows of the table.
void test_decode() {
  struct Row {
    unsigned offset, low, high;
    char field;
    unsigned shift;
  };
  const Row rows[] = {{0x00, 0, 7, 'o', 0},  {0x00, 16, 31, 'c', 0}, {0x04, 0, 12, 'l', 0}, {0x08, 0, 31, 's', 0},
                      {0x10, 0, 31, 'd', 0}, {0x18, 0, 31, 'p', 0},  {0x1C, 0, 31, 'p', 32}};
  for (unsigned word = 0; word < 8; ++word) {
    for (unsigned bit = 0; bit < 32; ++bit) {
      std::uint64_t o = 0, c = 0, l = 0, s = 0, d = 0, p = 0;
      for (const Row& row : rows) {
        if (row.offset == 4 * word && bit >= row.low && bit <= row.high) {
          const std::uint64_t value = 1ull << (bit - row.low + row.shift);
          (row.field == 'o' ? o : row.field == 'c' ? c : row.field == 'l' ? l
           : row.field == 's' ? s : row.field == 'd' ? d : p) = value;
        }
      }
      std::array<std::uint32_t, 8> words{};
      words[word] = 1u << bit;
      const Command got = cmd_dma::decode(words);
      const std::string at = "decode word " + std::to_string(word) + " bit " + std::to_string(bit);
      expect(at + " opcode", got.opcode, o);
      expect(at + " cid", got.cid, c);
      expect(at + " len", got.len, l);
      expect(at + " src", got.src, s);
      expect(at + " dst", got.dst, d);
      expect(at + " pattern", got.pattern, p);
    }
  }

  const Command ones = cmd_dma::decode({0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF,
                                        0xFFFFFFFF, 0xFFFFFFFF});
  expect("decode ones opcode", ones.opcode, 0xFF);
  expect("decode ones cid", ones.cid, 0xFFFF);
  expect("decode ones len", ones.len, 0x1FFF);
  expect("decode ones src", ones.src, 0xFFFFFFFF);
  expect("decode ones dst", ones.dst, 0xFFFFFFFF);
  expect("decode ones pattern", ones.pattern, 0xFFFFFFFFFFFFFFFFull);

  // Reserved bits do not reach the checks: LEN is 1 here, and 0 in the second command.
  expect("check with reserved bits set",
         cmd_dma::check(cmd_dma::decode({0xABCDFF01, 0xFFFFE001, 0, 0xFFFFFFFF, 0, 0xFFFFFFFF, 0, 0})), Status::kOk);
  expect("check with len 0x2000 in the word", cmd_dma::check(cmd_dma::decode({1, 0x2000, 0, 0, 0, 0, 0, 0})),
         Status::kInvalidLength);
}

// Section 5.4.3, with literals.
void test_check_cases() {
  struct Case {
    Command command;
    Status want;
  };
  const std::uint32_t top = 0xFFFFF000;  // 4096 bytes below the end of the address space
  const Case cases[] = {
      // The first and the last opcode, and the first outside.
      {make(0, 1, 0, 0), Status::kOk},
      {make(3, 1, 0, 0), Status::kOk},
      {make(4, 1, 0, 0), Status::kInvalidOpcode},
      {make(0xFF, 1, 0, 0), Status::kInvalidOpcode},
      // LEN.
      {make(1, 0, 0, 0x2000), Status::kInvalidLength},
      {make(1, 1, 0, 0x2000), Status::kOk},
      {make(1, 4096, 0, 0x2000), Status::kOk},
      {make(1, 4097, 0, 0x2000), Status::kInvalidLength},
      {make(1, 0x1FFF, 0, 0x2000), Status::kInvalidLength},
      {make(2, 0, 0, 0), Status::kInvalidLength},
      {make(2, 1, 0, 0), Status::kOk},
      {make(2, 4096, 0, 0), Status::kOk},
      {make(2, 4097, 0, 0), Status::kInvalidLength},
      {make(3, 0, 0, 0), Status::kInvalidLength},
      {make(3, 1, 0, 0), Status::kOk},
      {make(3, 4096, 0, 0), Status::kOk},
      {make(3, 4097, 0, 0), Status::kInvalidLength},
      // Alignment.
      {make(1, 8, 0x1001, 0x2000), Status::kInvalidAddress},
      {make(1, 8, 0x1004, 0x2000), Status::kInvalidAddress},
      {make(1, 8, 0x1007, 0x2000), Status::kInvalidAddress},
      {make(1, 8, 0x1008, 0x2000), Status::kOk},
      {make(1, 8, 0x1000, 0x2001), Status::kInvalidAddress},
      {make(1, 8, 0x1000, 0x2004), Status::kInvalidAddress},
      {make(1, 8, 0x1000, 0x2007), Status::kInvalidAddress},
      {make(1, 8, 0x1000, 0x2008), Status::kOk},
      {make(2, 8, 0, 0x2004), Status::kInvalidAddress},
      {make(3, 8, 0x1004, 0), Status::kInvalidAddress},
      // The end of the address space: a sum of 0x1_0000_0000 is legal, one more is not.
      {make(1, 4096, top, 0), Status::kOk},
      {make(1, 4096, 0, top), Status::kOk},
      {make(1, 4089, top + 8, 0), Status::kInvalidAddress},
      {make(1, 4088, top + 8, 0), Status::kOk},
      {make(1, 4089, 0, top + 8), Status::kInvalidAddress},
      {make(1, 4088, 0, top + 8), Status::kOk},
      {make(2, 8, 0, 0xFFFFFFF8), Status::kOk},
      {make(2, 9, 0, 0xFFFFFFF8), Status::kInvalidAddress},
      {make(3, 8, 0xFFFFFFF8, 0), Status::kOk},
      {make(3, 9, 0xFFFFFFF8, 0), Status::kInvalidAddress},
      {make(3, 1, 0xFFFFFFF8, 0), Status::kOk},
      // Several failures: the first check of the table gives the status.
      {make(4, 0, 1, 1), Status::kInvalidOpcode},
      {make(4, 4097, 0xFFFFFFFF, 0xFFFFFFFF), Status::kInvalidOpcode},
      {make(1, 0, 1, 1), Status::kInvalidLength},
      {make(1, 4097, 0xFFFFFFF8, 0xFFFFFFF8), Status::kInvalidLength},
      {make(2, 0, 0, 1), Status::kInvalidLength},
      {make(3, 4097, 0xFFFFFFFF, 0), Status::kInvalidLength},
      // Fields that the command does not use are not checked.
      {make(0, 0, 1, 1), Status::kOk},
      {make(0, 0x1FFF, 0xFFFFFFFF, 0xFFFFFFFF), Status::kOk},
      {make(2, 4096, 0xFFFFFFFF, 0), Status::kOk},
      {make(3, 4096, 0, 0xFFFFFFFF), Status::kOk},
  };
  for (const Case& c : cases) {
    expect("check " + describe(c.command), cmd_dma::check(c.command), c.want);
  }
  // More than the 13 bits of the field, which only a Command built by hand can hold.
  expect("check len 8193", cmd_dma::check(make(1, 8193, 0, 0x4000)), Status::kInvalidLength);
}

// Every opcode with the edges of the other fields. The expected status is the smallest order of a check
// that fails. The end of a range is found from a wrap of 32 bits at its last byte.
void test_check_sweep() {
  const char* const used[] = {"", "LSD", "LD", "LS"};  // the column "Fields used" of section 5.4.2
  const Status by_order[] = {Status::kOk, Status::kInvalidOpcode, Status::kInvalidLength, Status::kInvalidAddress,
                             Status::kInvalidAddress};
  const std::uint32_t lengths[] = {0, 1, 7, 8, 9, 4088, 4089, 4095, 4096, 4097, 8191};
  const std::uint32_t addresses[] = {0,          1,          7,          8,          0x80000000, 0xFFFFEFF8,
                                     0xFFFFF000, 0xFFFFF001, 0xFFFFF008, 0xFFFFFFF0, 0xFFFFFFF8, 0xFFFFFFFF};
  for (unsigned opcode = 0; opcode < 256; ++opcode) {
    const std::string fields = opcode < 4 ? used[opcode] : "";
    const auto uses = [&fields](char field) { return fields.find(field) != std::string::npos; };
    for (std::uint32_t len : lengths) {
      for (std::uint32_t src : addresses) {
        for (std::uint32_t dst : addresses) {
          int order = 5;
          const auto fail = [&order](int check) { order = std::min(order, check); };
          for (char field : {'S', 'D'}) {
            const std::uint32_t address = field == 'S' ? src : dst;
            if (uses(field) && len != 0 && static_cast<std::uint32_t>(address + len - 1) < address) fail(4);
            if (uses(field) && (address & 7u) != 0) fail(3);
          }
          if (uses('L') && !(len >= 1 && len <= 4096)) fail(2);
          if (opcode >= 4) fail(1);
          const Command command = make(opcode, len, src, dst);
          expect("sweep " + describe(command), cmd_dma::check(command), by_order[order % 5]);
        }
      }
    }
  }
}

void test_reads_writes() {
  for (unsigned opcode = 0; opcode < 256; ++opcode) {
    const Command command = make(opcode, 8, 0, 0);
    expect("reads opcode " + std::to_string(opcode), cmd_dma::reads(command), opcode == 1 || opcode == 3);
    expect("writes opcode " + std::to_string(opcode), cmd_dma::writes(command), opcode == 1 || opcode == 2);
  }
}

std::vector<std::uint32_t> edge_lengths() {
  std::vector<std::uint32_t> lengths;
  for (std::uint32_t len = 1; len <= 33; ++len) {
    lengths.push_back(len);
  }
  for (std::uint32_t len : {127u, 128u, 129u, 2047u, 2048u, 2049u, 4087u, 4088u, 4089u, 4095u, 4096u}) {
    lengths.push_back(len);
  }
  return lengths;
}

void test_crc() {
  const Bytes digits = {'1', '2', '3', '4', '5', '6', '7', '8', '9'};
  expect("crc check value", cmd_dma::crc32c(digits.data(), digits.size()), 0xE3069283u);
  expect("crc_by_division check value", crc_by_division(digits), 0xE3069283u);
  // With no data, the initial value and the final XOR cancel.
  expect("crc of no byte", cmd_dma::crc32c(nullptr, 0), 0);
  for (std::uint32_t len : edge_lengths()) {
    for (const Bytes& data : {noise(len, len), Bytes(len, 0x00), Bytes(len, 0xFF)}) {
      expect("crc of " + std::to_string(len) + " bytes", cmd_dma::crc32c(data.data(), len), crc_by_division(data));
    }
  }
  for (unsigned value = 0; value < 256; ++value) {
    const Bytes one = {static_cast<std::uint8_t>(value)};
    expect("crc of byte " + std::to_string(value), cmd_dma::crc32c(one.data(), 1), crc_by_division(one));
  }
}

void expect_result(const std::string& what, const Result& got, Status status, std::uint32_t crc, std::uint32_t bytes,
                   const Bytes& written) {
  expect(what + " status", got.status, status);
  expect(what + " crc", got.crc, crc);
  expect(what + " bytes", got.bytes, bytes);
  expect_bytes(what + " written", got.written, written);
}

// The source of a command that must not read: null, so that an access cannot stay unseen. A model that
// would read all the same gets bytes, so that the tests report a failure and do not crash.
const std::uint8_t* no_source(const Command& command) {
  static const Bytes spare(8192, 0xA5);
  return cmd_dma::check(command) == Status::kOk && cmd_dma::reads(command) ? spare.data() : nullptr;
}

void expect_no_data(const std::string& what, const Command& command, Status status) {
  expect_result(what, cmd_dma::execute(command, no_source(command)), status, 0, 0, {});
}

void test_execute() {
  // The bytes of the pattern in the order of their addresses, as at offset 0x18 of the command.
  const std::uint8_t pattern_bytes[8] = {0x10, 0x21, 0x32, 0x43, 0x54, 0x65, 0x76, 0x87};
  const std::uint64_t pattern = 0x8776655443322110ull;

  for (std::uint32_t len : edge_lengths()) {
    const std::string size = " len " + std::to_string(len);
    const Bytes source = noise(len, 77 + len);  // exactly LEN bytes, so that a sanitizer sees a read beyond them
    const std::uint32_t crc = crc_by_division(source);
    expect_result("copy" + size, cmd_dma::execute(make(1, len, 0x1000, 0x8000, pattern), source.data()), Status::kOk,
                  crc, len, source);
    expect_result("crc" + size, cmd_dma::execute(make(3, len, 0x1000, 0x8001, pattern), source.data()), Status::kOk,
                  crc, len, {});
    Bytes filled;
    while (filled.size() < len) {
      filled.push_back(pattern_bytes[filled.size() & 7u]);
    }
    expect_result("fill" + size, cmd_dma::execute(make(2, len, 0x1001, 0x8000, pattern), nullptr), Status::kOk, 0,
                  len, filled);
    expect_result("fill with a source" + size,
                  cmd_dma::execute(make(2, len, 0x1000, 0x8000, pattern), source.data()), Status::kOk, 0, len, filled);
    expect_result("nop" + size, cmd_dma::execute(make(0, len, 0x1000, 0x8000, pattern), source.data()), Status::kOk,
                  0, 0, {});
  }

  // Bytes behind the source do not matter.
  Bytes longer = noise(16, 5);
  const Result before = cmd_dma::execute(make(1, 9, 0, 0x100), longer.data());
  std::fill(longer.begin() + 9, longer.end(), std::uint8_t{0xEE});
  const Result after = cmd_dma::execute(make(1, 9, 0, 0x100), longer.data());
  expect("copy ignores bytes behind the source: crc", after.crc, before.crc);
  expect_bytes("copy ignores bytes behind the source: data", after.written, before.written);

  // The last bytes of the address space.
  const Bytes last = noise(8, 9);
  expect_result("copy to the end of memory", cmd_dma::execute(make(1, 8, 0xFFFFFFF8, 0xFFFFFFF8), last.data()),
                Status::kOk, crc_by_division(last), 8, last);

  // A command that fails a check, or is a NOP, accesses no data: a null source is enough.
  expect_no_data("nop", make(0, 0, 1, 1), Status::kOk);
  expect_no_data("bad opcode", make(4, 8, 0, 0), Status::kInvalidOpcode);
  for (unsigned opcode = 1; opcode <= 3; ++opcode) {
    const std::string name = "opcode " + std::to_string(opcode);
    expect_no_data(name + " len 0", make(opcode, 0, 0, 0), Status::kInvalidLength);
    expect_no_data(name + " len 4097", make(opcode, 4097, 0, 0), Status::kInvalidLength);
    expect_no_data(name + " addresses 4", make(opcode, 8, 4, 4), Status::kInvalidAddress);
    expect_no_data(name + " beyond the end", make(opcode, 9, 0xFFFFFFF8, 0xFFFFFFF8), Status::kInvalidAddress);
  }
}

// Section 5.7: the entry as bytes of memory, lowest address first.
void test_entry() {
  struct Case {
    std::uint32_t crc;
    unsigned sq_head, sq, cid;
    bool phase;
    Status status;
    Bytes want;
  };
  const Case cases[] = {
      {0x44332211, 0x55, 2, 0x7766, true, Status::kOk,
       {0x11, 0x22, 0x33, 0x44, 0, 0, 0, 0, 0x55, 0, 0x02, 0, 0x66, 0x77, 0x01, 0x00}},
      {0, 0, 0, 0, false, Status::kOk, Bytes(16, 0)},
      {0xFFFFFFFF, 0xFF, 3, 0xFFFF, true, Status::kOk,
       {0xFF, 0xFF, 0xFF, 0xFF, 0, 0, 0, 0, 0xFF, 0, 0x03, 0, 0xFF, 0xFF, 0x01, 0x00}},
      {0, 1, 1, 0x0001, false, Status::kInvalidOpcode, {0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1}},
      {0, 1, 1, 0x0001, true, Status::kInvalidLength, {0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 1, 0, 1, 2}},
      {0, 1, 1, 0x0100, false, Status::kInvalidAddress, {0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 0, 3}},
      // The CRC is 0 when the status is not OK, also when the caller passes another value.
      {0xFFFFFFFF, 1, 0, 0, false, Status::kReadError, {0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 4}},
      {0xFFFFFFFF, 1, 0, 0, true, Status::kWriteError, {0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 5}},
      // The reading of Q7: bits of the queue number above its field do not reach the reserved bits.
      {0, 0, 0xFD, 0, false, Status::kOk, {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0}},
  };
  int index = 0;
  for (const Case& c : cases) {
    Bytes got;
    for (std::uint32_t word : cmd_dma::entry(c.crc, static_cast<std::uint8_t>(c.sq_head),
                                             static_cast<std::uint8_t>(c.sq), static_cast<std::uint16_t>(c.cid),
                                             c.phase, c.status)) {
      for (int byte = 0; byte < 4; ++byte) {
        got.push_back(static_cast<std::uint8_t>(word & 0xFFu));
        word >>= 8;
      }
    }
    expect_bytes("entry case " + std::to_string(index++), got, c.want);
  }
}

// One command from its words to its completion entry.
void test_whole_command() {
  const Bytes digits = {'1', '2', '3', '4', '5', '6', '7', '8', '9'};
  const Command command = cmd_dma::decode({0xBEEF0003, 9, 0x1000, 0, 0, 0, 0, 0});
  const Result result = cmd_dma::execute(command, digits.data());
  const std::array<std::uint32_t, 4> got = cmd_dma::entry(result.crc, 7, 1, command.cid, true, result.status);
  const std::uint32_t want[4] = {0xE3069283, 0, 0x00010007, 0x0001BEEF};
  for (int word = 0; word < 4; ++word) {
    expect("whole command word " + std::to_string(word), got[word], want[word]);
  }
}

}  // namespace

int main() {
  test_decode();
  test_check_cases();
  test_check_sweep();
  test_reads_writes();
  test_crc();
  test_execute();
  test_entry();
  test_whole_command();
  std::printf("CHECKS %d FAILURES %d\n", checks, failures);
  return failures == 0 ? 0 : 1;
}
