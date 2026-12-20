# Formal checks of the small blocks

[日本語](m6-formal.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-20. State: the 12 formal targets pass on macOS arm64. Each mutant that names a property gives a counterexample, and the simulation repeats it. The run in CI is not confirmed.

M6 puts the two checkers behind commands, and lets their results count for items of the item table ([plan](../PLAN.md#8-formal-verification), section 8). The [first experiments](m2-formal.md) were made by hand in M2.

## What ran

| Tool | Version |
| --- | --- |
| kirimasim | 0.7.0 |
| kirimasim-formal-native | `1cecfc1`, with Z3 5.3.3.0 |
| kirimasim-formal | `5cca453`, with CaDiCaL 3.0.1 |
| kirimasim-regress | `ee3f6af` |

The machine is an Apple M5 Max with 18 cores. Other work of its user went on beside the runs, so the times are a rough guide.

## The targets

`dv.py formal`, with no other work of this project beside it:

| Target | Begins | Samples | Assertions | Covers | Native | kirimasim-formal |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `cmd_dma_regs` | In reset | 16 | 18 | 6 | Refused | 0.4 s |
| `cmd_dma_arb` | In any sound state | 2 | 14 | 10 | 4.6 s | 1.0 s |
| `cmd_dma_burst` | In any sound state | 2, and 34 for the covers | 6 | 36 | 98.3 s | 24.1 s |
| `cmd_dma_cq` | In reset | 16 | 13 | 6 | 15.2 s | 2.3 s |
| `cmd_dma_irq` | In any sound state | 2 | 8 | 5 | 0.1 s | 0.2 s |
| `cmd_dma_check` | Has no state | 2 | 5 | 6 | 0.0 s | 0.2 s |
| `cmd_dma_log` | In reset | 16 | 3 | 4 | 2.6 s | 0.1 s |
| `cmd_dma_stat` | In any state | 2 | 4 | 3 | 0.0 s | 0.1 s |
| `sync_fifo` | In reset | 16 | 3 | 2 | 14.6 s | 0.4 s |
| `crc32c_x8` | Has no state | 2 | Equal | | 0.0 s | 0.1 s |
| `crc32c_x16` | Has no state | 2 | Equal | | 4.8 s | 14.6 s |
| `cmd_dma_crc_bytes` | Has no state | 2 | Equal | | 5.6 s | 0.3 s |

- Every assertion holds and every cover is reached. Both checkers gave each answer, but for `cmd_dma_regs`.
- kirimasim-formal-native refuses `cmd_dma_regs`, because its ports have two packed dimensions. So nothing confirms the 18 assertions of this block.
- An answer depends on the time that a checker gets. In earlier runs beside other work, `crc32c_x16` and some assertions of `cmd_dma_cq` and `sync_fifo` had the answer of one checker alone. The report says so in a note.

## From any sound state

In M2 each block began in reset and was followed for 16 samples. Three limits lie beyond that: the 45 choices after which a waiting queue must have its turn, the 33 bursts of a transfer, and a timeout of up to 65535 cycles.

`cmd_dma_arb`, `cmd_dma_burst` and `cmd_dma_irq` now describe their sound states in a signal `sound` ([method](../guide/formal-tools.md#from-any-sound-state)). The check begins in reset or in any of these states. It also shows that a reset leads into them, and that no cycle leads out. Two samples then show what holds after any number of cycles.

| Block | What its sound states say |
| --- | --- |
| `cmd_dma_arb` | For each queue, how many choices it has waited at most, given the shares of the others |
| `cmd_dma_burst` | The beats so far and the beats that are left add up to the transfer, and the place follows from them |
| `cmd_dma_irq` | The time that has passed and the time that is left add up to the timeout |

The checkers still call the result bounded, because they do not know of this argument. A cover is another matter: it may begin in a sound state that no reset leads to. So the covers of `cmd_dma_burst` begin with the start of a transfer.

`am_first` is an assumption on the state, and section 8.1 of the plan had allowed assumptions on the reset and the inputs alone. Plan 0.21 has the new wording.

## The CRC of 1 to 8 bytes

A last beat may have fewer than 8 bytes. The step that moves them stood inside `cmd_dma_rd`, which no checker takes. It is now the module `cmd_dma_crc`, with the same logic. `scripts/gen_crc.py --bytes` writes a pair around it: the step of the design, and the step bit by bit. Their inputs are the number of one bit, or none, and the number of bytes.

Both sides are built from XOR alone. So two sides that agree on zero and on each of the 96 single bits, for each number of bytes, agree on every input. `tests/test_crc.py` reads that there is nothing but XOR. The simulation of the block begins with the same inputs.

## The planted bugs

`mutate.py --formal` gives 24 of the 38 mutants to the checkers. Each of the 24 breaks the property that its line `Formal` names, and kirimasim breaks the same property at the same sample.

| Finding | What was done |
| --- | --- |
| `cq_phase_kept`, `cq_phase_stuck`, `cq_tail_after_error` and `cq_full_without_entry` broke no property in M2 | `cmd_dma_cq` got properties for the phase bit, for CQ_TAIL and for the full queue without a waiting entry |
| kirimasim-formal-native refused `arb_turn_not_loaded` | The same bug is written in another way |
| `crc_lost_term` breaks the comparison at 64 bits, where the good design has no answer in time | It counts, with a note. The replay shows that the two forms differ |
| `regs_enable_while_busy` has no property | The rule needs the state of the engine, which is outside the block. A test finds it |

## How deep each checker gets

`dv.py assess --max-depth 64 --seconds 30` tries 4, 8, 16, 32 and 64 samples. The table has the greatest number at which each assertion had an answer within 30 s:

| Block | Bits of state | Native | kirimasim-formal |
| --- | ---: | ---: | ---: |
| `cmd_dma_regs` | 156 | Refused | 64 |
| `cmd_dma_arb` | 62 | None | 8 |
| `cmd_dma_burst` | 89 | 4 | 8 |
| `cmd_dma_cq` | 70 | 16 | 16 |
| `cmd_dma_irq` | 67 | 64 | 32 |
| `cmd_dma_check` | 0 | 64 | 64 |
| `cmd_dma_log` | 78 | 32 | 64 |
| `cmd_dma_stat` | 96 | 64 | 64 |
| `sync_fifo`, 4 entries of 8 bits | 52 | 16 | 32 |

The number of bits says little about the depth. `cmd_dma_stat` has more state than `cmd_dma_arb`, and reaches the end.

## The strategy against the assessment

The assessment ran again with the new facts. `dv.py vplan check` lists each row of the sheet `strategy` that differs from it, and the row has the reason. Two kinds are worth a word:

- Not followed: the assessment offers a formal property for `cmd_dma_top`, `cmd_dma_fetch`, `cmd_dma_rd` and `cmd_dma_wr`, because kirimasim-formal takes them. The strategy stays with the simulation. They move data or follow long sequences, and only one checker could answer.
- Beyond the candidates: assertions in simulation, covergroups, a review, and the comparison of `cmd_dma_crc` on single bits. The rules of the assessment do not name these.

## The items of the table

Eight items now rest on a formal target, with the tag `formal`: ACC-02, ARB-04, CMD-09, CRC-03, DATA-04, INT-08, LOG-06 and STAT-04. `dv.py regress --formal` judges them one after the other, and all eight pass.

The design changed, so the whole regression ran again:

| Step | Result |
| --- | --- |
| Simulations | 94 runs of 40 tests. All passed |
| Items that rest on assertions and covers | 7, all passed |
| Items that rest on a formal target | 8, all passed |
| Items of the table | 53 of 117 have a test or such a check, and all 53 passed |
| Line, branch and toggle coverage of the RTL | 98.1 %, 97.5 %, 90.2 % |
| Covergroups | 89.1 % |
| Cover statements that a test matched | 91 of 165 |

In M5 it was 66 of 72 cover statements. The new covers ask for cases that the tests do not look for. Of the 74 that are missing, 60 ask for a transfer with a certain number of bursts, in the two places where the design uses `cmd_dma_burst`. M7 looks at what is missing.

## Found on the way

- A new assertion of `cmd_dma_cq` held `?:`. Both checkers took it, and the build with coverage stopped ([G14](tool-gaps.md#g14--in-a-concurrent-assertion-with-branch-coverage)). It is two assertions now.
- The replay cannot set the words of a memory. SystemVerilog allows no second writer of a variable that `always_ff` writes, and kirimasim refuses a `force` on one word. So these words are X until the design writes them. All 24 counterexamples replay in spite of it.
- kirimasim-regress takes letters, digits, `_`, `-` and `.` in the name of a property, and no `[ ]`. A cover in a generate loop is reported as `bursts.2.cp` and not as `bursts[2].cp`.

## Not confirmed

| Not confirmed | How to check |
| --- | --- |
| Whether both checkers build and the targets pass on ubuntu-24.04 | The first run of the workflow `formal` after the push |
| Whether the limits of time are wide enough on a machine of CI | The same run |
| The 18 assertions of `cmd_dma_regs` by a second checker | A version of kirimasim-formal-native that takes ports with two packed dimensions |
