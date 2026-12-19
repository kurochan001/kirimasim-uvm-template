// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The implementation of the reference model of cmd_dma, written from the specification, version 1.1.
// A comment "Question Qn" marks a place where the text leaves a choice, and says which one was taken.
#include "cmd_dma_model.h"

namespace cmd_dma {
namespace {

// Section 5.6.
constexpr std::uint32_t kCrcPolynomial = 0x1EDC6F41;
constexpr std::uint32_t kCrcInitial = 0xFFFFFFFF;
constexpr std::uint32_t kCrcFinalXor = 0xFFFFFFFF;

// Section 5.4.3: address + LEN may reach this value, and not pass it.
constexpr std::uint64_t kAddressEnd = std::uint64_t{1} << 32;

constexpr std::uint32_t reflect(std::uint32_t value) {
  std::uint32_t result = 0;
  for (int bit = 0; bit < 32; ++bit) {
    result = (result << 1) | ((value >> bit) & 1u);
  }
  return result;
}

bool has_opcode(const Command& command, Opcode opcode) {
  return command.opcode == static_cast<std::uint8_t>(opcode);
}

// Section 5.4.2, the column "Fields used". COPY, FILL and CRC use LEN, SRC is used by the commands that
// read, and DST by the commands that write.
bool uses_length(const Command& command) { return reads(command) || writes(command); }

// Checks 3 and 4 of section 5.4.3, for one address. `length` has passed check 2.
bool address_is_valid(std::uint32_t address, std::uint32_t length) {
  return address % 8 == 0 && std::uint64_t{address} + length <= kAddressEnd;
}

}  // namespace

// Question Q1: the header does not say how memory becomes words. Word i is taken as the value of the 32
// bits at offset 4 * i, read as little-endian (section 1.4).
Command decode(const std::array<std::uint32_t, 8>& words) {
  Command command;
  command.opcode = static_cast<std::uint8_t>(words[0] & 0xFFu);
  command.cid = static_cast<std::uint16_t>(words[0] >> 16);
  command.len = words[1] & 0x1FFFu;
  command.src = words[2];
  command.dst = words[4];
  command.pattern = (std::uint64_t{words[7]} << 32) | words[6];
  return command;
}

// Question Q2: a Command built by hand can hold a len of more than 13 bits, which decode() never gives.
// It is judged as it stands, so it fails check 2.
Status check(const Command& command) {
  if (!has_opcode(command, Opcode::kNop) && !uses_length(command)) {
    return Status::kInvalidOpcode;
  }
  if (uses_length(command) && (command.len == 0 || command.len > kLargestLength)) {
    return Status::kInvalidLength;
  }
  if (reads(command) && !address_is_valid(command.src, command.len)) {
    return Status::kInvalidAddress;
  }
  if (writes(command) && !address_is_valid(command.dst, command.len)) {
    return Status::kInvalidAddress;
  }
  return Status::kOk;
}

// Question Q3: these two look at the opcode alone, as the comments of the header say. A command that
// fails a check accesses no data, whatever they return.
bool reads(const Command& command) {
  return has_opcode(command, Opcode::kCopy) || has_opcode(command, Opcode::kCrc);
}

bool writes(const Command& command) {
  return has_opcode(command, Opcode::kCopy) || has_opcode(command, Opcode::kFill);
}

// The bits of each byte enter from the least significant one, so the register is kept reflected: it
// shifts right, with the reflected polynomial, and needs no reflection at the end.
std::uint32_t crc32c(const std::uint8_t* data, std::size_t size) {
  constexpr std::uint32_t kReflectedPolynomial = reflect(kCrcPolynomial);
  std::uint32_t crc = kCrcInitial;
  for (std::size_t index = 0; index < size; ++index) {
    crc ^= data[index];
    for (int bit = 0; bit < 8; ++bit) {
      crc = (crc & 1u) != 0 ? (crc >> 1) ^ kReflectedPolynomial : crc >> 1;
    }
  }
  return crc ^ kCrcFinalXor;
}

// `source` is not touched, and may be null, when the command reads nothing or fails a check.
Result execute(const Command& command, const std::uint8_t* source) {
  Result result;
  result.status = check(command);
  if (result.status != Status::kOk || !uses_length(command)) {
    return result;
  }
  result.bytes = command.len;
  if (reads(command)) {
    result.crc = crc32c(source, command.len);
  }
  if (has_opcode(command, Opcode::kCopy)) {
    // Question Q4: section 5.5 does not specify the destination and the CRC of a COPY whose ranges
    // overlap, and Result cannot say so. The result is that of a source read before the first write.
    result.written.assign(source, source + command.len);
  } else if (has_opcode(command, Opcode::kFill)) {
    // Question Q5: byte 0 of PATTERN is taken as its bits 7:0, the byte at offset 0x18 of the command.
    result.written.resize(command.len);
    for (std::uint32_t k = 0; k < command.len; ++k) {
      result.written[k] = static_cast<std::uint8_t>(command.pattern >> (8 * (k % 8)));
    }
  }
  return result;
}

std::array<std::uint32_t, 4> entry(std::uint32_t crc, std::uint8_t sq_head, std::uint8_t sq, std::uint16_t cid,
                                   bool phase, Status status) {
  std::array<std::uint32_t, 4> words{};
  // Question Q6: the field CRC is 0 when the status is not OK (section 5.7). It is made 0 here too, so
  // that a caller with an injected error may pass the CRC that execute() gave.
  words[0] = status == Status::kOk ? crc : 0;
  words[1] = 0;
  // Question Q7: a queue number above 3 does not exist. Only its two low bits are kept, so the reserved
  // bits stay 0.
  words[2] = std::uint32_t{sq_head} | (std::uint32_t{sq} & 0x3u) << 16;
  words[3] = std::uint32_t{cid} | (phase ? 1u : 0u) << 16 | static_cast<std::uint32_t>(status) << 24;
  return words;
}

}  // namespace cmd_dma
