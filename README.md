# kirimasim-uvm-template

We use AI to assist development. People decide specifications and acceptance. [AI policy](AI_POLICY.md)

[日本語](README.ja.md)

[Run from a clone](docs/learn/00-run-template.md) · [Documents](docs/README.md) · [Development plan](docs/PLAN.md) · [Handoff](HANDOFF.md) · [User manual](docs/manual/USER_MANUAL.md) · [Course](docs/learn/README.md) · [FAQ](docs/FAQ.md) · [Glossary](docs/GLOSSARY.md)

[![Version: 0.0.0 pre-release](https://img.shields.io/badge/version-0.0.0%20pre--release-875400)](CHANGELOG.md)
[![kirimasim 0.7.4](https://img.shields.io/badge/kirimasim-0.7.4-1f497d)](docs/notes/kirimasim-0.7.4.md)
[![License: Apache-2.0 WITH LLVM-exception](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue)](LICENSE)

### Use of commercial simulators and other commercial EDA tools

Commercial software licenses may restrict reverse engineering, use of a product to develop competing products, and publication of comparisons and evaluation results.

To avoid license violations, keep development independent and make verification reproducible, this project prohibits the following activities regardless of the license terms of any individual product.

- Running commercial simulators or other commercial electronic design automation (EDA) tools for the purpose of development, investigation, comparison, or verification within this project
- Comparing behavior, performance or results with those of these products
- Reverse engineering these products or investigating how they work internally
- Asking a third party to perform any of the above activities
- Using or posting output or diagnostics from these products

This prohibition also covers third-party results, anonymized excerpts and summaries. Sharing this material through file attachments or external links is also prohibited.

Base implementation and verification on published standards and specifications, minimal examples you create to reproduce the behavior, analytical solutions, independent reference models and [open-source tools approved by the project](docs/OPEN_SOURCE_TOOLS.md).

## Project overview

A verification environment in UVM that runs on open-source tools alone. Run it on the example, a small DMA engine with command queues, or [make a project](#start-your-own-project) for a design of your own.

![The work from a specification to the sign-off](docs/diagrams/workflow.svg)

It covers the whole way in the figure, step by step in the [guide to building an environment](docs/guide/building.md):

- A specification in Word, and two Excel workbooks: the items to verify, each with a quote of the specification, and the plan with its methods, risks and schedule. Scripts check them against each other.
- A UVM environment with agents for APB, AXI4 and an interrupt, a register model, a scoreboard with a reference model in C++, coverage, and a performance monitor.
- Formal checks of the small blocks with two checkers, and of the whole design for the first cycles after a reset. Each counterexample is replayed in the simulator.
- For the points of the small blocks that no test reached: inputs that reach them, or a proof that none can, where kirimasim-unr finds one.
- Regressions with new seeds every night, and one record on which a person decides about the sign-off.
- Planted bugs that show whether the tests find anything.
- Prompts with which an AI assistant drafts much of this. Scripts check each draft, and people approve it.

[cmd_dma at a glance](docs/dut/overview.md) introduces the example.

## Where to begin

| You want to | Begin with |
| --- | --- |
| See what a UVM environment looks like | The [description of the environment](docs/guide/environment.md) |
| Connect agents to another design | [APB](docs/apb-vip/usage.md) · [AHB-Lite](docs/ahb-vip/usage.md) · [AXI4](docs/axi4-vip/usage.md) |
| Run the example as supplied | [From git clone to the first UVM test, a waveform and a smoke regression](docs/learn/00-run-template.md) · [Formal checks and counterexample replay](docs/learn/00-run-template.md#7-formal-verification) |
| Try constrained random verification | [Randomize COPY lengths near a 4 KiB boundary, check coverage and reproduce a run](docs/learn/00-run-template.md#9-constrained-random-verification) |
| Investigate a missed cover | [Use a kirimasim-unr witness to add a UVM case and confirm coverage](docs/learn/00-run-template.md#8-use-unr-to-cover-a-missed-condition) · [Find the inputs, the sample and the property that breaks, and see the waveform in Surfer](docs/learn/00-run-template.md#10-find-which-property-a-missed-case-breaks) |
| Understand what `scripts/dv.py` does with a command | The [guide to dv.py](docs/guide/dv-py.md) |
| Learn verification from the beginning | The [course for beginners](docs/learn/README.md) |
| Start your own design | [Start your own project](#start-your-own-project), then [Use the template for your own design](docs/ADAPTING.md) |
| Choose between the kinds of checks | [Which kind of check do I need?](docs/FAQ.md#which-kind-of-check-do-i-need) |
| Find an answer or a word | The [FAQ](docs/FAQ.md) and the [glossary](docs/GLOSSARY.md) |

The [documentation guide](docs/README.md) lists everything, by reader and by task.

## Run the first test

This needs Linux x86-64 or macOS on Apple silicon, Python 3.12 or later, a C++ compiler and a release of kirimasim. The [tutorial](docs/learn/00-run-template.md) has the installation, and each line that you should see.

```sh
export KIRIMASIM=/path/to/kirimasim-0.7.4-macos-arm64/bin/kirimasim   # or kirimasim-0.7.4-linux-x86_64
python3 scripts/dv.py fetch-uvm
python3 scripts/dv.py doctor
python3 scripts/dv.py sim --test t_smoke --seed 1 --out work/first
```

The last line of the output is `pass  t_smoke  seed 1  work/first`. `doctor` may report openpyxl and et-xmlfile as `MISSING`. This test runs without them.

With GNU Make, you can run the same test from the repository root with `make run TEST=t_smoke SEED=1 OUT=work/first`. Both commands use `scripts/dv.py`. See [GNU Make shortcuts](docs/manual/USER_MANUAL.md#gnu-make-shortcuts) or run `make help`.

To try [Kirima UVM](https://github.com/kurochan001/kirima-uvm), run `make fetch-uvm UVM=kirima` and then `make run TEST=t_smoke UVM=kirima`. Accellera UVM stays the default. See [how to select compatible or fix mode](docs/manual/USER_MANUAL.md#use-kirima-uvm).

[Try the synchronizer example](docs/manual/USER_MANUAL.md#vary-synchronizer-depth) with `make run FILE=tests/sims/sync.toml TEST=t_sync SYNC_RANDOM=1 SEED=42`. Each of twelve synchronizers draws its own depth of one to three stages.

## Start your own project

A copy still holds the example design, its tests and the rules of this repository. `dv.py init` takes them out:

1. On GitHub, choose "Use this template", and clone the new repository.
2. Look at what would change. This needs Git and Python 3.12 or later, and no other tool. Without `--apply`, nothing is written:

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

[Use the template for your own design](docs/ADAPTING.md) goes on from there: what to replace, what to keep, and where the template does not fit.

## Status

There are 91 [UVM tests](docs/guide/environment.md). The last three nightly runs with new seeds and the regression with fixed seeds passed all of their 323 simulations and 114 of the 117 items, 27 of them judged from assertions and covers and eight from formal checks ([record](docs/notes/m8-regression.md)). These runs used kirimasim 0.7.1. With 0.7.4 the 323 simulations and the 27 items pass too ([check](docs/notes/kirimasim-0.7.4.md)). The other three items are reviews of the RTL by a person, which the maintainer [accepted](docs/reviews/rtl-2026-12-23.md) on 2026-12-23. See [tool gaps](docs/notes/tool-gaps.md) for the workarounds that still apply.

The milestones M0 to M8 of the [plan](docs/PLAN.md#15-milestones) are done, but for one trial on GitHub: a project made with "Use this template". M9 has [tried the template on a second design](docs/notes/m9-second-design.md). Version 0.0.0 is a [pre-release](CHANGELOG.md), and 0.1.0 comes at the end of M9. The example is [not signed off](docs/signoff/README.md#the-example), on purpose: its record shows how the open points look.

The commands that you will use most:

| Command | What it does |
| --- | --- |
| `scripts/dv.py doctor` | Compares your tools with the pinned versions |
| `scripts/dv.py vplan check` | Checks both workbooks against the specification and each other |
| `scripts/dv.py sim` | Runs one test |
| `scripts/dv.py regress` | Runs a regression from the item table, with its coverage |
| `scripts/dv.py formal`, `scripts/dv.py unr` | Check the small blocks, and ask about the points that no test reached |
| `scripts/dv.py signoff` | Writes the record for the sign-off |
| `scripts/gen_regs.py` | Writes the register block, the register model and the register table |
| `scripts/new_agent.py` | Writes the skeleton of an agent for a new bus |
| `scripts/mutate.py` | Shows whether the checks find the planted bugs |
| `tools/local_ci.py` | Runs every check of the repository |

The [user manual](docs/manual/USER_MANUAL.md#the-commands-at-a-glance) has all of them, and the [guide to dv.py](docs/guide/dv-py.md) what they do inside.

## What is where

| Directory | Content | In your own project |
| --- | --- | --- |
| `docs/` | Guides, manuals, prompts, templates, records | Stays, without the parts about the example |
| `rtl/` | The example design, and a FIFO | Yours. The FIFO stays |
| `tb/agents/`, `tb/common/` | Agents for APB, AHB-Lite, AXI4 and interrupts, clock, reset and helpers | Stays |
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
| [kirimasim 0.7.4](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4) | SystemVerilog simulator: UVM, DPI-C, assertions, coverage |
| [kirimasim-regress](https://github.com/kurochan001/kirimasim-regress) | Regressions from a verification plan, with Excel reports |
| [kirimasim-formal](https://github.com/kurochan001/kirimasim-formal) and [kirimasim-formal-native](https://github.com/kurochan001/kirimasim-formal-native) | Bounded model checking of assertions and covers |
| [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr) | Witnesses for missed covers, and checked proofs of unreachability |
| [kirimasim-vscode](https://github.com/kurochan001/kirimasim-vscode) | Viewing saved results in VS Code |

Accellera UVM 2020.3.2 is fetched by the user from the official distribution and is not part of this repository.

## License

Apache License 2.0 with LLVM Exceptions (`Apache-2.0 WITH LLVM-exception`). See [LICENSE](LICENSE).
