# kirimasim-uvm-template

[日本語](README.ja.md) · [Run from a clone](docs/learn/00-run-template.md) · [Documents](docs/README.md) · [Development plan](docs/PLAN.md) · [Handoff](HANDOFF.md) · [User manual](docs/manual/USER_MANUAL.md) · [Course](docs/learn/README.md) · [FAQ](docs/FAQ.md) · [Glossary](docs/GLOSSARY.md)

[![Status: M8 regression](https://img.shields.io/badge/status-M8%20regression-875400)](docs/PLAN.md#15-milestones)
[![kirimasim 0.7.1](https://img.shields.io/badge/kirimasim-0.7.1-1f497d)](docs/notes/kirimasim-0.7.1.md)
[![License: Apache-2.0 WITH LLVM-exception](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue)](LICENSE)

kirimasim-uvm-template is a UVM verification environment that you can run on the example DMA engine or adapt to a new design. The example includes functional tests, performance limits and [formal checks](docs/guide/formal-tools.md) with counterexample replay. For a new design, [start a project](#start-your-own-project) with `dv.py init` or `dv.py create`.

The [development plan](docs/PLAN.md) covers the following work. What is left is the trial on another design and the first release, in M9.

- a verification plan in Excel, with the strategy that decides where to use simulation, formal property checks and equivalence checks, the completion criteria, the risks and the schedule, drafted with an AI assistant and checked,
- templates of a specification in Word, and of a verification plan with its schedule and a verification item table in Excel, each with the example filled in,
- a verification item table in Excel drafted from a Word specification, by hand or with an AI assistant, then checked against the specification's text and reviewed; it links requirements to tests, coverage goals, assertions and formal checks,
- a UVM environment with agents, a register model, a scoreboard with a C++ reference model, functional and code coverage, and a performance monitor,
- formal checks of small blocks, counterexample replay, and the analysis of missed coverage,
- regressions with Excel reports and a sign-off record,
- AI assistants that draft much of the work (plans, tests, assertions, mutants, triage, reports), each draft checked by scripts and tools and approved by people, with the prompts and the record of trials,
- documents: a description of the environment, a user manual, a guide to building an environment, a course for beginners, a FAQ and a glossary.

![The work from a specification to the sign-off](docs/diagrams/workflow.svg)

The steps in the figure are those of the [guide to building an environment](docs/guide/building.md).

The example design is a small DMA engine with command queues, a kind of block found in many SoCs. [cmd_dma at a glance](docs/dut/overview.md) introduces it.

## Where to begin

| You want to | Begin with |
| --- | --- |
| See what a UVM environment looks like | The [description of the environment](docs/guide/environment.md) |
| Run the example as supplied | [From git clone to the first UVM test, a waveform and a smoke regression](docs/learn/00-run-template.md) · [Formal checks and counterexample replay](docs/learn/00-run-template.md#7-formal-verification) |
| Try constrained random verification | [Randomize COPY lengths near a 4 KiB boundary, check coverage and reproduce a run](docs/learn/00-run-template.md#9-constrained-random-verification) |
| Investigate a missed cover | [Use a kirimasim-unr witness to add a UVM case and confirm coverage](docs/learn/00-run-template.md#8-use-unr-to-cover-a-missed-condition) · [Find the inputs, the sample and the property that breaks, and see the waveform in Surfer](docs/learn/00-run-template.md#10-find-which-property-a-missed-case-breaks) |
| Understand what `scripts/dv.py` does with a command | The [guide to dv.py](docs/guide/dv-py.md) |
| Learn verification from the beginning | The [course for beginners](docs/learn/README.md) |
| Start your own design | [Start your own project](#start-your-own-project), then the [guide to building an environment](docs/guide/building.md) |
| Find an answer or a word | The [FAQ](docs/FAQ.md) and the [glossary](docs/GLOSSARY.md) |

The [documentation guide](docs/README.md) lists everything, by reader and by task.

## Start your own project

A copy still holds the example design, its tests and the rules of this repository. `dv.py init` takes them out:

1. On GitHub, choose "Use this template", and clone the new repository.
2. Look at what would change. This needs Python 3.11 or later and nothing else. Without `--apply`, nothing is written:

   ```sh
   python3 scripts/dv.py init --name my_block
   python3 scripts/dv.py init --name my_block --copyright "Copyright 2026 Example Corp." --apply
   ```

3. Look at the changes with `git status` and `git diff`, and commit them.

With a clone of the template itself, `dv.py create` makes the same project in a new directory, and leaves the clone as it is:

```sh
python3 scripts/dv.py create --name my_block --output ../my_block
python3 scripts/dv.py create --name my_block --output ../my_block --git-init --apply
```

Programs can call it too, and get an answer in JSON. The source of kirimasim-vscode has a button on top of it ([plan of the integration](docs/integration/PLAN.md)).

The [guide to building an environment](docs/guide/building.md) goes on from there, and the [user manual](docs/manual/USER_MANUAL.md#make-a-project-from-a-copy) has the details.

## Status

There are 91 [UVM tests](docs/guide/environment.md) on kirimasim 0.7.1. The last three nightly runs with new seeds and the regression with fixed seeds passed all of their 323 simulations and 114 of the 117 items, 27 of them judged from assertions and covers and eight from formal checks ([record](docs/notes/m8-regression.md)). The other three items are reviews of the RTL by a person, which the maintainer [accepted](docs/reviews/rtl-2026-12-23.md) on 2026-12-23. See [tool gaps](docs/notes/tool-gaps.md) for the workarounds that still apply.

| Milestone | Content | State |
| --- | --- | --- |
| M0 | Rules, pinned tools, the verdict, CI | Done |
| M1a, M1b, M1c | The specification, the item table, the plan with its schedule | Approved |
| M2 | The RTL, the reference model, the planted bugs | Done |
| M3, M3b | The agents, and a project from a copy | M3 is done. M3b is written, and its steps on GitHub have not been tried yet |
| M4 | The environment, the tests, the first regression | Done |
| M5 | The performance monitor | Done |
| M6 | Formal checks and equivalence | Done |
| M7 | Missed coverage and UNR | Done |
| M8 | The whole regression, reports, the sign-off | Done, but for the first run of the nightly workflow on GitHub. The example is not signed off |
| M9 | A trial on another design, the first release | Not started |

What runs now, after the set-up of the [user manual](docs/manual/USER_MANUAL.md):

- `scripts/dv.py init` converts a copy into a project, and `scripts/dv.py create` makes a project in a new directory,
- `scripts/dv.py doctor` compares your tools with the pinned versions, and `scripts/dv.py fetch-uvm` fetches UVM and checks it,
- `scripts/dv.py vplan extract` extracts the text of a [specification in Word](docs/dut/cmd_dma_spec.docx), and `scripts/gen_regs.py` generates the register block, the register model and the [register table](docs/dut/registers.md) from one description,
- `scripts/dv.py vplan` also starts and checks the [verification item table](docs/guide/vplan.md), an Excel workbook whose rows quote the specification, and lists what a new version of the specification touches,
- the same command keeps the [verification plan](docs/manual/USER_MANUAL.md#keep-the-verification-plan), a second workbook with the strategy, the schedule and the progress. The [example](vplan/cmd_dma_plan.xlsx) is approved,
- `tests/sims/run.py` simulates the [example design](rtl/cmd_dma_top.sv) against a [reference model](tb/refmodel/cmd_dma_model.h) in C++, and `scripts/mutate.py` shows that planted bugs are found,
- `scripts/dv.py sim` runs one [test](docs/manual/USER_MANUAL.md#run-a-test) of the UVM environment, and `scripts/dv.py regress` runs a [regression](docs/manual/USER_MANUAL.md#run-a-regression) from the item table, with the coverage of its runs,
- `tests/sims/run.py` also runs the self-tests of the [agents](docs/guide/environment.md#how-the-agents-are-tested), and breaks each rule of both buses,
- a [course for beginners](docs/learn/README.md) in chapters 0 to 12, including performance, formal verification, missed coverage and the nightly regression,
- `scripts/dv.py assess` gathers facts about each block for the choice of methods,
- `scripts/dv.py unr` asks kirimasim-unr whether a [missed point](docs/guide/unr.md) of a small block can be reached at all, and leaves the decision to people,
- `scripts/dv.py regress --tag nightly` runs every row of the item table with new seeds, and `scripts/dv.py signoff` puts the results and the open points into a [record](docs/signoff/README.md) on which a person decides,
- `scripts/dv.py figures` compares the figures of a [report](docs/ai/PROMPT_REPORT.md) with the files that they come from,
- `scripts/verdict.py` decides whether a UVM run passed,
- the [trials of M0](docs/notes/m0-probes.md) run a minimal UVM environment on kirimasim, and show that three faulty designs fail,
- `tools/local_ci.py` runs every check.

What the tools cannot do yet is in the [tool gaps](docs/notes/tool-gaps.md).

## What is where

| Directory | Content | In your own project |
| --- | --- | --- |
| `docs/` | Guides, manuals, prompts, templates, records | Stays, without the parts about the example |
| `rtl/` | The example design, and a FIFO | Yours. The FIFO stays |
| `tb/agents/`, `tb/common/` | The agents for APB, AXI4 and the interrupt, clock, reset and helpers | Stays |
| `tb/` otherwise | The environment, the model, the checkers and the tests of the example | Yours |
| `vplan/` | The item table, the plan and the text of the specification | Yours |
| `mutants/` | The planted bugs | Yours. The one for the FIFO stays |
| `scripts/`, `tools/`, `regress/` | The commands, the checks and the runners | Stays |
| `tests/` | Tests of the scripts and of the parts | Stays, without those of the example |
| `init/` | What `dv.py init` and `dv.py create` need | Removed |
| `schemas/` | The JSON Schema of `dv.py create`, with examples | Removed |

## Tools

| Tool | Role |
| --- | --- |
| [kirimasim 0.7.1](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.1) | SystemVerilog simulator: UVM, DPI-C, assertions, coverage |
| [kirimasim-regress](https://github.com/kurochan001/kirimasim-regress) | Regressions from a verification plan, with Excel reports |
| [kirimasim-formal](https://github.com/kurochan001/kirimasim-formal) and [kirimasim-formal-native](https://github.com/kurochan001/kirimasim-formal-native) | Bounded model checking of assertions and covers |
| [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr) | Witnesses for missed covers, and checked proofs of unreachability |
| [kirimasim-vscode](https://github.com/kurochan001/kirimasim-vscode) | Viewing saved results in VS Code |

Accellera UVM 2020.3.2 is fetched by the user from the official distribution and is not part of this repository.

## License

Apache License 2.0 with LLVM Exceptions (`Apache-2.0 WITH LLVM-exception`). See [LICENSE](LICENSE).
