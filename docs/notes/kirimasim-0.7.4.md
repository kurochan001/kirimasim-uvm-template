# Checking kirimasim 0.7.4

[日本語](kirimasim-0.7.4.ja.md) · This English text is the main version; where the two differ, this text holds.

Run on 2026-12-27 with kirimasim 0.7.4, UVM 2020.3.1 and kirimasim-regress ee3f6af.

On 2026-12-27 the template moved from 0.7.1 to [0.7.4](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4), at the maintainer's request. The release binary and the source of the coverage merger come from commit `52b90da9e71d`. The complete hashes are in [tools.lock.json](../../tools.lock.json). The [check of 0.7.1](kirimasim-0.7.1.md) is the one before.

The machine of this check could not reach the pinned UVM 2020.3.2, so it used 2020.3.1 from its public repository. The [last section](#not-confirmed) says what this leaves open.

## What changed

| Area | What to know |
| --- | --- |
| Tool gaps | G4, G6, G7, G9 and G23 run now, and so do dynamic arrays and queues of G1. G3, G25 and the slices of G1 are still refused. The message of G3 is another one ([tool gaps](tool-gaps.md)) |
| Workarounds | Those in the example design and its environment stay. They work with every version, and a change would need the whole regression again |
| Line coverage | The simulator has no line point any more for a concurrent assertion that stands in a module. The counts of the design are the same, because `scripts/cov_report.py` always left the lines of properties out |
| New possibilities | Assertions with several clocks, checkers, tagged unions and more ([release notes](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4)). The template uses none of them yet |

## Results on Linux x86-64

Ubuntu 24.04.5 with two virtual CPUs and Python 3.13:

| Check | Result |
| --- | --- |
| Release files | Both downloaded archives, Linux x86-64 and macOS arm64, matched the published SHA-256 sums. Only the Linux executable ran here |
| `dv.py vplan check` | Both workbooks have no error and no warning. Only the version of the simulator changed in the sheet `environment` of the plan |
| `tests/sims/run.py --only gaps` | 14 examples that run and two refusals pass. With 0.7.1 the check fails, as it should |
| The repaired constructs | For G4, G6, G7 and G23 a variant of the example that has to fail did fail, at the expected edges alone. For G1 the CRC of three bytes, of none and of 4096 bytes is right |
| [M0 trials](m0-probes.md) | Five of the six pass. `unr_scan` did not run, because kirimasim-unr is not on this machine |
| The regression with `--tag functional --evidence` | All 217 jobs with their 323 simulations and all 27 items that rest on assertions and covers pass: 107 of the 117 items. Three are the reviews, and seven rest on a formal target alone. It took 1 h 36 min with two jobs |
| Coverage of the build with two queues | As with 0.7.1: 705 of 721 bins, 575 of 576 lines and 434 of 435 branches. 506 toggles are open, as many as in the [review](../reviews/code-2026-12-23.md) |
| Comparison with 0.7.1 | `t_backpressure` with the seeds 1 to 3, and again with the constraint of [chapter 7](../learn/07-random.md): both versions hit the same 721 bins as often, and print the same log |
| Course | The figures of the chapters 2 to 6 and 9 came out as they stand there. Those of the chapters 7 and 8 did not ([below](#not-confirmed)) |

The [run of `kirimasim-main.yml`](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51998828306) of the same day used the pinned UVM 2020.3.2 on ubuntu-24.04, with a `main` of kirimasim six commits after the release (`3cc747303988`). All its 217 jobs passed too. The workflow failed after them: `dv.py regress` adds up the coverage only with the sources of the pinned commit, and this workflow has those of `main`. This is a fault of the workflow and not of the simulator. It was corrected later on the same day ([plan](../PLAN.md#17-confirmed-trials-of-2026-12-19), section 17).

## When changing the pin

1. Verify both archives. Update the version, tag, commit and hashes together in the lock file.
2. Update the setup step and the source checkout of each workflow. The workflow tests compare these with the lock.
3. With the plan workbook closed, run `python3 scripts/dv.py vplan sources`, `python3 scripts/dv.py vplan check` and `python3 scripts/dv.py vplan export`. Review the TOML diff with the workbook.
4. Run `python3 tests/sims/run.py --only gaps --out work/gaps`. When an example that was refused runs now, try variants that have to fail before you change the expected result.
5. Run the whole regression, `python3 scripts/dv.py regress --tag functional --evidence --formal --out work/full`, and compare its coverage with the last one. Run nothing else beside the formal checks.
6. Run `python3 tools/check_docs.py`. It lists the documents that were checked with another version. Change the line `Checked with` of a document only after its commands have run again.
7. Record what ran, and what could not run.

## Not confirmed

| What | How to check it |
| --- | --- |
| The regression and the course with UVM 2020.3.2 and the release itself | `nightly.yml` runs the regression every night. For the course, repeat the chapters on a machine with the pinned UVM |
| The tables of the chapters 7 and 8. With UVM 2020.3.1 seed 1 hits 88 of the 127 bins of `cg_cmd`, and the table has 72. The simulator is not the cause, because 0.7.1 gives 88 here too. The version of UVM is the only known difference | Run the exercise with UVM 2020.3.2 |
| The formal targets, `dv.py unr` and `mutate.py --formal` with 0.7.4 | The workflow `formal.yml` runs them after the push |
| macOS | `ci.yml` runs there |
| The other documents that `check_docs.py` lists | As in step 6 |
