# kirimasim-uvm-template development handoff

[日本語](HANDOFF.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19 · For Claude Code and Codex

## Where the work stands

The maintainer approved plan 0.9 on 2026-12-19 and chose the recommendation of every row of section 16 of the [plan](docs/PLAN.md#16-approvals-this-plan-needs). Plan 0.10 records this, and plan 0.11 the layout of the item table.

M0 is done. It holds the rules ([CONTRIBUTING.md](CONTRIBUTING.md)), [tools.lock.json](tools.lock.json), `scripts/dv.py` (`doctor`, `fetch-uvm`), `scripts/verdict.py`, `scripts/toolchain.py`, `tools/check_docs.py`, `tools/local_ci.py`, the workflow of CI, the unit tests, the first documents ([map](docs/README.md)) and the [trials of M0](docs/notes/m0-probes.md). The checks and the trials pass with UVM 2020.3.2 on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50440874326) on ubuntu-24.04. On macOS the trial of open arrays needs kirimasim built from source (G2).

M1a is written. On 2026-12-19 the maintainer opened the four Word files in Word, saved them, and approved the specification of cmd_dma, version 1.0, as committed in `26113b8`. The limits of its chapter 7 were estimates, and the RTL of M2 meets them in simulation. The checks pass with the files of M1a on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50445431901) on ubuntu-24.04. M1a holds:

- the specification of cmd_dma in Word ([English](docs/dut/cmd_dma_spec.docx), [Japanese](docs/dut/cmd_dma_spec.ja.docx)) with the decisions of section 4.5 of the plan, and the [template](docs/templates/spec_template.docx) from which it is written. `tests/docx_writer.py` built these first versions;
- the [register description](rtl/regs/cmd_dma_regs.toml) and `scripts/gen_regs.py`, which writes the RTL register block, the register model, a C header and the register table;
- `dv.py vplan extract` (`scripts/vplan.py`), and the text of the specification in `vplan/`;
- `tests/sims/run.py`, which simulates the generated register block and model;
- the design of the assessment: the [block list](docs/strategy/blocks.toml) and the [rules with the format of assess.json](docs/strategy/assessment-rules.md);
- the first three steps of the [guide to building an environment](docs/guide/building.md).

The text that `dv.py vplan extract` reads from the files saved by Word is the same as before. The Word files are the masters now.

Two [tool gaps](docs/notes/tool-gaps.md) were found: kirimasim refuses dynamic arrays and queues in DPI-C (G1, open in 0.7.0), and the macOS archive of 0.6.2 did not export the functions of `svdpi.h` (G2, fixed in the archive of 0.7.0). The pin moved from 0.6.2 to 0.7.0 on 2026-12-19, at the maintainer's request.

M1b is in review. The commands `template`, `registers`, `check`, `diff` and `export` of `dv.py vplan` are written (`scripts/items.py`, `scripts/items_check.py`), with the empty workbooks in `docs/templates/`, the [guide](docs/guide/vplan.md), the [reference](docs/manual/REFERENCE.md) and the [prompts](docs/ai/PROMPT_ITEMS.md). Two sessions of Claude tried the prompt ([record](docs/notes/m1b-trial-items.md)). The English draft, with small corrections, is `vplan/cmd_dma_items.xlsx`: 171 requirements, 117 items, 30 of them with the priority 1, no row reviewed. Its 23 questions have answers, which the maintainer approved on 2026-12-19 ([note](docs/notes/m1b-questions.md)). They made version 1.1 of both Word files, which the maintainer has not yet opened, saved and approved. The workbooks need openpyxl, so run the checks with a Python that has the packages of `requirements.txt`.

M1c waits for the maintainer: the [proposal](docs/notes/m1c-layout-proposal.md) for the layout of the plan workbook is a stop point. Nothing else of M1c is written.

M2 is written as far as it needs no new dependency. It holds:

- the RTL in `rtl/`, with the properties of the small blocks in their modules, and `scripts/gen_crc.py` for the two CRC modules;
- the reference model in `tb/refmodel/`, written by a session that had not seen the RTL;
- `tests/sims/run.py` with random inputs for the small blocks and a directed test of the whole design, `mutants/` with 35 bugs, and `scripts/mutate.py`;
- `dv.py assess` with the ports, the parameters and the instances of each block;
- the [record of two trials](docs/notes/m2-trials.md), the [guide to AI assistants](docs/guide/ai.md), and steps 6 and 7 of the guide to building an environment.

