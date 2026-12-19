// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// A DPI-C function with scalar arguments: one byte of CRC-32C.
#include <cstdint>

extern "C" unsigned int probe_crc32c_byte(unsigned int crc, unsigned char data) {
  crc ^= data;
  for (int bit = 0; bit < 8; bit++) crc = (crc >> 1) ^ (0x82F63B78u & (0u - (crc & 1u)));
  return crc;
}
