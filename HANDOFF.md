# kirimasim-uvm-template development handoff

[日本語](HANDOFF.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19 · For Claude Code and Codex

## Where the work stands

The maintainer approved plan 0.9 on 2026-12-19 and chose the recommendation of every row of section 16 of the [plan](docs/PLAN.md#16-approvals-this-plan-needs). Plan 0.10 records this.

M0 is written. It holds the rules ([CONTRIBUTING.md](CONTRIBUTING.md)), [tools.lock.json](tools.lock.json), `scripts/dv.py` (`doctor`, `fetch-uvm`), `scripts/verdict.py`, `scripts/toolchain.py`, `tools/check_docs.py`, `tools/local_ci.py`, the workflow of CI, the unit tests, the first documents ([map](docs/README.md)) and the [trials of M0](docs/notes/m0-probes.md). On macOS arm64 the checks and the trials pass with UVM 2020.3.2. CI has not run yet, as nothing was pushed, so the acceptance of M0 on ubuntu-24.04 is open.

Two [tool gaps](docs/notes/tool-gaps.md) were found: kirimasim 0.6.2 refuses dynamic arrays and queues in DPI-C (G1), and its macOS archive does not export the functions of `svdpi.h` (G2).

## First work

1. Read [AGENTS.md](AGENTS.md) and the whole [plan](docs/PLAN.md).
2. Close M0. When the maintainer says so, push, read the first run of CI on ubuntu-24.04, and correct what it finds. Then remove the row on Linux from section 18 of the plan and from the [record](docs/notes/m0-probes.md#not-confirmed).
3. When the maintainer says to go on, do M1a (section 15 of the plan):
   - the specification template in Word with its Japanese version, and from it the specification of cmd_dma in both languages, with the decisions of section 4.5 of the plan. The small writer in `tests/` builds the first versions;
   - the register description and `scripts/gen_regs.py`;
   - `dv.py vplan extract`, with tests;
   - the design of the assessment: the block list, the schema of `assess.json` and the first rules;
   - the first part of `docs/guide/building.md`, with its Japanese version.
4. Stop when the Word files are ready. The maintainer opens them in Word, saves them, and approves the specification.

## Where the tools are

- kirimasim: the release archives of 0.6.2 for Linux x86-64 (glibc 2.38 or later) and macOS arm64. See kirimasim's USER_MANUAL, "Build and version" and "Use a release in CI". `--tier=native` needs a C++20 compiler.
- UVM 2020.3.2: Accellera's official download. Its SHA-256 is recorded in kirimasim-uvm-tests's `third_party/uvm.lock`; check the archive against it and record where the value came from.
- kirimasim-regress, kirimasim-unr, kirimasim-formal and kirimasim-formal-native: clone them outside this repository at the commits of `tools.lock.json`, and follow each README. kirimasim-unr is needed at M0 (`scan` on a toy block), the two checkers from the experiments of M2, and kirimasim-regress from M4.
- For M1: the maintainer opens the first versions of the Word files in Word and saves them. Word or LibreOffice to edit the specification by hand, and an AI assistant for the trials of M1b and M1c (sections 6.5 and 5.2 of the plan), each in a new session that sees only its inputs, an empty workbook and the prompt. Later milestones try the other work of section 2.1 in the same way and record it in `docs/ai/TRIALS.md`. Nothing in the repository calls an AI service.
- kirimasim's source at the pinned tag, cloned outside this repository: `tools/merge_coverage.py` is not in the release archive.

## Open questions for the maintainer

- Whether to push M0, so that CI runs.
- Whether to file gap G2 as an issue of kirimasim. It is a candidate with its cause found ([tool gaps](docs/notes/tool-gaps.md)).
- The form of the formal source, if the experiment of M2 does not confirm the recommendation, and the formal scope of E1.
- The specification of cmd_dma (at the end of M1a).
- Small files saved with Word itself, for the tests of the extractor (M1a).
- Which new dependencies to admit, each just before use.

## Not confirmed

Section 18 of the plan lists what is not confirmed, with how and when to check it. Update this file when an item is checked.
