# Changelog

[日本語](CHANGELOG.ja.md) · This English text is the main version; where the two differ, this text holds.

The versions of the template. A project made from it keeps the scripts that it was made with ([how to take in a later version](docs/ADAPTING.md#take-in-a-later-version-of-the-template)).

## Unreleased

- The cmd_dma diagnostics prefix the command ID with `0x`. This lets `triage` recognize a value such as `0xeabe` as a number and group the same symptom across command IDs.
- The template now uses kirimasim-regress 0.1.0. The optional columns Functional coverage and Experiment evidence let you judge coverage goals per item and compare regressions. The approved example has no new goals.
- Runners record setup errors in JUnit and return 3 for a missing tool or 4 for another setup error. In an older item table, set `error_exit_codes` in `defaults` to `3; 4` and run `dv.py vplan export`.
- Regression summaries group failures by symptom and give relative paths to logs and waveforms. The manual and exercise show [how to trace a failure](docs/manual/USER_MANUAL.md#trace-a-regression-failure).
- `dv.py cov-report` and `dv.py vplan progress` exclude default bins and bins of zero-weight coverpoints and crosses from functional coverage. The example smoke regression now counts 720 bins instead of 721.

- The [UVM library](docs/manual/USER_MANUAL.md#use-kirima-uvm) can also be Kirima UVM 2020.3.2-1, in compatible or fix mode.
- The [single-bit synchronizer model](docs/manual/USER_MANUAL.md#vary-synchronizer-depth) uses two stages by default. With `--sync-random` each instance draws one to three stages from the seed and its ID. The run records the choices for replay.

- The optional [Makefile](docs/manual/USER_MANUAL.md#gnu-make-shortcuts) calls `scripts/dv.py` in both the template and new projects. Existing Python commands are unchanged.
- `dv.py formal` takes a block with other blocks inside. The assumptions of the inner blocks on their inputs become assertions there, so that a wrong connection shows ([guide](docs/guide/formal-tools.md#a-block-with-other-blocks-inside)). [blocks.toml](docs/strategy/blocks.toml) has two new keys, `formal_wrapper` and `formal_assumed`.
- `cmd_dma_wr` and `cmd_dma_rd` of the example have properties and are formal targets. Their logic is the same.
- The whole design of the example, `cmd_dma_top`, is a formal target with a model of the outside in `tb/formal/`.
- `dv.py vplan check` knows the labels of the formal targets, also those of inner blocks and wrappers.
- 15 more figures, in English and Japanese, and new tables: which kind of check answers what, what each formal target of the example shows, and the two ways to begin a formal check.
- The manual says [what to run after a change](docs/manual/USER_MANUAL.md#after-a-change), which tools each kind of work needs, how long the commands take on WSL 2, and when each workflow starts. Three more figures.
- `dv.py create` leaves no temporary directory when it is stopped just as it makes this directory.
- `dv.py regress` says at its start when openpyxl is missing, with exit code 3. It named the TOML copy of the item table as the fault before.
- `dv.py regress --wave-rerun` runs each failed job of the simulations a second time and writes its [waveforms](docs/manual/USER_MANUAL.md#get-the-waveforms-of-the-failures). The first result stands, and every number is the same as without the option. An item table from an earlier version needs one more row for it in its sheet `defaults`: `wave_arg` with the value `--waves`.
- The pinned simulator is kirimasim 0.7.4 ([check](docs/notes/kirimasim-0.7.4.md)). Six constructs that 0.7.1 refused can be used in new code, among them a variable index and a function call in an assertion ([tool gaps](docs/notes/tool-gaps.md)).
- `dv.py` starts with Python 3.11 again, the oldest version that it accepts. Two scripts needed 3.12, also in 0.0.0, so each command stopped with a `SyntaxError`.
- `dv.py cov-report` and `dv.py regress` take the sources of kirimasim at the commit of the simulator in use too. They took the pinned commit alone, so the workflow `kirimasim-main.yml`, which builds the latest kirimasim, could not pass.

## 0.0.0 (pre-release, 2026-12-23)

A pre-release, to try the template before version 0.1.0: a verification environment in UVM that runs on open-source tools alone, with a small DMA engine as its example.

Tested with kirimasim 0.7.1 and UVM 2020.3.2, on Ubuntu 24.04 and on macOS with Apple silicon. [tools.lock.json](tools.lock.json) has the version of each tool.

What it holds:

- `dv.py init` and `dv.py create`, which make a project for a design of your own. [ADAPTING.md](docs/ADAPTING.md) says what to replace and what to keep.
- The way from a specification in Word to two Excel workbooks, the item table and the plan, with the checks that hold them together.
- Agents for APB, AXI4 memory and an interrupt, and `scripts/new_agent.py` for the skeleton of another one.
- `scripts/gen_regs.py`, which writes the register block, the register model, a C header and the register table from one description.
- Regressions from the item table, coverage of all runs, limits of the performance, and a nightly run with new seeds.
- Formal checks of small blocks with two checkers, the replay of each counterexample, and the analysis of missed coverage with kirimasim-unr.
- A record for the sign-off, on which a person decides.
- Prompts for drafts by an AI assistant, with the record of their trials.
- A course for beginners, a user manual, a reference, guides, a FAQ and a glossary, in English and in Japanese.

What to know before you use it:

- Anything may still change before 0.1.0.
- "Use this template" on GitHub copies the newest state of `main`, not this version. Nobody has followed the [steps of the README](README.md#start-your-own-project) on such a copy yet.
- It fits designs with one clock and a synchronous reset, active low. A formal target has one source file.
- The [tool gaps](docs/notes/tool-gaps.md) list what the tools do not take, each with a way around it.
- It has been used for two small designs beside the example. The documents were tested with sessions of an AI assistant ([record](docs/notes/m9-reader-test.md)). A test by a person is still open. The assertions of the APB and AXI4 agents have not been compared with the text of the specifications of Arm.
- There is no command yet that takes a later version of the template into a project.
