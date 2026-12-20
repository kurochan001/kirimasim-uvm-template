// Copyright (c) 2026 The kirimasim-uvm-template Authors
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Generated from tests/reuse/timer_regs.toml by scripts/gen_regs.py. Do not edit.
#ifndef TIMER_REGS_H
#define TIMER_REGS_H

#define TIMER_ID_OFFSET 0x000u
#define TIMER_ID_RESET 0x71ae0001u
#define TIMER_ID_VALUE_SHIFT 0u
#define TIMER_ID_VALUE_MASK 0xffffffffu

#define TIMER_CTRL_OFFSET 0x004u
#define TIMER_CTRL_RESET 0x00000000u
#define TIMER_CTRL_ENABLE_SHIFT 0u
#define TIMER_CTRL_ENABLE_MASK 0x00000001u

#define TIMER_PERIOD_OFFSET 0x008u
#define TIMER_PERIOD_RESET 0x00000064u
#define TIMER_PERIOD_CYCLES_SHIFT 0u
#define TIMER_PERIOD_CYCLES_MASK 0x0000ffffu

#define TIMER_STATUS_OFFSET 0x00cu
#define TIMER_STATUS_RESET 0x00000000u
#define TIMER_STATUS_EXPIRED_SHIFT 0u
#define TIMER_STATUS_EXPIRED_MASK 0x00000001u

#define TIMER_COUNT_OFFSET 0x010u
#define TIMER_COUNT_RESET 0x00000000u
#define TIMER_COUNT_PERIODS_SHIFT 0u
#define TIMER_COUNT_PERIODS_MASK 0xffffffffu

#endif  // TIMER_REGS_H
