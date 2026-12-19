# Review of plan 0.4 (2026-12-19)

[日本語](review-2026-12-19-plan-0.4.ja.md) · This English text is the main version; where the two differ, this text holds.

The maintainer asked for a review of the development plan 0.4. The plan was read again from start to end, its claims about the other tools were checked in their sources, and the points that could be tried were run with the kirimasim 0.6.2 release. This note records each point, how it was checked, and where it went in plan 0.5. The runs are in the [trial record](probes-2026-12-19/README.md#checks-for-the-review-of-plan-04).

## Points, checks and where they went

| # | Point | How it was checked | Result | Plan 0.5 |
| --- | --- | --- | --- | --- |
| 1 | The equivalence example E1 could not run as planned. Its reference was to be written as a loop, and its width was 64 data bits | kirimasim-formal-native at `1cecfc1`: `src/frontend.cpp` lowers only blocks, `if`, `case` and assignments in procedures, and refuses calls other than a few system functions. A trial with Z3 5.5.0 outside the checkers (`crc_miter`): 8 data bits proved in 0.03 s, 16 in about 11 s, 24 not within 60 s | The refusal of loops was read, not run. The Z3 times were measured, with an encoding of the trial's own | 4.4, 8.2, M2, 17, 18 |
| 2 | The plan did not say how the properties of a `bind` checker reach the top of the formal source | kirimasim-formal at `5cca453`: its CLI asks for labeled top-level properties, and its README lists hierarchical labels as the next step of P2. kirimasim-formal-native's README, "Scope": properties in child instances get paths relative to the top. kirimasim-unr at `c29566a`: `plan.py` (a target's name is the instance followed by the label) | Confirmed. Two forms are now given, and M2 chooses by experiment | 7.4, 7.5, 8.1, 9, 16 |
| 3 | The plan excluded interleaved read data, but AXI4 lets a subordinate interleave read data of different IDs, and the DUT issues reads with different IDs | Answers on Arm's community forum say so. The text of the AXI specification was not opened in this review | Raised as a decision for the specification. M1 cites the clause | 4.2, 4.5, 18 |
| 4 | `UVM_NO_DPI` was the default, although UVM warns that its support may end | Run: the register trial with `--uvm-dpi` passed with no UVM warning, from source and from saved SIR; `+UVM_TESTNAME` and `+UVM_VERBOSITY` worked | Confirmed with UVM 2020.3.1. M0 repeats it with 2020.3.2 | 7.8, M0, 16, 17 |
| 5 | Merging coverage: the tool's place, and how it matches covergroup instances | The release archive was listed: it holds no `tools/merge_coverage.py`. The tool at `v0.6.2` was read and run (`covergroup_merge`): instances are matched by type and construction order | Confirmed. A run that constructs one more object puts hits on another instance | 7.5, 13.1, 17 |
| 6 | No limit stopped a test that never ends, and the pass criteria would have been written twice (in `dv.py sim` and in the regress runner) | Run: `--max-time=100ns` ended with exit code 4 and the reason `time_limit` | Confirmed. One `scripts/verdict.py` from M0 | 10, 12, M0 |
| 7 | kirimasim-regress came late: the tests of M4 would have run without it, and openpyxl was decided at M5 | The milestone table of the plan | A judgment. A minimal plan and runner at M4, the measurements at M5, the whole at M8; openpyxl decided with M0 | M4, M5, M8, 16 |
| 8 | Limits of the native checker missing from the plan, and the clock's name | Its README, "Scope" (whole-signal assignments, no general SVA), and `src/frontend.cpp` as in point 1. kirimasim-unr `plan.py`: `formal.clock` is fixed to `clk` | Confirmed by reading | 4.4, 8.1 |
| 9 | A replay script was planned although the series has replay tools | kirimasim-formal-native `tools/replay.py` (a report, a label, a new directory, `--source`, `--sim`, `--deposit`) | The tool exists. Whether it fits every block here is not confirmed | 8.3, 18 |
| 10 | UVM 2020.3.2 has one source | The tags of `accellera-official/uvm-core` on GitHub ended at 2020.3.1 on 2026-12-19. accellera.org could not be reached from the working environment | Confirmed for GitHub. `fetch-uvm --archive`, and a cache in CI | 12, 13.1, 13.2 |
| 11 | Mutants written after the tests may be fitted to them | — | A judgment. Mutants are written in M2 with the RTL | 7.7, M2 |
| 12 | Corrections of the plan's own text | See below | Corrected | 2, 8.1, 9, 11, 16 |

## Corrections of the plan's own text

- Section 2 said that every tool of the series is written in Python. kirimasim and kirimasim-formal-native are C++, and kirimasim-formal is Rust. The reason for Python is now that the scripts, kirimasim-regress and kirimasim-unr use it.
- Section 8.1 said that kirimasim-formal runs on Linux x86-64 only. Its build steps are written for Linux x86-64, and the upstream part of its README reports macOS on Apple Silicon too. Whether the fork's CLI runs on macOS is not confirmed here.
- Section 9 named some of the options that kirimasim-unr accepts. It now gives the whole list from `coverage.py` at `c29566a`, and names `--timescale`, `-D` and `-I` among those refused.
- Section 11 named `dv.py rerun` and `docs/debug.md`, which the command table and the documents of section 14.2 did not have. The rerun is `dv.py sim` with `--waves`, and the reading of UVM logs goes into the user manual.
- Section 16 still asked for the name and the visibility. The maintainer has created the repository, private and as a template. What remains is when to make it public.
- HANDOFF.md said that the other tools are needed from M5, M6 and M7. kirimasim-unr is needed at M0, the checkers from the experiments of M2, and kirimasim-regress from M4.

## What was not run

- No formal checker and no kirimasim-unr was built or run in this review. Points 1, 2, 8 and 9 rest on reading their READMEs and sources at the commits named.
- The Z3 times of point 1 come from a script that builds the two forms itself with the `z3-solver` package. They show that the problem is hard, not what the checkers will measure. M2 measures E1 on the checkers (section 18 of the plan).
- `z3-solver` is not a dependency of this repository. The script is kept as a record of the trial.
- UVM 2020.3.2 was not used. The runs used 2020.3.1.

## Left to the maintainer

Section 16 of the plan gained two rows, each with a recommendation that an experiment must first confirm: whether `--uvm-dpi` is the default (M0), and the form of the formal source (M2). The approval of openpyxl moved to M0.
