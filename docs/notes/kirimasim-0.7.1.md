# Checking kirimasim 0.7.1

[日本語](kirimasim-0.7.1.ja.md) · The English version is the reference.

Run on 2026-12-22 with kirimasim 0.7.1, UVM 2020.3.2 and kirimasim-regress ee3f6af. The pin has moved on since then ([0.7.4](kirimasim-0.7.4.md)).

On 2026-12-22 the template moved from 0.7.0 to [0.7.1](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.1). The release binary and the source of the coverage merger must match. Both come from commit `e7a1e0c8ec14`. The complete hashes are in [tools.lock.json](../../tools.lock.json).

## What changed

| Area | What to check |
| --- | --- |
| Installer | Both workflows use `setup@v0.7.1` and request `0.7.1`. The CI checkout for `merge_coverage.py` uses the commit of the tag. |
| Saved builds | A change to the simulator version or commit invalidates the saved SIR. Keep results of different builds in separate directories. |
| Testbench | The nine examples for G8 and G10–G17 now have to finish normally and produce the expected values. G1, G3, G4, G6, G7 and G9 still have to give their specific diagnostics. See [tool gaps](tool-gaps.md). |
| Coverage | The template collects line, branch and toggle coverage. The new expression and FSM counters are outside this summary. |
| Upgrading a copy | Check calls to `std::randomize` and task-form `$cast`. Nonstandard arguments to the former are errors by default. A failed task cast reports an error and keeps the destination. The runner uses `--fail-on-error`. |

## Results on Linux x86-64

| Check | Result |
| --- | --- |
| Release files | Both downloaded archives, Linux x86-64 and macOS arm64, matched the published SHA-256 sums. Only the Linux executable ran here. |
| `dv.py doctor` | Python 3.12, kirimasim, UVM and the pinned checkouts matched. Checking a source commit does not run a formal checker. |
| `dv.py vplan check` | 172 requirements and 117 items. Both workbooks had zero errors and zero warnings. Only the simulator version changed in the plan's environment sheet. |
| [M0 trials](m0-probes.md) | All six passed, including DPI-C from source and from saved SIR. |
| `tests/sims/run.py --only gaps` | Nine positive examples and five expected refusals passed. The two G1 refusals are checked in the M0 trial `dpi_arrays`. |
| Comparison with 0.7.0 | All nine positive examples failed the same checks on the older release. Seven gave compile diagnostics and two crashed. |
| Smoke regression | All 11 runs of seven tests passed. |
| Functional regression | All 94 runs of 40 tests passed, with no failures or timeouts. |
| `--evidence` | All seven items judged from the combined assertion and cover results passed. |
| Formal items | All eight passed. We ran the last stage of `--formal` separately, one item at a time. |
| `local_ci.py --strict --only formal` | All 12 targets passed. Within their bounds, 74 assertions held, 78 covers were reached and three equivalences held. All 24 mutant counterexamples replayed. |
| Plan progress | Row `full-071` in the `progress` sheet records 53 passing items with tests and zero open failures. |
| Mutants | The intended check caught each of 38 faults. In the [performance exercise](../learn/09-performance.md), a 4096-byte COPY took 515 cycles. Halving the write rate raised it to 1026, beyond the limit of 640. |
| Course | The log in [chapter 2](../learn/02-first-test.md) has 31 register accesses. We measured the bins hit after changing the random constraints in [chapter 7](../learn/07-random.md) and the weights in [chapter 8](../learn/08-coverage.md). |
| Creating a project | The `init` check of `local_ci.py` made a project from a copy of the working tree. The checks in that project passed too. The GitHub button "Use this template" remains untested. |

The two builds were kirimasim-formal-native `1cecfc1` (slang 12.2.0, Z3 5.3.3.0) and kirimasim-formal `5cca453` (Rust 1.100.0, CaDiCaL 3.0.1). This Linux build used the system Tcl 8.6.16. The earlier build recorded under `built_with` in the lock file used 8.6.18.

