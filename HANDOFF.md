# kirimasim-uvm-template development handoff

[日本語](HANDOFF.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19 · For Claude Code and Codex

## Where the work stands

The repository holds the [development plan](docs/PLAN.md), version 0.9, and nothing else to run yet. The maintainer has not approved the plan. The [trials of 2026-12-19](docs/notes/probes-2026-12-19/README.md) showed that the kirimasim 0.6.2 release runs `bind` with SVA, DPI-C, coverage output, constrained randomization and a minimal UVM environment with a register model (with UVM 2020.3.1). Plan 0.3 takes in a review of 2026-12-19; the [review record](docs/notes/review-2026-12-19.md) says what was checked and where each point went. Plan 0.4 adds the documents (section 14.2 of the plan); each milestone writes its share of them. Plan 0.5 takes in a review of plan 0.4; its [review record](docs/notes/review-2026-12-19-plan-0.4.md) says what was run and read, and what stays open for M0 and M2. Plan 0.6 plans the verification plan as it is made today: a Word specification, an Excel item table and a first draft by an AI assistant, checked by scripts and approved by people (section 6 of the plan). Plan 0.7 adds a specification template in Word and an item table template in Excel, each with the example filled in. Plan 0.8 adds the verification plan workbook with the strategy, the completion criteria, the risks and the schedule, drafted and checked in the same way (section 5.2 of the plan). Plan 0.9 lists the other work that an AI assistant can draft, how each draft is checked and when it is tried (section 2.1 of the plan).

## First work

1. Read [AGENTS.md](AGENTS.md) and the whole [plan](docs/PLAN.md).
2. Ask the maintainer, in Japanese, about the approvals of section 16 of the plan that M0 needs: the licence, the kirimasim version policy, and openpyxl, which M1b uses for the workbook and kirimasim-regress depends on. The name and the visibility are already decided. Give the choices and the recommended ones. Stop until the maintainer answers.
3. Then do M0 (section 15):
   - CONTRIBUTING.md and its Japanese version, from AGENTS.md and section 3 of the plan.
   - `tools.lock.json` with the versions of section 13.1, each checked: the kirimasim release and the SHA-256 of its archives, the UVM 2020.3.2 archive and its SHA-256, the commits of the other tools.
   - `scripts/dv.py` with `doctor` and `fetch-uvm`. `fetch-uvm` fetches UVM 2020.3.2 from Accellera's official download, checks the SHA-256, and unpacks it under `third_party/uvm/2020.3.2/`, which is not committed. Write the script anew; do not copy kirimasim-uvm-tests's `tools/fetch_uvm.py`. `fetch-uvm --archive <file>` takes an archive that the user downloaded and checks the same SHA-256. If accellera.org cannot be reached, stop and ask the maintainer for the archive. Do not substitute another UVM release.
   - `scripts/verdict.py` (section 10 of the plan): the one implementation of the pass criteria, with unit tests that include the two mock logs of the review.
   - `tools/local_ci.py`: document checks through `tools/check_docs.py` (links, every `X.md` with an `X.ja.md`, glossary links, and the code blocks marked `<!-- run -->`), the licence lines of source files, Python unit tests, and the smoke run when kirimasim is present.
   - The first documents of section 14.2, each with its Japanese version: `docs/README.md` (the map of the documents), the set-up part of `docs/manual/USER_MANUAL.md`, `docs/GLOSSARY.md` and `docs/FAQ.md`.
   - `.github/workflows/ci.yml` on ubuntu-24.04, installing the kirimasim release with the action in kirimasim's `setup/`, pinned as `kurochan001/kirimasim/setup@v0.6.2` with `version: 0.6.2` (section 13.2).
   - Redo the three trials with UVM 2020.3.2 and the fixes listed in the M0 row of section 15: the register trial with a reset wait, a status check after each operation, X detection and three faulty designs; the randomization trial with counts per bin; DPI-C with open arrays from source and saved SIR; two tests chosen by `+UVM_TESTNAME`, with `--uvm-dpi` and with `UVM_NO_DPI`, and a report of which should be the default (section 7.8); the UNR input form and `scan` on a toy block. Record the results in `docs/notes/m0-probes.md` and its Japanese version.
4. Report the end of M0 and stop.

## Where the tools are

- kirimasim: the release archives of 0.6.2 for Linux x86-64 (glibc 2.38 or later) and macOS arm64. See kirimasim's USER_MANUAL, "Build and version" and "Use a release in CI". `--tier=native` needs a C++20 compiler.
- UVM 2020.3.2: Accellera's official download. Its SHA-256 is recorded in kirimasim-uvm-tests's `third_party/uvm.lock`; check the archive against it and record where the value came from.
- kirimasim-regress, kirimasim-unr, kirimasim-formal and kirimasim-formal-native: clone them outside this repository at the commits of `tools.lock.json`, and follow each README. kirimasim-unr is needed at M0 (`scan` on a toy block), the two checkers from the experiments of M2, and kirimasim-regress from M4.
- For M1: the maintainer opens the first versions of the Word files in Word and saves them. Word or LibreOffice to edit the specification by hand, and an AI assistant for the trials of M1b and M1c (sections 6.5 and 5.2 of the plan), each in a new session that sees only its inputs, an empty workbook and the prompt. Later milestones try the other work of section 2.1 in the same way and record it in `docs/ai/TRIALS.md`. Nothing in the repository calls an AI service.
- kirimasim's source at the pinned tag, cloned outside this repository: `tools/merge_coverage.py` is not in the release archive.

## Open questions for the maintainer

The approvals of section 16 of the plan, among them these, which come later than M0:

- Whether `--uvm-dpi` is the default (after the comparison of M0).
- The form of the formal source and the formal scope of E1 (after the experiments of M2).
- Before M1: the format of the plan's master, the master of the example specification, how Word files are read, how AI assistants are used, and the form of the verification plan and schedule (section 16).
- Small files saved with Word itself, for the tests of the extractor (M1a).
- Which new dependencies to admit, each just before use.

## Not confirmed

Section 18 of the plan lists what is not confirmed, with how and when to check it. Update this file when an item is checked.
