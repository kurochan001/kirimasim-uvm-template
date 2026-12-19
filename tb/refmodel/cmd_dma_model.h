// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The reference model of cmd_dma: what one command does, as docs/dut/cmd_dma_spec.docx says.
//
// It knows nothing of cycles. Errors of the bus are not its matter: the testbench injects them, so it
// knows the status that follows.
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <vector>

namespace cmd_dma {

constexpr std::uint32_t kLargestLength = 4096;

enum class Opcode : std::uint8_t { kNop = 0, kCopy = 1, kFill = 2, kCrc = 3 };

enum class Status : std::uint8_t {
  kOk = 0, kInvalidOpcode = 1, kInvalidLength = 2, kInvalidAddress = 3, kReadError = 4, kWriteError = 5
};

// Section 5.4.1. The reserved bits are not kept.
struct Command {
  std::uint8_t opcode = 0;
  std::uint16_t cid = 0;
  std::uint32_t len = 0;
  std::uint32_t src = 0;
  std::uint32_t dst = 0;
  std::uint64_t pattern = 0;
};

// What an executed command leaves behind when no burst has an error.
struct Result {
  Status status = Status::kOk;
  std::uint32_t crc = 0;                // the field CRC of the completion entry
  std::uint32_t bytes = 0;              // what STAT_BYTES adds
  std::vector<std::uint8_t> written;    // the bytes from DST on; empty when the command writes nothing
};

Command decode(const std::array<std::uint32_t, 8>& words);

// Section 5.4.3: the status of the first check that fails.
Status check(const Command& command);

bool reads(const Command& command);    // COPY and CRC
bool writes(const Command& command);   // COPY and FILL

// Section 5.6.
std::uint32_t crc32c(const std::uint8_t* data, std::size_t size);

// `source` holds the bytes from SRC on, at least LEN of them when the command reads.
Result execute(const Command& command, const std::uint8_t* source);

// Section 5.7: the four words of a completion entry.
std::array<std::uint32_t, 4> entry(std::uint32_t crc, std::uint8_t sq_head, std::uint8_t sq, std::uint16_t cid,
                                   bool phase, Status status);

}  // namespace cmd_dma
