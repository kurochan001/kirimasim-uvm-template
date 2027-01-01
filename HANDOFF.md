# kirimasim-uvm-template development handoff

[日本語](HANDOFF.ja.md) · This English text is the main version; where the two differ, this text holds.

2027-01-01 · For Claude Code and Codex

## Start here for the bus VIPs

Run `git log --oneline 71e95eb..ad80941` to see the 45 development commits after the plans at `71e95eb` through the final verification record at `ad80941`. To check the current state before continuing, run `git fetch origin`, `git status -sb` and `git branch -a --contains ad80941`. Look for both `main` and `remotes/origin/main` in the last command's output. A fresh clone will lack the local run logs listed below.

The approved implementation steps are complete. Start with a review of the changes and outstanding specification checks. The earlier template milestones are recorded below.

| Scope | What to inspect | References |
| --- | --- | --- |
| APB P0–P5 | APB4 at 8, 16 and 32 data bits, APB3 at 32 bits. Requester, completer, passive monitor, register prediction and byte effects. | [Plan](docs/apb-vip/PLAN.md) · [Contract](docs/apb-vip/contract.md) · [Usage](docs/apb-vip/usage.md) |
| AHB-Lite H0–H5 | One manager, 32- or 64-bit data, pipelined transfers, bursts, memory and passive observation. `4689e83` tests automatic and explicit register prediction on both widths. | [Plan](docs/ahb-vip/PLAN.md) · [Contract](docs/ahb-vip/contract.md) · [Usage](docs/ahb-vip/usage.md) |
| AXI4 V0–V5 | Memory-mapped manager, memory subordinate and observer. Address/data/ID widths are 32/32/1, 32/64/4 and 64/128/8. Review ID ordering, back-pressure and reset. | [Plan](docs/axi4-vip/PLAN.md) · [Contract](docs/axi4-vip/contract.md) · [Usage](docs/axi4-vip/usage.md) |

### Suggested review order

1. Review `e0e470f` and `0922e91` against [the AXI4 ordering tests](tests/sims/agents/tb_axi4_order.svh). Unknown response IDs must leave ID 0 pending. An unknown request ID or address must cause no memory effect or reply. A rejected AW must still consume its W beats in order. Recovery assumes known lengths and correct LAST.
2. Check the three rule matrices against the Arm revisions linked in the contracts. Human review remains open. The tested scope uses one width per protocol per build. AHB5 extensions, AXI4 exclusives, AXI4-Lite and AXI4-Stream are outside it.
3. For reuse, start with [the concurrent example](tests/sims/agents/tb_vip_together.sv) and [its runner](tests/sims/sims_vip.py) in `3bb8ee2`. Three independent buses use address 0x80 and a common reset. Each must retain its own data. Keep shared files in [the initialization manifest](init/files.toml). The initialization trial caught missing guides, fixed in `756517f` and tested in `71258dd`.

### Reproduce the checks

Use [the pinned tools](tools.lock.json). The recorded runs used macOS arm64, kirimasim 0.7.4 and UVM 2020.3.2. From the repository root, use a fresh output directory. On the original machine, `work/vip-shift-20270101/env.sh` contains local settings. Check its temporary paths before sourcing it. On another machine follow [the setup instructions](README.md).

```sh
python3 scripts/dv.py doctor
python3 tests/sims/run.py --only axi4_order ahb_ral apb_profiles vip_together --out work/vip-review
```

