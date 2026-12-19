// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// DPI-C functions with open arrays: one reads an array, the other writes one.
#include <cstdint>

#include "svdpi.h"

extern "C" unsigned int probe_crc32c(const svOpenArrayHandle data) {
  std::uint32_t crc = 0xFFFFFFFFu;
  // Elements are visited from the left bound to the right one, whichever is the larger.
  const int left = svLeft(data, 1), right = svRight(data, 1), size = svSize(data, 1);
  const int step = right < left ? -1 : 1;
  for (int k = 0; k < size; k++) {
    crc ^= *static_cast<const std::uint8_t*>(svGetArrElemPtr1(data, left + k * step));
    for (int bit = 0; bit < 8; bit++) crc = (crc >> 1) ^ (0x82F63B78u & (0u - (crc & 1u)));
  }
  return ~crc;
}

extern "C" void probe_fill(const svOpenArrayHandle data, unsigned int first) {
  const int low = svLow(data, 1), size = svSize(data, 1);
  for (int k = 0; k < size; k++)
    *static_cast<std::uint8_t*>(svGetArrElemPtr1(data, low + k)) =
        static_cast<std::uint8_t>(first + 3u * static_cast<unsigned int>(k));
}
