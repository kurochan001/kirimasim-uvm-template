# The whole regression with new seeds

[日本語](m8-regression.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-23. State: the RTL and the tests of `677c3e2`, and of `db035c2` in the section on the upper bits of the statistics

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

C-03 of the plan workbook asks for three runs in a row without a failure. After each correction the count began again, and `677c3e2` meets it:

| Commit | Run | Master seed | Simulations passed | Items passed | What failed |
| --- | ---: | ---: | ---: | ---: | --- |
| `1059996` | 1 | 2573931655 | 319 of 321 | 112 of 117 | `t_order`, `t_reset` |
| `6f8982f` | 1 | 3158740436 | 321 of 321 | 114 of 117 | Nothing |
| | 2 | 3968684564 | 319 of 321 | 112 of 117 | `t_err_restart`, `t_disable` |
| `677c3e2` | 1 | 2844748524 | 321 of 321 | 114 of 117 | Nothing |
| | 2 | 4221497901 | 321 of 321 | 114 of 117 | Nothing |
| | 3 | 4171166647 | 321 of 321 | 114 of 117 | Nothing |

The three items that never pass are the reviews. A run took 12 to 26 minutes, depending on the other work of the machine. The last ones took 9 minutes for the 215 jobs of the functional tests, 1 second for the 27 items that rest on assertions and covers, and 3 minutes for the 8 formal targets.

None of the failures was one of the design. Three were errors of a test, and one of the scoreboard:

| Test | Build and seed | What it reported | Cause and correction |
| --- | --- | --- | --- |
| `t_order` (CMD-10) | Two queues, 570540190 | No COPY was held behind an invalid command | The test left the order of the commands to chance. The first of its four rounds has a fixed order with late entries now |
| `t_reset` (PAR-01) | Four queues, 179667390 | No reset of one cycle came in the middle of a command | The test took a NOP that an earlier part had left for its COPY of 4096 bytes. It waits for the COPY now |
| `t_err_restart` (ERR-13) | Two queues, 3796995770 | The scoreboard expected 46 commands, and 48 completed | An error of the scoreboard. It counted the commands that an enable drops with the new SQ_SIZE, and not with the one of the doorbell. The count was wrong when the queue had wrapped before the size changed |
| `t_disable` (PAR-01) | One queue, 4164357441 | A write of CQ_HEAD was refused | The test wrote CQ_HEAD after the engine had become idle by itself. Section 4.3 refuses this write, so the design is right. The test writes only while the queue is full now |

After the second pair every pair of test and build ran with eight new seeds, 1712 runs without coverage. Only `t_err_restart` failed, twice, for the same reason. After the corrections the failing seeds pass, and so do 62 other runs of the first two tests and 65 of the last two.

Three runs without a failure show that failures have become rare, and prove nothing more.

The first run of `nightly.yml` on GitHub ([run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51235899899)) passed on 2026-12-23, at `33d0495` on ubuntu-24.04, with the master seed 2232627743: 323 of 323 simulations and 114 of 117 items. The regression took 50 minutes there. The points of the small blocks that it missed are all in the [review](../reviews/unr-2026-12-22.md), where the maintainer has accepted them.

## The regression with the seeds of the table

The same commit then ran with the fixed seeds of the item table. It is the snapshot `m8-1` in the sheet `progress`: 321 of 321 simulations and 114 of the 117 items pass.

| Build | Runs | Covergroups | Cover statements | Line | Branch | Toggle |
| --- | ---: | --- | --- | --- | --- | --- |
| Two queues, end of M7 | 103 | 96.2 % (541 of 562) | 108 of 171 | 575 of 576 | 434 of 435 | 92.8 % (11606 of 12498) |
| Two queues | 186 | 97.7 % (705 of 721) | 157 of 219 | 575 of 576 | 434 of 435 | 92.9 % (11612 of 12498) |
| Four queues | 39 | 89.1 % (795 of 892) | 132 of 219 | 568 of 576 | 425 of 435 | 93.7 % (12540 of 13374) |
| One queue | 32 | 85.7 % (590 of 688) | 130 of 219 | 563 of 576 | 421 of 435 | 91.7 % (11064 of 12060) |
| Three queues | 32 | 89.2 % (696 of 780) | 134 of 219 | 568 of 576 | 426 of 435 | 93.1 % (12050 of 12936) |
| No value of NUM_SQ | 32 | 88.0 % (635 of 721) | 133 of 219 | 567 of 576 | 425 of 435 | 92.5 % (11562 of 12498) |

The builds other than the one with two queues run the tests of PAR-01 and those that need more queues. So their coverage is lower. The maintainer decided on 2026-12-23 that the criteria C-06 and C-08 ask for 100 % in the build with two queues alone.

In that build 16 bins are missed: nine of `transfers`, two of `endings` and five of `cg_burst`. They are those of three groups in the [review of the missed points](../reviews/unr-2026-12-22.md#points-that-the-specification-speaks-against), whose reasons the maintainer has accepted. So no bin is open for C-06. The report still counts them as missed. For C-08 one line, one branch and 886 toggles are missed. Their [review](../reviews/code-2026-12-23.md) has a reason for all but 190 toggles, which showed a gap: no check looked at the upper bits of the statistics on their way to PRDATA. A test has [closed it](#the-upper-bits-of-the-statistics).

## The planted bugs

`scripts/mutate.py` found all 38 bugs of `mutants/`, each with the check that its patch names, in one minute.

## The upper bits of the statistics

The maintainer decided on 2026-12-23 to close the gap with a test. `t_stat_wrap` puts values into the three counters, follows each bit to PRDATA, and lets the counters wrap. It passes with 30 seeds. The two bugs that had shown the gap are in `mutants/` now, and `scripts/mutate.py` finds all 40.

The RTL is the same as before. A change of the tests needs the whole regression again, and the sign-off record counts only the nightly runs of its own commit, so all of it ran again at `db035c2`:

| Run | Master seed | Simulations passed | Items passed | Time |
| --- | ---: | ---: | ---: | ---: |
| Nightly 1 | 297073910 | 323 of 323 | 114 of 117 | 19 minutes |
| Nightly 2 | 765664788 | 323 of 323 | 114 of 117 | 19 minutes |
| Nightly 3 | 2260277245 | 323 of 323 | 114 of 117 | 30 minutes |
| With the seeds of the table | | 323 of 323 | 114 of 117 | 25 minutes |

Other builds went on beside these runs. The last one is the snapshot `m8-2` in the sheet `progress`. In the build with two queues, 188 runs reach 11992 of the 12498 toggles (95.9 %) and 159 of the 219 cover statements. The lines, the branches and the bins are the same as in `m8-1`, and so are the other four builds. 508 points of the code are left, and the maintainer has accepted the reason of each.

## The sign-off record

`dv.py signoff` wrote the [record of the example](../signoff/cmd_dma.md) from these runs. The first one named three open points: 12 rows of the two reviews without a decision, and 53 rows of the workbooks without an approval. On 2026-12-23 the maintainer accepted the nine rows of the review of the RTL and approved the 53 rows.

The record was then written again at `677c3e2`, with the workbooks and the reviews of that day. The maintainer then accepted the last two rows of the review of the missed points and approved the new text of C-06 and C-08, so the scripts found no open point. The draft of the review of the missed code came after that. The maintainer accepted 16 of its rows, and decided to add a test for the last one.

The record of now comes from the runs at `db035c2`. The maintainer approved the changed row of STAT-04 on the same day, so the scripts find no open point. The record is not signed off.

## Not confirmed

- The time of `kirimasim-main.yml` on the machines of GitHub was open here. It took 87 minutes there on 2026-12-27 ([plan](../PLAN.md#17-confirmed-trials-of-2026-12-19), section 17).
