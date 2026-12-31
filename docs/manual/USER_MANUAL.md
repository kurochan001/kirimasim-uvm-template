# User manual

[日本語](USER_MANUAL.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.

This manual covers every command, from a new project to the sign-off record. The figures and the names of tests, such as `t_smoke`, are those of the example `cmd_dma`. In a project made from the template, yours stand in their place. `--help` after a command lists all of its options. The manual explains the ones that you need most.

To try the supplied example first, follow the [tutorial from a fresh clone](../learn/00-run-template.md). It introduces each tool as you need it.

## The commands at a glance

Run every command from the top of the repository. The column Needs names what the command needs beside Python.

| Task | Command | Needs | Writes |
| --- | --- | --- | --- |
| [Make a project from a copy](#make-a-project-from-a-copy) | `dv.py init --name <name>` | Git | With `--apply`: the files of the project |
| [Make a project in a new directory](#make-a-project-in-a-new-directory) | `dv.py create --name <name> --output <directory>` | Git | With `--apply`: the new directory |
| [Compare the tools with the pins](#check-the-versions) | `dv.py doctor` | - | Nothing |
| [Fetch UVM](#fetch-uvm) | `dv.py fetch-uvm` | The network, or `--archive` | `third_party/uvm/` |
| [Extract a specification](#extract-a-specification) | `dv.py vplan extract <docx>` | - | `vplan/spec.txt`, `vplan/spec.json` |
| [Generate the register files](#generate-the-register-files) | `gen_regs.py <toml>` | - | RTL, model, header, table |
| [Generate the CRC modules](#generate-the-crc-modules) of the example | `gen_crc.py` | - | `rtl/crc/` |
| [Assess the blocks](#assess-the-blocks) | `dv.py assess` | kirimasim | `work/assess/` |
| [Start a workbook](#start-a-table) | `dv.py vplan template` | openpyxl | The workbook |
| [Write the rows of the registers](#start-a-table) | `dv.py vplan registers` | openpyxl | Rows of the item table |
| [Write the sources of the plan](#start-a-plan) | `dv.py vplan sources` | openpyxl | The sheet `overview` |
| [Copy the assessment into the plan](#start-a-plan) | `dv.py vplan assess` | openpyxl | The sheet `strategy` |
| [Check the workbooks](#check-the-table) | `dv.py vplan check` | openpyxl, kirimasim-regress | Nothing |
| [See what a new specification changes](#take-in-a-new-version-of-the-specification) | `dv.py vplan diff <docx>` | openpyxl | With `--mark`: the status of the rows |
| [Write the copies of the workbooks](#write-the-toml-copies) | `dv.py vplan export` | openpyxl, kirimasim-regress | The TOML files in `vplan/` |
| [Get a workbook back from its copy](#get-a-workbook-back) | `dv.py vplan restore <copy> --out <workbook>` | openpyxl | The workbook |
| [Build the testbench alone](#run-a-test) | `dv.py build` | kirimasim, UVM, a C++ compiler | `work/build/` |
| [Run a test](#run-a-test) | `dv.py sim --test <name>` | kirimasim, UVM, a C++ compiler | `work/sim/<test>-<seed>/` |
| [Run a regression](#run-a-regression) | `dv.py regress --tag <tag> --out <directory>` | The same, openpyxl, kirimasim-regress and the sources of kirimasim | The directory of `--out` |
| [Get the waveforms of the failures](#get-the-waveforms-of-the-failures) | `dv.py regress --wave-rerun ...` | The same | `waves.fst` of each failed job |
| [Run every row with new seeds](#run-the-nightly-regression) | `dv.py regress --tag nightly --out <directory>` | The same, and both formal checkers | The directory of `--out` |
| [Add the coverage of runs](#run-a-regression) | `dv.py cov-report <directory>` | kirimasim, UVM and the sources of kirimasim | `work/coverage/` |
| [See what a run measured](#measure-the-performance) | `dv.py perf <directory>` | - | Nothing |
| [Judge a run that you started yourself](#judge-a-run) | `verdict.py` | - | Nothing |
| [Add a regression to the plan](#add-the-results-of-a-regression) | `dv.py vplan progress <directory>` | openpyxl, kirimasim-regress | A row of the sheet `progress` |
| [Write the sign-off record](#write-the-sign-off-record) | `dv.py signoff --regression <directory> --out <record>` | openpyxl, kirimasim-regress | The record, in English and Japanese |
| [Compare the figures of a report](#compare-the-figures-of-a-report) | `dv.py figures <report>` | - | Nothing |
| [Start an agent for a new bus](#start-an-agent-for-a-new-bus) | `new_agent.py <name>` | - | The agent and its two tests |
| [Simulate the parts](#simulate-the-parts) | `tests/sims/run.py` | kirimasim, C++ for DPI-C and UVM for some | The directory of `--out` |
| [Check with planted bugs](#check-with-planted-bugs) | `mutate.py` | kirimasim, the command `patch`, and for some UVM and kirimasim-regress | The directory of `--out` |
| [Check the formal targets](#check-the-formal-targets) | `dv.py formal` | kirimasim and both formal checkers | The directory of `--out` |
| [Ask about the missed points](#ask-about-the-missed-points) | `dv.py unr` | kirimasim, kirimasim-unr and both formal checkers. For proofs also the checkers of certificates | The directory of `--out` |
| [Run every check](#run-every-check) | `tools/local_ci.py` | All of the above | `work/` |

The scripts without a directory are in `scripts/`. `dv.py` and `local_ci.py` use these exit codes:

| Exit code | `dv.py` | `tools/local_ci.py` |
| --- | --- | --- |
| 0 | Done, and nothing is wrong | No check failed. Read what was not run |
| 1 | It found a problem: a test that failed, an error in a workbook, a difference | A check failed |
| 2 | An option is unknown or missing. A name that does not exist, such as that of a test, gives 1 | The command line is wrong |
| 3 | A part was not run, because a tool is missing. This is not a pass | - |
| 4 | `dv.py formal` alone: no block has the key `formal`, so there is nothing to check | - |

How long the longer commands took on 2026-12-23. The Mac has Apple silicon. The PC has 16 cores and runs Ubuntu 24.04 under WSL 2, and other programs were busy there at the same time. A dash means not measured:

| Command | Mac | PC with WSL 2 |
| --- | --- | --- |
| The first build of the testbench, with one test | Under a minute | 10 seconds |
| `dv.py regress --tag smoke` | 16 seconds | 26 seconds |
| `tests/sims/run.py` | 12 seconds | 24 seconds |
| `dv.py formal`, all 15 targets | 3 to 5 minutes | 3 minutes 5 seconds, with 14 targets |
| `dv.py regress --tag functional --evidence --formal` | 14 to 20 minutes, with 18 jobs | 32 minutes, with 10 jobs |
| `dv.py regress --tag nightly`, with 10 or 12 jobs | 12 to 26 minutes | - |

The [guide to dv.py](../guide/dv-py.md) shows what each command does inside: the scripts it calls, the tools it starts, the files it reads and writes, and where each exit code comes from.

## GNU Make shortcuts

Run `make help` at the repository root to see the shortcuts. They call `scripts/dv.py` and use its build cache, logs and verdicts. You can switch between the two ways of running a test. Python commands work without Make. Projects made with `init` or `create` keep the Makefile. Use the build and test names from your own `tb/sim.toml`.

| GNU Make | Equivalent command |
| --- | --- |
| `make fetch-uvm` | `python3 scripts/dv.py fetch-uvm` |
| `make fetch-uvm UVM=kirima` | `python3 scripts/dv.py fetch-uvm --uvm kirima` |
| `make doctor` | `python3 scripts/dv.py doctor` |
| `make build` | `python3 scripts/dv.py build` |
| `make build BUILD=cmd_dma COV=1` | `python3 scripts/dv.py build --name cmd_dma --cov` |
| `make run TEST=t_smoke` | `python3 scripts/dv.py sim --test t_smoke` |
| `make sim TEST=t_smoke SEED=2 WAVES=1 COV=1 OUT=work/second` | `python3 scripts/dv.py sim --test t_smoke --seed 2 --waves --cov --out work/second` |
| `make perf DIR=work/second` | `python3 scripts/dv.py perf work/second` |
| `make cov-report DIR=work/second` | `python3 scripts/dv.py cov-report work/second` |
| `make regress TAG=smoke JOBS=2 OUT=work/smoke-01` | `python3 scripts/dv.py regress --tag smoke --jobs 2 --out work/smoke-01` |
| `make regress TAG=smoke WAVE_RERUN=1 OUT=work/smoke-02` | `python3 scripts/dv.py regress --tag smoke --out work/smoke-02 --wave-rerun` |

- `run` and `sim` require `TEST`. They build as needed. The seed defaults to 1 unless `SYNC_RANDOM=1` draws a fresh one. To keep a previous run, select a different `OUT`.
- Flags such as `WAVES` and `COV` take 1 to turn them on and 0 to turn them off. They are off by default.
- `regress` takes a single tag, by default `smoke`. You can write `LIST` in place of `TAG`. The default output is `work/regress/<tag>`. Give each repeat a fresh `OUT`. Use `JOBS` for the number of parallel simulations.
- Use `make -n run TEST=t_smoke` to preview the command. Set `PYTHON=.venv/bin/python` to choose an interpreter. When `dv.py` fails, Make also fails. Call Python directly if you need its exact exit code or other options.

## Set up

### What you need

- Linux x86-64 with glibc 2.38 or later, or macOS 14 or later on Apple silicon.
- Python 3.12 or later.
- Git, and the `gh` command or a browser for the downloads.
- A C++ compiler named `c++`, or one named by the environment variable `CXX`. It builds the [DPI-C](../GLOSSARY.md#dpi-c) libraries.

[tools.lock.json](../../tools.lock.json) has the version of every tool.

You do not need all of it at once. This table says what each kind of work needs beside Python, so that you can begin with the first rows:

| Work | openpyxl | kirimasim | UVM and C++ | kirimasim-regress | Sources of kirimasim | Formal checkers | kirimasim-unr |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Generate the register files, extract a specification | - | - | - | - | - | - | - |
| Fill in the workbooks | yes | - | - | - | - | - | - |
| Check and export the workbooks, write a sign-off record | yes | - | - | yes | - | - | - |
| Assess the blocks | - | yes | - | - | - | - | - |
| Run a test | - | yes | yes | - | - | - | - |
| Run a regression | yes | yes | yes | yes | yes | - | - |
| Run the nightly regression | yes | yes | yes | yes | yes | yes | - |
| Check the formal targets | - | yes | - | - | - | yes | - |
| Ask about the missed points | - | yes | - | - | - | yes | yes |
| Run all checks before a push | yes | yes | yes | yes | yes | yes | yes |

A tool that is missing stops no other work, and `tools/local_ci.py` names what it did not run.

The variables that the next steps set, and the Python environment, are gone in a new terminal. The tutorial has a block that [sets them again](../learn/00-run-template.md#resume-in-a-new-terminal), for tools in the places that it uses.

### Install kirimasim

In a new directory outside this repository, use the commands for your platform. Check the downloaded archive against the [release checksums](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4) before extracting it.

Linux x86-64

```sh
gh release download v0.7.4 --repo kurochan001/kirimasim \
  --pattern '*linux-x86_64.tar.gz' --pattern '*SHA256SUMS'
sha256sum -c --ignore-missing kirimasim-0.7.4-SHA256SUMS
tar -xzf kirimasim-0.7.4-linux-x86_64.tar.gz
export KIRIMASIM="$PWD/kirimasim-0.7.4-linux-x86_64/bin/kirimasim"
```

macOS arm64

```sh
gh release download v0.7.4 --repo kurochan001/kirimasim \
  --pattern '*macos-arm64.tar.gz' --pattern '*SHA256SUMS'
shasum -a 256 -c --ignore-missing kirimasim-0.7.4-SHA256SUMS
tar -xzf kirimasim-0.7.4-macos-arm64.tar.gz
export KIRIMASIM="$PWD/kirimasim-0.7.4-macos-arm64/bin/kirimasim"
```

Run `"$KIRIMASIM" --version`. Expect `0.7.4` and `52b90da9e71d`. For coverage merging, also update the [source checkout](#the-other-tools-of-the-series). A simulator change rebuilds the saved SIR on the next run. Use a fresh output directory to keep old results separate.

### Install the Python packages

The commands that read or write workbooks use openpyxl. Install the pinned packages into an environment of this repository, which git ignores, and activate it. `python3` then finds them:

```sh
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install --require-hashes -r requirements.txt
```

The other commands run without them.

### Fetch UVM

```sh
python3 scripts/dv.py fetch-uvm
```

This fetches [UVM](../GLOSSARY.md#uvm) 2020.3.2 from Accellera, checks its SHA-256 and unpacks it under `third_party/uvm/2020.3.2/`. Git ignores that directory. Run again, the command finds the library and changes nothing.

Without access to accellera.org, download the archive elsewhere from the [UVM page](https://www.accellera.org/downloads/standards/uvm) and pass it. The same SHA-256 is checked:

```sh
python3 scripts/dv.py fetch-uvm --archive <file>
```

To use a copy of UVM that you already have, set `UVM_HOME` to the directory that holds its `src/`. `dv.py doctor` reports a copy whose files differ from the release.

### Use Kirima UVM

Select the library separately on each call to `fetch-uvm`, `doctor`, `build`, `sim` and `regress`.

| dv.py | Make | Library |
| --- | --- | --- |
| `--uvm accellera` | `UVM=accellera` | Accellera UVM 2020.3.2, the default |
| `--uvm kirima` | `UVM=kirima` | [Kirima UVM 2020.3.2-1](https://github.com/kurochan001/kirima-uvm/releases/tag/v2020.3.2-1) in compatible mode |
| `--uvm kirima-fix` | `UVM=kirima-fix` | The same release in fix mode. Defines `KIRIMA_UVM_FIX_ALL` for both the library and the testbench |

```sh
python3 scripts/dv.py fetch-uvm --uvm kirima
python3 scripts/dv.py doctor --uvm kirima
python3 scripts/dv.py sim --test t_smoke --uvm kirima --seed 1
python3 scripts/dv.py sim --test t_smoke --uvm kirima-fix --seed 1
python3 scripts/dv.py regress --tag smoke --uvm kirima --out work/kirima-smoke
```

Use `--archive` for an offline copy. The archive and the unpacked files are checked against their SHA-256 values in `tools.lock.json`. The Kirima modes use `KIRIMA_UVM_HOME` and ignore `UVM_HOME`. Each mode has its own build and default simulation directory, such as `work/sim/t_smoke-kirima-1`. Regression jobs and reruns with waves keep the mode. `cov-report` reads `uvm` from `run.json` and refuses to merge different modes for one build name.

### The other tools of the series

Clone them side by side, outside this repository, at the commits of `tools.lock.json`, and set `KIRIMA_TOOLS` to the directory that holds the clones. The checks use kirimasim-unr and kirimasim-regress now. They also need the sources of kirimasim, because the release archive does not hold `tools/merge_coverage.py`, which adds the coverage of several runs:

```sh
git clone https://github.com/kurochan001/kirimasim-unr.git
git -C kirimasim-unr checkout c29566a78510920cc439b3a1803522062d56a07e
git clone https://github.com/kurochan001/kirimasim-regress.git
git -C kirimasim-regress checkout 49e2c8a9f9240469e4cc35ad7c7dc824bb2466ca
git clone https://github.com/kurochan001/kirimasim.git
git -C kirimasim checkout 52b90da9e71db162c4394e8cb304a5aff1f72f81
export KIRIMA_TOOLS="$PWD"
```

With another version of kirimasim than the pinned one, check its sources out at the commit that `"$KIRIMASIM" --version` names.

The two formal checkers have to be built. The [guide to the formal checkers](../guide/formal-tools.md#build-them) has the steps. Only the check `formal`, the items with the tag `formal` and `dv.py unr` need them. `dv.py unr` also uses the [checkers of certificates](../guide/unr.md#what-you-need) when they are there.

### The variables of the environment

| Variable | Names | Without it |
| --- | --- | --- |
| `KIRIMASIM` | The executable of kirimasim | `kirimasim` on `PATH` |
| `UVM_HOME` | The directory that holds the `src/` of UVM | `third_party/uvm/2020.3.2/` |
| `KIRIMA_UVM_HOME` | The unpacked directory of Kirima UVM | `third_party/uvm/kirima-uvm-2020.3.2-1/` |
| `KIRIMA_TOOLS` | The directory with the clones of the other tools | What needs them is not run |
| `PROOF_TOOLS` | The directory with the checkers of certificates | `proof-tools` below `KIRIMA_TOOLS` |
| `CXX` | The C++ compiler | `c++` |

### Check the versions

<!-- run: kirimasim uvm openpyxl -->
```sh
python3 scripts/dv.py doctor
```

Linux x86-64 example. The checks of the two formal repositories compare their commits. To run formal checks, build the executables too.

```text
Linux x86_64; pinned versions from tools.lock.json
ok         python                   pinned 3.12 (3.12 or later); found 3.12
ok         kirimasim                pinned 0.7.4 (52b90da9e71d); found 0.7.4 (52b90da9e71d)
ok         uvm                      pinned 2020.3.2; found 2020.3.2
ok         openpyxl                 pinned 3.1.5; found 3.1.5
ok         et-xmlfile               pinned 2.0.0; found 2.0.0
ok         kirimasim-unr            pinned c29566a78510; found c29566a78510
ok         kirimasim-formal         pinned 5cca4536bf33; found 5cca4536bf33
ok         kirimasim-formal-native  pinned 1cecfc1441c5; found 1cecfc1441c5
ok         kirimasim-regress        pinned 49e2c8a9f924; found 49e2c8a9f924
not found  kirimasim-vscode         pinned 19292db81765; not in KIRIMA_TOOLS
0 problem(s)
```

| State | Meaning |
| --- | --- |
| `ok` | The pinned version, or for Python an accepted one |
| `DIFFERS` | Another version or commit, or files that were changed |
| `MISSING` | Not found, and needed now |
| `not found` | Not found, and needed only for a part of the work |

The exit code is 1 when a line says `DIFFERS` or `MISSING`.

## Make a project from a copy

A copy of the template starts with the example design, its tests, and the rules of this repository. One command makes a project out of it. Run it once, before any other work:

```sh
python3 scripts/dv.py init --name my_block
python3 scripts/dv.py init --name my_block --copyright "Copyright 2026 Example Corp." --apply
```

The first line is a preview and writes nothing. `--list` adds the name of each file. The second line does it. `--copyright` gives the first line of your own source files. Without it, that rule is off.

| What | What happens |
| --- | --- |
| The example design, its tests, documents and workbooks, and the course built on them | Removed |
| The files about the development of the template, such as its rules for contributions | Removed |
| README, AGENTS, CLAUDE and HANDOFF in both languages, the block list, `project.toml` | Written anew for your project |
| `docs/dut/<name>_spec.docx` | Added: the template of a specification |
| Links to a removed file | Lead to the repository of the template |
| The scripts, the agents, the FIFO, the guides, the trials of the tools | Stay as they are |

It removes only files that came with the template. A file of your own is not touched. The command stages and commits nothing, so `git status` and `git diff` show all of it. It stops before it writes anything when:

- the repository is a project already,
- there are changes that are not committed,
- `origin` is the repository of the template itself,
- the specification that it would add exists.

The rules about the form of the repository, such as a Japanese version of each document, are off in a project. Switch on those that you want in `project.toml` ([reference](REFERENCE.md#settings-of-the-repository)). The checks of the verification itself cannot be switched off.

## Make a project in a new directory

Use this way when you have a clone of the template itself, and want to keep it for the next project or for reading the example. The content is the same as with `dv.py init`:

```sh
python3 scripts/dv.py create --name my_block --output ../my_block --git-init
python3 scripts/dv.py create --name my_block --output ../my_block --git-init --apply
```

The first line is a preview and writes nothing. The second line makes the directory. `--copyright` and `--list` mean the same as with `init`.

| Rule | Reason |
| --- | --- |
| The directory must not exist, and its parent must | Nothing is ever replaced |
| The directory is outside of the template | The template stays as it is |
| Only files of the last commit of the template count | Your notes and local settings stay out. A warning tells when there are some |
| `--git-init` makes a Git repository, and stages and commits nothing | The checks of a project ask Git for its files, so it needs a repository |

After a failure, nothing of the project is left. To be sure that the second command makes what the preview showed, give it the `planId` of the preview with `--expect-plan-id`. The other options have to be the same in both. With `--json` the answer is one JSON document for programs ([contract](../integration/create-json.md)). All options are in the [reference](REFERENCE.md#a-project-in-a-new-directory).

The command needs a clone with Git. An archive without `.git` does not work yet. It runs on macOS and Linux, and not on Windows itself.

| You have | Use |
| --- | --- |
| A repository made with "Use this template" | `dv.py init` |
| A clone of the template | `dv.py create` |

## Judge a run

`scripts/verdict.py` decides whether a simulation passed, from its log, its result file and its exit code. A UVM test that reports errors still ends with exit code 0, so the exit code alone says little.

`dv.py sim` and the regression call it for you. You need it only for a run of kirimasim that you started yourself, with `--fail-on-error`, `--result=<file>` and `--max-time=<time>`, and whose output, stdout and stderr, is in a file. To try it, give it the files of a run of `dv.py sim`:

```sh
python3 scripts/dv.py sim --test t_smoke
python3 scripts/verdict.py --test t_smoke --kind scoreboard --log work/sim/t_smoke-1/run.log --result work/sim/t_smoke-1/result.json --exit-code 0
```

The first line of `run.log` shows the options with which `dv.py sim` starts kirimasim.

| Option | Value |
| --- | --- |
| `--test` | The test that you asked for. The log must name it |
| `--kind` | `uvm` for the common criteria, `register` and `scoreboard` for those and the line of the register test or of the [scoreboard](../GLOSSARY.md#scoreboard) |
| `--log`, `--result` | The output and the result file |
| `--exit-code` | The exit code of kirimasim |

It prints `PASS` or `FAIL` with every reason. The exit code is 0 for a pass and 1 for a failure. A missing summary, a missing result file and a missing count are failures. The criteria are in section 10 of the [plan](../PLAN.md#10-regression-and-reports).

## Run a test

<!-- run: kirimasim uvm example -->
```sh
python3 scripts/dv.py sim --test t_smoke
```

It builds the testbench when no build fits the sources, runs the test, and judges it as above. The output has one line for a pass:

```text
pass  t_smoke  seed 1  work/sim/t_smoke-1
```

| Option | Meaning |
| --- | --- |
| `--seed <n>` | Another [seed](../GLOSSARY.md#seed). The default is 1 |
| `--sync-random` | [Draw one to three stages per synchronizer](#vary-synchronizer-depth). A fresh seed is drawn when omitted |
| `--waves` | Write `waves.fst` too |
| `--expect-inputs <sha256>` | Check the [runtime files](REFERENCE.md#testbenches-and-tests) against `inputs_sha256` from the original `run.json` before replay |
| `--cov` | Measure functional and code coverage. The testbench has a build of its own for this |
| `--build <name>` | Another build of `tb/sim.toml` than that of the test, such as `cmd_dma_1sq` |
| `--out <directory>` | Another place than `work/sim/<test>-<seed>`. The files of an earlier run there are replaced |
| `--timeout <seconds>` | Stop the run after this time. The default is 600 |
| `--file <list>` | Another list than `tb/sim.toml` |

A failure lists the reasons and a command to repeat the run with waveforms. It keeps the original seed and build settings, including `--cov` when selected. The command suggests a fresh `--out` under `work/waves/`, leaving the first run's files in place. Reusing the same command later replaces the files in that retry directory. The [description of the environment](../guide/environment.md#where-an-error-shows) explains the messages. The [reference](REFERENCE.md#files-of-a-run) lists the files.

`dv.py build` only builds. This is worth a separate step before many runs. `--name <build>` makes some of the builds.

### Vary synchronizer depth

The model `tb/common/dv_sync_bit.sv` samples one asynchronous level on rising edges of the destination clock. It normally uses two stages. With `--sync-random` (`SYNC_RANDOM=1`), each instance draws one, two or three stages at the start of a simulation. The depth stays fixed through resets. Two instances may draw the same number.

Try either command with the UVM demo. To use Kirima UVM after fetching it, add `UVM=kirima` to Make or `--uvm kirima` to Python.

```sh
make run FILE=tests/sims/sync.toml TEST=t_sync SYNC_RANDOM=1 SEED=42
python3 scripts/dv.py sim --file tests/sims/sync.toml --test t_sync --sync-random --seed 42 --waves
```

The demo checks twelve instances over two resets. It checks both transitions of the input and the actual latency at each output. In `work/sim/t_sync-sync-42/run.log` the first three choices are:

```text
DV_SYNC id=request seed=42 stages=2
DV_SYNC id=tb_sync_top.u_tb.g_sync[1].u_sync seed=42 stages=3
DV_SYNC id=tb_sync_top.u_tb.g_sync[2].u_sync seed=42 stages=1
```

For a fresh draw, omit the seed. Repeat with the printed seed to reproduce the stimulus and depths. The draw is a function of the unsigned 64-bit simulation seed and the instance path (`%m`). It consumes no random numbers from the testbench. Adding an instance leaves all other draws unchanged if their paths stay the same. To keep a draw across a rename, set a unique stable parameter such as `#(.SYNC_ID("rx_ready"))` from the start. A duplicate ID fails the randomized run. The full mapping is in `run.json` under `sync_stages`.

For your own design, add `tb/common/dv_sync_bit.sv` to the build's `files` in `tb/sim.toml`. Instantiate it in the simulation version of each level synchronizer. For example:

```systemverilog
dv_sync_bit u_req (.clk(dst_clk), .rst_n(dst_rst_n), .async_i(req_async), .sync_o(req_sync));
dv_sync_bit u_ack (.clk(src_clk), .rst_n(src_rst_n), .async_i(ack_async), .sync_o(ack_sync));
```

Use it in place of the existing synchronizer so the two delays do not add up. Reset is synchronous, active low, and clears all stages to zero. Use the production synchronizer for synthesis. This exercise varies digital latency only. It cannot predict metastability or establish CDC safety. Do not use separate instances to transfer the bits of a data bus. The single-clock `cmd_dma` example contains no such crossings. A requested run with no model reports a warning and an empty mapping.

On `dv.py regress --sync-random` the regression draws a master seed unless you give `--master-seed` (`MASTER_SEED` in Make). The runner uses each job's actual seed. Rows with explicit seed lists keep them. For a blank Seeds cell, the runner derives a seed from the master seed, test name and build name. Replay a job with its seed, `--sync-random` and the same UVM mode. Wave reruns keep these choices. The part test `python3 tests/sims/run.py --only sync_bit --out work/sync-test` needs only kirimasim.

### When a run fails

Begin with the first reason that the command prints. The figure leads from there to the place to look:

![Where to look first when a run has failed](../diagrams/failure_triage.svg)

| Reason | Meaning |
| --- | --- |
| `the build ... failed with exit code ...` | The sources did not compile. The message names `build.log` |
| `there is no result file` | kirimasim did not finish. Read the last lines of `run.log` |
| `the run ended in stage ..., before the end of simulation` | The design was refused before time 0, for example for a construct that kirimasim does not take |
| `the exit code is 1`, `the result file counts ... of assertion_failures` | An assertion failed, or `$error` or `$fatal` was called. Look for `error:` in `run.log` |
| `the UVM summary counts ...` | Only a count. The reason before or after it names the first message |
| `the exit code is 4`, `the simulation ended with time_limit` | The limit of simulated time, `max_time` in `tb/sim.toml` |
| `the run was stopped after ... s`, `the exit code is -1` | The limit of real time, `--timeout` |
| `the log names the test (none), not ...` | The test did not start, for example because no class has this name |
| `... UVM_ERROR or UVM_FATAL message(s), the first: ...` | The testbench found an error. The [table of messages](../guide/environment.md#where-an-error-shows) explains the ID in the brackets |
| `the log has 0 UVM summaries instead of 1` | The simulation ended before the report phase |
| `the scoreboard expected nothing`, `no register operation ran` | Nothing was checked, so it is no pass |
| `the scoreboard expected ..., and ... completed` | Something that the scoreboard expected is missing at the end |

Several reasons often have one cause. Once it is repaired, run the same test with the same seed, and then the tests of the same tag.

kirimasim itself ends with these exit codes. `dv.py sim` accepts only 0, and reads the log too:

| Exit code | Meaning |
| --- | --- |
| 0 | The simulation ended normally. Errors of UVM do not change it |
| 1 | `$fatal`, or `$error` or a failed assertion with `--fail-on-error` |
| 2 | A wrong command line, an input that it does not take, or an error of the design at run time |
| 3 | An internal error of kirimasim |
| 4 | A limit of time |
| 5, 6 | A limit of steps without progress of time, or of resources |

## Run a regression

```sh
python3 scripts/dv.py regress --tag functional --evidence --out work/regress/<name>
```

![What a regression reads, runs and writes](../diagrams/regression_flow.svg)

The [item table](../guide/vplan.md) says which tests belong to an item, with their seeds and tags. The command has up to four steps:

1. kirimasim-regress runs the tests with the tag, each with its seeds, through `regress/runners/sim.py`. Its results go into `sim`.
2. The coverage of the passing runs is added, into `coverage`. Read `coverage.md` there first.
3. With `--evidence`, the items that rest on assertions and covers are judged from this coverage, into `evidence`. It needs the runs of all functional tests.
4. With `--formal`, the items that rest on a formal property or an equivalence are judged by both checkers, one item after the other, into `formal`. It needs the [checkers](../guide/formal-tools.md), and nothing else should run beside it.

| Tag | Tests |
| --- | --- |
| `smoke` | Seven short tests, 11 runs with their seeds. The check `smoke` and CI run them |
| `functional` | Every functional test |
| `nightly` | Every row of the table: `functional` with new seeds, then `evidence` and `formal`. No row carries this tag ([next section](#run-the-nightly-regression)) |
| `perf` | The tests with a limit of section 7.2 of the specification |
| `evidence` | The items of step 3 |
| `formal` | The items of step 4 |

The current `functional` set has 112 rows. With their seeds they are 217 jobs. A job usually runs one test. The jobs of the item PAR-01 repeat many tests on the other [builds](../guide/environment.md#the-builds). `--jobs` limits parallelism. `--evidence` adds 27 checks. With both checkers installed, `--formal` adds eight formal items. These counts refer to different units.

For a regression, set the wall time per job with `timeout` in the item table. The example allows 25 minutes. A new table has this value in its sheet `defaults`. A table without either a default or a test limit has no wall time limit in a regression. Run alone, `dv.py sim` and `regress/runners/sim.py` default to 600 seconds. An explicit `--timeout` on the runner limits the simulator even in a regression, where the job limit still applies. The limit on simulated time defaults to 50 ms. Set `max_time` in `tb/sim.toml` to change it for a test.

Read `summary.md` in the directory of `--out` first. It has the verdicts of all steps together, the coverage of each build, the failures, and the versions of the tools. A failed simulation comes with the command that repeats it, and an item of step 3 or 4 with its reason and its log. `junit.xml` beside it is for a CI system. Each step also has an Excel file, `report.xlsx`, with a sheet for its tests.

The exit code is 1 when a test or an item failed. A change of the workbook needs `dv.py vplan export` first, because the regression reads the TOML copy.

To judge coverage per item, enter `coverage-cases.json` in Functional coverage for each row that uses `sim.py`. In Coverage goals on the first row of the item, enter JSON. For example, `[{"group":"apb_agent_pkg::apb_coverage::transfers","percent":100}]` requires every counted bin. When there are goals, `dv.py regress` gives kirimasim-regress `--coverage` for the simulations. In a trial all three simulations passed and reached 18 of 45 bins. The item with a 10 % goal passed and the one with a 100 % goal failed. Look for the missed bins in `sim/summary.md` and `sim/report.xlsx` under the output directory.

To add the coverage of single runs, run them with `--cov` and name the directory that holds them:

```sh
python3 scripts/dv.py sim --test t_smoke --cov
python3 scripts/dv.py cov-report work/sim --out work/coverage
```

If you used a separate test list, pass the same `--file` when merging. For the synchronizer demo use `--file tests/sims/sync.toml` (`FILE=tests/sims/sync.toml` in Make). A passing build missing from the list is an error.

Runs of other sources than the present ones are refused, since their points may be others.

### Get the waveforms of the failures

```sh
python3 scripts/dv.py regress --tag smoke --wave-rerun --out work/regress/<name>
```

Each failed job runs a second time with the same seed, and writes [`waves.fst`](../FAQ.md#with-what-do-i-open-wavesfst). `summary.md` names the file below the failure. A job that passed does not run again. For one failure of an earlier regression, use the command that its `summary.md` gives.

- The first result stands. When the second run passes, the job still counts as failed, and `summary.md` says that the failure does not come every time.
- The second run is no further job and no further simulation, and its coverage is not added. So the numbers are the same with and without the option.
- A failed job takes its time twice, also one that reached its limit of time. The waveform of such a job goes up to the moment at which it was stopped.
- The option works with every tag. The steps of `--evidence` and `--formal` run once.

In the example the waveforms of the tests of `smoke` have 17 KB to 0.6 MB, and that of a test of nearly five minutes has 3.8 MB. The coverage file of each run has 2.7 MB.

The option needs the field `wave_arg` with the value `--waves` in the sheet `defaults` of the item table. A new table has it, and without it the command stops at its start. To an older table, add the row and run `dv.py vplan export`. In Excel, type an apostrophe before the value, as in `'--waves`, so that it does not become a formula.

The first trial used UVM 2020.3.1. On 2026-12-31 the [smoke trial](../PLAN.md#17-confirmed-trials-of-2026-12-19) ran again on macOS with UVM 2020.3.2. Only the nine failed jobs had waveforms.

### Run the nightly regression

```sh
python3 scripts/dv.py regress --tag nightly --out work/nightly
```

The seeds of the item table are the same in every regression, so that two of them can be compared. A nightly regression draws new ones, and each night tries cases that no run has tried before. It then judges the evidence and the formal targets too. It needs both checkers, and stops at the start when one is missing.

The new seeds come from one number, the master seed. `summary.md` names it. To run the same seeds again:

```sh
python3 scripts/dv.py regress --tag nightly --master-seed <number> --out work/nightly-again
```

`--master-seed` works with every tag.

When a test fails with a new seed, `summary.md` has the command that repeats this one run. Find the cause before anything else: it can be in the design or in the test. When it is corrected, give the seed a place in the item table, so that it runs in every regression: add a row for the same item with an empty ID, another name in Test, the same Args, and the seed in brackets, such as `[2476748179]`. Leave the number of seeds in the first row as it is. A list does not get new seeds at night.

The workflow `nightly.yml` runs this command every night in GitHub Actions, and keeps the report as an artifact for as long as the settings of the repository say. The workflow `kirimasim-main.yml` runs the simulations once a week on the latest state of kirimasim, to find a change of the simulator before its release. In a new project both wait, because there is no test yet. Set the repository variables `NIGHTLY` and `KIRIMASIM_MAIN` to `on` when you want them (Settings, Secrets and variables, Actions, Variables). A start by hand works without a variable.

## Trace a regression failure

Start with the [exercise in chapter 12](../learn/12-regression.md#find-the-commit-that-broke-the-crc) for a reproducible failure. The commands below use that copy of the template, its `work/bad` regression and two revisions called `good` and `bad`. Run them from the root of the copy. The trial used kirimasim 0.7.4, Accellera UVM 2020.3.2 and kirimasim-regress 0.1.0 (`49e2c8a`) on macOS arm64.

The failure section in `work/bad/summary.md` lists symptoms. Start with the representative test and seed of one group. The same symptom can have several causes. A change in the data printed by a test can also split one cause into several groups. To see the members, read the result of each step separately. The following loop skips steps that did not run.

```sh
export PYTHONPATH="$KIRIMA_TOOLS/kirimasim-regress/src"
for step in sim evidence formal; do
  part="work/bad/$step"
  if test -f "$part/results.jsonl"; then
    python3 -m kirimasim_regress triage "$part" --json > "$part/triage.json"
  fi
done
python3 -m kirimasim_regress triage work/bad/sim
```

Read the first diagnostic of `t_smoke`, seed 1. A missing tool or failed build leaves a setup error in the job's `out/junit.xml`. Correct it before looking for a design error. If the test ran, use `failures` in [summary.json](REFERENCE.md#summary-of-a-regression) to find its log and result. In this exercise a scoreboard comparison fails. With `--wave-rerun` the second attempt also has a waveform.

Start the local WCP server in Surfer with [`wcp_server_start`](https://docs.surfer-project.org/book/commands/). The following command opened the waveform in Surfer 0.7.0 and placed the cursor at the first UVM error, 595 ns.

```sh
python3 -m kirimasim_regress view work/bad/sim t_smoke/1/attempt-2
```

To find the first failing commit, give `bisect` a passing and a failing revision and a failure that repeats. It builds each trial in a separate Git worktree. The UVM library under `third_party/` stays behind, so set `UVM_HOME` to an absolute path before cloning. Use an absolute `KIRIMASIM` too if the simulator is outside `PATH`.

```sh
python3 -m kirimasim_regress bisect vplan/cmd_dma_items.toml --repo . \
  --good "$good" --bad "$bad" --failed work/bad/sim --test t_smoke --seed 1 --out work/search
```

Read the commit in `work/search/bisect.json` and inspect its change. In the exercise only, reverse the patch to repair the copy. Replay the failed jobs with their original seeds. The plan is under `vplan/`, so pass `--root .` to resolve the runner paths from the repository root.

```sh
git apply -R mutants/crc_lost_term.patch
python3 -m kirimasim_regress run --rerun work/bad/sim --root . --out work/recheck
python3 -m kirimasim_regress diff work/bad/sim work/recheck
```

The trial found the planted commit in four builds. All nine failed jobs passed after the repair. A job absent from the replay may have passed the first time. For comparisons of entire nights, give `diff` the two full `sim` directories. Check the design fingerprint and simulator version before investigating a difference for one seed. An `unverified` comparison lacks evidence.

Compare the same test and seed before and after the repair. The FST example needs an existing `fst2vcd` on `PATH`. The trial used two native VCD files with `wave-diff` and found the first difference in the CRC logic at 415 ns, before the scoreboard error. FST decoding was not confirmed.

```sh
python3 scripts/dv.py sim --test t_smoke --seed 1 --waves --cov --out work/fixed
python3 -m kirimasim_regress wave-diff \
  work/bad/sim/runs/t_smoke/1/attempt-2/out/waves.fst work/fixed/waves.fst
```

If you already have VCD files from both runs, compare them directly. Substitute the paths of your two files in this example.

```sh
python3 -m kirimasim_regress wave-diff work/fault/waves.vcd work/good/waves.vcd
```

## Measure the performance

```sh
python3 scripts/dv.py sim --test t_perf_copy
python3 scripts/dv.py perf work/sim/t_perf_copy-1
```

The second command shows what the [performance monitor](../guide/environment.md#the-performance-monitor) measured, and the stages of the first commands in cycles. `--commands <n>` shows more of them. Every test of the engine writes these values.

`dv.py sim` does not compare them with a limit. The limits stand in the item table, and the regression judges them:

```sh
python3 scripts/dv.py regress --tag perf --out work/regress/<name>
```

A value that misses its limit fails its item, with a line such as `copy_4096: 1026 cycles is outside its limits`. [Chapter 9 of the course](../learn/09-performance.md) shows how to find the reason.

## Extract a specification

```sh
python3 scripts/dv.py vplan extract docs/dut/cmd_dma_spec.docx
```

It reads a specification in Word and writes its text to `vplan/spec.txt` and `vplan/spec.json`. Each paragraph and each table row gets an ID, such as `5.3#2` for the second one of section 5.3, and the JSON file adds a hash of each text.

| Option | Meaning |
| --- | --- |
| `--out <directory>` | Another directory than `vplan` |
| `--check` | Compare the files with the Word file and write nothing. The exit code is 1 when they differ |

- The headings need the heading styles of Word or an outline level. Numbers that Word makes are computed, and typed numbers are read. A heading without a number gets one with `~`, such as `3~1`.
- Paragraphs of the style `Guidance` and the table of contents are skipped.
- What the text does not hold is counted: figures, text boxes, equations, hidden text. Comments are printed.
- A file with tracked changes is refused. Accept or reject them first.

## Generate the register files

```sh
python3 scripts/gen_regs.py rtl/regs/cmd_dma_regs.toml
```

It writes the RTL register block, the register model of UVM, a C header and the [register table](../dut/registers.md) in both languages. With `--check` it compares them and writes nothing. For your own design, name your own description. The [guide](../guide/building.md#step-2-the-register-description) shows how to write one.

A field with `rise = true` also gets an output that is 1 in the cycle in which the field changes from 0 to 1. The [reference](REFERENCE.md#register-description) explains every key.

## Generate the CRC modules

```sh
python3 scripts/gen_crc.py
```

This script belongs to the example design. It writes `rtl/crc/crc32c_x64.v`, which takes 64 bits of data in one step, and `rtl/crc/crc32c_ref.v`, which is built from steps of one bit. With `--check` it compares them and writes nothing. `--width 8 --out <directory>` writes both for another width, for the trials of the equivalence check.

## Start an agent for a new bus

APB, the AXI4 memory and an interrupt have their agents in `tb/agents/`. For another bus this command writes a skeleton that works from the first minute:

```sh
python3 scripts/new_agent.py stream --payload data:8 last:1
python3 tests/sims/run.py --out work/sims --only stream stream_rules
```

The name becomes the prefix of every file and class. `--payload` lists the signals that a transfer carries, each with its width of at most 64 bits. `new_agent.py --help` lists the names that are taken, such as `count`. The skeleton speaks a handshake with `valid` and `ready`, as a source and as a sink. It has three parts:

| Files | Content |
| --- | --- |
| `tb/agents/<name>/` | The interface with its assertions, and the classes of the agent |
| `tests/sims/agents/tb_<name>.sv`, `tb_<name>_rules.sv` | The self-test, and the test that breaks each rule |
| `tests/sims/sims_<name>.py` | Both tests as simulations of `tests/sims/run.py`, and so of `tools/local_ci.py` |

If your bus is such a handshake, the agent is ready. Otherwise the lines with `CHANGE` say what your protocol replaces. Change one thing at a time, and run both tests after each step. The command never writes over a file. An environment with two ports of different payloads needs two agents, so give each a name of its own.

## Simulate the parts

```sh
python3 tests/sims/run.py --out work/sims
```

It simulates the parts of the template, each by itself. `--only <name>` runs some of them. The logs go into the directory of `--out`.

| Simulation | What it does |
| --- | --- |
| `sync_fifo` | Random inputs for the FIFO, which is compared with a queue |
| `sync_bit` | Check two default stages, random depths of one to three and seed replay on twelve synchronizers |
| `regs_access`, `regs_model` | The generated register block, and the block with the register model of UVM |
| `blocks` | Random inputs for the small blocks with control logic, whose properties check the rules |
| `dma_1`, `dma_2`, `dma_4` | The whole design with 1, 2 and 4 submission queues against the reference model |
| `apb`, `axi4_mem`, `irq` | The self-test of each [agent](../guide/environment.md#how-the-agents-are-tested), without a design |
| `apb_rules`, `axi4_rules` | Break each rule of a bus. The assertion of that rule has to report it, and no other |
| `learn_apb` | The exercise of [chapter 3 of the course](../learn/03-uvm-blocks.md) |
| `learn_mirror` | The exercise of [chapter 4 of the course](../learn/04-register-model.md) |
| `scoreboard` | A played engine makes one fault at a time, and the [scoreboard](../guide/environment.md#how-the-scoreboard-is-tested) has to report it |
| `new_agent` | Two skeletons of `scripts/new_agent.py`, each with its self-test and its rule test |
| `reuse` | The register test of a second design, `tests/reuse/`, with the shared parts alone |
| `gaps` | Check the remaining [diagnostics](../notes/tool-gaps.md) and the results of nine fixed examples, including a DPI-C call built with C++ |

`regs_access`, `regs_model`, `blocks`, the three `dma` simulations, `scoreboard`, `learn_apb` and `learn_mirror` belong to the example design, and a project does not have them.

To add a simulation for your design, write a file `tests/sims/sims_<name>.py`. The script finds it by its name:

```python
from harness import counted


def my_block(work):
    return counted(work, "my_block", ["rtl/my_block.sv", "tests/sims/my_block/tb_my_block.sv", "--seed=1"])


SIMS = {"my_block": my_block}
```

`counted` runs a testbench whose top module is `tb`. The testbench calls `$error` for each fault and prints a line `CHECKS <number>` at its end. `harness.py` has the other ways to judge a log.

## Check with planted bugs

```sh
python3 scripts/mutate.py --out work/mutants
python3 scripts/mutate.py --list
```

Each file of `mutants/` is a patch with one bug ([mutant](../GLOSSARY.md#mutant)). The script plants it in a copy of the design and runs the simulation that the patch names. A patch can also name an item of the item table. Then kirimasim-regress runs the tests of this item and judges them with their limits, which finds a bug that only makes the design slow. The mutant counts as detected only when the good design passes the same simulation, and the property or the message that the patch names reports the bug. The [reference](REFERENCE.md#head-of-a-mutant) has the format.

| Result | Meaning |
| --- | --- |
| `detected` | The check aimed at the bug found it |
| `MISSED` | The simulation passed, did not compile, or failed for another reason. The exit code is 1 |
| `NOT RUN` | With `--tests` alone: the simulation could not start, for example because a test has another name |

`--only irq_early wr_half_rate` runs these mutants alone.

Do the formal properties find the bugs of their blocks?

```sh
python3 scripts/mutate.py --formal --out work/formal_mutants
```

This takes the patches with a line `Formal`. A mutant counts as detected when a checker gives a counterexample for the assertion that the line names, the simulation of the counterexample breaks the same assertion at the same sample, and the good design keeps the assertion.

How many of the bugs do the functional tests find by themselves?

```sh
python3 scripts/mutate.py --out work/mutants_by_tests --jobs 8 --tests t_commands t_strobe t_cq_full
```

For each bug it runs the named tests, one after the other, until one fails. The last line gives the share. A bug that the tests miss is no error here: it names a case that the tests do not reach yet. `--seeds <n>` tries the seeds 1 to n.

## Check the formal targets

```sh
python3 scripts/dv.py formal --out work/formal
```

It gives each block with the key `formal` in [blocks.toml](../strategy/blocks.toml), and each pair of an `[[equivalence]]`, to both checkers, compares their answers and replays each counterexample in kirimasim. A property that breaks comes with a [table](../guide/formal-tools.md#read-a-counterexample) of the inputs in each sample and a command that opens the waveform in Surfer. The [guide to the formal checkers](../guide/formal-tools.md) says how to build the checkers, read the result and add a target. A block with `same_as`, such as `crc32c_x64`, is compared with its twin only when `--block` names it, because no checker shows in time that the two are equal. Run nothing else beside the command, because an answer depends on the time that a checker gets.

## Ask about the missed points

```sh
python3 scripts/dv.py unr --coverage work/regress/<name> --out work/unr
```

It takes the covers that no run of the regression in `work/regress/<name>` reached, and asks kirimasim-unr for each formal target whether a stimulus can reach them. `unr.md` in the directory of `--out` has the answers. A point that can be reached comes with the inputs that reach it. A point with a proof that nothing reaches it is a candidate for a person to review. The [guide to missed points](../guide/unr.md) says how to build the checkers of certificates, read the answers and ask about the toggles of a register.

## Assess the blocks

```sh
python3 scripts/dv.py assess
```

It reads each block of [blocks.toml](../strategy/blocks.toml) with `kirimasim inspect` and writes `work/assess/assess.json` and `assess.md`: facts, and candidates for the methods. It decides nothing. The [rules](../strategy/assessment-rules.md) say what each state and each rule means. `--block <name>` takes some of the blocks, and `--out <directory>` another place. With both formal checkers under `KIRIMA_TOOLS` it also asks them whether they take each block, and for its bits of state. `--max-depth <n>` measures the depth that each of them finishes. `--unr <directory>` adds the missed covers and the answers of `dv.py unr --coverage`.

## Keep the verification item table

The table is an Excel workbook: the requirements of the specification, each with an exact quote, and the items that verify them. The [reference](REFERENCE.md#verification-item-table) has its sheets and columns, and the [guide](../guide/vplan.md) goes through the work.

The commands take the one file `vplan/*_items.xlsx` and `vplan/spec.json`. Name others with `--workbook` and `--spec`. Save and close the workbook in Excel before a command writes to it.

### Start a table

In a copy of the template, [make it a project](#make-a-project-from-a-copy) first. Otherwise the commands find two tables, yours and that of the example. The second command needs the [text of the specification](#extract-a-specification) and the [register description](#generate-the-register-files). Leave it out when the design has no registers.

```sh
python3 scripts/dv.py vplan template --kind items --name my_block --out vplan/my_block_items.xlsx
python3 scripts/dv.py vplan registers --registers rtl/regs/my_block_regs.toml
```

The first command writes an empty workbook. `--headings ja` gives Japanese headings. Only the sheet `defaults` has values, which the runners of the regression need ([reference](REFERENCE.md#sheets)). A table from before this version has to get them by hand. The second one writes a requirement for each register and the items that check them all, from the [register description](#generate-the-register-files). Run it again after a change of the registers: it corrects its own rows and keeps the references that you added.

The other rows come from you, or from an AI assistant with the [prompt](../ai/PROMPT_ITEMS.md).

### Check the table

```sh
python3 scripts/dv.py vplan check
```

It compares every quote with the specification, finds the texts that nobody quotes, and follows the references. It also runs `plan validate` of kirimasim-regress.

| Option | Meaning |
| --- | --- |
| `--signoff` | What is still open is an error too: rows without a review, items without a test, questions without an answer |

| Exit code | Meaning |
| --- | --- |
| 0 | No error. There may be warnings |
| 1 | Errors |
| 3 | No error, but a part was not run, such as `plan validate` without kirimasim-regress. This is not a pass |

### Take in a new version of the specification

Keep the order: the comparison needs the old text.

```sh
python3 scripts/dv.py vplan diff docs/dut/my_block_spec.docx
python3 scripts/dv.py vplan diff docs/dut/my_block_spec.docx --mark
python3 scripts/dv.py vplan extract docs/dut/my_block_spec.docx
python3 scripts/dv.py vplan sources
python3 scripts/dv.py vplan check
```

`diff` lists each changed, moved, removed and added text, with the requirements that quote it and the items that cite them. With `--mark` it sets the Status of those rows to `changed` and writes the new version into `about`. `sources` writes the new version into the plan. Then `check` shows the quotes to correct and the new texts without a requirement. When they are corrected, [write the TOML copies](#write-the-toml-copies).

### Write the TOML copies

```sh
python3 scripts/dv.py vplan export
```

The workbook is the master. The command writes copies of it beside it, so that git shows what changed and a script can read the rows without Excel. Commit them together with the workbook, and do not edit them. `--check` compares them and writes nothing. The [reference](REFERENCE.md#toml-copies-of-the-workbooks) has their form.

### Get a workbook back

Take a lost or broken workbook from git first: that brings back its look too. When git has none, write a new one from its copy:

```sh
python3 scripts/dv.py vplan restore vplan/my_block_items.sheets.toml --out work/my_block_items.xlsx
```

The plan has its copy in `vplan/my_block_plan.toml`. The new workbook has the content of every cell of the template's columns, and the look of the template. Colours and widths given by hand, comments, and sheets or columns of your own are not in a copy. `export` names such sheets and columns in a warning. The command does not write over a file. After you put a new item table in place, run `dv.py vplan sources`, because the plan keeps the SHA-256 of the table.

## Keep the verification plan

The plan is a second Excel workbook: the methods for each block, the criteria of completion, the risks, and the schedule with its progress. The [reference](REFERENCE.md#verification-plan-workbook) has its sheets and columns.

The commands take the one file `vplan/*_plan.xlsx`. Name another with `--plan`. With `--workbook` and an item table outside `vplan/`, this plan is left out, as it belongs to the table in `vplan/`. Without such a file, `check` and `export` treat the item table alone.

### Start a plan

The item table and the [block list](../strategy/blocks.toml) come first, as the plan is made from them.

```sh
python3 scripts/dv.py vplan template --kind plan --name my_block --out vplan/my_block_plan.xlsx
python3 scripts/dv.py assess
python3 scripts/dv.py vplan sources
python3 scripts/dv.py vplan assess
```

`sources` writes which specification and which item table the plan rests on, and the versions of `tools.lock.json`. `vplan assess` copies the candidates and the open facts of `work/assess/assess.json` into the strategy, with a row for each block. Run both again after a change: they correct what they wrote, and leave the other columns alone.

The other rows come from you, or from an AI assistant with the [prompt](../ai/PROMPT_PLAN.md).

### Check the plan

`dv.py vplan check` reads the plan after the item table. It follows the dependencies, looks for a block or an item that no task covers, and compares the work of each owner with the sheet `team`. `--signoff` also refuses a row without a review. It cannot tell whether an estimate is right.

### Add the results of a regression

```sh
python3 scripts/dv.py vplan progress work/regress/<name>/sim work/regress/<name>/evidence --coverage work/regress/<name>/coverage/summary.json
```

The directory `evidence` is there after a regression with `--evidence`, and `formal` after one with `--formal`. All are outputs of `kirimasim-regress run`, which judges each item. Several of them make one row: an item passes when it passes in one and fails in none. The row has the name of the directory above them. `--coverage` takes the summary of `dv.py cov-report`, or a coverage file of kirimasim. Without `--coverage` the two cells stay empty. A regression that did not finish is refused, and so is one that the sheet has already.

### Write the sign-off record

```sh
python3 scripts/mutate.py --out work/mutants
python3 scripts/dv.py signoff --regression work/final --nightly work/night1 work/night2 work/night3 \
  --mutants work/mutants/mutants.json --out docs/signoff/<name>.md
```

The record puts everything that a person needs for the sign-off in one place: what is open, the versions, the results, each completion criterion with its measure, and each requirement with its items and their verdicts. The command takes every figure from a file of a tool, and it also runs `dv.py vplan check --signoff`. The cells for the decision stay empty. A record that exists is not written again, because it may hold decisions.

Commit the sources first and run the regressions on this commit. The record says so when they ran on other sources, or on files that were not committed. [docs/signoff/](../signoff/README.md) says how to read a record, and has an example.

### Compare the figures of a report

```sh
python3 scripts/dv.py figures report.docx --figures figures.toml --source regression=work/night1/summary.json plan=vplan/<name>_plan.toml
```

An assistant or a person writes a weekly report, and beside it a list that says where each figure comes from ([format](../manual/REFERENCE.md#figures-of-a-report)). The command compares each figure with its file. It also finds every number of the report that is not in the list. The [prompt](../ai/PROMPT_REPORT.md) asks an assistant for both files.

## After a change

Much of what is in the repository is written by a command from something else. So a change in one place has to be carried on to the others:

![What follows from what, and which command carries a change on](../diagrams/after_a_change.svg)

| You changed | Run, in this order | The check that notices when you forget it |
| --- | --- | --- |
| The specification in Word | `vplan diff --mark`, `vplan extract`, `vplan sources`, `vplan check`. Correct the rows, then `vplan export` ([steps](#take-in-a-new-version-of-the-specification)) | `generated`, `items` |
| A register | `gen_regs.py`, then the table in the Word file as above, then `vplan registers`, `vplan sources`, `vplan check` and `vplan export` | `generated`, `items` |
| The item table | `vplan sources`, `vplan check`, `vplan export` | `items` |
| The plan workbook | `vplan check`, `vplan export` | `items` |
| The block list | `dv.py assess`, `vplan assess`, `vplan export` | `assess`, `items` |
| The RTL | `dv.py formal --block <block>` for a formal target, `mutate.py`, then the whole regression and `vplan progress` | `mutants` when a patch does not fit any more, `formal`, `smoke` |
| The model of the outside in `tb/formal/` | `dv.py formal --block <block>`, `mutate.py --formal` | `formal` |
| A test or the environment | `dv.py sim --test <name>`, then the whole regression and `vplan progress` | `smoke`, for the short tests alone |
| An agent | `tests/sims/run.py`, then the whole regression | `sims`, `smoke` |
| A document | `tools/check_docs.py` | `docs` |
| The version of a tool in `tools.lock.json` | `dv.py doctor`, `vplan sources`, `vplan check`, `vplan export`, every check, then the whole regression | `items` |

- The commands that begin with `vplan` belong to `dv.py`. The whole regression is `dv.py regress --tag functional --evidence --formal`.
- A row of a workbook that changes after its approval needs a new one.
- No check runs the whole regression. The rows with it depend on you, and on the [nightly regression](#run-the-nightly-regression).
- Before a push, run every check.

## Run every check

```sh
python3 tools/local_ci.py
```
![Which checks run on each system](../diagrams/ci_checks.svg)

The workflows `ci.yml` and `formal.yml` run different parts of this command with `--strict`. The CI workflow runs the smoke set. All other tests run in the [nightly regression](#run-the-nightly-regression). The local `commits` check needs an upstream branch.

| Workflow | It starts | System, limit of time | What it runs |
| --- | --- | --- | --- |
| `ci.yml` | With each push to `main` and each pull request | `ubuntu-24.04` and `macos-26`, 40 minutes | Every check but `commits`, `formal` and `unr` |
| `formal.yml` | With a push to `main` that changes the RTL, a model in `tb/formal/`, the block list, the planted bugs, the pinned tools or the scripts of these checks. By hand | `ubuntu-24.04`, 120 minutes | The checks `formal` and `unr` |
| `nightly.yml` | Every day at 17:23 UTC. By hand, also with a master seed | `ubuntu-24.04`, 300 minutes | `dv.py regress --tag nightly`, then `dv.py unr` with its coverage |
| `kirimasim-main.yml` | On Saturdays at 15:47 UTC. By hand | `ubuntu-24.04`, 350 minutes | `dv.py regress --tag functional --evidence` with the latest state of kirimasim |

In a project made from the template the last two start by themselves only when a [variable of the repository](#run-the-nightly-regression) says so.

| Check | What it does |
| --- | --- |
| `licence` | The licence lines of the source files |
| `content` | No path of one machine. No name of a person or a company in the properties, the comments and the changes of a Word or Excel file |
| `generated` | The files of each register description match it, the CRC modules match their generator, `vplan/` matches the Word file, and the templates of the workbooks are those that the command writes |
| `items` | `dv.py vplan check` and `export --check` on the verification item table and the plan |
| `commits` | Addresses, first lines and trailers of the commits that are not pushed yet |
| `docs` | `tools/check_docs.py --run`: links, pairs of languages, glossary entries, and the marked commands |
| `tests` | The unit tests |
| `sims` | `tests/sims/run.py`: parts of the template, each simulated by itself |
| `smoke` | `dv.py regress --tag smoke`: the short tests of the item table, with their coverage |
| `assess` | `dv.py assess`: kirimasim reads each block of the block list |
| `mutants` | `scripts/mutate.py`: each planted bug is found by the check aimed at it |
| `formal` | `dv.py formal`, `scripts/mutate.py --formal`, and `tests/formal/run.py`, which plants faults in a small design of several files. It starts when the other checks have ended. The workflow `formal.yml` runs it in CI when a file that it looks at has changed |
| `unr` | `dv.py unr` on the blocks with a table `unr/<block>/toggles.toml`: a change of the RTL can make a condition of the table wrong. It starts after `formal`, and `formal.yml` runs it too |
| `trials` | The [trials of M0](../notes/m0-probes.md) on kirimasim |
| `init` | Only in the template: a copy of it becomes a project with `dv.py init`, and passes its own checks |

The summary has one word for each check:

| Word | Meaning |
| --- | --- |
| `pass` | Everything that the check looked at is right. The lines below it name what it did not look at |
| `FAIL` | Something is wrong |
| `PART` | Something in the check was not run, because a tool is missing. The script lists what. It is not a pass, and with `--strict`, as in CI, it is a failure |
| `none` | There is nothing of this kind to check yet. This is normal in a new project, and not a pass. In the template it is a failure |
| `off` | `project.toml` switches the rule off |

`--only <check>` runs some of the checks. The logs of a failed run stay under `work/`.

## Troubleshooting

| Message | What to do |
| --- | --- |
| `kirimasim is not found` | Set `KIRIMASIM` to the executable, or put it on `PATH` |
| `the UVM release is not here` | Run `dv.py fetch-uvm`. When the message names `UVM_HOME`, correct this variable or unset it |
| `no row of the item table has the tag` | The message lists the tags that there are |
| `the download failed` | Use `fetch-uvm --archive` |
| `the file has ... tracked change(s)` | Accept or reject the changes in Word, save the file, and extract it again |
| `it names a person or a company` | Word or Excel wrote a name into the file. Remove the personal information in Word and save it again |
| `differs from the Word file` | Run `dv.py vplan extract` without `--check`, and commit the two files with the Word file |
| `has 2 files *_items.xlsx` | In a copy of the template, [run `dv.py init`](#make-a-project-from-a-copy), which removes the example. Otherwise name the workbook with `--workbook` |
| `the first lines are not those of the licence` | Start the file with the lines of `header` in `project.toml`, or change them there |
| `the workbooks need openpyxl` | [Install the Python packages](#install-the-python-packages), and activate the environment |
| `the specification does not have this text` | Copy the passage again from the Word file. Write one passage on each line, all from the section that the row names |
| `is not the version that was extracted` | The Word file changed. [Take in the new version](#take-in-a-new-version-of-the-specification) |
| `there is no test ...`, `there is no cover ...` | The item table names something that the sources do not have. Correct Args, or add the test to `tb/sim.toml` |
| `is not the copy of` | The workbook changed after the last export. Run `dv.py vplan export` |
| `have changed since its runs` | The coverage comes from other sources. Run the regression again |
| `the sources of kirimasim are not found` | [Clone them](#the-other-tools-of-the-series) at the commit of `tools.lock.json` |
| `the sources of kirimasim are at` | [Check them out](#the-other-tools-of-the-series) at the commit of `tools.lock.json`, or at that of the simulator in use |
| `differs from the release` | A file of UVM was changed. Move the directory away and fetch again |
| `gap G2: this kirimasim executable does not export the functions of svdpi.h` | The macOS archive of 0.6.2 has this gap. Use the pinned version. See the [tool gaps](../notes/tool-gaps.md) |
| `cannot open DPI library` | `-sv_lib` takes the name without its suffix. The file ends in `.so` on Linux and in `.dylib` on macOS |
