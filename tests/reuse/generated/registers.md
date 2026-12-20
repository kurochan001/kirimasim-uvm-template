# Registers of timer

[日本語](registers.ja.md) · This English text is the main version; where the two differ, this text holds.

Generated from `tests/reuse/timer_regs.toml` by `scripts/gen_regs.py`. Do not edit. The specification has the meaning and the behaviour.

## Registers and fields

| Offset | Register | Field | Bits | Access | Reset | Description |
| --- | --- | --- | --- | --- | --- | --- |
| 0x000 | ID | VALUE | 31:0 | RO | 0x71AE0001 | Identifies the block. |
| 0x004 | CTRL | ENABLE | 0 | RW | 0x0 | 1 lets the timer count. |
| 0x008 | PERIOD | CYCLES | 15:0 | RW | 0x64 | Clock cycles of one period. |
| 0x00C | STATUS | EXPIRED | 0 | W1C | 0x0 | A period has ended. |
| 0x010 | COUNT | PERIODS | 31:0 | RO | 0x0 | Number of periods that have ended. |

## Limits on writes

A write outside these limits completes with PSLVERR and changes nothing.

| Field | Values | When |
| --- | --- | --- |
| PERIOD.CYCLES | 1 to 65535 | While CTRL.ENABLE is 0 |
