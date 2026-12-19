# kirimasim-uvm-template

[日本語](README.ja.md) · [Development plan](docs/PLAN.md) · [Handoff](HANDOFF.md)

[![Status: planning](https://img.shields.io/badge/status-planning-875400)](docs/PLAN.md)
[![License: Apache-2.0 WITH LLVM-exception](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue)](LICENSE)

kirimasim-uvm-template will be a template of a UVM verification environment that runs on the open-source tools of the [kirimasim](https://github.com/kurochan001/kirimasim) series. Copy it with "Use this template" when the verification of a new design starts.

It covers the work of block verification on an SoC from start to finish:

- a verification plan in Excel, with the strategy that decides where to use simulation, formal property checks and equivalence checks, the completion criteria, the risks and the schedule, drafted with an AI assistant and checked,
- templates of a specification in Word, and of a verification plan with its schedule and a verification item table in Excel, each with the example filled in,
- a verification item table in Excel drafted from a Word specification, by hand or with an AI assistant, then checked against the specification's text and reviewed; it links requirements to tests, coverage goals, assertions and formal checks,
- a UVM environment with agents, a register model, a scoreboard with a C++ reference model, functional and code coverage, and a performance monitor,
- formal checks of small blocks, counterexample replay, and the analysis of missed coverage,
- regressions with Excel reports and a sign-off record,
- AI assistants that draft much of the work (plans, tests, assertions, mutants, triage, reports), each draft checked by scripts and tools and approved by people, with the prompts and the record of trials,
- documents: a description of the environment, a user manual, a guide to building an environment, a course for beginners, a FAQ and a glossary.

The example design is a small DMA engine with command queues, a kind of block found in many SoCs.

## Status

Planning. The repository holds the [development plan](docs/PLAN.md) and the records of the [first trials](docs/notes/probes-2026-12-19/README.md). Nothing runs yet. The plan awaits the maintainer's approval; Claude Code and Codex implement it milestone by milestone.

## Tools

| Tool | Role |
| --- | --- |
| [kirimasim](https://github.com/kurochan001/kirimasim) | SystemVerilog simulator: UVM, DPI-C, assertions, coverage |
| [kirimasim-regress](https://github.com/kurochan001/kirimasim-regress) | Regressions from a verification plan, with Excel reports |
| [kirimasim-formal](https://github.com/kurochan001/kirimasim-formal) and [kirimasim-formal-native](https://github.com/kurochan001/kirimasim-formal-native) | Bounded model checking of assertions and covers |
| [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr) | Witnesses for missed covers, and checked proofs of unreachability |
| [kirimasim-vscode](https://github.com/kurochan001/kirimasim-vscode) | Viewing saved results in VS Code |

Accellera UVM 2020.3.2 is fetched by the user from the official distribution and is not part of this repository.

## License

Apache License 2.0 with LLVM Exceptions (`Apache-2.0 WITH LLVM-exception`). See [LICENSE](LICENSE).
