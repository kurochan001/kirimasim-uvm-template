# Tutorial 0. Run UVM and formal checks from a fresh Git clone

[日本語](00-run-template.ja.md) · [Course](README.md) · [User manual](../manual/USER_MANUAL.md)

Checked with: kirimasim 0.7.1, UVM 2020.3.2, kirimasim-regress ee3f6af, kirimasim-formal-native 1cecfc1, kirimasim-formal 5cca453.

Send a single 64-byte COPY command to the [cmd_dma engine](../dut/overview.md) supplied with the template. Steps 1–4 take you from an empty directory to a UVM scoreboard that compares the expected completion with the actual one. Steps 5 and 6 add a coverage report and a short regression. To check the interrupt logic, you can go straight from step 4 to [formal verification in step 7](#7-formal-verification).

Keep the clone in template form. Skip "Use this template" and `dv.py create`. Running `dv.py init --apply` would remove the example RTL and testbench that this tutorial uses.

![First run and output files, with optional tools for reports and regressions](../diagrams/template_run.svg)

## 1. Clone the repository

Use Linux x86-64 with glibc 2.38 or later, or macOS 14 or later on Apple silicon. Install Git, curl, tar, Python 3.12 with venv and pip, and a C++17 compiler named `c++`. The simulator calls a reference model built in C++.

Start a new terminal in a writable directory. Run the blocks in order in the same shell. If a command fails, stop at that step and check the error.

```sh
mkdir kirima-lab
cd kirima-lab
git clone https://github.com/kurochan001/kirimasim-uvm-template.git
cd kirimasim-uvm-template
git rev-parse --short HEAD
python3 --version
c++ --version
```

Stay in `kirima-lab/kirimasim-uvm-template` for the rest of the tutorial. Install the Python packages in a virtual environment.

```sh
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install --require-hashes --only-binary :all: -r requirements.txt
```

## 2. Install kirimasim

Make a directory called `tools` beside the clone and select the release archive.

```sh
export KIRIMA_TOOLS="$(cd .. && pwd)/tools"
mkdir -p "$KIRIMA_TOOLS"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64 ;;
  Darwin-arm64) platform=macos-arm64 ;;
  *) platform=unsupported ;;
esac
printf '%s\n' "$platform"
```

Continue if you see `linux-x86_64` or `macos-arm64`. For `unsupported`, check the OS and CPU in step 1. Verify the SHA-256 of the download against [tools.lock.json](../../tools.lock.json) in your clone.

```sh
archive="kirimasim-0.7.1-$platform.tar.gz"
curl -fL --retry 3 -o "$KIRIMA_TOOLS/$archive" \
  "https://github.com/kurochan001/kirimasim/releases/download/v0.7.1/$archive"
python3 - "$platform" "$KIRIMA_TOOLS/$archive" <<'PY'
import hashlib, json, pathlib, sys
pin = json.loads(pathlib.Path("tools.lock.json").read_text())["tools"]["kirimasim"]
with open(sys.argv[2], "rb") as f:
    digest = hashlib.file_digest(f, "sha256").hexdigest()
if digest != pin["archives"][sys.argv[1]]["sha256"]:
    raise SystemExit("SHA-256 mismatch")
print("SHA-256 OK")
PY
```

Extract the archive only after you see `SHA-256 OK`. Fetch UVM from Accellera for this clone. Unsetting `UVM_HOME` keeps the shell from selecting another installation.

```sh
tar -xzf "$KIRIMA_TOOLS/$archive" -C "$KIRIMA_TOOLS"
export KIRIMASIM="$KIRIMA_TOOLS/kirimasim-0.7.1-$platform/bin/kirimasim"
"$KIRIMASIM" --version
unset UVM_HOME
python3 scripts/dv.py fetch-uvm
```

## 3. Check the tools

```sh
python3 scripts/dv.py doctor
```

| Output | What to check |
| --- | --- |
| `ok` | Look for kirimasim `0.7.1 (e7a1e0c8ec14)` and UVM `2020.3.2`. Check Python, openpyxl and et-xmlfile too. |
| `not found` | The first test runs without kirimasim-regress, kirimasim-unr, the two formal checkers or the VS Code extension. |
| `MISSING`, `DIFFERS` | Check the tool on that line. Run the command again and look for `0 problem(s)`. |

## 4. Run the first test

```sh
python3 scripts/dv.py sim --test t_smoke --seed 1 --cov --out work/first
```

The first run builds the RTL, the UVM testbench and the C++ reference model. The option `--seed 1` sets the random seed. The option `--cov` records coverage. Look for this line in the terminal.

```text
pass  t_smoke  seed 1  work/first
```

Extract the scoreboard results and print the performance measurements.

```sh
grep -E 'SCOREBOARD:|REGISTERS:|^UVM_(ERROR|FATAL) *:' work/first/run.log
python3 scripts/dv.py perf work/first
git status --short
```

With timestamps and file names omitted, the log includes these lines.

```text
SCOREBOARD: expected 1 completed 1 extra 0 missing 0 duplicate 0
REGISTERS: operations 31 failed 0
UVM_ERROR :    0
UVM_FATAL :    0
```

The test expected one completion and received it, with no extra, missing or duplicate completions. All 31 register accesses succeeded. [Chapter 2](02-first-test.md) explains that count. The performance monitor reported 64 bytes and 25 busy cycles. The command `git status --short` prints nothing even after the run.

| File | What to look for |
| --- | --- |
| `work/first/run.log` | Test name, scoreboard and UVM error counts. On a failure, read the first error. |
| `work/first/run.json` | Test name, seed, `passed` and the `reasons` for a failure |
| `work/first/perf.json` | Per-command measurements read by `dv.py perf` |
| `work/first/coverage.json` | Raw counts used in step 5 |

You can stop here. To try another seed and record a waveform, write to a new directory. The waveform will be in `work/second/waves.fst`.

```sh
python3 scripts/dv.py sim --test t_smoke --seed 2 --waves --out work/second
```

## 5. Read a coverage report (optional)

The report uses `tools/merge_coverage.py`, which comes with the source. Clone kirimasim at the release tag. There is no need to build the simulator.

```sh
git clone --depth 1 --branch v0.7.1 \
  https://github.com/kurochan001/kirimasim.git "$KIRIMA_TOOLS/kirimasim"
git -C "$KIRIMA_TOOLS/kirimasim" rev-parse --short=12 HEAD
python3 scripts/dv.py cov-report work/first --out work/first-report
head -n 12 work/first-report/coverage.md
```

Git reports a detached HEAD because you selected a tag. Check that the commit is `e7a1e0c8ec14`. Open `work/first-report/coverage.md`. This report covers just the first seed. One 64-byte COPY leaves many bins empty.

## 6. Run a smoke regression (optional)

Keep the sources from step 5. Add kirimasim-regress to select tests from the item table. Check the workbook against its TOML copy.

```sh
git clone https://github.com/kurochan001/kirimasim-regress.git \
  "$KIRIMA_TOOLS/kirimasim-regress"
git -C "$KIRIMA_TOOLS/kirimasim-regress" checkout --detach ee3f6afd4d00bf41ddd6d32b182d6ed1f7880e13
python3 scripts/dv.py doctor
python3 scripts/dv.py vplan check
python3 scripts/dv.py vplan export --check
```

Look for `ok` beside `kirimasim-regress` and check that both workbooks and their copies pass. Run up to two jobs at a time.

```sh
python3 scripts/dv.py regress --tag smoke --jobs 2 --out work/smoke-01
head -n 12 work/smoke-01/coverage/coverage.md
git status --short
```

The warning `the item has no test` identifies a planned item that has no test yet. The report says `partial regression` because the tag selects only some tests. Read `work/smoke-01/sim/summary.md` for the results and `work/smoke-01/coverage/coverage.md` for coverage. Use a fresh output directory for another regression.

| Selection | Passed | Covergroup bins | Cover statements | Line | Branch | Toggle |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `t_smoke`, seed 1 | 1/1 | 80/433 | 14/165 | 88.1% | 82.9% | 30.8% |
| Seven tests tagged `smoke` | 11/11 | 256/433 | 53/165 | 93.1% | 90.7% | 82.6% |

The name `t_smoke` selects one test. The tag `smoke` selects a group. For all 94 functional runs and the formal checks, see the [0.7.1 results](../notes/kirimasim-0.7.1.md).

## 7. Formal verification

Use the setup from step 4 to check the interrupt logic in [cmd_dma_irq.sv](../../rtl/cmd_dma_irq.sv). When too few completions have arrived to trigger an interrupt by count, can any input or initial state cause an interrupt before the timeout? First check the supplied RTL. Then look for a counterexample in a copy with a deliberate bug. Only step 7.4 needs the extra tools from steps 5 and 6.

### 7.1 Prepare the checkers

For the first build, check [what you need](../guide/formal-tools.md#what-you-need). In the same terminal, change to the tools directory from step 2.

```sh
template_dir="$PWD"
cd "$KIRIMA_TOOLS"
```

Follow just the [build section](../guide/formal-tools.md#build-them) there. kirimasim-formal-native uses Z3 and kirimasim-formal uses CaDiCaL. Return to the template after building both.

```sh
cd "$template_dir"
```

If you have already built the checkers, start here. Check that `doctor` reports `ok` for both commits, that both executables start and that the shell prints a path for `patch`, used in step 7.3.

```sh
python3 scripts/dv.py doctor
"$KIRIMA_TOOLS/kirimasim-formal-native/build/kirimasim-formal-native" --version
"$KIRIMA_TOOLS/kirimasim-formal/target/release/informal" --version
command -v patch
```

### 7.2 Check interrupt timing on the supplied RTL

Wait for other regressions and builds to finish first. The checkers run with time limits.

```sh
python3 scripts/dv.py formal --block cmd_dma_irq --out work/irq-good
grep -A 5 -E '/(ap_not_early|cp_count_before_time)"' work/irq-good/formal.json
```

With the timings omitted, the result is as follows.

```text
pass  cmd_dma_irq        2 samples  8 of 8 assertions hold, 5 of 5 covers are reached
1 of 1 targets pass
```

| In `formal.json` | What it tells you |
| --- | --- |
| `ap_not_early` is `bounded` | Within the two samples checked under the assumptions, the checkers found no early interrupt when the count condition was false. |
| `cp_count_before_time` is `reached` | At least one example meets the count condition before timeout with 2 left on the timer. |
| `engine` | Both checker names appear for these two properties. |

Two samples are useful even for a long timeout because the check can start in reset or in any state satisfying `sound`. The assertion `ap_sound` checks that the next state still satisfies this condition. [Chapter 10](10-formal.md) explains the role of this invariant.

### 7.3 Detect an early interrupt and replay the counterexample

[irq_early.patch](../../mutants/irq_early.patch) changes the timeout test from `timer_q <= 1` to `timer_q <= 3`. The command below applies the patch only to a working copy and automatically replays the counterexample in kirimasim.

```sh
python3 scripts/mutate.py --formal --only irq_early --out work/irq-bug
```

```text
detected  irq_early                ap_not_early at sample 0 with kirimasim-formal-native and kirimasim-formal, and in the replay
1 of 1 mutants give a counterexample that the simulation confirms
```

Here `detected` means success. The simulation reproduced the assertion failure at the same sample. In this run the names after `with` show that both checkers found the violation. Sample 0 is the first rising clock edge observed. Look for `Assertion failed` in the replay log to confirm the failure.

```sh
replay=work/irq-bug/irq_early/out/cmd_dma_irq/replay_ap_not_early
grep -E 'force dut\.(age_q|timer_q|timeout_q)' "$replay/stimulus.sv"
grep 'Assertion failed' "$replay/sim.log"
ls "$replay/replay.vcd"
git status --short
```

In decimal, our initial values in `stimulus.sv` were 256 for the setting `timeout_q`, 255 for elapsed cycles `age_q` and 2 for remaining cycles `timer_q`. The wait starts at 1, so 255 + 2 = 256 + 1. The count condition is false, but the modified circuit raises `set` with 2 left. The interrupt comes one cycle early. The checkers may choose other values.

The figure simplifies the counts to focus on the timeout. In the actual counterexample and in each row of the figure, `cpl = 0` and `by_count = 0`.

![Four independent initial states. With 3 or 2 left, only the modified circuit raises an early interrupt.](../diagrams/formal_tutorial.svg)

Open `replay.vcd` in a waveform viewer. Compare `age_q`, `timer_q`, `by_count`, `by_time` and `set` just before the first rising edge. The output of `git status --short` should still be empty.

### 7.4 Add formal checks to the smoke regression (optional)

With the tools from steps 5 and 6, add `--formal` to run the formal items from the verification plan one at a time after the smoke tests.

```sh
python3 scripts/dv.py regress --tag smoke --formal --jobs 2 --out work/smoke-formal
head -n 11 work/smoke-formal/sim/summary.md work/smoke-formal/formal/summary.md
git status --short
```

| File under `work/smoke-formal/` | Result of this run |
| --- | --- |
| `sim/summary.md` | 11 of 11 simulation runs passed. |
| `coverage/coverage.md` | Simulation hit the same 256 of 433 covergroup bins as in step 6. |
| `formal/summary.md` | 8 of 8 formal items passed. These count entries in the plan. The eight assertions in step 7.2 belong to a single block. |

Also check the `note:` lines in each item's `formal/runs/*/unseeded/attempt-1/output.log`. In this run only kirimasim-formal answered for `cmd_dma_regs`, and only kirimasim-formal-native answered within the time limit for the `crc32c_x16` equivalence check. See the [0.7.1 results](../notes/kirimasim-0.7.1.md) for details.

## Resume in a new terminal

Return to `kirima-lab/kirimasim-uvm-template` and run this block before returning to step 4 or 7. You can reuse the clone and the downloads.

```sh
. .venv/bin/activate
export KIRIMA_TOOLS="$(cd .. && pwd)/tools"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64 ;;
  Darwin-arm64) platform=macos-arm64 ;;
  *) platform=unsupported ;;
esac
export KIRIMASIM="$KIRIMA_TOOLS/kirimasim-0.7.1-$platform/bin/kirimasim"
unset UVM_HOME
python3 scripts/dv.py doctor
```

## Troubleshooting

| Symptom | What to do |
| --- | --- |
| Cannot find `scripts/dv.py` | Use `pwd` to check that you are at the root of the clone. |
| UVM download fails | [Use a local archive](../manual/USER_MANUAL.md#fetch-uvm). |
| `no C++ compiler` | Check `c++ --version`. For a compiler with another name, set `CXX` to its executable. |
| `the sources of kirimasim are not found` | Check the clone in step 5 and `KIRIMA_TOOLS`. The archive and the source go in separate directories. |
| A regression or formal check says `exists already` | Choose an unused name for `--out`. Update the paths in subsequent commands, including `grep` and `replay`, to match. |

We ran these steps from a fresh clone on Linux x86-64 on 2026-12-22. Step 7 reused both checkers built from the pinned commits. The macOS instructions were not run in this check.