After a change to tests, the environment or RTL, follow [First work](#first-work) and record the run in the plan workbook. The full run used `python3 scripts/dv.py regress --tag functional --evidence --formal --jobs 6 --out work/vip-review-full`. Run formal checks alone. An early 12-job run timed out on `t_sq_wrap_4sq`. It passed alone and in later six-job runs with the same limit.

| Evidence | Result on 2027-01-01 |
| --- | --- |
| `vip-together-full` at `3bb8ee2` | 217 simulation jobs, 323/323 simulations, 27/27 evidence checks and 8/8 formal jobs passed. The formal results include bounded checks. |
| [Plan progress](vplan/cmd_dma_plan.toml) at `ad80941` | 114 of 117 cmd_dma items passed. PORT-02, CLK-01 and PAR-02 have no automated test and remain unrun. See [the RTL review](docs/reviews/rtl-2026-12-23.md). |
| `python3 tools/local_ci.py --strict` at `ad80941` | All 15 checks passed. A separate project initialized as `vip_demo` without cmd_dma passed all 21 VIP tests, including 24 profile combinations in `vip_together`. |

Local evidence under `work/vip-shift-20270101/` includes `vip-together-full/summary.md`, `together-strict.log`, `vip-delivery-tests.log` and `seed-sweep.log`. The additional 30 runs used seeds 3, 17 and 31. Earlier individual coverage files are in each run's `individual-coverage.zip`. Keep these outputs local.

Strict local CI passed all 15 checks again at `ff218b7`. Check [GitHub Actions](https://github.com/kurochan001/kirimasim-uvm-template/actions) for the pushed commit's results. Publication and sign-off remain separate decisions.

## Where the work stands

The maintainer approved plan 0.9 on 2026-12-19 and chose the recommendation of every row of section 16 of the [plan](docs/PLAN.md#16-approvals-this-plan-needs). Plan 0.10 records this, plan 0.11 the layout of the item table, plan 0.12 the layout of the plan workbook, plan 0.13 the experiments on both checkers, plan 0.14 the TOML copies of the two workbooks, plan 0.15 the 24 weeks of the example, plan 0.16 which agents have a driver and a sequencer, plan 0.17 the milestone M3b, plan 0.18 the results of M4, plan 0.19 those of M5, plan 0.20 three new formal targets, plan 0.21 the results of M6, plan 0.22 the command `dv.py create`, and plan 0.23 the table of commands of section 12. Plan 0.24 updates the pinned simulator and the description of CI. Plan 0.25 records the results of M7, and plan 0.26 takes the runner for UNR out of M8. Plan 0.27 adds the commands `signoff` and `figures` and the option `--master-seed`, and plan 0.28 the results of M8. The maintainer approved both on 2026-12-23. Plan 0.29 records the checks on WSL2, as the maintainer asked on the same day. Plan 0.30 records the results of M9, plan 0.31 the formal targets with other blocks inside, plan 0.32 the whole regression on WSL2, plan 0.33 `cmd_dma_wr` as a formal target, plan 0.34 `cmd_dma_top`, and plan 0.35 `cmd_dma_rd`. Plan 0.36 records the decision to register the template in kirima-meta, plan 0.37 adds the option `--wave-rerun`, plan 0.38 moves the pin to kirimasim 0.7.4, and the plans 0.39 and 0.40 record the first two runs of `kirimasim-main.yml`.

M0 is done. It holds the rules ([CONTRIBUTING.md](CONTRIBUTING.md)), [tools.lock.json](tools.lock.json), `scripts/dv.py` (`doctor`, `fetch-uvm`), `scripts/verdict.py`, `scripts/toolchain.py`, `tools/check_docs.py`, `tools/local_ci.py`, the workflow of CI, the unit tests, the first documents ([map](docs/README.md)) and the [trials of M0](docs/notes/m0-probes.md). The checks and the trials pass with UVM 2020.3.2 on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50440874326) on ubuntu-24.04. On macOS only the original 0.6.2 archive needed a source build for the open array trial (G2).

M1a is written. On 2026-12-19 the maintainer opened the four Word files in Word, saved them, and approved the specification of cmd_dma, version 1.0, as committed in `26113b8`. The limits of its chapter 7 were estimates, and the RTL of M2 meets them in simulation. The checks pass with the files of M1a on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50445431901) on ubuntu-24.04. M1a holds:

- the specification of cmd_dma in Word ([English](docs/dut/cmd_dma_spec.docx), [Japanese](docs/dut/cmd_dma_spec.ja.docx)) with the decisions of section 4.5 of the plan, and the [template](docs/templates/spec_template.docx) from which it is written. `tests/docx_writer.py` built these first versions;
- the [register description](rtl/regs/cmd_dma_regs.toml) and `scripts/gen_regs.py`, which writes the RTL register block, the register model, a C header and the register table;
- `dv.py vplan extract` (`scripts/vplan.py`), and the text of the specification in `vplan/`;
- `tests/sims/run.py`, which simulates the generated register block and model;
- the design of the assessment: the [block list](docs/strategy/blocks.toml) and the [rules with the format of assess.json](docs/strategy/assessment-rules.md);
- the first three steps of the [guide to building an environment](docs/guide/building.md).

The text that `dv.py vplan extract` reads from the files saved by Word is the same as before. The Word files are the masters now.

Two [tool gaps](docs/notes/tool-gaps.md) were found: kirimasim refuses dynamic arrays and queues in DPI-C (G1, open in 0.7.0), and the macOS archive of 0.6.2 did not export the functions of `svdpi.h` (G2, fixed in the archive of 0.7.0). The pin moved from 0.6.2 to 0.7.0 on 2026-12-19, at the maintainer's request.

M1b is done. On 2026-12-20 the maintainer saved the item table and the plan workbook with Excel. Every cell, table, list of allowed values and chart stayed, and the commands read and write the saved files. The commands `template`, `registers`, `check`, `diff`, `export` and `restore` of `dv.py vplan` are written (`scripts/items.py`, `scripts/items_check.py`, `scripts/copies.py`), with the empty workbooks in `docs/templates/`, the [guide](docs/guide/vplan.md), the [reference](docs/manual/REFERENCE.md) and the [prompts](docs/ai/PROMPT_ITEMS.md). Two sessions of Claude tried the prompt ([record](docs/notes/m1b-trial-items.md)). The English draft, with small corrections, is `vplan/cmd_dma_items.xlsx`: 172 requirements, 117 items, 30 of them with the priority 1. The maintainer approved the whole table on 2026-12-20, without a change. Its first 25 questions have answers, which the maintainer approved on 2026-12-19 and 2026-12-20 ([note](docs/notes/m1b-questions.md)). They made version 1.1 of both Word files, which the maintainer saved in Word and approved on 2026-12-20, as committed in `8bc0d16`. The workbooks need openpyxl, so run the checks with a Python that has the packages of `requirements.txt`.

M1c is done. The maintainer approved the [layout](docs/notes/m1c-layout-proposal.md) of the plan workbook on 2026-12-20. The commands `template --kind plan`, `sources`, `assess`, `progress`, `check` and `export` of `dv.py vplan` handle it (`scripts/plan.py`, `scripts/plan_check.py`, `scripts/progress.py`), with the empty workbooks in `docs/templates/`, the [manual](docs/manual/USER_MANUAL.md#keep-the-verification-plan), the [reference](docs/manual/REFERENCE.md#verification-plan-workbook) and the [prompt](docs/ai/PROMPT_PLAN.md). A new session of Claude drafted the example on 2026-12-20 ([record](docs/notes/m1c-trial-plan.md)). Corrected after the RTL and the experiments of M2, it is `vplan/cmd_dma_plan.xlsx`: 19 rows of strategy, 18 criteria, 17 risks and 50 tasks, without an error or a warning in `vplan check`. On 2026-12-20 the maintainer moved its sign-off from W20 to W24, because the work did not fit, and approved the sheets `strategy`, `criteria` and `risks`. The move changed eight risks after that approval. The maintainer approved these eight and the new `schedule` on the same day, as committed in `50a7c62`.

M2 is done. It holds:

- the RTL in `rtl/`, with the properties of the small blocks in their modules, and `scripts/gen_crc.py` for the two CRC modules;
- the reference model in `tb/refmodel/`, written by a session that had not seen the RTL;
- `tests/sims/run.py` with random inputs for the small blocks and a directed test of the whole design, `mutants/` with 35 bugs, and `scripts/mutate.py`;
- `dv.py assess` with the ports, the parameters and the instances of each block;
- the [record of two trials](docs/notes/m2-trials.md), the [guide to AI assistants](docs/guide/ai.md), and steps 6 and 7 of the guide to building an environment.

The experiments of M2 have run on both checkers, on macOS arm64 ([record](docs/notes/m2-formal.md)): both read the RTL files of the five formal targets and agree wherever both have an answer, E1 completes at 8 and 16 bits, and both give the bits of state. For the 64 bits of the CRC, the simulation begins with 97 fixed inputs, as the maintainer chose on 2026-12-20. The maintainer approved the sheet `strategy` of the example on 2026-12-20, the last open point of M2. The checks of M2 pass on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50509656937) on ubuntu-24.04.

M3 is done. The maintainer gave the go for it on 2026-12-20. It holds:

- the agents in `tb/agents/`: `apb`, `axi4_mem` and `irq`, with 40 assertions in their interfaces, and their tests in `tests/sims/agents/`. `tests/sims/run.py` compares what each part of a test announces with what is reported;
- the [description of the environment](docs/guide/environment.md), the [course for beginners](docs/learn/README.md) with chapters 1 and 3, step 8 of the guide to building an environment, and three figures;
- the [prompt for an agent](docs/ai/PROMPT_AGENT.md) and the [record of two trials](docs/notes/m3-trials.md). One session wrote the agent for APB. Another broke the rules of both buses without having seen the assertions, and found that a rule on AxCACHE was missing;
- four new [tool gaps](docs/notes/tool-gaps.md), G6 to G9, each with a way around it. They are the issues #308 to #311 of kirimasim, filed on 2026-12-20 with the maintainer's go.

57 faults planted in the agents by hand are all found. The checks of M3 pass on macOS arm64. They were pushed as `d418277` on 2026-12-20. Their run of CI was cancelled while it waited for a machine, because the push of M3b replaced it.

M3b is written: a copy of the template becomes a project of its own. The maintainer gave the go for it on 2026-12-20, after a [review](docs/notes/review-2026-12-20.md). It holds:

- [project.toml](project.toml) with the role of the repository and six rules that a project can switch off, read by `scripts/project.py`;
- `dv.py init` (`scripts/init.py`), with the class of every file in `init/files.toml` and the first documents of a project in `init/`;
- the tests of the example in files of their own: `tests/test_cmd_dma.py`, `tests/sims/sims_cmd_dma.py`. The FIFO has its own testbench;
- the states `none` and `off` of `tools/local_ci.py`, and its check `init` (`tests/init_trial.py`), which makes a project out of a copy and runs the checks there;
- the steps for a copy in the README, the [manual](docs/manual/USER_MANUAL.md#make-a-project-from-a-copy) and the [guide](docs/guide/building.md).

The checks of M3b pass on macOS arm64. M3b was pushed as `97798e8` on 2026-12-20, and the checks pass in its [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50571438348), the first with M3 too, on ubuntu-24.04. The maintainer approved the words on the licence in `init/README.md.tmpl` on the same day. Nobody has tried the steps with "Use this template" on GitHub yet.

M4 is done. The maintainer gave the go for it on 2026-12-20, without waiting for CI. It holds:

- the environment of cmd_dma in `tb/` with 35 tests, its scoreboard, coverage and two checkers for the ports and the register accesses ([description](docs/guide/environment.md)), and a test of the scoreboard itself in `tests/sims/scoreboard/`;
- `dv.py` commands that build, run, add up coverage and run a regression with kirimasim-regress (`scripts/sim.py`, `scripts/cov_report.py`, `regress/runners/`), with the list of builds and tests in `tb/sim.toml`, and the check `smoke` of `tools/local_ci.py`;
- a second design, a timer, in `tests/reuse/`, whose register test uses the shared parts alone;
- chapters 2 and 4 to 8 of the course, step 9 of the guide, and the prompts for tests, covergroups and the sorting of failures;
- the [record of the regression](docs/notes/m4-environment.md): 85 runs and 7 items that rest on assertions and covers pass, and the tests alone find 34 of the 35 mutants. It is the first snapshot in the sheet `progress` of the plan workbook;
- the [record of three trials](docs/notes/m4-trials.md). A session wrote six of the tests and found an error of the scoreboard, one wrote covergroups, which are kept as a draft for M7, and one found the three bugs that were planted for it;
- six new [tool gaps](docs/notes/tool-gaps.md), G10 to G15, each with a way around it. They are the issues #316 to #321 of kirimasim, filed on 2026-12-20 with the maintainer's go;
- [cmd_dma at a glance](docs/dut/overview.md), 14 figures, and more of the glossary, the FAQ, the manual, the guides and the course, written at the maintainer's request on 2026-12-20. The session had no UVM library, so it ran no exercise of the course again.

The first part of M4 was pushed as `21f98ec` on 2026-12-20. From this push on CI runs on macOS (`macos-26`) too, and the checks pass in its [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50580851216) on both systems. The trials, the six tests and the snapshot were pushed as `9e7c7e4` on the same day, and the checks pass in their [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50595195338) on both systems. Version 1.2 of the specification came after that push. It has the answers to two [questions of the trials](docs/notes/m4-trials.md#questions-on-the-specification). The maintainer approved it on 2026-12-20, as committed in `b959c47`.

M5 is done. The maintainer gave the go for it on 2026-12-20. It holds:

- the performance monitor `tb/env/cmd_dma_perf_monitor.svh`, which measures, compares the statistics registers with its own count in every test, and watches the conditions of section 7.1 of the specification ([description](docs/guide/environment.md#the-performance-monitor));
- five tests, for PERF-01 to PERF-03, STAT-02 and STAT-03, and the sequences in `tb/seq/cmd_dma_perf_vseqs.svh`;
- `scripts/perf.py` and `dv.py perf`, and the new column Measurements of the item table with the limits, which kirimasim-regress judges;
- three mutants. `scripts/mutate.py` can now judge a mutant by an item of the table, with its limits. `wr_half_rate` is found by a limit alone;
- chapter 9 of the course, step 10 of the guide, and the [record](docs/notes/m5-performance.md): 94 runs and 7 items that rest on assertions and covers pass, the third snapshot in the sheet `progress`.

M5 was pushed as `1954ebd` on 2026-12-20. Its [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50598533563) failed on both systems, in the check `mutants` alone: the three mutants that an item of the table judges run UVM tests in a copy of the design, and the copy did not find the UVM release. A machine with `UVM_HOME` set does not show this. `ecff2e7` corrects it. It was pushed with `9c20c05`, and the checks pass in its [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50601595404) on both systems. That run does not print the three measured values.

M6 is done. The maintainer had approved its start for the time when that run has passed. It holds:

- `dv.py formal` (`scripts/formal.py`, `scripts/replay.py`): both checkers on the 12 formal targets of [blocks.toml](docs/strategy/blocks.toml), the comparison of their answers, and the replay of each counterexample in kirimasim. The [guide](docs/guide/formal-tools.md) says how to build the checkers;
- an invariant in `cmd_dma_arb`, `cmd_dma_burst` and `cmd_dma_irq`, so that their results hold after any number of cycles, and more properties in `cmd_dma_cq` and the register block;
- the modules `cmd_dma_check`, `cmd_dma_log`, `cmd_dma_stat` and `cmd_dma_crc`, which were parts of `cmd_dma_top` and `cmd_dma_rd`. Their logic is the same;
- `mutate.py --formal`: 24 mutants break the property that their line `Formal` names, and the replay repeats each of them;
- the column Formal of the item table and `regress/runners/formal.py`: eight items rest on a formal target. `dv.py regress --formal` judges them;
- `dv.py assess` with the facts of the checkers, and the sheet `strategy` compared with them;
- the check `formal` of `tools/local_ci.py`, and the workflow `.github/workflows/formal.yml`, which passes on ubuntu-24.04 in its first [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728489);
- chapter 10 of the course, step 11 of the guide, and the [record](docs/notes/m6-formal.md): 94 runs, 7 items that rest on assertions and covers and 8 that rest on a formal target pass, the fifth snapshot in the sheet `progress`.

Plan 0.21 changes two rules, which the maintainer approved on 2026-12-20: a formal target may assume an invariant that it shows itself (section 8.1), and the step of the CRC has a module of its own for the sake of the check (section 8.2). On the same day the maintainer approved the rows of the two workbooks that M6 changed, as committed in `c2036e2`: eight items, and in the plan workbook 11 rows of `strategy`, C-12, R-03, R-05 and T-19.

M6 was pushed with `c2036e2` on 2026-12-20. The [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728452) says `PART` for the check `tests` on ubuntu-24.04, which `--strict` takes as a failure: a new test of `dv.py create` was left out, because no Python before 3.11 is there. The test needs none any more. Every other check passes on ubuntu-24.04, and every check on macOS (`macos-26`). The [later run at 1518a13](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50753837671) passed on both systems with 0.7.0. This closed M6.

The integration with kirimasim-vscode has a [plan](docs/integration/PLAN.md) of its own, with the steps U0 to U9. The maintainer asked for it on 2026-12-20. It changes none of the milestones. U0 to U3 are done. The maintainer accepted U2 and U3 on 2026-12-23, from the records of kirimasim-vscode ([results](docs/integration/acceptance.md#results)). Nobody has opened the specification of a new project in Word yet. The maintainer approved the contract, the steps U0 to U3 and the [other points](docs/integration/PLAN.md#approvals) on 2026-12-20:

- `dv.py create` (`scripts/create.py`): it makes a project in a new directory from the last commit of the template, and shares the classes and the rewriting with `init`. The template stays as it is;
- the contract for programs: [schemas/create-1.schema.json](schemas/create-1.schema.json) with examples, its [description](docs/integration/create-json.md) and the [page for the developers of the extension](docs/integration/vscode.md);
- `tests/test_create.py` and the [acceptance tests](docs/integration/acceptance.md).

On 2026-12-20 the maintainer approved every row of the two workbooks that had changed since its last approval: 48 items and 3 requirements of the item table, and five rows of `strategy`, the risk R-17 and four tasks of the plan workbook, as committed in `9c20c05`.

Two more [tool gaps](docs/notes/tool-gaps.md), G16 and G17, caused kirimasim 0.7.0 to crash without a message. Both examples give the expected results in 0.7.1. They are the issues #324 and #325 of kirimasim, filed on 2026-12-20 with the maintainer's go. Nothing here uses the two constructs.

The [guide to dv.py](docs/guide/dv-py.md), with two figures, says what each command does inside: the scripts it calls, the tools it starts, the files it reads and writes, and where each exit code comes from. It was written at the maintainer's request on 2026-12-21. When a command of `dv.py` changes, change the guide in the same commit.

[Step 10 of the tutorial](docs/learn/00-run-template.md#10-find-which-property-a-missed-case-breaks) was added at the maintainer's request on 2026-12-23. It takes a missed cover that UNR can reach, finds the inputs, the sample and the property that breaks, replays the counterexample and opens it in Surfer. It uses kirimasim-formal-tests at `73d3581` and Surfer 0.7.0. Neither is in `tools.lock.json`, as the maintainer decided on that day: only the tutorial needs them. The step ran on macOS arm64. The maintainer looked at both waveforms in Surfer on the same day and found them right.

On the same day the maintainer gave the go for the first of three steps towards formal checks of any circuit: `dv.py formal` and `scripts/mutate.py --formal` write a table of the samples and a command file for Surfer for each counterexample that the replay confirms ([guide](docs/guide/formal-tools.md#read-a-counterexample)). `scripts/replay.py` makes both. The next step is targets of several files. The maintainer decided that it comes after M9. kirimasim-formal-tests stays a test suite for the checkers.

That step has begun. On 2026-12-23 the maintainer took the recommendation for all seven questions of its [proposal](docs/notes/formal-files-proposal.md), which has the steps F1 to F4. F1 is done:

- `scripts/joined.py` joins the sources of a target into one file. The input assumptions of the inner blocks are assertions there, so that a parent that breaks one shows. `blocks.toml` has the new keys `formal_wrapper` and `formal_assumed` ([guide](docs/guide/formal-tools.md#a-block-with-other-blocks-inside));
- a small design in `tests/formal/`, with six planted faults that `tests/formal/run.py` finds. The check `formal` runs it;
- the [tool gaps](docs/notes/tool-gaps.md) G26 to G29 of kirimasim-formal-native, filed on 2026-12-23 as its issues #16 to #19 with the maintainer's go.

The maintainer gave the go for the push of F1 and for F2 on the same day. F1 was pushed as `d50ef08`, and the workflow [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51304349672) passes there.

F2 is done. `cmd_dma_wr` is a formal target with its inner blocks inside, 14 properties of its own and 12 samples ([record](docs/notes/formal-files-proposal.md#step-f2-cmd_dma_wr)). Its text changed at `b8bf7a3`, and its logic is the same. Three of its four planted bugs break a property. The regression passes there with 323 simulations and 114 of the 117 items, the snapshot `f2-1` in the sheet `progress`. F2 was pushed as `4fe1257`. On the same day the maintainer approved the row `cmd_dma_wr` of the sheet `strategy` and the risk R-03, as committed in `ad67af4`, and accepted the new rows of the reviews of the [RTL](docs/reviews/rtl-2026-12-23.md#after-the-change-of-cmd_dma_wr) and of the [missed code](docs/reviews/code-2026-12-23.md#after-the-change-of-cmd_dma_wr). They also decided that the criterion C-10, which names the formal targets, takes the new ones in one change after F4, and gave the go for F3.

F3 is done. The whole design `cmd_dma_top` is a formal target with a model of the outside, [cmd_dma_top_env.sv](tb/formal/cmd_dma_top_env.sv) ([record](docs/notes/formal-files-proposal.md#step-f3-cmd_dma_top)). At 24 samples 32 contracts of the inner blocks and 11 properties of the ports hold, and four more planted bugs name a property. No RTL, no test and no environment has changed, so the regression `f2-1` still holds. F3 was pushed as `6e0eed8` with the documents below, and the checks pass in its [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51335946563) on both systems. On the same day the maintainer approved the row `cmd_dma_top` of the sheet `strategy`, as committed in `a134932`, and gave the go for F4.

F4, the last step, is done. `cmd_dma_rd` is a formal target with its inner blocks inside, 15 properties of its own and 9 samples ([record](docs/notes/formal-files-proposal.md#step-f4-cmd_dma_rd)). Its text changed at `c171c3d`, and its logic is the same. Both bugs planted in it break a property. In the check of `cmd_dma_top` the contracts are 36 now. All 15 formal targets pass. The regression passes there with 323 simulations and 114 of the 117 items, the snapshot `f4-1` in the sheet `progress`, and leaves the same points of the code open as before. On the same day the maintainer approved the row `cmd_dma_rd` of the sheet `strategy`, the risk R-03 and the criterion C-10, which takes `cmd_dma_rd`, `cmd_dma_wr` and `cmd_dma_top` now, as committed in `c37e2d6`. They also accepted the new rows of the reviews of the [RTL](docs/reviews/rtl-2026-12-23.md#after-the-change-of-cmd_dma_rd) and of the [missed code](docs/reviews/code-2026-12-23.md#after-the-change-of-cmd_dma_rd). F4 was pushed as `6eb509c`, and the checks pass there in the runs of [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51351484406) on both systems and of the workflow [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51351484700).

At the maintainer's request of the same day the documents got 15 more figures and new tables: the ways of `dv.py formal` and `dv.py unr`, the contract of a block, the map of the course, the [kinds of checks](docs/FAQ.md#which-kind-of-check-do-i-need), what each [formal target](docs/dut/overview.md#what-the-formal-checks-show) shows, and others. [docs/README.md](docs/README.md#figures) lists the figures. Each was rendered and looked at in both languages. All 14 formal targets passed again, in 3 minutes on macOS arm64.

A second session on WSL2 had the same request at the same time. It added only what was missing: the section [After a change](docs/manual/USER_MANUAL.md#after-a-change), three tables of the manual, two answers of the FAQ and three figures. When a step, a limit or a workflow changes, look at its table and its figure too: no check compares the text inside a figure with the scripts.

In the [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51311186153) for `bb9da14` the check `tests` failed on ubuntu-24.04. `dv.py create` left its temporary directory behind when the signal to stop came just as it made this directory. `17963ac` corrects it, with a test.

On 2026-12-22 the simulator moved to [0.7.1](docs/notes/kirimasim-0.7.1.md). The `gaps` check now runs nine former failures as positive tests. The sixth progress snapshot, `full-071`, records 53 passing items from 94 functional runs, seven evidence items and eight formal items. The regression runner now respects the job limit in the item table. Check [the remaining gaps](docs/notes/tool-gaps.md) against a release before removing workarounds.

M7 is done. The maintainer gave the go for it on 2026-12-22, and admitted the checkers of certificates (AIGER, Certifaiger and Kissat) on the same day. It holds:

- `dv.py unr` (`scripts/unr.py`), which asks kirimasim-unr about the missed points of the formal targets, `unr/cmd_dma_log/` with a testbench and the conditions of its registers, and `dv.py assess --unr`. The [guide](docs/guide/unr.md) has the steps;
- six covergroups and six covers for cases that nobody had counted, and eleven new tests. There are 51 now;
- data and queues spread over the address space. The missed toggles had shown that nearly all data was always in the same 2 MiB;
- the [prompt](docs/ai/PROMPT_HOLES.md) for closing the holes of the coverage, with its trial, chapter 11 of the course, and step 12 of the guide to building an environment;
- the [record](docs/notes/m7-coverage.md): 111 runs, 10 items that rest on assertions and covers and 8 that rest on a formal target pass, 62 items in all. It is the snapshot `m7-3` in the sheet `progress`;
- the [review of the missed points](docs/reviews/unr-2026-12-22.md). The maintainer accepted the six groups with a proposal on 2026-12-22, and three stay open;
- five new [tool gaps](docs/notes/tool-gaps.md), G18 to G22, of kirimasim-unr and kirimasim-formal. They are the issues #2 to #6 of kirimasim-unr and #8 of kirimasim-formal, filed on 2026-12-22 with the maintainer's go.

M7 was pushed as `ae02b45` on 2026-12-22, and `16c6d68` on 2026-12-23. The commits between them hold what the maintainer chose on the same day from the open questions of M7: version 1.3 of the specification, which says what the design does in two cases that could be read in two ways ([record](docs/notes/m7-coverage.md#questions-on-the-specification)), the test `t_sq_wrap_4sq`, the decisions of the review, the numbers in C-06 and C-09 of the plan workbook, and plan 0.26. On 2026-12-23 the maintainer approved version 1.3, as committed in `e96c51d`, and every row of the two workbooks that M7 and version 1.3 had changed, as committed in `16c6d68`: 18 items and three requirements, and in the plan workbook nine rows of `strategy`, C-06, C-09 and R-12. They saved both Word files of version 1.3 with Word on the same day. The extracted text is the same, so the approval holds. The checks pass at `16c6d68` in the runs of [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51095577857) and of the workflow [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51095577871).

M8 is done. The maintainer gave the go for it on 2026-12-23. It holds:

- 40 new tests, 91 in all, two checkers, nine covergroups, and builds with each legal NUM_SQ and two that have to be refused. Every item has something that judges it now, but for the three reviews of the RTL;
- `dv.py regress --tag nightly`, which runs every row of the item table with new seeds and writes one summary, a JUnit file and the Excel reports (`scripts/regression.py`), and the workflows `nightly.yml` and `kirimasim-main.yml`;
- `dv.py signoff` (`scripts/signoff.py`), which puts the results, the criteria and the open points into a [record](docs/signoff/README.md) on which a person decides;
- `dv.py figures` (`scripts/figures.py`), which compares the figures of a report with their sources, the [prompt](docs/ai/PROMPT_REPORT.md) for a status report, and its [trial](docs/notes/m8-trials.md);
- a [draft](docs/reviews/rtl-2026-12-23.md) of the reviews for PORT-02, CLK-01 and PAR-02, chapter 12 of the course, step 13 of the guide to building an environment, and the tool gap G23, which is the issue #345 of kirimasim, filed on 2026-12-23 with the maintainer's go;
- the [record](docs/notes/m8-regression.md): three nightly runs in a row at `db035c2` without a failure (C-03), then the regression with the seeds of the table, 323 simulations and 114 of the 117 items. It is the snapshot `m8-2` in the sheet `progress`. The other three items are the reviews, whose rows the maintainer accepted on the same day. `scripts/mutate.py` finds all 40 bugs;
- the [sign-off record](docs/signoff/cmd_dma.md) of the example, which is not signed off. The maintainer decided on 2026-12-23 to keep it as an example with an empty decision, and M8 needs no more than this. The [reasons](docs/signoff/README.md#the-example) are there, C-17 first;
- the [review of the missed code](docs/reviews/code-2026-12-23.md) for C-08, with a decision in every row. Its draft found a gap: no check looked at the upper bits of the statistics on their way to PRDATA. The test `t_stat_wrap` closed it.

The nightly runs before these found errors in six tests and one in the scoreboard, and none in the design. When a nightly run fails, look at the record first: it says how each of them was found.

The first part of M8 was pushed as `6f8982f` on 2026-12-23. The checks pass in its runs of [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51125158327) on both systems and of the workflow [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51125158296). In the [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51133813842) for `c7ac6c6`, which changed this file alone, GitHub had no machine with macOS, and ubuntu-24.04 passed. The first [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51235899899) of `nightly.yml`, started by hand at `33d0495` on the same day, passed: 323 simulations, 114 of the 117 items, 50 minutes. The points of the small blocks that it missed are all in the accepted review. The first [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51998828306) of `kirimasim-main.yml`, on 2026-12-27 at `0d1e4fc`, failed after its 217 jobs had passed: `cov-report` took the sources of the pinned kirimasim alone. On the same day the maintainer gave the go to correct this. The second [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/52054164597), started by hand at `fae6a85` on that day, passed with a kirimasim that was not the pinned one: 323 simulations, 107 of the 117 items, 87 minutes ([plan](docs/PLAN.md#17-confirmed-trials-of-2026-12-19), section 17). This closed M8, as the maintainer agreed on the same day.

M8 was pushed as `63202a3` on 2026-12-23. On the same day the maintainer approved the rows that M8 had changed, as committed there: 52 items, and C-06 of the plan workbook. They also decided that C-06 and C-08 ask for 100 % in the build with two queues alone. The two rows say so now. The maintainer approved their text, and accepted the last two rows of the review of the missed points, on the same day.

The draft of the review of the missed code was pushed as `6e6f736` on 2026-12-23, and the checks pass in its [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51195333582) on both systems. On the same day the maintainer accepted the 16 rows with that proposal and decided to add the test. The test changed the item STAT-04, which the maintainer approved again on that day, as committed in `db035c2`.

On 2026-12-23 every check of `tools/local_ci.py` passed on WSL2 too, with Ubuntu 24.04.4 for x86-64 and the pinned tools ([plan](docs/PLAN.md#17-confirmed-trials-of-2026-12-19), section 17). The whole regression passed there on the same day at `ca32532`: 323 simulations and 114 of the 117 items, with the same coverage as on macOS. A run beside other heavy work had failed before: `t_sq_wrap_4sq` reached its time limit of 25 minutes. Leave the PC some room, for example with `--jobs 10` on 16 cores.

M9 is written. The maintainer gave the go for it on 2026-12-23. It holds:

- a [second design](docs/notes/m9-second-design.md), `pkt_sum`, made in a working directory. It found six errors of the shared parts, which are corrected. No script and no shared agent has to change for a new design now;
- `scripts/new_agent.py`, which writes the skeleton of an agent with its tests;
- [ADAPTING.md](docs/ADAPTING.md) and step 14 of the guide to building an environment;
- a tidier README, the review of the FAQ and the glossary, and a check of every figure;
- the [reader test](docs/notes/m9-reader-test.md): four sessions that had not seen the work followed the course, the manual and ADAPTING.md. They wrote down 117 places, and the documents and the scripts are corrected. The fourth one made a design of its own, `evt_count`;
- the [changelog](CHANGELOG.md), with version 0.0.0;
- two new [tool gaps](docs/notes/tool-gaps.md), G24 of kirimasim-formal-native and G25 of kirimasim. They are the issues #14 of kirimasim-formal-native and #349 of kirimasim, filed on 2026-12-23 with the maintainer's go;
- the regression `m9-1` in the sheet `progress`: 323 simulations and 114 of the 117 items pass, as after M8. The same numbers came out at `72e81ec`, after the last change of the scripts.

M9 changed one approved row of the item table: To cover of REG-REFUSED says "a copy of a register" in place of "a queue", because the generated rows have to fit any design. The maintainer approved the row on 2026-12-23, as committed in `784e6dd`.

M9 was pushed as `5d3c40b` on 2026-12-23. All 15 checks of `tools/local_ci.py` passed at that commit on macOS arm64. The checks pass in its runs of [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51258485719) on ubuntu-24.04 and of the workflow [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51258485707). GitHub had no machine with macOS for it before the push of the pre-release.

At the maintainer's request of 2026-12-23, version 0.0.0 is published as a [pre-release](https://github.com/kurochan001/kirimasim-uvm-template/releases/tag/v0.0.0), with the tag `v0.0.0` at `7a97d85`. The checks pass in its [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51267790132) on both systems, on macOS at the second attempt: at the first one GitHub had no machine, and the job was cancelled before its first step.

On 2026-12-26 the maintainer asked for a plan with a DDR memory controller as its subject. The [proposal](docs/ddr/PLAN.md) has the steps D0 to D10 and eight [questions](docs/ddr/PLAN.md#questions-for-the-maintainer). It rests on a trial outside this repository, and it changes none of the milestones. On 2026-12-27 the maintainer took the recommended answer to each of the eight questions and gave the go for the steps D0 and D1. The project goes on in a repository of its own, `kirimasim-uvm-ddr`, which is private for now and holds version 2 of the plan. The proposal here stays as it was written, as version 1.

On 2026-12-27 the maintainer gave the go for [issue 1](https://github.com/kurochan001/kirimasim-uvm-template/issues/1). `dv.py regress --wave-rerun` runs each failed job of the simulations a second time and writes its waveforms ([manual](docs/manual/USER_MANUAL.md#get-the-waveforms-of-the-failures)). The first result stands, and the summary names the waveforms. For this the sheet `defaults` of the item table has the field `wave_arg`. No row with an approval changed. The first trials used UVM 2020.3.1. On 2026-12-31 the `smoke` trial in [section 17 of the plan](docs/PLAN.md#17-confirmed-trials-of-2026-12-19) ran again on macOS with the pinned UVM 2020.3.2. All nine failures had waveforms and the original counts stood. The workflows do not use the option.

On the same day the simulator moved to [0.7.4](docs/notes/kirimasim-0.7.4.md), with the maintainer's go. The check `gaps` takes 14 examples as running and two as refused now. The 323 simulations and the 27 items on assertions and covers passed on Linux with UVM 2020.3.1, with the coverage of before. The [last section](docs/notes/kirimasim-0.7.4.md#not-confirmed) of the record says what is open: the tables of the chapters 7 and 8 first, on a machine with the pinned UVM.

## First work

1. Read [AGENTS.md](AGENTS.md) and the whole [plan](docs/PLAN.md).
2. Close M1a. Only the small file saved by Word is open:
   - add the small files saved by Word to the tests of the extractor, and remove the row on them from section 18 of the plan;
   - after each change of a Word file, run `dv.py vplan extract docs/dut/cmd_dma_spec.docx` and `tools/local_ci.py`. Its check `content` refuses a Word file that names a person.
   A change that the maintainer asks for goes into the Word files of both languages, and into the register description when it touches a register. Do not build the files again with `tests/docx_writer.py`.
3. Keep the item table right. Excel writes the name of the person into a file that it saves, and the check `content` refuses such a file. Its bytes change too, so `dv.py vplan sources` has to run again.
   Never fill Reviewed by, Review date, Answer or Answered by for the maintainer without a clear word. A row that changes after the approval needs a new one. Write to the workbook only while Excel has it closed.
   After each change of the workbook, run `dv.py vplan check` and `dv.py vplan export`, and commit the three files together.
4. Keep the plan workbook right. A row that changes after the approval needs a new one. After each change of the plan workbook, run `dv.py vplan check` and `dv.py vplan export`, and commit it with its TOML copy. After a change of the item table or the specification, run `dv.py vplan sources` first. After a change of the RTL, see that the patches of `mutants/` still fit: `scripts/mutate.py` refuses one that does not.
5. Close M3b. The maintainer tries the README on a repository made with "Use this template", once. M9 is pushed, so this can happen now.
   A new file needs a line in `init/files.toml`. A file of the example goes into the class `example`, and no shared file may need it.
6. Watch the runs of M8. `kirimasim-main.yml` passes on GitHub since 2026-12-27, which was the last open point of M8. When it or a nightly run fails, look at that first.
   A change of a test, of the environment or of the RTL needs the whole regression again: `dv.py regress --tag functional --evidence --formal`, and then `dv.py vplan progress`. Run nothing else beside the formal checks.
7. Close M9: the points below that wait for the maintainer, then version 0.1.0. The pre-release 0.0.0 is no go for it. Do not tag or publish it without the maintainer's go.
8. The formal targets of several files are done, with the [steps](docs/notes/formal-files-proposal.md#steps) F1 to F4. More targets, such as `cmd_dma_fetch`, need a proposal first.
9. Go on with the integration only as its [plan](docs/integration/PLAN.md) says. U0 to U3 are done, and U4 to U9 each need a proposal first. A change of an option, a code or a member of the JSON goes into the command, the schema, the examples, the tests and the pages of `docs/integration/` in both languages together. A change of a meaning needs version 2 of the contract.
10. Do nothing for the [DDR project](docs/ddr/PLAN.md) here. It has a repository of its own. When that one becomes public, replace the proposal here by a pointer to it, with the maintainer's go.

## Where the tools are

- kirimasim: the release archives of 0.7.4 for Linux x86-64 (glibc 2.38 or later) and macOS arm64. See kirimasim's USER_MANUAL, "Build and version" and "Use a release in CI". `--tier=native` needs a C++20 compiler.
- UVM 2020.3.2: Accellera's official download. Its SHA-256 is recorded in kirimasim-uvm-tests's `third_party/uvm.lock`; check the archive against it and record where the value came from.
- kirimasim-regress, kirimasim-unr, kirimasim-formal and kirimasim-formal-native: clone them outside this repository at the commits of `tools.lock.json`, and follow each README. kirimasim-unr is needed at M0 (`scan` on a toy block), kirimasim-regress from M1b (`plan validate` and `plan export`), and the two checkers from the experiments of M2. The [record](docs/notes/m2-formal.md#what-kirimasim-formal-needs) lists what kirimasim-formal needs.
- For M1: Word or LibreOffice to edit the specification by hand, and an AI assistant for the trials of M1b and M1c (sections 6.5 and 5.2 of the plan), each in a new session that sees only its inputs, an empty workbook and the prompt. Later milestones try the other work of section 2.1 in the same way and record it in `docs/ai/TRIALS.md`. Nothing in the repository calls an AI service.
- kirimasim's source at the pinned tag, cloned outside this repository: `tools/merge_coverage.py` is not in the release archive.

## Open questions for the maintainer

- By the end of M9, small files saved with Word itself, for the tests of the extractor: a cross-reference and a table inside a table.
- The go for version 0.1.0.
- A comparison of the assertions of the APB and AXI4 agents with the text of Arm, by a person (section 18 of the plan). On 2026-12-23 the maintainer decided that it comes after version 0.1.0.
- Whether the assessment becomes a repository of its own (section 5.1 of the plan). It worked for another design without a change of its code.
- Which new dependencies to admit, each just before use.

## Not confirmed

Section 18 of the plan lists what is not confirmed, with how and when to check it. Update this file when an item is checked.
