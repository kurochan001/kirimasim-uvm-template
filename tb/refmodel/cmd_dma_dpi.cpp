// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// The reference model as functions of DPI-C. cmd_dma_model_pkg.sv declares them.
//
// Data goes through arrays of a fixed size with its length beside it, because kirimasim refuses
// dynamic arrays and queues here (G1 in docs/notes/tool-gaps.md).
#include <algorithm>
#include <cstdint>
#include <vector>

#include "cmd_dma_model.h"
#include "svdpi.h"

namespace {

template <typename T>
T& element(const svOpenArrayHandle array, int index) {
  return *static_cast<T*>(svGetArrElemPtr1(array, svLow(array, 1) + index));
}

}  // namespace

extern "C" void cmd_dma_model_execute(const svOpenArrayHandle command, const svOpenArrayHandle source,
                                      const svOpenArrayHandle written, unsigned int* written_size, unsigned int* status,
                                      unsigned int* crc, unsigned int* bytes) {
  std::array<std::uint32_t, 8> words{};
  for (int k = 0; k < static_cast<int>(words.size()); k++) words[k] = element<std::uint32_t>(command, k);
  std::vector<std::uint8_t> data(cmd_dma::kLargestLength);
  const int given = std::min<int>(svSize(source, 1), static_cast<int>(data.size()));
  for (int k = 0; k < given; k++) data[k] = element<std::uint8_t>(source, k);
  const cmd_dma::Result result = cmd_dma::execute(cmd_dma::decode(words), data.data());
  for (int k = 0; k < svSize(written, 1); k++)
    element<std::uint8_t>(written, k) = k < static_cast<int>(result.written.size()) ? result.written[k] : 0;
  *written_size = static_cast<unsigned int>(result.written.size());
  *status = static_cast<unsigned int>(result.status);
  *crc = result.crc;
  *bytes = result.bytes;
}

extern "C" unsigned int cmd_dma_model_entry_word(unsigned int word, unsigned int crc, unsigned int sq_head, unsigned int sq,
                                                 unsigned int cid, unsigned int phase, unsigned int status) {
  return cmd_dma::entry(crc, static_cast<std::uint8_t>(sq_head), static_cast<std::uint8_t>(sq), static_cast<std::uint16_t>(cid),
                        phase != 0, static_cast<cmd_dma::Status>(status))[word % 4];
}