Still open in M2: the three experiments on the formal checkers (sections 8.1, 8.2 and 18 of the plan), which need Rust for kirimasim-formal, and slang and Z3 for kirimasim-formal-native, and the sheet `strategy`, which needs the workbook of M1c. The checks of M2 pass on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50501886197) on ubuntu-24.04.

## First work

1. Read [AGENTS.md](AGENTS.md) and the whole [plan](docs/PLAN.md).
2. Close M1a. Only the small file saved by Word is open:
   - add the small files saved by Word to the tests of the extractor, and remove the row on them from section 18 of the plan;
   - after each change of a Word file, run `dv.py vplan extract docs/dut/cmd_dma_spec.docx` and `tools/local_ci.py`. Its check `content` refuses a Word file that names a person.
   A change that the maintainer asks for goes into the Word files of both languages, and into the register description when it touches a register. Do not build the files again with `tests/docx_writer.py`.
3. Close M1b (section 15 of the plan). It waits for the maintainer:
   - version 1.1 of the specification: open both Word files in Word, save them and approve them. Then run `dv.py vplan extract` and see that the text is the same;
   - the review of the item table with the [checklist](docs/ai/REVIEW.md). Never fill Reviewed by, Review date, Answer or Answered by for the maintainer without a clear word. Write what the review changed into the record of the trial;
   - two questions on the specification from the [trials of M2](docs/notes/m2-trials.md#questions-for-the-maintainer), best answered before version 1.1 is approved;
   - the workbook saved once with Excel, to see that its tables and lists stay (section 18 of the plan).
   After each change of the workbook, run `dv.py vplan check` and `dv.py vplan export`, and commit the three files together.
4. Go on with M1c when its layout is approved, and with the experiments of M2 when the new tools are admitted. After a change of the RTL, see that the patches of `mutants/` still fit: `scripts/mutate.py` refuses one that does not.

## Where the tools are

- kirimasim: the release archives of 0.7.0 for Linux x86-64 (glibc 2.38 or later) and macOS arm64. See kirimasim's USER_MANUAL, "Build and version" and "Use a release in CI". `--tier=native` needs a C++20 compiler.
- UVM 2020.3.2: Accellera's official download. Its SHA-256 is recorded in kirimasim-uvm-tests's `third_party/uvm.lock`; check the archive against it and record where the value came from.
- kirimasim-regress, kirimasim-unr, kirimasim-formal and kirimasim-formal-native: clone them outside this repository at the commits of `tools.lock.json`, and follow each README. kirimasim-unr is needed at M0 (`scan` on a toy block), kirimasim-regress from M1b (`plan validate` and `plan export`), and the two checkers from the experiments of M2.
- For M1: Word or LibreOffice to edit the specification by hand, and an AI assistant for the trials of M1b and M1c (sections 6.5 and 5.2 of the plan), each in a new session that sees only its inputs, an empty workbook and the prompt. Later milestones try the other work of section 2.1 in the same way and record it in `docs/ai/TRIALS.md`. Nothing in the repository calls an AI service.
- kirimasim's source at the pinned tag, cloned outside this repository: `tools/merge_coverage.py` is not in the release archive.

## Open questions for the maintainer

- The form of the formal source, if the experiment of M2 does not confirm the recommendation, and the formal scope of E1.
- The approval of version 1.1 of the specification, with two [questions](docs/notes/m2-trials.md#questions-for-the-maintainer) on it, and the review of the item table.
- The layout of the plan workbook ([proposal](docs/notes/m1c-layout-proposal.md)).
- The Rust toolchain, and building kirimasim-formal-native with slang and Z3, for the experiments of M2.
- Whether the gap G3 of the [tool gaps](docs/notes/tool-gaps.md) becomes an issue of kirimasim.
- Small files saved with Word itself, for the tests of the extractor: a cross-reference and a table inside a table.
- Which new dependencies to admit, each just before use.

## Not confirmed

Section 18 of the plan lists what is not confirmed, with how and when to check it. Update this file when an item is checked.
