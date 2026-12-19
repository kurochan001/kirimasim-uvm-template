# Trials of 2026-12-19

[日本語](README.ja.md) · This English text is the main version; where the two differ, this text holds.

Three small trials, run before the plan was written, to see whether kirimasim can carry the environment of [the plan](../../PLAN.md). They are records, not parts of the template. M0 redoes them with UVM 2020.3.2.

## Environment

- Ubuntu 24.04.5 LTS, x86-64, 2 vCPUs, glibc 2.39
- kirimasim 0.6.2, the Linux x86-64 release archive (`kirimasim --version`: commit `e5be7a7c9d8d`, built with GNU 13.3.0). The archive's SHA-256 matched the release's SHA256SUMS
- gcc 13.3.0, Python 3.13.18
- UVM: tag `2020.3.1` (`78c06547`) of `accellera-official/uvm-core` on GitHub. accellera.org, which serves 2020.3.2, could not be reached from the working environment

In the commands, `KIRIMASIM` is the kirimasim executable, `UVM_HOME` the UVM library, and `WORK` a new empty directory.

## bind_dpi: bind, SVA, DPI-C and coverage

```sh
cd bind_dpi
gcc -shared -fPIC -o "$WORK/libref.so" ref.c
"$KIRIMASIM" --top=tb -sv_lib "$WORK/libref" dut.sv chk.sv tb.sv \
  --coverage="$WORK/cov.json" --code-coverage=line,branch,toggle --result="$WORK/res.json"
```

- Standard output had `crc32c=e3069283` (the CRC-32C check value of "123456789") and `cov=100.0`. Exit code 0.
- The coverage file's `directives` held `tb.dut.u_chk.c_all` with 51 attempts and 0 successes. The checker attached by `bind` was in the design, and its cover was counted.
- The coverage file's `code` held line, branch and toggle points.

## uvm_ral: a minimal UVM environment with a register model

```sh
cd uvm_ral
"$KIRIMASIM" --timescale=1ns/1ps --top=tb +incdir+"$UVM_HOME/src" -DUVM_NO_DPI \
  "$UVM_HOME/src/uvm_pkg.sv" dut.sv tb.sv
```

- `uvm_reg_hw_reset_seq`, `write`, `mirror(UVM_CHECK)`, `read` and `uvm_reg_predictor` ran.
- `thr=1234 st=UVM_IS_OK`. UVM_ERROR 0, UVM_FATAL 0, UVM_WARNING 2 (`NO_DPI_USED` and `NO_VISIT_CHECK`, both from `UVM_NO_DPI`). Finish at 205 ns.
- Wall time 0.8 s.

## randomize: constrained randomization and a class covergroup

```sh
cd randomize
"$KIRIMASIM" --top=tb t.sv --seed=7
```

- `ok=1`: all 200 results met the constraints.
- `cov=81.5`: corrected after the review. Per bin (rerun with `--coverage`): READ 48, WRITE 55, FLUSH 97 times; lengths 0 (FLUSH) 97, 1 to 64 only 2, 65 to 4095 101 times. The cross hit 4 of its 9 bins. Besides the 4 bins that the constraints make impossible, READ with a length of 1 to 64 was possible but never produced. The two coverpoints at 100% and the cross at 4/9, weighted equally, give 81.5%.
- `len` is 12 bits, so this trial never makes 4096, although the constraint allows it. cmd_dma needs a length field of at least 13 bits.
- Wall time 3.9 s at seed 1 and 4.0 s at seed 7, about 20 ms per `randomize()`.

## Errors met on the way

These were mistakes in the first drafts of the trials, kept as lessons for the coding rules of the plan (section 7.8):

- `int unsigned c = 32'hFFFFFFFF;` inside an `initial` block is an error under slang's `-Wexplicit-static`. Write `automatic`.
- `small` is a keyword and cannot name a bin.
- `%08h` gives a warning that the `0` flag with `%h` is not in IEEE 1800-2023.

## Checks after the review

A review of plan 0.2 led to three more runs on the same environment ([review record](../review-2026-12-19.md)).

- Test selection without DPI: in a copy of `uvm_ral/tb.sv`, a second test class `t_other` was added and `run_test("t_regs")` became `run_test()`. With `-DUVM_NO_DPI`, `+UVM_TESTNAME=t_regs` and `+UVM_TESTNAME=t_other` each printed `Running test <name>` for the named test and ran it, both from source and from a SIR saved with `--dump-sir=1` and run with `--load-sir`. From source, UVM printed `NO_DPI_TSTNAME`: without DPI it reads the plusarg with `$value$plusargs`.
- Saved SIR with DPI-C: `bind_dpi` saved with `--dump-sir=1` and run with `--load-sir=<file> -sv_lib "$WORK/libref"` printed `crc32c=e3069283` and `cov=100.0`, exit code 0. Only a scalar function was tried.
- Code coverage of a bound checker: `bind_dpi` with `--code-coverage=line,branch,toggle --coverage-scope=tb.dut` counted the DUT `tb.dut` (11 lines, 8 branch points, 24 toggle points) and also the checker `tb.dut.u_chk` (3 lines, 20 toggle points).

