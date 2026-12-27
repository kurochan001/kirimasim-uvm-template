# Trials of M0

[日本語](m0-probes.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.

The [trials before the plan](probes-2026-12-19/README.md), done again with UVM 2020.3.2 and with the fixes of the [review](review-2026-12-19.md), and three new ones: the choice of tests, DPI-C with open arrays, and the input form of kirimasim-unr. Their sources are in [m0-probes/](m0-probes/run.py).

## Environment

- macOS 27.2.1 on Apple silicon (18 cores), Apple clang 21.0.0, Python 3.14.7. Run on 2026-12-19.
- The kirimasim 0.6.2 macOS arm64 archive (commit `e5be7a7c9d8d`). The archive matched the SHA256SUMS of the release.
- For the open arrays, kirimasim built from the source of `v0.6.2` with the preset `release`, because of [gap G2](tool-gaps.md#g2-the-macos-archive-does-not-export-the-functions-of-svdpih).
- UVM 2020.3.2 from accellera.org. Its SHA-256 matched the value that kirimasim-uvm-tests records.
- kirimasim-unr at `c29566a`.
- Linux x86-64: the [first run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50440874326) on ubuntu-24.04, with the Linux archive of kirimasim 0.6.2 and Python 3.12. `tools/local_ci.py --strict` passed there, so every trial ran and passed. The figures below are from macOS.
- Again on 2026-12-19 with kirimasim 0.7.0 (commit `2171f3d256e4`), on macOS: the release archive, which matched its SHA256SUMS, and an executable built from source. Every trial passed with both, and the checks printed the same lines as with 0.6.2. CI runs the trials with the Linux archive of the pinned version.
- On 2026-12-27, after the trial `dpi_arrays` was changed for 0.7.4, five trials passed with its Linux x86-64 archive and UVM 2020.3.1. `unr_scan` did not run there ([release check](kirimasim-0.7.4.md)).
- On 2026-12-22 all six trials passed with the 0.7.1 Linux x86-64 archive, Python 3.12 and UVM 2020.3.2. See the [release check](kirimasim-0.7.1.md). The earlier timings below still refer to the original runs.

The tools are set up as the [user manual](../manual/USER_MANUAL.md#set-up) says. Then one command runs every trial and checks its results:

```sh
python3 docs/notes/m0-probes/run.py --out work/m0
```

## Results

| Trial | macOS archive | macOS source build | Linux archive, in CI |
| --- | --- | --- | --- |
| `registers`: the register test and three faulty designs | Pass | Pass | Pass |
| `selection`: two tests by `+UVM_TESTNAME`, with and without UVM's DPI | Pass | Pass | Pass |
| `randomize`: counts per bin, impossible bins, directed values | Pass | Pass | Pass |
| `bind_dpi`: `bind`, SVA, coverage, a scalar DPI-C function | Pass | Pass | Pass |
| `dpi_arrays`: DPI-C with open arrays | 0.6.2: not run, gap G2. 0.7.0: pass for arrays of fixed size | Pass for arrays of fixed size | Pass for arrays of fixed size |
| `unr_scan`: the input form of kirimasim-unr | Pass | Pass | Pass |

## The register test

`uvm_regs/` has a minimal UVM environment with a register model, and four designs. The driver waits for the reset, an assertion checks that no access starts during it, the status of each operation is checked right after it, and a read-back is compared with the value written. The monitor looks for X before it converts a value to a two-state type.

| Design | Planted bug | Errors in the log | Verdict |
| --- | --- | --- | --- |
| `dut_good.sv` | None | None; `operations 9 failed 0` | Pass |
| `dut_lost_write.sv` | The first write to `thr` is ignored | `REG_READBACK` once | Fail |
| `dut_slverr.sv` | One write answers PSLVERR, although it is stored | `REG_STATUS` once | Fail |
| `dut_x_read.sv` | One read returns X in a byte | `APB_X` and `REG_STATUS`, once each | Fail |

- All four runs ended with exit code 0, also with `--fail-on-error`, because UVM's messages are not calls of `$error`. `scripts/verdict.py` finds the failures in the log.
- The bugs of the second and third designs leave the right value in the register at the end. A check at the end of the test alone would miss them.

## Test selection and UVM's DPI

`run_test()` has no name, and `+UVM_TESTNAME` chooses `t_regs` or `t_other`. Each ran from source and from SIR saved with `--dump-sir=1`.

| Condition | Verdicts | UVM warnings | From source | From saved SIR |
| --- | --- | --- | --- | --- |
| `--uvm-dpi` | 4 of 4 pass | 0 | 0.317 s | 0.174 s |
| `-DUVM_NO_DPI` | 4 of 4 pass | 2 | 0.317 s | 0.173 s |

- The times are medians of 5 runs of `t_regs` on the archive, taken in turns after one run that was dropped, with no other command of this work running. The load average was 22 to 27 just after a build. Each set of 5 stayed within 4%.
- The 2 warnings are `NO_DPI_USED`, in which UVM says that it may remove support for `UVM_NO_DPI`, and `NO_VISIT_CHECK`.
- Result for the default: `--uvm-dpi`. It passes, gives no warning, takes the same time and keeps the checks of component names. `UVM_NO_DPI` stays as the fallback. `--load-sir` takes `--uvm-dpi` again.
- kirimasim's `docs/spec/CLI.md` names UVM 2020.3.1 for `--uvm-dpi`. These runs show that it also serves 2020.3.2 for these tests. HDL access through UVM's DPI was not tried.

## Constrained randomization

The length has 13 bits, so that 4096 fits. The cross of 3 operations and 3 length classes excludes its 4 impossible bins with `ignore_bins`, which leaves 5. At seed 7:

| Operation | Length 0 | 1 to 64 | 65 to 4096 |
| --- | --- | --- | --- |
| READ, 200 random calls | excluded | 1 | 51 |
| WRITE, 200 random calls | excluded | 0 | 46 |
| FLUSH, 200 random calls | 102 | excluded | excluded |

- All values met the constraints. The coverage was 93.3% after the random calls and 100% after 9 directed values.
- Before the directed values, seeds 1, 2 and 3 gave 75.6%, 100% and 93.3%. Seed 1 made no length of 1 to 64 at all. The classes are far from equal in size, but FLUSH, which allows one length, again came about half of the time. So closure must not depend on the solver's spread (section 7.5 of the plan).
- 1.5 s for 200 calls, about 8 ms per call. The trial before the plan took about 20 ms on another machine.

## bind, SVA and a scalar DPI-C function

A checker attached with `bind` ran, and its covers were counted: `c_grant` hit 43 times, and `c_all_never`, which the testbench never makes, 0 times. The scalar function gave the CRC-32C check value `e3069283`. The results from source and from saved SIR were the same. `--load-sir` repeated the saved `--code-coverage` and `--coverage-scope`.

## DPI-C with open arrays

With the source build on macOS and with the Linux archive, from source and from saved SIR:

- `input byte unsigned data[]` read a fixed-size array with a rising and with a falling index range, and gave `e3069283` for both.
- `output byte unsigned data[]` filled a fixed-size array of 4096 bytes, with no wrong element.

Two gaps were found, and both are in the [tool gaps](tool-gaps.md):

- G1: dynamic arrays, queues and slices are refused. 0.7.4 takes dynamic arrays and queues, and the trial checks their values now.
- G2: the macOS archive cannot load a library that uses the functions of `svdpi.h`.

## Input form of kirimasim-unr

`unr_toy/` has a block with three covers of one sample and one over two samples, all in the block itself.

- `scan` ended with 0 and sorted the points: 1 `HIT` (`c_idle`) and 3 `MISS` (`c_done`, which the block can reach; `c_never`, which it cannot; `c_step`, over two samples). `scan` does not tell the three apart. That is the work of `analyze` in M7.
- A simulation run with `--timescale=1ns/1ps` was refused with exit code 2, and the message names the option. So the testbench of a block for UNR has no `--timescale`.
- With an absolute path in `--result`, the sources must be absolute paths too. With relative sources, `scan` stopped with exit code 2.

## Lessons for the scripts

- `-sv_lib` takes a name without its suffix. kirimasim opens `.dylib` on macOS and `.so` on Linux, and a `.so` on macOS is not found.
- The linker of macOS refuses a library with functions that the executable provides later. `-undefined dynamic_lookup` allows it. `scripts/toolchain.py` adds both.

## Not confirmed

- HDL access and the regular expressions of UVM's DPI. Check: a test that uses `uvm_hdl_read`, when the environment needs it.
