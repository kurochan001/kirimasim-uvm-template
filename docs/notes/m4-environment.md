# The first regression, and the second design

[日本語](m4-environment.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-20, for M4 ([plan](../PLAN.md#15-milestones)). What the functional tests found and missed, what the tests showed about our own checks, and where the shared files still know the example design.

## The first whole regression

The command was `dv.py regress --tag functional --evidence`, with kirimasim 0.7.0 on macOS arm64, and 12 runs at a time on 18 cores.

| Step | Result |
| --- | --- |
| Simulations | 67 runs of 29 tests, each with the seeds of the item table. All passed |
| Items that rest on assertions and covers | 7, all passed |
| Time | 2 minutes and 31 seconds in all |
| Line coverage of the RTL of `cmd_dma` | 713 of 723 points |
| Branch coverage | 520 of 533 |
| Toggle coverage | 11488 of 12356 |
| Covergroups | 381 of 433 bins |
| Cover statements | 64 of 72 |

The holes are the work of M7. Nothing was excluded.

The regression was repeated after three waits had got a limit, with the same results. It ran again with the six tests of a [trial](m4-trials.md), on the final files of M4. This run is the first row of the sheet `progress` of the [plan workbook](../../vplan/cmd_dma_plan.xlsx):

| With the six tests | Result |
| --- | --- |
| Simulations | 85 runs of 35 tests. All passed |
| Items that rest on assertions and covers | 7, all passed |
| Items of the table | 40 of 117 have a test, and all 40 passed |
| Line, branch and toggle coverage of the RTL | 714 of 723, 521 of 533, 11506 of 12356 |
| Covergroups and cover statements | 386 of 433 bins, 66 of 72 |

It ran once more on 2026-12-20 with version 1.2 of the specification, in which `ID.MINOR` is 2. The results are the same, and they are the second row of the sheet `progress`.

## The planted bugs against the tests alone

In the other runs, each of the 35 [mutants](../GLOSSARY.md#mutant) meets the check that is aimed at it. Here the 28 tests that use the engine ran against each, with seed 1, one after the other until one failed. `t_reg_access` and the assertions inside the RTL count too.

31 were found. These were missed:

| Mutant | What the design does | Item without a test |
| --- | --- | --- |
| `regs_write_wins` | A write of 1 wins over an event of the same cycle | ACC-01 |
| `regs_enable_while_busy` | CTRL.ENABLE can be set while the engine is busy | EN-06 |
| `top_first_error` | The status is that of the first error | ERR-03 |
| `irq_lost_completion` | A completion in the cycle of the timeout is not counted | INT-08 |

Each belongs to an item with the priority 2 that had no test then. So the list of items told before the run where the tests were blind. A new session of an assistant then wrote tests for three of these items and for three others ([record](m4-trials.md)).

All 35 tests together find 34 of the 35, with seed 1. The last one is `irq_lost_completion`. Section 5.8 of the specification allows two results for this cycle, and the pins do not tell them apart. The property `ap_kept` finds it, in simulation of the block and with both formal checkers.

## What the tests showed about our own checks

| Found | Where | What was changed |
| --- | --- | --- |
| Two assertions were too strict, and an assumption hid the case from both formal checkers | `cmd_dma_cq` | The [record](m2-formal.md#properties-changed-in-m4) has the details |
| The log of the scoreboard had the write first when a read and a write end with an error in one cycle | `cmd_dma_scoreboard` | The read is first, as section 6.5 of the specification says. A [trial](m4-trials.md) found it |
| The snapshot of progress said that no item has a test | `dv.py vplan progress` | It counts the rows of the tests now, and a unit test sees to it |
| Three waits had no limit. With a bug that stops the engine, the run went on until the limit of time | `t_multi_sq`, `t_disable` | Each wait reports `HANG` after 20000 cycles |
| A failed property without a message has no label in the log, only a file and a line. The judgement of items could miss it | `scripts/cov_report.py` | The label is looked up at that place |
| The predictor of UVM changes the mirror after an access that the design refused | The register model | The environment has a predictor of its own, which leaves the mirror as it is |
| kirimasim-regress got the wrong TOML copy, and ran nothing | `dv.py regress` | It names the copy itself, and refuses one that is older than the workbook |

## The second design

`tests/reuse/` holds a timer with APB registers. Its register test runs with the shared parts alone: the APB agent, the generated register block and model, the scripts, and the interface for clock and reset. There is no DMA, no AXI and no C++ model.

Written by hand were 224 lines: the design (35), the register description (58), the testbench with its test (108) and the list for the scripts (23). No shared file had to change for the test itself. One option was added so that the second list can stand beside the first: `--file`.

## Where shared files name the example design

A search for `cmd_dma` in the scripts, the runners, the tools, the shared parts of the testbench and the shared tests found:

| Place | What |
| --- | --- |
| `scripts/init.py` | A comment, and the text of the preview: "of the example cmd_dma". `dv.py init` is the script that takes the example out |
| `scripts/init.py` | It keeps the head of `tb/sim.toml`, and leaves out the builds and tests |

Nothing else reads the name. The scripts take the design from `tb/sim.toml`, the [block list](../strategy/blocks.toml) and the item table. Two limits are left:

- `tests/sims/sims_common.py` simulates the agents, so it names APB and AXI4. A project without AXI4 keeps these simulations, which do not need its design.
- `dv.py regress` adds coverage, for which each test of a build has to construct the same covergroups in the same order.
