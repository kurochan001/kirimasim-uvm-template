# Missed coverage and UNR

[日本語](m7-coverage.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-22. State: the RTL and the tests of `5badf00`

M7 asks of each point that no test reached why that is so ([plan](../PLAN.md#9-coverage-closure-and-unr), section 9). It did so in three ways: a comparison with covergroups that somebody else had written, a trial of an AI assistant on the list of missed points, and kirimasim-unr on the small blocks. The [guide](../guide/unr.md) has the commands.

## What ran

| Tool | Version |
| --- | --- |
| kirimasim | 0.7.1 |
| kirimasim-unr | `c29566a` |
| kirimasim-formal-native | `1cecfc1` |
| kirimasim-formal | `5cca453` |
| kirimasim-regress | `ee3f6af` |
| Checkers of certificates | AIGER, Certifaiger and Kissat, at the commits that kirimasim-unr names |

The workflow `formal` builds the checkers of certificates on ubuntu-24.04 too, and passes there ([run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51095577871) of 2026-12-23).

The machine is an Apple M5 Max with 18 cores. Other work of its user went on beside the runs, so the times are a rough guide.

## Before and after

Three whole regressions: one before the new covergroups and tests, one after them, and a last one with `t_sq_wrap_4sq` too. The RTL is the same but for ID.MINOR, which reads 3 in the last one. Each has a build with two queues and one with four. The last regression repeats the numbers of the build with two queues.

| Regression | Runs | Covergroups | Cover statements | Line | Branch | Toggle |
| --- | ---: | --- | --- | --- | --- | --- |
| Two queues, before | 88 | 89.1 % (386 of 433) | 91 of 165 | 571 of 576 | 429 of 435 | 92.0 % (11504 of 12498) |
| Two queues, after | 103 | 96.2 % (541 of 562) | 108 of 171 | 575 of 576 | 434 of 435 | 92.8 % (11606 of 12498) |
| Four queues, before | 6 | 115 of 461 | 27 of 165 | 488 of 576 | 344 of 435 | 5046 of 13374 |
| Four queues, after | 7 | 140 of 614 | 27 of 171 | 488 of 576 | 344 of 435 | 6093 of 13374 |
| Four queues, with `t_sq_wrap_4sq` | 8 | 211 of 614 | 35 of 171 | 490 of 576 | 350 of 435 | 7097 of 13374 |

All 111 runs of the last regression pass, with the ten items that rest on assertions and covers and the eight that rest on a formal target. These are 62 of the 117 items. The other 55 have no test yet. The simulations took 4.5 minutes with 8 jobs, and the formal items 3 minutes.

The new covergroups count only after the change, so the shares of the bins do not compare directly. Of the 129 points on the first list, without the toggles, 51 are reached now. The other 78 stay open. The new covergroup `cg_sq` had 18 open bins more, because no test wrapped the queues 2 and 3 with each size. `t_sq_wrap_4sq`, which the maintainer chose on 2026-12-22, reaches them all.

## Cases without a bin

A list of missed points cannot show a case that nobody counts. In M4 a session of Claude had listed 45 cases without seeing our covergroups ([draft](m4-trials.md#the-covergroups)). 19 of them were missing in ours. Six covergroups and six covers now count the values beside a limit, the sizes and places of the submission queues, the command after an error, the beat of an error with the state of the engine, the bursts beside an error, a fetch beside a data read, and the reasons of a refused access.

The draft and our groups counted the same 38 runs. They agree but for one point: the draft counts a fetch when it ends, and ours when its command is completed, so dropped commands are missing in ours. The comparison corrected ours once. A fetch can be outstanding together with several data reads, and we had looked at the last one only.

Some cases of the 45 have no bin of their own yet:

| Case | Where it is looked at instead |
| --- | --- |
| The number of commands in a queue at a doorbell | Nowhere. SQ-05 asks for it, and that item has no test yet |
| A doorbell for a queue that is stopped or off | A goal of `t_err_fetch` for a stopped one. Nowhere for one that is off |
| The set of eligible queues with the queue chosen last, and the first choice after an enable | `cg_sched` has the number of eligible queues. The properties of `cmd_dma_arb` hold for every set |
| Which limit set the length of a burst | Goals of `t_4k_boundary` |
| Read or write, crossed with each reason of a refusal | Goals of `t_reg_refused` and `t_reg_limits` |
| A bit of INT_STATUS with its old value and INT_ENABLE | Goals of `t_irq_sources` |

## The trial on the holes

A session of Claude (`claude-opus-5-6`), a subagent of Claude Code, got the list of 129 points without the toggles, the specification, the environment and the prompt [holes-1](../ai/PROMPT_HOLES.md). It was told not to open the RTL, the planted bugs or the records. Claude Code puts the instructions of this repository into its context, as in the earlier trials.

| Check | Result |
| --- | --- |
| Points reached with the seeds 1, 2 and 3 | 51 of 129 |
| Points that stay open | 78. It called none of them impossible, and named the sentence of the specification that speaks for it |
| Tests | Eight new ones, and three changed ones |
| Time | 18 minutes, with 52 simulations |
| Bugs of the design | None |
| Errors of the environment | One: `cg_irq` took an interrupt of the timer for one of the count, when a register write came between the end of the timer and `irq`. The scoreboard notes the cause now |

What was changed in the draft:

- `t_axi_exokay` became `t_axi_resp`, with all four responses for each kind of burst, as AXI-09 asks.
- `t_log_race` got goals for both errors in one cycle with VALID at 0 and at 1, as LOG-05 asks.
- Two tests came in addition, `t_err_late` and `t_err_halt`, for errors after a disable and at a halt. The new covergroups had shown that nobody tried them.
- A NOP with illegal values in its unused fields stands in `t_err_late` and not in `t_bad_cmd`, because an exercise of the course adds it there.

The session had planted no bug. Afterwards the new tests ran against 17 bugs of `mutants/` in their area. They find 15, and `t_arb_wrr` and `t_backpressure` find the other two. Nine more bugs were planted by hand for the new cases, such as an EXOKAY that counts as an error, and a halt that hides the error of a fetch. Each is found.

## What the toggles showed

The trial had left the toggles out, because most of them say little. Sorted by signal they showed the largest gap of the tests. Apart from a few addresses that a test names, the data was always in the same 2 MiB and the queues at the same places. So bits 21 to 31 of most addresses never changed.

| Bug, planted by hand | Test | Before | After |
| --- | --- | --- | --- |
| The address of a data write loses bit 30 | `t_copy_rand` | Passes | Fails |
| The address in the error log loses bit 30 | `t_axi_error` | Passes | Fails |

Now each queue and each of the 240 places for data has an area of 2 MiB of its own, drawn from the seed. The other random numbers of the tests are the same as before. The 80 missed toggles of the upper address bits are all reached now.

Of the toggles, 896 are missed in both builds. Before `t_sq_wrap_4sq` there were 1294. Sorted by the name of the signal, each has a plain reason:

| Toggles | Why no test reaches them |
| ---: | --- |
| 348 | The upper bits of the statistics, which would need far longer runs |
| 232 | Outputs that never change by the specification, such as ARSIZE and PREADY, and bits of codes that have few values |
| 204 | The lower bits of aligned addresses |
| 112 | The registers of the queues 2 and 3. One build does not have these queues. In the other no test disables or stops them, no error of theirs is logged, and they get few of the sizes |

## The answers of kirimasim-unr

`dv.py unr --coverage` asks about the covers that a regression missed in the formal targets, and about the registers of the error log.

| Answer | Before | After | Points |
| --- | ---: | ---: | --- |
| `REACHABLE` | 16 | 4 | Before, four covers of three blocks and twelve bits of the error log. The new tests and the spread addresses reach twelve of these points |
| `UNREACHABLE`, with a checked certificate | 1 | 1 | `cmd_dma_log.started_q`, a register for the checkers alone. The proof needs no assumption |
| `UNSUPPORTED` | 3 | 3 | The wraps of the statistics, covers of several cycles |
| Not asked | 31 | 30 | The numbers of bursts in one transfer. Their covers stand in a generate block (G21) |

The block can reach the four points that are left, and the design cannot: three bits of an address that is always a multiple of 8, and the number of a queue that this build does not have. So `REACHABLE` was the useful answer here. It sorted the points into those that need a test and those that need a reason. All questions together took 24 seconds.

Three things about the tool were not known before:

- A proof counts only when the assumptions of the block leave the other covers possible. Without a coverage file `dv.py unr` asks a second question for this ([guide](../guide/unr.md#read-the-answers)).
- A block needs a testbench and a condition for each register that is asked. This is written for `cmd_dma_log` alone.
- Five [tool gaps](tool-gaps.md), G18 to G22, limit what can be asked. They were filed as issues on 2026-12-22.

The [review](../reviews/unr-2026-12-22.md) has a field for the decision on each group of points. On 2026-12-22 the maintainer accepted the six groups with a proposal. The three groups that stay open have no decision.

## Questions on the specification

The maintainer chose on 2026-12-22 that the specification says what the design does. The answers are in version 1.3 of the specification, and in the sheet `questions` of the item table as Q-28 and Q-29. `t_reset_hit` and `t_axi_resp` had checked both before.

| Section | Question | What the design does |
| --- | --- | --- |
| 2.2 and 3 | A register write ends at an edge at which `rst_n` is 0. Both take effect at this edge | The reset wins, and the write has no effect |
| 2.3 and 9.1 | The block never asks for an exclusive access. Is EXOKAY a legal answer, or a broken assumption? | It is a success, and it breaks no assumption |

## The other tools

- kirimasim-regress `ee3f6af` does not read coverage of kirimasim yet, so `scripts/cov_report.py` goes on adding it up.
- The reader of kirimasim-vscode `19292db`, called without the editor, opens a regression, the result and the coverage of a run and the merged coverage. It refuses the output of `analyze` of kirimasim-unr, because it reads that of `scan`. Nobody has looked at the views in the editor.

## Not confirmed

- Whether two completions can be closer than the 5 cycles that were measured. If they can, `x_cause[5]` may be reachable.
