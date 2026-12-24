# Tutorial 0. Run UVM, formal checks and UNR from a fresh Git clone

[日本語](00-run-template.ja.md) · [Course](README.md) · [User manual](../manual/USER_MANUAL.md)

Checked with: kirimasim 0.7.1, UVM 2020.3.2, kirimasim-regress ee3f6af, kirimasim-formal-native 1cecfc1, kirimasim-formal 5cca453, kirimasim-unr c29566a, kirimasim-formal-tests 73d3581, Surfer 0.7.0.

Send a single 64-byte COPY command to the [cmd_dma engine](../dut/overview.md) supplied with the template. Steps 1–4 take you from an empty directory to a UVM scoreboard that compares the expected completion with the actual one. Steps 5 and 6 add a coverage report and a short regression. To check the interrupt logic, you can go straight from step 4 to [formal verification in step 7](#7-formal-verification). [Step 8](#8-use-unr-to-cover-a-missed-condition) uses UNR to find a missed case and add it to a UVM test. You can try [constrained random verification in step 9](#9-constrained-random-verification) immediately after step 4. [Step 10](#10-find-which-property-a-missed-case-breaks) takes a missed case that can be reached, finds the inputs and the sample at which a property breaks, and shows the waveform in Surfer.

Keep the clone in template form. Skip "Use this template" and `dv.py create`. Running `dv.py init --apply` would remove the example RTL and testbench that this tutorial uses.

![First run and output files, with optional tools for reports and regressions](../diagrams/template_run.svg)

## 1. Clone the repository

Use Linux x86-64 with glibc 2.38 or later, or macOS 14 or later on Apple silicon. Install Git, curl, tar, Python 3.12 or later with venv and pip, and a C++17 compiler named `c++`. The simulator calls a reference model built in C++.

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
| `not found` | There is no clone of this tool in `KIRIMA_TOOLS` yet. The first test runs without kirimasim-regress, kirimasim-unr, the two formal checkers and the VS Code extension. |
| `MISSING`, `DIFFERS` | Check the tool on that line. Run the command again and look for `0 problem(s)`. |

## 4. Run the first test

```sh
python3 scripts/dv.py sim --test t_smoke --seed 1 --cov --out work/first
```

If you use GNU Make, you can replace the command above with `make run TEST=t_smoke SEED=1 COV=1 OUT=work/first`. Run just one of the two commands. They write the same files. See [GNU Make shortcuts](../manual/USER_MANUAL.md#gnu-make-shortcuts).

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
| `work/first/result.json`, `work/first/measurements.json` | Read by the scripts and by kirimasim-regress. You need neither here. |

You can stop here. To try another seed and record a waveform, write to a new directory. The waveform will be in `work/second/waves.fst`. The [FAQ](../FAQ.md#with-what-do-i-open-wavesfst) names a viewer. With a directory that exists, `dv.py sim` replaces the files of the earlier run without asking.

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

Git reports a detached HEAD because you selected a tag. It may also warn that the tag `is not a commit!`, which does no harm. Check that the commit is `e7a1e0c8ec14`. Open `work/first-report/coverage.md`. This report covers just the first seed. One 64-byte COPY leaves many bins empty. The numbers in the table of step 6 are in the line `cmd_dma: 1 runs; ...`, which the command prints last.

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

Look for `ok` beside `kirimasim-regress`. Both workbooks pass when each has a line with `0 error(s), 0 warning(s)`. The lines with `differs from the assessment` are notes: there a person chose another method than the rules propose. Run up to two jobs at a time.

```sh
python3 scripts/dv.py regress --tag smoke --jobs 2 --out work/smoke-01
head -n 12 work/smoke-01/coverage/coverage.md
git status --short
```

With GNU Make, the first line of the block above is `make regress TAG=smoke JOBS=2 OUT=work/smoke-01`. Choose one way to start the regression. Both require a new directory.

The warning `the item has no test` names three items that a person judges in a review. They are the `3 items not run` of the last line. The report says `This regression is partial` because the tag selects only some tests. Read `work/smoke-01/summary.md` for the results and `work/smoke-01/coverage/coverage.md` for coverage. Use a fresh output directory for another regression.

| Selection | Passed | Covergroup bins | Cover statements | Line | Branch | Toggle |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `t_smoke`, seed 1 | 1/1 | 125/721 | 25/231 | 87.8% | 83.4% | 35.1% |
| Seven tests tagged `smoke` | 11/11 | 411/721 | 85/231 | 93.0% | 91.2% | 87.0% |

The name `t_smoke` selects one test. The tag `smoke` selects a group. For the whole regression with the formal checks, see [chapter 12](12-regression.md) and the [record of M8](../notes/m8-regression.md).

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

The build of kirimasim-formal makes two programs, `informal` and `kirimasim-formal`. The scripts here use the first, and step 10 uses the second.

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
| `cp_count_before_time` is `reached` | At least one example meets the count condition before timeout with 2 left on the timer. Its `depth` is 3, because the covers of this block get one more sample than its assertions. |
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

In decimal, our initial values in `stimulus.sv` were 256 for the setting `timeout_q`, 255 for elapsed cycles `age_q` and 2 for remaining cycles `timer_q`. The wait starts at 1, so 255 + 2 = 256 + 1. The count condition is false, but the modified circuit raises `set` with 2 left. From this state the interrupt comes one cycle early. From a reset it would come two cycles early, when 3 are left. The checkers may choose other values: on a Mac they were 128, 127 and 2.

The figure simplifies the counts to focus on the timeout. In the actual counterexample and in each row of the figure, `cpl = 0` and `by_count = 0`.

![Four independent initial states. With 3 or 2 left, only the modified circuit raises an early interrupt.](../diagrams/formal_tutorial.svg)

The replay also wrote `counterexample.txt`, a table of these values in hexadecimal, and `view.sucl`, which sets up the waveform in the viewer Surfer. [Step 10.4](#104-replay-it-in-kirimasim-and-open-the-waveform-in-surfer) shows how to open it. In `replay.vcd`, compare `age_q`, `timer_q`, `by_count`, `by_time` and `set` just before the first rising edge. The output of `git status --short` should still be empty.

### 7.4 Add formal checks to the smoke regression (optional)

With the tools from steps 5 and 6, add `--formal` to run the formal items from the verification plan one at a time after the smoke tests.

```sh
python3 scripts/dv.py regress --tag smoke --formal --jobs 2 --out work/smoke-formal
head -n 11 work/smoke-formal/sim/summary.md work/smoke-formal/formal/summary.md
git status --short
```

This took between three and four minutes on macOS arm64. One item can run for two minutes without a line of output.

| File under `work/smoke-formal/` | Result of this run |
| --- | --- |
| `sim/summary.md` | 11 of 11 simulation runs passed. |
| `coverage/coverage.md` | Simulation hit the same 411 of 721 covergroup bins as in step 6. |
| `formal/summary.md` | 8 of 8 formal items passed. These count entries in the plan. The eight assertions in step 7.2 belong to a single block. |

Also check the `note:` lines in each item's `formal/runs/*/unseeded/attempt-1/output.log`. In this run only kirimasim-formal answered for `cmd_dma_regs`, and only kirimasim-formal-native answered within the time limit for the `crc32c_x16` equivalence check. See the [0.7.1 results](../notes/kirimasim-0.7.1.md) for details.

## 8. Use UNR to cover a missed condition

The [0.7.1 functional regression](../notes/kirimasim-0.7.1.md) never hit `cp_unused` in [cmd_dma_check.sv](../../rtl/cmd_dma_check.sv). A later test, `t_unused_fields`, hits it. Imagine that nobody has written that test yet. Use [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr) to find an input that reaches it. Then add one case to a UVM test. Keep the RTL and the cover condition unchanged.

```systemverilog
cp_unused: cover property (@(posedge clk) valid && opcode == NOP && status == OK && len > 13'd4096 && src[2:0] != 3'd0);
```

Commands that transfer data have a length limit of 4096 bytes. A NOP transfers nothing and ignores both length and address. This cover asks whether a NOP succeeds even with an excessive length and a source address off the 8-byte boundary.

![UNR finds a way to reach the missed NOP. Test runs then hit the cover once on the block and on five samples in UVM.](../diagrams/unr_tutorial.svg)

### 8.1 Measure UVM coverage before the change

Use the setup from step 4, the source for coverage reports from step 5 and kirimasim-formal-native from step 7.1. Start at the template root with Python 3.12 or later. If you have yet to fetch kirimasim-unr, run these commands.

```sh
git clone https://github.com/kurochan001/kirimasim-unr.git \
  "$KIRIMA_TOOLS/kirimasim-unr"
git -C "$KIRIMA_TOOLS/kirimasim-unr" checkout --detach c29566a78510920cc439b3a1803522062d56a07e
python3 scripts/dv.py doctor
```

Check that `doctor` reports `c29566a78510` for kirimasim-unr. Stay in the same shell. For another run, change `unr-01` to an unused name such as `unr-02`.

```sh
lab="$PWD/work/unr-01"
mkdir "$lab"
python3 scripts/dv.py sim --test t_bad_cmd --seed 1 --cov --out "$lab/before"
python3 scripts/dv.py cov-report "$lab/before" --out "$lab/before-report"
grep -F 'tb_top.u_dut.u_check.cp_unused":' "$lab/before-report/summary.json"
```

The test `t_bad_cmd` passes, but the report shows `"tb_top.u_dut.u_check.cp_unused": 0`. The [existing NOP](../../tb/seq/cmd_dma_command_vseqs.svh) has an unaligned SRC and a LEN of 0, so it misses `len > 4096`.

### 8.2 Confirm the MISS on the block and find a witness

kirimasim-unr checks a single simulation result against the coverage from that run. Some options in a UVM run are unsupported, so drive the same RTL from a [small testbench](unr/tb.sv). The [analysis plan](unr/plan.json) selects just `tb.dut.cp_unused` out of the six covers in the block. Run the kirimasim-unr CLI directly with the `native` checker at a depth of two samples. The `--rerun-baseline` option repeats the original run and checks that the design and coverage match.

```sh
(
  set -e
  mkdir "$lab/short"
  cp rtl/cmd_dma_check.sv docs/learn/unr/tb.sv docs/learn/unr/plan.json "$lab/short/"
  cd "$lab/short"
  "$KIRIMASIM" --top=tb cmd_dma_check.sv tb.sv --coverage=coverage.json --result=result.json
  export PYTHONPATH="$KIRIMA_TOOLS/kirimasim-unr"
  python3 -m kirimasim_unr scan plan.json --out scan
  python3 -m kirimasim_unr analyze plan.json --out analysis --rerun-baseline \
    --native "$KIRIMA_TOOLS/kirimasim-formal-native/build/kirimasim-formal-native"
  grep -E '"(scan|verdict|reason)"' analysis/report.json
  grep -E '(valid|opcode|len|src) = ' analysis/evidence/*/native/replay/replay-1/tb.sv
)
```

kirimasim-unr prints its summary in Japanese. The words of this table stand in it in English.

| Output | How to read it |
| --- | --- |
| `MISS 1` from `scan` | A NOP with LEN 0 produced one attempt and zero hits. |
| `REACHABLE` and `WITNESS_REPLAYED` from `analyze` | UNR confirmed the original run was reproducible and replayed the checker's witness in kirimasim. The UVM count is still zero. |
| `INCONCLUSIVE` | The search could not decide, for example because it ran out of time or depth. Keep the point open. |

At the first sample our replay `tb.sv` set `valid = 1`, `opcode = 0` (NOP), `len = 13'b1000000000001` (4097) and `src = 1`. The checker may choose other values. The smallest length satisfying the condition is 4097.

This plan searches for witnesses and has no proof step. Neither `MISS` nor `INCONCLUSIVE` justifies an exclusion. If another plan proves `UNREACHABLE`, review the target mapping and check whether the assumptions exclude any behaviour allowed in the full system.

### 8.3 Add a stimulus and confirm a HIT

First run the block with `+long_nop`. Only the NOP length changes. The testbench checks that `status == OK` and that the command requests neither a data read nor a data write.

```sh
(
  set -e
  mkdir "$lab/long"
  cp rtl/cmd_dma_check.sv docs/learn/unr/tb.sv docs/learn/unr/plan.json "$lab/long/"
  cd "$lab/long"
  "$KIRIMASIM" --top=tb cmd_dma_check.sv tb.sv +long_nop --coverage=coverage.json --result=result.json
  export PYTHONPATH="$KIRIMA_TOOLS/kirimasim-unr"
  python3 -m kirimasim_unr scan plan.json --out scan
)
```

Once you see `HIT 1`, exercise the same condition in UVM. The [exercise patch](unr/add-nop.patch) adds this line to `cmd_dma_limits_vseq`, the sequence used by `t_bad_cmd`. It keeps the existing zero-length case.

```systemverilog
expect_status(OK, "NOP ignores large LEN and unaligned SRC", NOP, 4097, src + 1, 32'hffff_ffff);
```

The commands below change only a copy of the local commit in `$lab/uvm`. The address `src` is aligned, so the low three bits of `src + 1` are nonzero. A completion status other than `OK` fails the test.

```sh
(
  set -e
  git clone --local . "$lab/uvm"
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  git -C "$lab/uvm" apply --check "$PWD/docs/learn/unr/add-nop.patch"
  git -C "$lab/uvm" apply "$PWD/docs/learn/unr/add-nop.patch"
  cd "$lab/uvm"
  git diff -- tb/seq/cmd_dma_command_vseqs.svh
  python3 scripts/dv.py sim --test t_bad_cmd --seed 1 --cov --out "$lab/after"
  python3 scripts/dv.py cov-report "$lab/after" --out "$lab/after-report"
)
```

### 8.4 Confirm coverage in UVM

Compare the two reports separately because the testbench changed between builds. Check that `git status --short` still prints nothing in the original clone.

```sh
grep -F 'tb_top.u_dut.u_check.cp_unused":' "$lab/before-report/summary.json" "$lab/after-report/summary.json"
grep -E 'SCOREBOARD:|^UVM_(ERROR|FATAL) *:' "$lab/before/run.log" "$lab/after/run.log"
git status --short
```

| Measurement (UVM seed 1) | Before | After |
| --- | ---: | ---: |
| Block `tb.dut.cp_unused` | MISS (0/1) | HIT (1/1) |
| Successful samples of `tb_top.u_dut.u_check.cp_unused` in UVM | 0 | 5 (Covered) |
| Cover statements hit in UVM | 55/219 | 56/219 |
| Scoreboard completions / expected | 60/60 | 61/61 |
| `UVM_ERROR` / `UVM_FATAL` | 0 / 0 | 0 / 0 |

You added one command. The [top module](../../rtl/cmd_dma_top.sv) keeps `u_check.valid` high while a command is at the head of the queue. In this run the condition held on five rising edges. Check that the test passed and that the target count went from zero to at least one.

## 9. Constrained random verification

You can start with just the setup from step 4. Start each COPY eight bytes before a 4 KiB boundary and choose the length at random from 7, 8 and 9 bytes. Which lengths cross the boundary? Make a prediction, then compare the commands you generated with the coverage sampled at completion.

![Source offset 4088. Seven bytes leave one byte in the page, eight end at its last byte and nine use the first byte of the next page.](../diagrams/random_tutorial.svg)

### 9.1 Run the usual random test

At the template root, run `t_backpressure`. It processes 40 commands while the AXI agent inserts stalls. Stay in the same shell throughout. For another run, change `random-01` to an unused name.

```sh
lab="$PWD/work/random-01"
mkdir "$lab"
python3 scripts/dv.py sim --test t_backpressure --seed 1 --cov --out "$lab/base"
grep -F 'SCOREBOARD:' "$lab/base/run.log"
```

Look for `expected 40 completed 40`. The [command class](../../tb/env/cmd_dma_item.svh) declares random fields with `rand` and gives their allowed values and weights in `constraint` blocks. The usual test can generate NOP, COPY, FILL and CRC.

### 9.2 Add constraints for this test alone

Apply the [exercise patch](random/boundary-copy.patch) to a local clone. It changes command generation in [cmd_dma_backpressure_vseq](../../tb/seq/cmd_dma_command_vseqs.svh). It keeps the AXI stall settings and the checks on the data transferred.

```sh
git clone --local . "$lab/uvm"
git -C "$lab/uvm" apply --check "$PWD/docs/learn/random/boundary-copy.patch"
git -C "$lab/uvm" apply "$PWD/docs/learn/random/boundary-copy.patch"
git --no-pager -C "$lab/uvm" diff -- tb/seq/cmd_dma_command_vseqs.svh
```

Here is the key part of the patch. The constraints in `randomize() with` apply to this call alone.

```systemverilog
cmd_dma_item t = cmd_dma_item::type_id::create("command");
int queue_index = n % cfg.num_sq;
must(t.randomize() with {
  sq == local::queue_index;
  opcode == COPY;
  len inside {7, 8, 9};
  src_line == 511;
  dst_line inside {[0:510]};
});
t.src = host.place(8 * t.src_line);
t.dst = host.place(8 * t.dst_line);
`uvm_info("BOUNDARY", t.convert2string(), UVM_LOW)
```

| Constraint | What stays fixed and what varies |
| --- | --- |
| `sq == local::queue_index` | Use the submission queue selected by the loop. In the default configuration it alternates between 0 and 1. |
| `opcode == COPY` | Issue 40 copies. |
| `len inside {7, 8, 9}` | Choose one of three lengths. Values can repeat. The counts need not be equal. |
| `src_line == 511` | Each unit is eight bytes, placing the source at byte 4088 of the page. |
| `dst_line inside {[0:510]}` | Choose a random destination offset in units of eight bytes. Even at the largest offset, 4080, nine bytes fit in the page. |

[host.place](../../tb/env/cmd_dma_host.svh) allocates separate regions for each command. Only the low 12 bits of the source address are fixed. [must](../../tb/seq/cmd_dma_base_vseq.svh) stops the test if randomization fails.

### 9.3 Change the seed and then repeat the first run

```sh
(
  set -e
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  cd "$lab/uvm"
  python3 scripts/dv.py sim --test t_backpressure --seed 1 --cov --out "$lab/seed1"
  python3 scripts/dv.py sim --test t_backpressure --seed 2 --cov --out "$lab/seed2"
  python3 scripts/dv.py sim --test t_backpressure --seed 1 --cov --out "$lab/repeat"
)
```

Inspect the lengths and addresses in the `[BOUNDARY]` lines. The [comparison script](random/check.py) checks completion records in `perf.json` against the [coverpoints](../../tb/env/cmd_dma_coverage.svh) in `coverage.json`.

```sh
grep -F '[BOUNDARY] SQ' "$lab/seed1/run.log" | head -n 3
grep -E 'SCOREBOARD:|^UVM_(ERROR|FATAL) *:' "$lab/seed1/run.log"
python3 docs/learn/random/check.py "$lab"
git status --short
```

Here are excerpts from the first three commands generated with seed 1. Addresses are in hexadecimal.

```text
LEN 8 SRC 55800ff8 DST b4002588
LEN 7 SRC 69804ff8 DST e7206838
LEN 9 SRC d7808ff8 DST 18c0ae98
```

### 9.4 Check how often you reached the target

The length columns count copies. SRC and DST count copies that cross a 4 KiB boundary at the source and destination respectively.

| Run | COPY | 7 bytes | 8 bytes | 9 bytes | SRC | DST | `cg_cmd` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Original, seed 1 | 6 | 0 | 2 | 0 | 0 | 0 | 72/127 |
| Focused, seed 1 | 40 | 20 | 7 | 13 | 13 | 0 | 23/127 |
| Focused, seed 2 | 40 | 12 | 12 | 16 | 16 | 0 | 23/127 |
| Repeat seed 1 | 40 | 20 | 7 | 13 | 13 | 0 | 23/127 |

A copy hits `cp_src_crosses[1]` when the source offset plus the length exceeds 4096. Eight bytes bring the sum to exactly 4096, with the last byte at offset 4095. Only nine bytes reach the next page, so the 9-byte and SRC columns agree in the constrained runs.

All four runs completed 40 commands with zero `UVM_ERROR` and `UVM_FATAL` messages. The line `Seed 1 repeated` confirms that the build digest, the displayed fields of all 40 generated commands and the completion records matched across the two runs with seed 1. To reproduce a run, keep the test name, seed, sources, tool versions and options the same.

The focused test exercised source boundary crossings more often. Restricting the opcodes and lengths reduced the number of bins hit across `cg_cmd`. Keep the broad test alongside the focused one. [Chapter 7](07-random.md) explores what changes when you adjust the weights on lengths.

### 9.5 Try conflicting constraints (optional)

In the exercise copy, open `$lab/uvm/tb/seq/cmd_dma_command_vseqs.svh`. Add `len == 64;` immediately after `len inside {7, 8, 9};` and rerun the test.

```sh
(
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  cd "$lab/uvm" || exit 1
  python3 scripts/dv.py sim --test t_backpressure --seed 1 --cov --out "$lab/conflict"
)
```

This step alone should report `FAIL` with exit code 1. No length satisfies both constraints, so `randomize()` returns 0 and the log shows a `UVM_FATAL` with ID `[RANDOMIZE]`. Inspect `$lab/conflict/run.log`. Remove the added line to restore the constraints from step 9.3.

## 10. Find which property a missed case breaks

In step 8, UNR reached a missed cover and the design was right. A bug can hide in exactly such a case: no test tried it, so no test failed. This step answers three questions about a missed case that can be reached. Which inputs lead to it, at which sample does something go wrong, and which property breaks?

[kirimasim-formal-tests](https://github.com/kurochan001/kirimasim-formal-tests) asks these questions about small circuits of its own and compares both checkers with a reference model in Python. It does not read your design. Use it in step 10.2 to learn how to read a counterexample. Then ask the same of the register block of cmd_dma, replay the answer in kirimasim, look at it in Surfer and turn it into a UVM test.

The case here is a race. Software writes 1 to clear `INT_STATUS.CMD_ERR`, and the next error arrives in the same cycle. The [specification](../dut/cmd_dma_spec.docx), section 4.1, wants the bit to be 1 afterwards. With a 0, the second error leaves no trace in this bit.

![The missed case at sample 1 and the broken property at sample 2, with the bit in the right design and with the bug](../diagrams/missed_tutorial.svg)

### 10.1 Find a missed cover that can be reached

You need the environment from step 4, the sources from step 5, the checkers from step 7.1 and kirimasim-unr from step 8.1. Start at the root of the template and use one shell for the whole step. For another run, replace `miss-01` with an unused name.

```sh
lab="$PWD/work/miss-01"
mkdir "$lab"
python3 scripts/dv.py sim --test t_bad_cmd --seed 1 --cov --out "$lab/before"
python3 scripts/dv.py cov-report "$lab/before" --out "$lab/before-report"
python3 scripts/dv.py unr --block cmd_dma_regs --coverage "$lab/before-report" --out "$lab/unr"
grep -F 'cp_int_status_cmd_err_both":' "$lab/before-report/summary.json"
grep -F 'cp_int_status_cmd_err_both:' "$lab/unr/unr.md"
```

`t_bad_cmd` passes, and its report counts 0 for the cover `cp_int_status_cmd_err_both`. `dv.py unr` answers `6 REACHABLE` for the six covers of this kind in the block. The line in `unr.md` gives the inputs: at sample 1 `paddr` is 0x10 (`INT_STATUS`), `pwdata` is 0x2 (the bit `CMD_ERR`), and `int_status_cmd_err_set_i` is 1.

So the cover is missed but not unreachable, and you must not exclude it. `REACHABLE` says that the case can happen. It does not say that the design does the right thing when it happens.

The regression has a test for this case, `t_w1c_race`. Until step 10.5, imagine that nobody has written it yet.

### 10.2 Read a counterexample on a small circuit

Fetch the suite once.

```sh
git clone https://github.com/kurochan001/kirimasim-formal-tests.git \
  "$KIRIMA_TOOLS/kirimasim-formal-tests"
git -C "$KIRIMA_TOOLS/kirimasim-formal-tests" checkout --detach 73d35811f56f106fc073ca4b3f0bcadf8b6dc090
```

Its circuit [irq.sv](https://github.com/kurochan001/kirimasim-formal-tests/blob/73d35811f56f106fc073ca4b3f0bcadf8b6dc090/rtl/irq.sv) has the same race in three inputs and one bit. `irq_ok` is the right circuit. In `irq_bug` the clear wins over the event. The first command prints what the reference model expects, without a checker. The second runs both checkers and replays each counterexample in kirimasim. The third checks the saved results once more.

```sh
(
  set -e
  export INFORMAL="$KIRIMA_TOOLS/kirimasim-formal/target/release/kirimasim-formal"
  export NATIVE="$KIRIMA_TOOLS/kirimasim-formal-native/build/kirimasim-formal-native"
  cd "$KIRIMA_TOOLS/kirimasim-formal-tests"
  python3 run.py --depths 2..3 --plan | grep -E '^(case|irq_ok|irq_bug) '
  ./check.sh "$lab/suite"
  python3 audit_results.py initial "$lab/suite"
)
```

```text
case            depth  status          first sample per property
irq_ok            2    BOUNDED_SAFE    cp_both=1
irq_ok            3    BOUNDED_SAFE    cp_both=1
irq_bug           2    BOUNDED_SAFE    cp_both=1
irq_bug           3    FAILED          ap_set=2 cp_both=1
```

The last lines should say `42/42 expectations met` and `"replay_pairs": 6`. A `FAILED` that the model expects counts as met.

| In the table | What it tells you |
| --- | --- |
| `cp_both=1` | The cover is reached at sample 1, in the right circuit and in the faulty one. Reaching it does not show the bug. |
| `ap_set=2` | The property `ap_set` breaks at sample 2, one sample later. |
| `irq_bug` with depth 2 is `BOUNDED_SAFE` | Samples 0 and 1 alone do not show the bug. The result holds for the depth that was searched, and no further. |

Samples count from 0, so sample 2 is the third rising edge of the clock. Now print the inputs of the counterexample. [trace.py](missed/trace.py) reads the waveform and the log of a replay, and shows the values just before each rising edge.

```sh
python3 docs/learn/missed/trace.py "$lab/suite/irq_bug-d3/native/mutant" rst_n event_i w1c pending
python3 docs/learn/missed/trace.py "$lab/suite/irq_bug-d3/native/control" rst_n event_i w1c pending
```

```text
sample     ns  rst_n  event_i  w1c  pending  breaks
     0      5      0        0    0        x  -
     1     15      1        1    1        0  -
     2     25      0        0    0        0  ap_set
```

`mutant` is the faulty circuit and `control` the right one with the same inputs. There `pending` is 1 at sample 2 and nothing breaks. Before the first edge the replay has not reset the bit yet, hence the `x`.

### 10.3 Ask the same of the register block

The register block has the same parts under other names.

| In `irq.sv` | In [cmd_dma_regs.sv](../../rtl/regs/cmd_dma_regs.sv) |
| --- | --- |
| `event_i` | `int_status_cmd_err_set_i` |
| `w1c` | A write with `paddr` = 0x10 and `pwdata[1]` = 1 |
| `pending` | `int_status_cmd_err_o` |
| `cp_both` | `cp_int_status_cmd_err_both` |
| `ap_set` | `ap_int_status_cmd_err_set` |
| `irq_bug` | [regs_write_wins.patch](../../mutants/regs_write_wins.patch) |

First run the test of step 10.1 on a copy with this bug.

```sh
(
  set -e
  git clone --local . "$lab/bug"
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  cd "$lab/bug"
  git apply mutants/regs_write_wins.patch
  python3 scripts/dv.py sim --test t_bad_cmd --seed 1 --out "$lab/bug-bad-cmd"
)
```

It passes. The test does not reach the case, so it cannot see the bug. Now let the checkers look for it.

```sh
python3 scripts/mutate.py --formal --only regs_write_wins --out "$lab/formal"
replay="$lab/formal/regs_write_wins/out/cmd_dma_regs/replay_ap_int_status_cmd_err_set"
head -n 17 "$replay/counterexample.txt"
```

```text
detected  regs_write_wins          ap_int_status_cmd_err_set at sample 2 with kirimasim-formal, and in the replay
1 of 1 mutants give a counterexample that the simulation confirms
ap_int_status_cmd_err_set breaks at sample 2: rising edge 3 of the clock, at 25 ns.
Values are hexadecimal, read just before the edge.
design.sv:356: ap_int_status_cmd_err_set: assert property (@(posedge clk) rst_n && int_status_cmd_err_set_i |=> !rst_n || int_status_cmd_err_o);

sample                               0    1         2
ns                                   5   15        25
property
  rst_n                              0    1         1
  int_status_cmd_err_set_i           0    1         0
  int_status_cmd_err_o               0    0         0
inputs
  paddr                              0   10         0
  psel                               0    1         0
  penable                            0    1         0
  pwrite                             0    1         0
  pwdata                             0    2         0
  pstrb                              0    f         0
```

The replay wrote this table beside its waveform. The rest of the file has the other signals of the block. The table answers the three questions.

| Question | Answer |
| --- | --- |
| Which inputs? | At sample 1 an error arrives while software writes 0x2 to address 0x10. |
| At which sample? | Sample 2, the third rising edge, at 25 ns. |
| Which property? | `ap_int_status_cmd_err_set`: after an error, the bit is 1. |

Only kirimasim-formal is named, because kirimasim-formal-native does not accept this block. The replay in kirimasim is the second opinion. The checker may choose other values for the inputs that do not matter.

### 10.4 Replay it in kirimasim and open the waveform in Surfer

`mutate.py` has replayed the counterexample already. Do it once by hand, with the faulty block and with the right one. `stimulus.sv` drives the inputs of the counterexample, and `design.sv` is the block.

```sh
(
  set -e
  mkdir "$lab/wave" "$lab/wave/bug" "$lab/wave/right"
  cp "$replay/design.sv" "$replay/stimulus.sv" "$lab/wave/bug/"
  cp "$replay/stimulus.sv" "$lab/wave/right/"
  cp rtl/regs/cmd_dma_regs.sv "$lab/wave/right/design.sv"
  for design in bug right; do
    cd "$lab/wave/$design"
    code=0
    "$KIRIMASIM" --timescale=1ns/1ps --state=4 --top=kf_tb --fail-on-error \
      -Wno-unconnected-output-port --wave=replay.vcd design.sv stimulus.sv > sim.log 2>&1 || code=$?
    echo "$design: exit code $code"
    grep 'Assertion failed' sim.log || true
  done
)
```

```text
bug: exit code 1
design.sv:356: error: Assertion failed [kf_tb.dut @ 25000ps]
right: exit code 0
```

Exit code 1 is the expected result for `bug`. Line 356 of `design.sv` is `ap_int_status_cmd_err_set`.

[Surfer](https://surfer-project.org/) is an open-source waveform viewer (EUPL-1.2). On macOS, install it with `brew install surfer`. For Linux, take the program from its [releases](https://gitlab.com/surfer-project/surfer/-/releases). We used version 0.7.0. Any other viewer that reads VCD will do, but the command file `view.sucl` is for Surfer. The replay in step 10.3 wrote it.

```sh
surfer --version
surfer -c "$replay/view.sucl" "$lab/wave/bug/replay.vcd"
surfer -c "$replay/view.sucl" "$lab/wave/right/replay.vcd"
```

Each command opens a window and returns when you close it. The command file adds the signals of `counterexample.txt` in the same groups, shows the whole run and puts the cursor at 24 ns, just before the third rising edge. It fits both waveforms, because the signals have the same names. Compare the two windows with the figure at the start of this step.

| Time | What to look at | `bug` | `right` |
| --- | --- | --- | --- |
| 10 to 20 ns | `int_status_cmd_err_set_i`, `psel`, `penable` and `pwrite` are 1, `paddr` is 0x10, `pwdata` is 0x2 | The same | The same |
| 15 ns | `int_status_cmd_err_o` at the second rising edge | Stays 0 | Becomes 1 |
| 24 ns, the cursor | `int_status_cmd_err_o` | 0 | 1 |

The waveform has no signal for the assertion. Its time is in `sim.log`: 25000 ps is the third rising edge, which reads the value at the cursor. Without a display, for example over SSH, read `counterexample.txt` instead.

### 10.5 Turn the counterexample into a UVM test

The counterexample drives one block alone. To close the hole, the whole design has to reach the case, and the test has to check the bit. `t_w1c_race` does both: its [sequence](../../tb/seq/cmd_dma_race_vseqs.svh) holds an answer of the bus back until the error and the write to `INT_STATUS` meet in one cycle. Run it on the copy with the bug and on the original.

```sh
(
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  cd "$lab/bug" || exit 1
  python3 scripts/dv.py sim --test t_w1c_race --seed 1 --out "$lab/bug-race"
)
python3 scripts/dv.py sim --test t_w1c_race --seed 1 --cov --out "$lab/after"
python3 scripts/dv.py cov-report "$lab/after" --out "$lab/after-report"
grep -m 1 'Assertion failed' "$lab/bug-race/run.log"
grep -m 1 'REG_VALUE' "$lab/bug-race/run.log"
grep -F 'cp_int_status_cmd_err_both":' "$lab/before-report/summary.json" "$lab/after-report/summary.json"
git status --short
```

The first run has to report `FAIL`, and the second `pass`. The first message in the log of the failing run names line 356 of `cmd_dma_regs.sv`. This is the property of step 10.3, now broken in the whole design. The check of the register follows: `INT_STATUS` lacks the bit 0x2. `git status --short` prints nothing, because the bug is only in the copy.

| Seed 1 | `t_bad_cmd` | `t_w1c_race` |
| --- | --- | --- |
| Samples of `cp_int_status_cmd_err_both` in the original | 0 | 2 |
| Result on the original | Pass | Pass |
| Result with the bug | Pass | Fail |

A cover that goes from 0 to 2 shows that the case was reached. That the test fails with the bug shows that it was checked as well. You want both.

For your own design, write the property first: it says what is right in the missed case. Then `dv.py formal` looks for inputs that break it, and shows the same table and the command for Surfer. See the [guide to UNR](../guide/unr.md) and [chapter 10](10-formal.md).

## Resume in a new terminal

Return to `kirima-lab/kirimasim-uvm-template` and run this block before returning to step 4, 7, 8, 9 or 10. You can reuse the clone and the downloads.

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
| UNR cannot match the target | Check file order and options in steps 8.2 and 8.3. The `source` in `plan.json` gives the index into `sources` in `coverage.json`, then the line and column. Use the single block run here. |
| `unrecognized subcommand` in the `informal.log` files of step 10.2 | `INFORMAL` has to name the program `kirimasim-formal`, not `informal`. The build in step 7.1 makes both in `target/release`. |
| Surfer opens without signals | Check that `view.sucl` and `replay.vcd` belong to the same block. The names in the command file start with `kf_tb.dut`. |
| A regression or formal check says `exists already` | Choose an unused name for `--out`. Only `sim` and `cov-report` replace an earlier result. Update the paths in subsequent commands, including `grep` and `replay`, to match. |

We ran these steps from a fresh clone on Linux x86-64 on 2026-12-22. Steps 7 and 8 reused checkers built from the pinned commits. Two [readers](../notes/m9-reader-test.md) ran all steps from fresh clones on macOS arm64 on 2026-12-23, with the checkers already built and without opening Surfer. Step 10 has not been run on Linux.
