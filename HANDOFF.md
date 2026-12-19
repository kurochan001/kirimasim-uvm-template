# kirimasim-uvm-template development handoff

[日本語](HANDOFF.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19 · For Claude Code and Codex

## Where the work stands

The maintainer approved plan 0.9 on 2026-12-19 and chose the recommendation of every row of section 16 of the [plan](docs/PLAN.md#16-approvals-this-plan-needs). Plan 0.10 records this.

M0 is done. It holds the rules ([CONTRIBUTING.md](CONTRIBUTING.md)), [tools.lock.json](tools.lock.json), `scripts/dv.py` (`doctor`, `fetch-uvm`), `scripts/verdict.py`, `scripts/toolchain.py`, `tools/check_docs.py`, `tools/local_ci.py`, the workflow of CI, the unit tests, the first documents ([map](docs/README.md)) and the [trials of M0](docs/notes/m0-probes.md). The checks and the trials pass with UVM 2020.3.2 on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50440874326) on ubuntu-24.04. On macOS the trial of open arrays needs kirimasim built from source (G2).

M1a is written and waits for the maintainer, who opens the Word files in Word, saves them and approves the specification. It holds:

- the specification of cmd_dma in Word ([English](docs/dut/cmd_dma_spec.docx), [Japanese](docs/dut/cmd_dma_spec.ja.docx)) with the decisions of section 4.5 of the plan, and the [template](docs/templates/spec_template.docx) from which it is written. `tests/docx_writer.py` built these first versions;
- the [register description](rtl/regs/cmd_dma_regs.toml) and `scripts/gen_regs.py`, which writes the RTL register block, the register model, a C header and the register table;
- `dv.py vplan extract` (`scripts/vplan.py`), and the text of the specification in `vplan/`;
- `tests/sims/run.py`, which simulates the generated register block and model;
- the design of the assessment: the [block list](docs/strategy/blocks.toml) and the [rules with the format of assess.json](docs/strategy/assessment-rules.md);
- the first three steps of the [guide to building an environment](docs/guide/building.md).

The Word files pass a check against the schemas of Office Open XML. They were not opened in Word or LibreOffice yet.

Two [tool gaps](docs/notes/tool-gaps.md) were found: kirimasim 0.6.2 refuses dynamic arrays and queues in DPI-C (G1), and its macOS archive does not export the functions of `svdpi.h` (G2).

## First work

1. Read [AGENTS.md](AGENTS.md) and the whole [plan](docs/PLAN.md).
2. Close M1a, when the maintainer has saved the four Word files and approved the specification:
   - run `dv.py vplan extract docs/dut/cmd_dma_spec.docx`, look at the difference of `vplan/spec.txt`, which should name the new SHA-256 alone, and correct the extractor if Word's own file reads differently;
   - add the small files saved by Word to the tests of the extractor, and remove the row on them from section 18 of the plan;
   - run `tools/local_ci.py`. Its check `content` refuses a Word file that names a person.
   A change that the maintainer asks for goes into the Word files of both languages, and into the register description when it touches a register. Do not build the files again with `tests/docx_writer.py`.
3. When the maintainer says to go on, do M1b (section 15 of the plan). Its first step is a short proposal of the layout of the workbook, which is a stop point.

## Where the tools are

- kirimasim: the release archives of 0.6.2 for Linux x86-64 (glibc 2.38 or later) and macOS arm64. See kirimasim's USER_MANUAL, "Build and version" and "Use a release in CI". `--tier=native` needs a C++20 compiler.
- UVM 2020.3.2: Accellera's official download. Its SHA-256 is recorded in kirimasim-uvm-tests's `third_party/uvm.lock`; check the archive against it and record where the value came from.
- kirimasim-regress, kirimasim-unr, kirimasim-formal and kirimasim-formal-native: clone them outside this repository at the commits of `tools.lock.json`, and follow each README. kirimasim-unr is needed at M0 (`scan` on a toy block), the two checkers from the experiments of M2, and kirimasim-regress from M4.
- For M1: Word or LibreOffice to edit the specification by hand, and an AI assistant for the trials of M1b and M1c (sections 6.5 and 5.2 of the plan), each in a new session that sees only its inputs, an empty workbook and the prompt. Later milestones try the other work of section 2.1 in the same way and record it in `docs/ai/TRIALS.md`. Nothing in the repository calls an AI service.
- kirimasim's source at the pinned tag, cloned outside this repository: `tools/merge_coverage.py` is not in the release archive.

## Open questions for the maintainer

- Whether to move the pin of kirimasim from 0.6.2 to 0.7.0, released on 2026-12-19. Its notes name no fix of G1 or G2.
- The form of the formal source, if the experiment of M2 does not confirm the recommendation, and the formal scope of E1.
- The approval of the specification of cmd_dma, with the decisions that the [guide](docs/guide/building.md#what-was-decided-here) lists and the limits of its chapter 7, which no RTL has met yet.
- Small files saved with Word itself, for the tests of the extractor: headings with automatic numbers, a cross-reference, a table inside a table.
- Which new dependencies to admit, each just before use.

## Not confirmed

Section 18 of the plan lists what is not confirmed, with how and when to check it. Update this file when an item is checked.