The [M6 results](m6-formal.md) are the original measurements with 0.7.0. See [which checks run in CI](../manual/USER_MANUAL.md#run-every-check). The two checkers need a separate build for the formal targets and the replay of counterexamples.

### When a long test stops after 600 seconds

In the first regression, seeds 1 and 2 of `t_cq_wrap`, which wraps the completion queue, stopped after 600 seconds. The item table allowed 25 minutes, but the runner applied the shorter limit for a standalone run. In a regression the runner now leaves the wall time to kirimasim-regress and the item table. A separate trial with a two-second job limit returned `timeout` as expected. The example item table, simulated time limit and pass criteria are unchanged.

On the next run, seed 1 passed in 17 min 54 s and seed 2 in 16 min 12 s. Both completed all 3,340 commands, with no extra, missing or duplicate completions, and reached all four goals. Wall time depends on the machine load and the number of jobs.

## How many items does the regression judge?

The [item table](../../vplan/cmd_dma_items.toml) counts runs separately from verification items.

| Option | Evidence | Items |
| --- | --- | ---: |
| `--tag functional` | 40 UVM tests with their assigned seeds, for 94 runs | 39 |
| `--evidence` | Assertion and cover results merged across runs | 7 |
| `--formal` | Property and equivalence checks | 8 |

`AXI-03` appears twice, for `t_backpressure` and for checks on signals waiting for a handshake. Count it once to get 39 + 7 + 8 − 1 = 53 distinct items. The other 64 items have no assigned test yet. The 11 smoke runs are part of the functional regression.

## Coverage by configuration

The default build has two submission queues (SQs). The build with four queues has different numbers of bins and toggle points, so each build has its own row. Only six runs use four queues. These measurements show what this regression reached. Coverage closure is planned for M7.

| Build | Runs | Covergroups | Cover statements | Line | Branch | Toggle |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `cmd_dma` | 88 | 89.1% (386/433) | 91/165 | 98.1% | 97.5% | 90.2% |
| `cmd_dma_4sq` | 6 | 24.9% (115/461) | 27/165 | 86.8% | 81.0% | 37.8% |

## Where only one checker answered

The eight-item regression reported two exceptions to confirmation by both checkers. There were no conflicting answers.

| Target | kirimasim-formal-native | kirimasim-formal |
| --- | --- | --- |
| `cmd_dma_regs` | Refused the two packed dimensions of its ports | 18 assertions held and six covers were reached in 16 samples |
| `ap_same_crc_out` of `crc32c_x16` | Equal | `undetermined` at the default 20-second limit (timeout) |

In a separate run of `crc32c_x16` with a 60-second limit per query, kirimasim-formal confirmed equality in 36.7 seconds. Both checkers therefore agree on that comparison. The default limit and original regression results are unchanged. The 18 assertions and six covers of `cmd_dma_regs` still have only one checker's answer.

```sh
python3 scripts/dv.py formal --block crc32c_x16 --checker fork --seconds 60 --out work/crc16-fork-60s
```

## Reproduce the check

Follow the [installation steps](../manual/USER_MANUAL.md#set-up) and build [both checkers](../guide/formal-tools.md). Run the commands in the template root on a branch with an upstream. Use a fresh output directory for each regression.

```sh
python3 scripts/dv.py doctor
python3 scripts/dv.py vplan check
python3 scripts/dv.py vplan export --check
python3 tests/sims/run.py --only gaps --out work/gaps-071
python3 scripts/dv.py regress --tag functional --evidence --formal --jobs 6 --out work/full-071
python3 tools/local_ci.py --strict
```

The regression writes per-seed results in `sim/`, combined counts in `coverage/` and item results in `evidence/`. The last stage, `--formal`, writes the eight item results in `formal/`. Omit it for a simulation-only regression. Run no other checks alongside the formal stage. The strict local checks fail if a check reports `PART`.

## When changing the pin

1. Verify both archives. Update the version, tag, commit and hashes together in the lock file.
2. Update both setup steps and the source checkout. The workflow tests compare these with the lock.
3. With the plan workbook closed, run `python3 scripts/dv.py vplan sources`, `python3 scripts/dv.py vplan check` and `python3 scripts/dv.py vplan export`. Review the TOML diff with the workbook.
4. Repeat the checks above. Recheck the [small examples](tool-gaps.md) before changing the expected results. Record the checks that could not run.
