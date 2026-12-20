# Experiments with the formal checkers

[日本語](m2-formal.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-20. State: both checkers have run on macOS arm64. Both read the five blocks, and no result of one contradicts the other.

M2 asks three things of the checkers ([plan](../PLAN.md#8-formal-verification), sections 8.1, 8.2 and 18): whether the RTL file can be the formal source, how wide a CRC can be compared, and where the bits of state can be read.

## What ran

| Tool | Version | Licence |
| --- | --- | --- |
| kirimasim-formal-native | `1cecfc1`, as pinned, built from source on macOS arm64. Its own 24 tests pass | Apache-2.0 WITH LLVM-exception |
| slang, the fork that it fetches | 12.2.0, `1340a98f` | MIT, with parts under BSL-1.0 |
| Z3, the package `z3-solver` | 5.3.3.0 | MIT |
| kirimasim-formal | `5cca453`, as pinned, built from source on macOS arm64. Its own `kirima/check.sh` passes | Apache-2.0 |
| CaDiCaL | 3.0.1, `c607304` | MIT |
| Tcl | 8.6.18 | Tcl licence, like BSD |

The machine is an Apple M5 Max with 18 cores. The times were taken with no other work running. They hold for this machine alone. kirimasim-formal-native solves with Z3, and kirimasim-formal with CaDiCaL.

## The RTL file as the formal source

Each block was given to kirimasim-formal-native as the file stands in `rtl/`, to the depth of 16 samples, with 60 s for each query. The results of kirimasim-formal are [below](#the-second-checker).

| Block | Bits of state | Assertions | Covers | Time | Result |
| --- | ---: | --- | --- | ---: | --- |
| `sync_fifo` | 52 | 3 | 2 covered | 14.1 s | All bounded-safe |
| `cmd_dma_irq` | 67 | 5 | 4 covered | 0.4 s | All bounded-safe |
| `cmd_dma_cq` | 70 | 7 | 4 covered | 3.7 s | All bounded-safe |
| `cmd_dma_arb` | 62 | 8 | 4 covered | 75.3 s | All bounded-safe |
| `cmd_dma_burst` | 89 | 5 | 3 covered | 337 s | 3 bounded-safe, 2 without an answer |

- A formal checker starts from any state, not from the state after reset. Without more, the assertions failed in the first sample. Each of the five files now has the assumption `am_reset`: the first sample is in reset. In simulation it runs as a check, and passes.
- Bounded-safe means: no counterexample within 16 samples. It is no proof.
- `cmd_dma_burst` is the hard one. `ap_place` and `ap_total` had no answer after 60 s for samples 13 and 15. With 240 s for each query and 480 s in all, no assertion reached 16 samples: the first queries used up the time. `ap_place` compares an address of 29 bits with the start address and the beats so far, and `ap_total` the beats so far with the total of 10 bits.
- `cmd_dma_fetch` was tried too, and is refused: `expected a scalar or one packed dimension`. It is no formal target.

The [planted bugs](../../mutants) of these blocks were given to the checker in the same way:

| Bug | Expected | Result |
| --- | --- | --- |
| `arb_long_turn` | `ap_turn` | Counterexample |
| `arb_restart` | `ap_wait1` to `ap_wait3` | Counterexample |
| `arb_turn_ends_idle` | `ap_turn_kept` | Counterexample |
| `arb_turn_not_loaded` | `ap_turn_kept` | Refused: `expected a signal` |
| `burst_distance_once`, `burst_over_4k` | `ap_boundary` | Counterexample |
| `burst_short` | `ap_longest` | Counterexample |
| `cq_never_full` | `ap_no_overwrite` | Counterexample |
| `fifo_overwrite` | `ap_order` | Counterexample |
| `irq_early`, `irq_timer_runs_on` | `ap_not_early` | Counterexample |
| `irq_lost_completion` | `ap_kept` | Counterexample |
| `crc_lost_term` | The comparison of the two forms, at 64 bits | Counterexample |
| `cq_full_without_entry`, `cq_phase_kept`, `cq_phase_stuck`, `cq_tail_after_error` | A check of the testbench, no property | No counterexample |
| `cq_no_wait_for_response` | `am_req` | No counterexample: the checker takes it as given. [Changed in M4](#properties-changed-in-m4) |

Every bug that a property is meant to find is found by that property, within 10 samples, with one exception: the patch of `arb_turn_not_loaded` writes a part of a signal, which the checker does not take. It can be written in another way when M6 needs it. The last two rows show the limit of the method: a checker finds what the properties say, and nothing else.

### The second checker

kirimasim-formal got the same files, at the same depth. Its command line allows 3 s for each property and 25 s in all, and has no option to change this ([tool gap](tool-gaps.md#g5-fixed-time-limits-of-kirimasim-formal) G5). So each block ran twice: with the command line, and with the Tcl script that it writes, given to `informal shell` with 60 s for each property and 900 s in all.

| Block | kirimasim-formal-native | Command line of kirimasim-formal | The script with 60 s |
| --- | --- | --- | --- |
| `sync_fifo` | 14.1 s, all bounded-safe | 0.4 s, the same | 0.4 s, the same |
| `cmd_dma_irq` | 0.4 s, all bounded-safe | 0.2 s, the same | 0.2 s, the same |
| `cmd_dma_cq` | 3.7 s, all bounded-safe | 0.6 s, the same | 0.6 s, the same |
| `cmd_dma_arb` | 75.3 s, all bounded-safe | 2.9 s, the same | 2.9 s, the same |
| `cmd_dma_burst` | 337 s, `ap_place` and `ap_total` without an answer | 3.3 s, `ap_total` without an answer | 6.5 s, all bounded-safe |

- Both list the same assertions, covers and assumptions with the same labels. Each cover is reached at the same sample.
- The two differ only where one has no answer. `ap_place` and `ap_total` of `cmd_dma_burst` have the answer of kirimasim-formal alone, so nothing confirms these two.
- The planted bugs give the same picture. For each bug that both read, the same properties fail at the same samples. kirimasim-formal also reads `arb_turn_not_loaded`, and `ap_turn_kept` fails at sample 4 (the first sample is 0). The bugs of the last two rows above have no counterexample here either.
- `cmd_dma_fetch` is refused with `no assertion or cover goals`, because it has no properties.
- The comparison of the CRC is a top with two child instances, and kirimasim-formal takes it. Its child instances hold no properties.

So form (a) of section 8.1, properties inside the RTL module, holds for simulation and for both checkers.

### Properties changed in M4

On 2026-12-20 the first tests of the whole design showed two assertions of `cmd_dma_cq` that were too strict. Software finds an entry by its phase bit, so it may free the entry before the write response of this entry has come back. The assumption `am_head` forbade this, and `ap_used` and `ap_full` did not expect it. So neither checker could show the case: what an assumption excludes, no checker looks at. The design was right. In `cmd_dma_arb` two limits got names, without a change of meaning, because of a [tool gap](tool-gaps.md#g14--in-a-concurrent-assertion-with-branch-coverage) (G14).

Both blocks ran again on both checkers, at the same depth. Their bits of state stayed the same.

| Block | Assertions | Covers | Result |
| --- | --- | --- | --- |
| `cmd_dma_cq` | 7 | 5 covered, one of them the new case | All bounded-safe on both |
| `cmd_dma_arb` | 8 | 4 covered | All bounded-safe on both |

The planted bugs of the two blocks give the same results as above, with one difference. `cq_no_wait_for_response` now has a counterexample on both checkers, in `ap_used`, `ap_no_overwrite` and `ap_full`. The old assumption had hidden it. The times were taken while other work ran, so they are not given here.

### Other blocks

On 2026-12-20 the blocks that are no formal targets were tried too, for the [plan workbook](m1c-trial-plan.md). One trivial assertion and one cover were added to a copy of each, with a depth of 4. Only the acceptance was looked at.

| Block | kirimasim-formal-native | kirimasim-formal, command line |
| --- | --- | --- |
| `cmd_dma_regs` | Refused: `expected a scalar or one packed dimension` | Accepted |
| `cmd_dma_fetch` | Refused, with the same text | Accepted |
| `cmd_dma_rd` | Refused: `unconnected port: empty` | Refused: `expected simple explicit label: cmd_dma_rd.u_burst.ap_beats` |
| `cmd_dma_wr` | Refused, with the same text | Refused: `expected simple explicit label: cmd_dma_wr.u_burst.ap_beats` |

So a property inside a child instance is refused by the command line of kirimasim-formal. `cmd_dma_top`, which contains all four, was not tried.

## Comparing the two forms of the CRC

The matrix and the steps of one bit stand side by side, and one assertion compares their results. kirimasim-formal-native refused the generated file at first: `expected a signal`, because each bit of the result was assigned by itself. `scripts/gen_crc.py` now assigns the result as one vector.

| Bits of data | Native, one assertion for the vector | Native, one for each bit | kirimasim-formal, one for the vector | kirimasim-formal, one for each bit |
| ---: | --- | --- | --- | --- |
| 8 | Equal, 0.04 s | Equal, 0.09 s | Equal, 0.07 s | Equal, 0.4 s |
| 16 | Equal, 4.8 s | Equal, 2.5 s | Equal, 13.7 s | Equal, 4.8 s |
| 32 | No answer | No answer | No answer | No answer |
| 64 | No answer | No answer | No answer | No answer |

- The limit was 120 s for each run. The depth was 2. kirimasim-formal ran with the script. With its command line, the vector of 16 bits has no answer within the 3 s, and one assertion for each bit completes.
- Both checkers count no state, so one sample covers every input, and bounded-safe means equal here.
- A matrix of 8 bits with one term left out fails after 0.02 s on kirimasim-formal-native. At 64 bits both find the planted bug.

The rule of the plan makes the widest width that completes the formal scope of E1. That is 16 bits, on both checkers. The 64 bits of the design are checked by simulation.

### Proposal

The maintainer approved this proposal on 2026-12-20, and it is done.

The flat matrix of 64 bits stays, and its simulation begins with 97 fixed inputs: zero, and each of the 96 input bits alone. Both forms are built from XOR alone, so two forms that agree on these inputs agree on all. This argument rests on how the script writes the two files, and not on a tool. `tests/test_crc.py` checks that the matrix holds nothing but XOR and that the other form is the steps of one bit. The strategy then says: equivalence by a checker at 16 bits, by this argument at 64.

The fixed inputs are in `tests/sims/blocks/tb_blocks.sv`. With the planted bug `crc_lost_term`, the first wrong result comes with data bit 63 alone, before any random input.

The other way, eight steps of 8 bits that are each proven, would change the design for the sake of the check. It was not chosen.

## Bits of state

The report of kirimasim-formal-native has a list `signals`, where each signal has a width and is an input or a state. The sum over the states is the column above. For `sync_fifo` it equals a count by hand. It includes the registers that only the properties use, such as `started_q`.

The report of kirimasim-formal's command line has no such number. The command `get_design_info -json` of its shell does: the bits of flip-flops and memories add up to the same number for all five blocks, and to 0 for the comparison of the CRC. The same output has `state_bits` for the model that the solver gets. That is 2 or 3 bits more for `cmd_dma_irq`, `cmd_dma_cq` and `cmd_dma_arb`, the three blocks with `|=>` in a property. The likely reason, not confirmed, is the memory that such a property needs.

So the fact `state_bits` of the [assessment](../strategy/assessment-rules.md#facts) comes from this report, for a block that the checker takes. For the others it stays open.

## What kirimasim-formal needs

The versions and licences were read at the official sources on 2026-12-20.

| Tool | Version | Licence | Needed |
| --- | --- | --- | --- |
| Rust | 1.100.0, pinned by the repository | MIT or Apache-2.0 | Yes |
| 182 crates from crates.io | As its lock file says | MIT, Apache-2.0, ISC, BSD-3-Clause, Unicode-3.0, Unlicense, CDLA-Permissive-2.0 | Yes |
| 19 packages from svlang 0.9.0 | As its lock file says | Apache-2.0 | Yes |
| CaDiCaL | 3.0.1, `c607304` | MIT | Yes |
| Tcl | 8.6 | Tcl licence, like BSD | Yes |
| Bitwuzla | | MIT, but it needs GMP and MPFR under the LGPL | No. Its documents call it optional |

The maintainer admitted Rust, CaDiCaL and Tcl on 2026-12-20. Bitwuzla stays out. The whole build is outside this repository. On macOS arm64 it needed no change of the source. The build finds CaDiCaL and Tcl through the variables `INFORMAL_CADICAL_DIR` and `INFORMAL_TCL_LIB_DIR`. Whether it builds in CI on Linux is not confirmed. M6 needs it there.
