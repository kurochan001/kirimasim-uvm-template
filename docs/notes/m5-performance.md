# The performance monitor and the limits

[日本語](m5-performance.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-20, for M5 ([plan](../PLAN.md#15-milestones)). What was measured on the example, who judges it, and what the tries with planted faults showed. Everything ran with kirimasim 0.7.0 and UVM 2020.3.2 on macOS arm64.

## The limits of section 7.2

| Item | Test | Value | Limit |
| --- | --- | --- | --- |
| PERF-01, latency of one NOP | `t_perf_nop`, the longest of 10 | 11 cycles | 40 |
| PERF-02, one COPY of 4096 bytes | `t_perf_copy` | 515 cycles | 640 |
| PERF-03, 64 COPY of 512 bytes | `t_perf_stream` | 4993 cycles | 7168 |

The values are those that the directed test of M2 had measured with another testbench. They were the same with the seeds 1 to 3, because the tests fix the delays of the memory. So the item table asks for one seed.

In the COPY of 4096 bytes the bus moves 7.74 of 8 bytes in each busy cycle. In the stream of 64 commands it moves 6.56. There each command reads only after the writes of the one before have ended, and waits 8 cycles between.

## Who judges

The test writes `perf.json`, `dv.py` turns the values into the format of kirimasim-regress, and kirimasim-regress compares them with the column Measurements of the item table. The format was read from its document `docs/notes/m7-measurements-proposal.md` and from its source at the pinned commit. A missing value and a wrong unit are errors there, and no passes.

The column is new in the item table. A table without it is still read.

## The statistics registers

The monitor counts completions, bytes and busy cycles by itself, and compares each read of the three registers. Every test of the engine reads them at its end. Two new tests belong to items that had none:

- `t_stat_cycles` (STAT-02): single commands with pauses, a stream of 20 commands, a wait on a full completion queue, a disable with work left.
- `t_stat_clear` (STAT-03): the clear takes effect in each cycle from 2 before to 2 after the end of a COPY.

`t_stat_clear` found an error of the scoreboard. A completion in the cycle of the clear is lost, as section 5.9 of the specification says, and the scoreboard had counted it. The design was right.

## Faults planted to test the monitor

| Fault | Found by |
| --- | --- |
| `wr_half_rate`: write data in every other cycle | The limits of PERF-02, with 1026 cycles, and of PERF-03, with 9025. The tests themselves pass |
| `top_stat_clear_counts`: a completion in the cycle of the clear counts | STAT-03, `PERF_STAT` |
| `top_stat_cycles_held`: STAT_CYCLES leaves out the first fetch | STAT-02, `PERF_STAT` |
| `burst_short`: bursts of at most 8 beats | No limit. The assertion `ap_longest` finds it |

The last row was a surprise. The plan had named shorter bursts as the example of a bug that breaks a limit. But the engine sends its addresses ahead of the data, so the next burst waits already when one ends. `copy_4096` stays at 515 cycles and `stream_64x512` at 4993. With a slower memory this may be different. It was not measured.

The conditions of section 7.1 were broken by hand, one at a time, in a copy of the testbench: a READY at 0 on each of the three channels, a read delay of one cycle, a gap of one cycle between read beats, a response that is one cycle late, a second queue in use, and a full completion queue. The monitor reported each of the eight by its name. The same stream without a fault passed.

The new monitor had an error too. It looked at the reset in the middle of the cycle. `t_reset` gives a pulse on the reset between two edges, which a synchronous reset must not see, and the monitor took it for a reset. It looks at the rising edge now.

## The delay of a notification

`notice_max` shows how long a completion waits for `irq`. In `t_irq_sources`, without coalescing, it is 1 cycle. In `t_irq_timeout` it goes up to 65536 cycles, with the largest timeout. The specification has no limit for it, so nothing judges it.

## The regression

`dv.py regress --tag functional --evidence`, with the seeds of the item table:

| Step | Result |
| --- | --- |
| Simulations | 94 runs of 40 tests. All passed |
| Items that rest on assertions and covers | 7, all passed |
| Items of the table | 45 of 117 have a test or such a check, and all 45 passed |
| Line, branch and toggle coverage of the RTL | 714 of 723, 521 of 533, 11511 of 12356 |
| Covergroups and cover statements | 386 of 433 bins, 66 of 72 |

It is the third row of the sheet `progress` of the [plan workbook](../../vplan/cmd_dma_plan.xlsx).

The 38 [mutants](../GLOSSARY.md#mutant) are each found by the check aimed at them. The functional tests alone, without the limits, find 36. For the first 35 this is the result of [M4](m4-environment.md#the-planted-bugs-against-the-tests-alone), which was not repeated. Of the three new ones the five new tests find two, and `wr_half_rate` needs a limit. `irq_lost_completion` was tried with the new tests again, and they do not see it either.

## Not confirmed

| Not confirmed | How to check |
| --- | --- |
| The same values on Linux. The check `mutants` of [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50601595404) judges PERF-02 with its limit there, and it holds. The values are not printed | `dv.py regress --tag perf` on Linux |
| Whether the monitor makes the runs slower | Runs with and without it, one at a time, on a machine that does nothing else. The regression ran beside other work, so its times say nothing |
