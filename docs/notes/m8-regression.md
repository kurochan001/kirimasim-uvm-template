# The whole regression with new seeds

[日本語](m8-regression.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-23. State: M8 is not finished. This record has the runs so far, at `1059996`.

M8 gives every item of the table something that judges it, runs all of it every night with new seeds, and puts the results into a record on which a person decides ([plan](../PLAN.md#10-regression-and-reports), section 10). The [manual](../manual/USER_MANUAL.md#run-the-nightly-regression) has the commands.

## What ran

| Tool | Version |
| --- | --- |
| kirimasim | 0.7.1 |
| kirimasim-regress | `ee3f6af` |
| kirimasim-formal-native | `1cecfc1` |
| kirimasim-formal | `5cca453` |

The machine is an Apple M5 Max with 18 cores. Other work of its user went on beside the runs, so the times are a rough guide. The runs were made in a clone of the repository without a change, with 12 jobs.

## The items without a test

At the end of M7, 55 of the 117 items had no test. 52 of them have one now:

| What was added | Where |
| --- | --- |
| 39 tests, 90 in all | [tb/sim.toml](../../tb/sim.toml) |
| A checker that follows the state of the engine from the ports, and one for the widths of the ports | `tb/sva/cmd_dma_state_checker.sv`, `tb/sva/cmd_dma_port_widths.sv` |
| Nine covergroups, 25 in all | `tb/env/cmd_dma_coverage.svh` |
| Builds with one queue, three queues and no value of NUM_SQ, beside those with two and four | `tb/num_sq_top.sv` |
| Builds with NUM_SQ 0 and 5, which have to stop with the error that the RTL names | The key `fails` in `tb/sim.toml` |

The three items that are left, PORT-02, CLK-01 and PAR-02, are reviews of the RTL by a person. A [draft](../reviews/rtl-2026-12-23.md) of each waits for a decision.

One more [tool gap](tool-gaps.md) came up, G23: a property cannot read a member of an unpacked structure.

## What the first new seeds found

The first nightly run, before the tests were committed, had 4 failures in 203 jobs. All four were errors of the tests, and none was one of the design:

| Test | Build | What was wrong |
| --- | --- | --- |
| `t_sq_off` | Two queues | It waited 500 cycles for a command that was held. With a slow memory that was too short |
| `t_arb_sets` | Three queues, and no value of NUM_SQ | It counted the choices of a queue under the number of the queue, and not under its part in the test |
| `t_cq_wrap` | One queue | It asked for two queues |

The four seeds pass after the corrections, and so do 14 other runs of the three tests. This is what new seeds are for: a test that depends on luck fails some night.

## The nightly runs

C-03 of the plan workbook asks for three runs in a row on one commit without a failure. The first run at `1059996` had two failures, so the count begins again after their correction.

| Part | Jobs | Passed | Time |
| --- | ---: | ---: | ---: |
| Functional tests, 321 simulation runs | 215 | 213 | 21 minutes |
| Items that rest on assertions and covers | 27 | 27 | 1 second |
| Formal targets | 8 | 8 | 4 minutes |

So 112 of the 117 items pass, 2 fail, and the three reviews have no result. The master seed was 2573931655. In the build with two queues, 705 of 721 bins of the covergroups were hit, 157 of 219 covers, 575 of 576 lines, 434 of 435 branches and 92.9 % of the toggles.

The two failures are goals that a test announces and did not reach with its seed. No check of the design failed:

| Test | Build and seed | What did not happen | Cause and correction |
| --- | --- | --- | --- |
| `t_order` (CMD-10) | Two queues, 570540190 | A COPY that is held behind an invalid command | The test left the order of the commands to chance. The first of its four rounds has a fixed order with late entries now |
| `t_reset` (PAR-01) | Four queues, 179667390 | A reset of one cycle in the middle of a command | The test took a NOP that an earlier part had left for its COPY of 4096 bytes. It waits for the COPY now |

After the corrections both seeds pass, and so do 62 other runs of the two tests.

## What is left

- Three nightly runs in a row without a failure on one commit, now that `t_order` and `t_reset` are corrected.
- The regression with the seeds of the table, and its snapshot in the sheet `progress`.
- `scripts/mutate.py` over all 38 mutants. M8 changed the tests, and asks that every mutant is found.
- The sign-off record of the example.

## Not confirmed

- The time of `nightly.yml` and `kirimasim-main.yml` on the machines of GitHub. Neither has run there yet.
