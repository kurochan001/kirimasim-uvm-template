# How dv.py works

[日本語](dv-py.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, kirimasim-regress ee3f6afd4d00.

[`scripts/dv.py`](../../scripts/dv.py) is the one [entry point](../GLOSSARY.md#entry-point) of the repository: every task starts with `python3 scripts/dv.py <command>`. This guide shows what happens behind a command: which script does the work, which tools it starts, which files it reads and writes, and what its [exit code](../GLOSSARY.md#exit-code) means. Read it to understand a message, or before you change a command or add one. To do a task, the [user manual](../manual/USER_MANUAL.md#the-commands-at-a-glance) is shorter, and the [reference](../manual/REFERENCE.md) has the formats of the files.

## In short

- `dv.py` reads the command line, finds the files, calls the script that does the work, prints the result and returns the exit code. The work itself is in the other scripts of `scripts/`. Only `doctor` and `fetch-uvm` are written whole in `dv.py`.
- It needs Python 3.12 or later and its standard library. The commands that read or write a workbook also need openpyxl, which is loaded only when such a command runs.
- `scripts/toolchain.py` finds every tool, so that all scripts agree on where the tools are.
- A missing tool is never a pass: the part that needs it is [not run](../GLOSSARY.md#not-run), and the command ends with exit code 3 and names what is missing.
- Run it from the top of the repository. Some defaults are paths below the current directory.

## The parts

![dv.py: its commands, the scripts that do the work, and the tools they start](../diagrams/dv_py_parts.svg)

Each command is a function of `dv.py`. The function calls the scripts in the second column, and they start the tools in the third. Every command has `--help`, and `dv.py --help` lists the commands that exist now.

| Command | Function in `dv.py` | Main scripts | Tools | Writes |
| --- | --- | --- | --- | --- |
| `init` | `run_init` | `init.py`, `project.py` | Git | With `--apply`: the files of a project, in this copy |
| `create` | `run_create` | `create.py`, `init.py` | Git | With `--apply`: a new directory |
| `doctor` | `doctor` | `toolchain.py` | Each tool of `tools.lock.json`, to see its version | Nothing |
| `fetch-uvm` | `fetch_uvm` | `toolchain.py` | The network, or the file of `--archive` | `third_party/uvm/2020.3.2/` |
| `vplan extract` | `vplan_extract` | `vplan.py` | - | `vplan/spec.txt`, `vplan/spec.json` |
| `vplan template` | `vplan_template` | `items.py`, `plan.py` | openpyxl. kirimasim-regress for `--check` of an item table | A new workbook |
| `vplan registers` | `vplan_registers` | `items.py`, `gen_regs.py` | openpyxl | The register rows of the item table |
| `vplan check` | `vplan_check`, `plan_checked` | `items_check.py`, `plan_check.py`, `sim.py`, `formal.py` | openpyxl, kirimasim-regress | Nothing |
| `vplan diff` | `vplan_diff` | `vplan.py`, `items_check.py` | openpyxl | With `--mark`: the Status of rows, and the sheet `about` |
| `vplan export` | `vplan_export`, `plan_export` | `copies.py` | openpyxl, kirimasim-regress | The TOML copies in `vplan/` |
| `vplan restore` | `vplan_restore` | `copies.py` | openpyxl | A new workbook |
| `vplan sources` | `plan_sources` | `plan.py` | openpyxl | The sheets `overview` and `environment` of the plan |
| `vplan assess` | `plan_assess` | `plan.py` | openpyxl | The candidates in the sheet `strategy` of the plan |
| `vplan progress` | `plan_progress` | `progress.py` | openpyxl, kirimasim-regress | One row of the sheet `progress` |
| `assess` | `run_assess` | `assess.py`, `formal.py`, `unr.py` | kirimasim. The two formal checkers when they are there | `work/assess/assess.json`, `assess.md` |
| `formal` | `run_formal` | `formal.py`, `joined.py`, `replay.py` | kirimasim, kirimasim-formal-native, kirimasim-formal | `formal.json` and the files of the checkers, in a new directory |
| `unr` | `run_unr` | `unr.py`, `cov_report.py`, `formal.py` | kirimasim, kirimasim-unr, both formal checkers. The checkers of certificates when they are there | `unr.json`, `unr.md` and the files of kirimasim-unr, in a new directory |
| `build` | `run_build` | `sim.py` | kirimasim, UVM, a C++ compiler | `work/build/` |
| `sim` | `run_sim` | `sim.py`, `verdict.py`, `perf.py` | kirimasim, UVM, a C++ compiler | `work/sim/<test>-<seed>/` |
| `cov-report` | `run_cov_report` | `cov_report.py` | The sources of kirimasim | `work/coverage/` |
| `perf` | `run_perf` | `perf.py` | - | Nothing |
| `figures` | `run_figures` | `figures.py`, `vplan.py` for a report in Word | - | Nothing |
| `signoff` | `run_signoff` | `signoff.py`, `regression.py`, `items_check.py`, `plan_check.py` | openpyxl, kirimasim-regress | The record, in Japanese too where the project keeps both languages |
| `regress` | `run_regress` | `sim.py`, `cov_report.py`, `regression.py` | openpyxl, kirimasim-regress and the tools of `sim` and `cov-report`. The formal checkers with `--formal` | A new directory |

<!-- run -->
```sh
python3 scripts/dv.py --help
```

## The way of a command

![The way of one command through dv.py, and the exit code it ends with](../diagrams/dv_py_life.svg)

1. Before it imports any other script, `dv.py` checks the version of Python. With an older one it stops with exit code 1, and `create` with exit code 3 and the code `TOOL_MISSING`, in JSON when `--json` was given.
2. It imports the scripts of `scripts/`. Python finds them because they stand in the same directory as `dv.py`. For `create`, Python writes no cache files, so that the template stays as it is.
3. `create` has a parser of its own in `create.py`, so that a program that calls it gets every answer in JSON, also for a wrong command line ([its contract](../integration/create-json.md)). The other commands go on.
4. `argparse` reads the command line. A wrong one ends with exit code 2 and the usage of the command.
5. `main()` calls the function of the command. The function returns the exit code.
6. A script that cannot go on raises an exception, and `main()` turns it into a message and an exit code.

### Exit codes

| Code | Meaning | Where it comes from |
| --- | --- | --- |
| 0 | Done, and nothing is wrong | The return value of the function |
| 1 | A problem: a test that failed, an error in a workbook, a file that differs, a file that is missing | The return value, or the exception `ToolError` or `SpecError`. Also a Python that is too old |
| 2 | The command line is wrong | `argparse`, and `create` for a wrong option, name, copyright line or path |
| 3 | A part was not run, because a tool is missing. This is no pass | The exception `NotRun`. `vplan check` returns it when kirimasim-regress is missing or the registers were not compared |
| 4 | Nothing to check: no block has the key `formal` | `dv.py formal` alone. `tools/local_ci.py` shows it as `none` |

`vplan check` and `vplan export` handle the item table and the plan in one run. Their exit code is the worst of the two: 1 when either has a problem, else the larger code. When kirimasim-regress refuses the item table, `export` writes none of the copies.

### Messages

| A message that starts with | Means |
| --- | --- |
| `dv.py: not run:` | A tool is missing, and the rest of the line says which and how to get it. Exit code 3 |
| `dv.py:` | A problem that the scripts know, such as a file that is missing or that differs. Exit code 1 |
| `usage: dv.py` | The command line is wrong. Exit code 2 |
| `dv.py create:` | The answer of `create`, with its code, such as `OUTPUT_ALREADY_EXISTS` |
| `Traceback` | An error that no script expected. It is a bug of the scripts: report it with the command and its output |

For example, `dv.py sim --test t_smoke` without UVM ends with exit code 3:

```text
dv.py: not run: the UVM release is not here: run dv.py fetch-uvm
```

## Where the tools come from

`scripts/toolchain.py` finds the tools for every script, and `doctor` compares what it finds with the [pinned versions](../GLOSSARY.md#pinned-version) of [tools.lock.json](../../tools.lock.json).

| Tool | Found by | Without it |
| --- | --- | --- |
| kirimasim | `KIRIMASIM`, else `kirimasim` on `PATH` | `NotRun` in each command that needs it |
| UVM | `UVM_HOME`, else `third_party/uvm/2020.3.2/`, when it holds `src/uvm_pkg.sv` | `NotRun`: run `dv.py fetch-uvm` |
| kirimasim-regress, kirimasim-unr, the formal checkers, the sources of kirimasim | A directory of that name below `KIRIMA_TOOLS` | `NotRun`: set `KIRIMA_TOOLS` |
| The checkers of certificates | `PROOF_TOOLS`, else `proof-tools` below `KIRIMA_TOOLS`, when all five programs are there | `unr` tries no proof and says so |
| A C++ compiler | `CXX`, else `c++` | `NotRun`: the DPI-C library cannot be built |
| openpyxl | An import, the first time a workbook is opened. `regress` tries it before it builds | `NotRun`, with the command that installs it |

kirimasim-regress is not installed as a package. `toolchain.run_regress` starts it from its clone, as `python -m kirimasim_regress` with the same Python as `dv.py`, and with the `src/` of the clone on `PYTHONPATH`. `cov-report` runs `tools/merge_coverage.py` from the sources of kirimasim. It takes them at the commit of `tools.lock.json` or at that of the simulator in use, and refuses any other.

## Paths

Some defaults are fixed below the top of the repository, wherever you start the command. Others are paths below the current directory, so start `dv.py` from the top of the repository.

| Fixed below the top of the repository | Below the current directory |
| --- | --- |
| `tools.lock.json`, `third_party/uvm/` | `vplan/`, where the item table and the plan are found |
| `tb/sim.toml` (`--file`), `work/build/` | `vplan/spec.json` (`--spec`), `vplan/` of `vplan extract --out` |
| `docs/strategy/blocks.toml` (`--blocks`) | `work/assess/` (`assess --out`), and `work/assess/assess.json` of `vplan assess` |
| `work/sim/<test>-<seed>/` (`sim --out`) | `work/coverage/` (`cov-report --out`) |

Started from another directory, a command does not find the workbooks:

```text
dv.py: vplan/ has 0 files *_items.xlsx. Name the item table with --workbook
```

A file written for others names its source by its path below the top of the repository, or by its name alone when it lies outside, so that no path of one machine gets into a committed file.

## The commands by group

### Start a repository

- `doctor` asks each tool for its version, or the commit of its clone, and compares it with `tools.lock.json`. UVM is compared by one SHA-256 over all its files. A tool that only a part of the work needs may be missing: it is reported as `not found` or `not in KIRIMA_TOOLS`, and only `DIFFERS` and `MISSING` make exit code 1. The [user manual](../manual/USER_MANUAL.md#check-the-versions) shows its output.
- `fetch-uvm` downloads the archive of `tools.lock.json`, or takes the file of `--archive`, and checks its SHA-256. It unpacks the archive into a temporary directory beside the target, checks the SHA-256 over the unpacked files, and only then gives the directory its name. A broken run leaves no half of a library. When the target is there already with the right files, it does nothing; with other files, it refuses and changes nothing.
- `init` and `create` make a project. `init` changes this copy of the template, and `create` writes a new directory from the last commit of the template. Both show what they would do and write only with `--apply`. [The user manual](../manual/USER_MANUAL.md#make-a-project-from-a-copy) has the steps. A project has neither `scripts/init.py` nor `scripts/create.py`, and both commands then refuse.

### The workbooks

The commands of `dv.py vplan` keep the [verification item table](../GLOSSARY.md#verification-item) and the plan. Without `--workbook` and `--plan` they take the one file `vplan/*_items.xlsx` and the one file `vplan/*_plan.xlsx`. With two of either, the command stops and asks for the name. Without a plan, `check` and `export` look at the item table alone, and `sources`, `assess` and `progress` refuse.

| Step | Reads | Writes | Asks kirimasim-regress |
| --- | --- | --- | --- |
| `extract <docx>` | The specification in Word | `spec.txt` and `spec.json`. With `--check`, nothing | - |
| `template` | - | An empty workbook. It refuses a file that is there | `plan validate`, for `--check` of an item table |
| `registers` | `spec.json`, the register description | The register rows, and the sources in the sheet `about` | - |
| `check` | The workbooks, `spec.json`, the Word file, `tb/sim.toml`, `blocks.toml`, `tools.lock.json` | Nothing | `plan validate` |
| `diff <docx>` | `spec.json`, the new Word file, the item table | With `--mark`: the Status `changed` | - |
| `export` | The workbooks | `<name>_items.sheets.toml`, `<name>_items.toml`, `<name>_plan.toml` | `plan export`, or `plan check` with `--check` |
| `restore <copy>` | A TOML copy | A new workbook | - |
| `sources` | `spec.json`, the item table, `tools.lock.json` | The sheets `overview` and `environment` | - |
| `assess` | `work/assess/assess.json` | Candidates and open facts in the sheet `strategy` | - |
| `progress <dirs>` | The outputs of a regression, and a coverage summary | One row of the sheet `progress` | `report` |

`check` compares the workbooks with the text of the specification, with the names of the tests and builds of `tb/sim.toml` and with the formal targets of `blocks.toml` and the labels of their properties. It also refuses a workbook whose sheet `about` names another version of the specification than the extracted one. `export` writes two copies of the item table: `<name>_items.toml`, written by kirimasim-regress for its runs, and `<name>_items.sheets.toml`, every sheet for git and for `restore`. The [guide to the item table](vplan.md) and the [user manual](../manual/USER_MANUAL.md#keep-the-verification-item-table) say when to run each step.

### The facts of the blocks

- `assess` reads each block of `blocks.toml` with `kirimasim inspect` and writes facts and candidates for the methods. With both formal checkers it also asks them whether they take each block. Without them those facts stay `not_run`, and the command still ends with 0, unless `--max-depth` asks for the checkers. Exit code 1 means that kirimasim did not give the ports of a block. With `--unr` it takes the missed covers and the answers of kirimasim-unr from the directory of `dv.py unr --coverage`.
- `formal` gives each formal target to both checkers, compares their answers, and replays each counterexample in kirimasim (`replay.py`). The checkers take one file, so `joined.py` joins the sources of a block with other blocks inside into `<out>/<target>/made/design.sv`, after `kirimasim inspect` has named the instances. For each one that the replay confirms, it writes a table of the samples (`counterexample.txt`) and a command file for the viewer Surfer (`view.sucl`) beside the waveform, and prints the shortest table. It does not start Surfer. It writes `formal.json`, which kirimasim-regress reads. `--out` must name a new directory. The [guide to the formal checkers](formal-tools.md) explains the results.
- `unr` asks kirimasim-unr about the covers of each formal target that no run reached, and about the toggles of `unr/<block>/toggles.toml`. For each block it reads the ports with `kirimasim inspect`, writes an idle testbench (or takes `unr/<block>/tb.sv`), simulates the block, writes the plan `plan.json`, and starts `python -m kirimasim_unr analyze` from the clone. An answer that stays open is no error. Exit code 1 means that a plan was refused, that the coverage does not know the block, or that an answer does not count. The [guide to missed points](unr.md) explains the answers.

### The runs

- `build` builds each testbench of `tb/sim.toml` once, as a [saved SIR](../GLOSSARY.md#saved-sir) with its DPI-C library. A digest of the sources, the options and the tools is kept beside it, so a build whose inputs changed is made again.
- `sim` runs one test with one seed on that build, which it makes first when it is missing or old, and judges the run. The run directory gets the log, the result files and, with `--cov` and `--waves`, the coverage and the waveform ([files of a run](../manual/REFERENCE.md#files-of-a-run)).
- `cov-report` merges the coverage of the passing runs below the directories it gets, and lists the points that no run of any build reached.
- `perf` prints what the performance monitor of a run measured.
- `regress` runs a [regression](../GLOSSARY.md#regression). The [user manual](../manual/USER_MANUAL.md#run-a-regression) has a figure of it:
  1. It refuses an `--out` that exists, a TOML copy that is not that of the item table (`plan check`), a tag that no row has, and `--wave-rerun` with a table that has no `wave_arg`.
  2. With `--tag nightly` it looks for both checkers first, and draws a master seed. `--master-seed` gives one for any tag.
  3. It builds the testbenches of the selected rows, with coverage.
  4. kirimasim-regress runs the tests with the tags of `--tag` into `<out>/sim`. For each run it starts a [runner](../GLOSSARY.md#runner) of `regress/runners/`, which calls `sim.py`. When kirimasim-regress marks a job with `KIRIMASIM_REGRESS_JOB`, the item table's `timeout` limits the job. The runner sets a separate simulator limit only for an explicit `--timeout`. With `--wave-rerun`, kirimasim-regress starts each failed job once more, with the words of `wave_arg` from the item table behind its command: `--waves`. Its results have a row for each of the two attempts, and the key `wave` marks the second one.
  5. `cov-report` merges their coverage into `<out>/coverage`. It leaves out the attempts that `results.jsonl` marks with `wave`.
  6. With `--evidence`, kirimasim-regress judges the items that rest on assertions and covers into `<out>/evidence`, and the runners read the merged coverage.
  7. With `--formal`, it judges the items that rest on a formal target into `<out>/formal`, last and one at a time, because the answer of a checker depends on the time that it gets.
  8. kirimasim-regress writes `report.xlsx` for each step, and `regression.py` adds the steps up in `summary.json`, `summary.md` and `junit.xml` ([format](../manual/REFERENCE.md#summary-of-a-regression)). It counts the first attempt of each job, and names the second one below the failure.
  9. The exit code is 1 when any of these steps failed.
- `signoff` reads the summary of a regression, those of nightly ones, `mutants.json`, both workbooks and the tables of `docs/reviews/`, and writes the [sign-off record](../signoff/README.md). It runs nothing again, and leaves the decisions to a person.
- `figures` compares the figures of a report with the files that they come from ([format](../manual/REFERENCE.md#figures-of-a-report)).

## Files that pass from one command to the next

| File | Written by | Read by |
| --- | --- | --- |
| `vplan/spec.json` | `vplan extract` | `vplan registers`, `check`, `diff`, `sources` |
| `vplan/<name>_items.xlsx` | You, an assistant, `vplan template`, `registers`, `diff --mark`, `restore` | Every step of `vplan`, `regress` |
| `vplan/<name>_items.toml` | `vplan export` | `regress`, through kirimasim-regress |
| `vplan/<name>_plan.xlsx` | You, an assistant, `vplan template`, `sources`, `assess`, `progress` | `vplan check`, `export` |
| `work/assess/assess.json` | `assess` | `vplan assess` |
| `work/sim/<test>-<seed>/run.json` | `sim` | `cov-report`, `perf` reads `perf.json` beside it |
| `<out>/sim`, `<out>/evidence`, `<out>/formal` | `regress` | `vplan progress` |
| `summary.json` of a coverage directory | `cov-report`, `regress` | `vplan progress --coverage`, the runners of `--evidence`, `unr --coverage` |
| `<out>/summary.json` of a regression | `regress` | `signoff`, `figures` |
| `<out>/mutants.json` | `mutate.py` | `signoff` |
| `<out>/unr.json` | `unr` | `assess --unr` |

A change of the item table therefore needs `vplan export` before the next regression: `regress` refuses an old copy. The order of the whole work is in the [guide to building an environment](building.md#the-steps-at-a-glance).

## Change or add a command

1. Write the work in a script of `scripts/`, not in `dv.py`, with the two licence lines at its top. A unit test in `tests/` can then call it without a command line.
2. Add a function `run_<name>` to `dv.py` that returns the exit code: 0, 1, or 3 for a part that was not run.
3. Raise `NotRun` for a missing tool and `ToolError` for any other problem. Do not print a traceback for a problem that you expected.
4. Find tools with `toolchain.py`. Start them as lists of arguments, never through a shell.
5. Add the parser of the command in `main()`, with a help text for each option, and call the function before the lines that read `options.step`, which only the commands of `vplan` have.
6. Name a default path below `toolchain.ROOT` unless the command works on the current directory.
7. Add the command to the docstring of `dv.py`, to the [user manual](../manual/USER_MANUAL.md#the-commands-at-a-glance) and to this guide, in both languages. A new file needs a line in `init/files.toml`. Section 12 of the [plan](../PLAN.md#12-entry-point-and-layout) lists the commands; a change there is for the maintainer to approve.
8. Run `python3 tools/local_ci.py` before a push.

## What was checked

On Linux x86-64 with Python 3.13, kirimasim 0.7.0 and kirimasim-regress at its pinned commit, without UVM and without the formal checkers, on 2026-12-21:

- `dv.py --help` and the help of each command, from which the options here are taken;
- `doctor`, which reported UVM as `MISSING`, with exit code 1;
- `vplan check`, `vplan export --check` and `vplan extract docs/dut/cmd_dma_spec.docx --check`, each with exit code 0;
- `assess --block cmd_dma_cq`, with exit code 0 and the facts of the checkers left out;
- `sim`, `regress` and `formal`, each with exit code 3 and the message of what was missing;
- a wrong command line, with exit code 2, and `vplan check` from another directory, with exit code 1.

The [0.7.4 check](../notes/kirimasim-0.7.4.md) includes UVM. The CI workflow runs simulation on Ubuntu and macOS. A separate Formal workflow runs the two checkers on Ubuntu. For the original results see [M4](../notes/m4-environment.md), [M5](../notes/m5-performance.md) and [M6](../notes/m6-formal.md).
