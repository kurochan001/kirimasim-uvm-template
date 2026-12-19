# Experiments with the formal checkers

[日本語](m2-formal.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-20. State: kirimasim-formal-native has run. kirimasim-formal has not, because it needs tools that the maintainer has not admitted yet ([below](#what-kirimasim-formal-needs)). So the comparison of the two checkers is open.

M2 asks three things of the checkers ([plan](../PLAN.md#8-formal-verification), sections 8.1, 8.2 and 18): whether the RTL file can be the formal source, how wide a CRC can be compared, and where the bits of state can be read.

## What ran

| Tool | Version | Licence |
| --- | --- | --- |
| kirimasim-formal-native | `1cecfc1`, as pinned, built from source on macOS arm64. Its own 24 tests pass | Apache-2.0 WITH LLVM-exception |
| slang, the fork that it fetches | 12.2.0, `1340a98f` | MIT, with parts under BSL-1.0 |
| Z3, the package `z3-solver` | 5.3.3.0 | MIT |

The machine is an Apple M5 Max with 18 cores. The times were taken with no other work running. They hold for this machine alone.

## The RTL file as the formal source

Each block was given to the checker as the file stands in `rtl/`, to the depth of 16 samples, with 60 s for each query.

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
| `cq_no_wait_for_response` | `am_req` | No counterexample: the checker takes it as given |

Every bug that a property is meant to find is found by that property, within 10 samples, with one exception: the patch of `arb_turn_not_loaded` writes a part of a signal, which the checker does not take. It can be written in another way when M6 needs it. The last two rows show the limit of the method: a checker finds what the properties say, and nothing else.

So form (a) of section 8.1, properties inside the RTL module, holds for kirimasim-formal-native and for simulation. Whether kirimasim-formal reads the same files is not confirmed.

## Comparing the two forms of the CRC

The matrix and the steps of one bit stand side by side, and one assertion compares their results. The checker refused the generated file at first: `expected a signal`, because each bit of the result was assigned by itself. `scripts/gen_crc.py` now assigns the result as one vector.

| Bits of data | One assertion for the vector | One assertion for each bit |
| ---: | --- | --- |
| 8 | Equal, 0.04 s | Equal, 0.09 s |
| 16 | Equal, 4.8 s | Equal, 2.5 s |
| 32 | No answer within 120 s | No answer within 120 s |
| 64 | No answer within 120 s | No answer within 120 s |

- The limit was 120 s for each run. The depth was 2.
- The report lists no state, so one sample covers every input, and bounded-safe means equal here.
- A matrix of 8 bits with one term left out fails after 0.02 s.

The rule of the plan makes the widest width that completes the formal scope of E1. That is 16 bits. The 64 bits of the design are checked by simulation.

### Proposal

Keep the flat matrix of 64 bits, and add 97 fixed inputs to its simulation: zero, and each of the 96 input bits alone. Both forms are built from XOR alone, so two forms that agree on these inputs agree on all. This argument rests on how the script writes the two files, and not on a tool. The strategy then says: equivalence by a checker at 16 bits, by this argument at 64.

The other way, eight steps of 8 bits that are each proven, changes the design for the sake of the check. It is not recommended.

## Bits of state

The report has a list `signals`, where each signal has a width and is an input or a state. The sum over the states is the column above. For `sync_fifo` it equals a count by hand. It includes the registers that only the properties use, such as `started_q`.

So the fact `state_bits` of the [assessment](../strategy/assessment-rules.md#facts) comes from this report, for a block that the checker takes. For the others it stays open.

## What kirimasim-formal needs

Rust and CaDiCaL are not installed, and the checker is not built. The versions and licences were read at the official sources on 2026-12-20.

| Tool | Version | Licence | Needed |
| --- | --- | --- | --- |
| Rust | 1.100.0, pinned by the repository | MIT or Apache-2.0 | Yes |
| 182 crates from crates.io | As its lock file says | MIT, Apache-2.0, ISC, BSD-3-Clause, Unicode-3.0, Unlicense, CDLA-Permissive-2.0 | Yes |
| 19 packages from svlang 0.9.0 | As its lock file says | Apache-2.0 | Yes |
| CaDiCaL | 3.0.1, `c607304` | MIT | Yes |
| Tcl | 8.6 | Tcl licence, like BSD | Yes |
| Bitwuzla | | MIT, but it needs GMP and MPFR under the LGPL | No. Its documents call it optional |

The maintainer admitted Rust on 2026-12-20. CaDiCaL and Tcl were not named then. The recommendation is to admit both, to leave Bitwuzla out, and to keep the whole build outside this repository.
