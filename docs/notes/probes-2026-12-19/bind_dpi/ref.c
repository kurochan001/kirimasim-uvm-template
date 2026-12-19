// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
#include <stdint.h>
uint32_t ref_crc32c(uint32_t crc, uint32_t byte) {
  crc ^= byte & 0xff;
  for (int k = 0; k < 8; k++) crc = (crc >> 1) ^ (0x82F63B78u & (0u - (crc & 1u)));
  return crc;
}