## Checks for the review of plan 0.4

A review of plan 0.4 led to more runs on the same environment ([review record](../review-2026-12-19-plan-0.4.md)). Two of them have sources here: `covergroup_merge/` and `crc_miter/`.

### UVM's DPI, verbosity, time limit

```sh
cd uvm_ral
"$KIRIMASIM" --timescale=1ns/1ps --top=tb +incdir+"$UVM_HOME/src" --uvm-dpi \
  "$UVM_HOME/src/uvm_pkg.sv" dut.sv tb.sv
```

- Without `-DUVM_NO_DPI` and with `--uvm-dpi`: `thr=1234 st=UVM_IS_OK`, UVM_WARNING 0, UVM_ERROR 0, UVM_FATAL 0, exit code 0. No C compiler step was needed.
- The copy with two tests (see "Checks after the review") also ran with `--uvm-dpi`, from source and from saved SIR, and `+UVM_TESTNAME` chose the test.
- Three runs of each condition took 0.66 to 0.88 s with `--uvm-dpi` and 0.71 to 0.77 s with `-DUVM_NO_DPI`. The difference is within the noise of the machine.
- With `-DUVM_NO_DPI` and `+UVM_VERBOSITY=UVM_NONE`, the summary counted 2 UVM_INFO instead of 7, and the test's own line was gone.
- With `-DUVM_NO_DPI --max-time=100ns --result=<file>`: exit code 4, and the result file's `end.reason` was `time_limit` at 100 ns.
- With `-DUVM_NO_DPI --fail-on-error --result=<file>`: exit code 0, `end.reason` `finish` at 205 ns. The result file's `reports` were all 0, also for `info`: UVM's messages are not counted there.

### covergroup_merge: how merged coverage matches instances

`t.sv` has two classes, each with a covergroup. Plusargs change the order and the number of the objects: `+swap` constructs the two in the other order, `+extra` constructs one more `mon_a` first, and `+hi` samples the other values.

```sh
cd covergroup_merge
"$KIRIMASIM" --top=tb t.sv --coverage="$WORK/base.json"
"$KIRIMASIM" --top=tb t.sv --coverage="$WORK/same.json" +hi
"$KIRIMASIM" --top=tb t.sv --coverage="$WORK/swap.json" +swap +hi
"$KIRIMASIM" --top=tb t.sv --coverage="$WORK/extra.json" +extra +hi
python3 "$KIRIMASIM_SRC/tools/merge_coverage.py" -o "$WORK/m.json" "$WORK/base.json" "$WORK/extra.json"
```

`KIRIMASIM_SRC` is kirimasim's source at `v0.6.2`. The release archive holds `bin/kirimasim`, `include/svdpi.h`, the examples and the licence files, and no `tools/`.

- An instance has an ID of five integers. For the same type, only the last one differs, and it follows the order of construction. The `type` (`mon_a::cg`) is in the file, but the merge uses the ID.
- base + same: `mon_a::cg` 100%, `mon_b::cg` 50%. Correct.
- base + swap: the same. The order between different types does not matter.
- base + extra: the merge succeeded with exit code 0 and gave two `mon_a::cg` instances at 50% each. The monitor `a` saw 0 in one run and 1 in the other, but its hits went to two instances, because `a` was the first `mon_a` in one run and the second in the other.

### crc_miter: can a solver prove the CRC equivalence?

`crc_miter.py` builds CRC-32C twice with Z3's Python package: bit by bit, and as XOR equations from masks over GF(2). It asks whether the two can differ, for a growing number of data bits, with a time limit per query.

```sh
python3 -m venv "$WORK/venv" && "$WORK/venv/bin/pip" install z3-solver
"$WORK/venv/bin/python" crc_miter/crc_miter.py 60
```

- z3-solver 5.5.0.0 (MIT, by its package metadata). It is not a dependency of this repository.
- 8 data bits: `unsat` (equal) in 0.03 s. 16 bits: `unsat` in 11.5 s and 10.7 s in two runs. 24 bits: `unknown` at the 60 s limit. The script stops at the first width that does not finish.
- A planted fault (one output bit inverted) at 8 bits: `sat` in 0.01 s.
- This is not a run of kirimasim-formal-native or kirimasim-formal. Their encodings and limits differ, so M2 measures the miter on them.
