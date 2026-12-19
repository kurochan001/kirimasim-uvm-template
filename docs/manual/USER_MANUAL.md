# User manual

[日本語](USER_MANUAL.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.6.2, UVM 2020.3.2.

The first parts are written: setting up the tools, judging a run and running every check (M0), and extracting a specification and generating the register files (M1a). Later milestones add their commands, and M8 completes the manual. The commands were run on macOS arm64. On Linux x86-64 the workflow of CI runs them; a command for Linux alone is marked as not run here.

## Set up

### What you need

- Linux x86-64 with glibc 2.38 or later, or macOS on Apple silicon.
- Python 3.12. The scripts accept 3.11, but kirimasim-unr needs 3.12.
- Git, and the `gh` command or a browser for the downloads.
- A C++ compiler named `c++`, or one named by the environment variable `CXX`. It builds the [DPI-C](../GLOSSARY.md#dpi-c) libraries.

[tools.lock.json](../../tools.lock.json) has the version of every tool.

### Install kirimasim

Download the release outside this repository, in a new directory, and compare the archive with the sums of the release. On Apple silicon:

```sh
gh release download v0.6.2 --repo kurochan001/kirimasim \
  --pattern '*macos-arm64.tar.gz' --pattern '*SHA256SUMS'
shasum -a 256 -c --ignore-missing kirimasim-0.6.2-SHA256SUMS
tar -xzf kirimasim-0.6.2-macos-arm64.tar.gz
```

On Linux the archive is `kirimasim-0.6.2-linux-x86_64.tar.gz`, and the command for the sums is `sha256sum -c --ignore-missing` (not run here; CI installs the archive with kirimasim's own action).

Then name the executable. The scripts read `KIRIMASIM`, and without it they look for `kirimasim` on `PATH`:

```sh
export KIRIMASIM="$PWD/kirimasim-0.6.2-macos-arm64/bin/kirimasim"
```

The macOS archive of 0.6.2 cannot run DPI-C code that uses the functions of `svdpi.h`, such as code with open arrays. See gap G2 in the [tool gaps](../notes/tool-gaps.md).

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

### The other tools of the series

Clone them side by side, outside this repository, at the commits of `tools.lock.json`, and set `KIRIMA_TOOLS` to the directory that holds the clones. M0 uses kirimasim-unr alone:

```sh
git clone https://github.com/kurochan001/kirimasim-unr.git
git -C kirimasim-unr checkout c29566a78510920cc439b3a1803522062d56a07e
export KIRIMA_TOOLS="$PWD"
```

### Check the versions

<!-- run: kirimasim uvm -->
```sh
python3 scripts/dv.py doctor
```

Output on macOS, with kirimasim-unr alone under `KIRIMA_TOOLS`:

```text
Darwin arm64; pinned versions from tools.lock.json
ok         python                   pinned 3.12 (3.11 or later); found 3.14
ok         kirimasim                pinned 0.6.2 (e5be7a7c9d8d); found 0.6.2 (e5be7a7c9d8d)
ok         uvm                      pinned 2020.3.2; found 2020.3.2
not found  openpyxl                 pinned 3.1.5; needed from M1b
not found  et-xmlfile               pinned 2.0.0; needed from M1b
ok         kirimasim-unr            pinned c29566a78510; found c29566a78510
not found  kirimasim-formal         pinned 5cca4536bf33; needed from M2; set KIRIMA_TOOLS
not found  kirimasim-formal-native  pinned 1cecfc1441c5; needed from M2; set KIRIMA_TOOLS
not found  kirimasim-regress        pinned ee3f6afd4d00; needed from M4; set KIRIMA_TOOLS
not found  kirimasim-vscode         pinned 19292db81765; needed from M7; set KIRIMA_TOOLS
0 problem(s)
```

| State | Meaning |
| --- | --- |
| `ok` | The pinned version, or for Python an accepted one |
| `DIFFERS` | Another version or commit, or files that were changed |
| `MISSING` | Not found, and needed now |
| `not found` | Not found, and needed only from a later milestone or for a part of the checks |

The exit code is 1 when a line says `DIFFERS` or `MISSING`.

## Judge a run

`scripts/verdict.py` decides whether a simulation passed, from its log, its result file and its exit code. A UVM test that reports errors still ends with exit code 0, so the exit code alone says little.

Run a test with `--fail-on-error`, `--result=<file>` and `--max-time=<time>`, and keep its output, stdout and stderr, in a file. Then:

```sh
python3 scripts/verdict.py --test t_regs --kind register --log run.log --result result.json --exit-code 0
```

| Option | Value |
| --- | --- |
| `--test` | The test that you asked for. The log must name it |
| `--kind` | `uvm` for the common criteria, `register` and `dma` for those and the line of the register test or of the [scoreboard](../GLOSSARY.md#scoreboard) |
| `--log`, `--result` | The output and the result file |
| `--exit-code` | The exit code of kirimasim |

It prints `PASS` or `FAIL` with every reason. The exit code is 0 for a pass and 1 for a failure. A missing summary, a missing result file and a missing count are failures. The criteria are in section 10 of the [plan](../PLAN.md#10-regression-and-reports).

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

It writes the RTL register block, the register model of UVM, a C header and the [register table](../dut/registers.md) in both languages. With `--check` it compares them and writes nothing. The [guide](../guide/building.md#step-2-the-register-description) explains the register description.

## Run every check

```sh
python3 tools/local_ci.py
```

| Check | What it does |
| --- | --- |
| `licence` | The licence lines of the source files |
| `content` | No path of one machine. No name of a person or a company in the properties, the comments and the changes of a Word or Excel file |
| `generated` | The register files match the register description, and `vplan/` matches the Word file |
| `commits` | Addresses, first lines and trailers of the commits that are not pushed yet |
| `docs` | `tools/check_docs.py --run`: links, pairs of languages, glossary entries, and the marked commands |
| `tests` | The unit tests |
| `sims` | `tests/sims/run.py`: parts of the template, each simulated by itself |
| `trials` | The [trials of M0](../notes/m0-probes.md) on kirimasim |

`PART` in the summary means that something in the check was not run. The script lists what, and it is not a pass. With `--strict`, as in CI, it is a failure. `--only <check>` runs some of the checks. The logs of a failed run stay under `work/`.

## Troubleshooting

| Message | What to do |
| --- | --- |
| `kirimasim is not found` | Set `KIRIMASIM` to the executable, or put it on `PATH` |
| `UVM is not found` | Run `dv.py fetch-uvm`, or correct `UVM_HOME` |
| `the download failed` | Use `fetch-uvm --archive` |
| `the file has ... tracked change(s)` | Accept or reject the changes in Word, save the file, and extract it again |
| `it names a person or a company` | Word or Excel wrote a name into the file. Remove the personal information in Word and save it again |
| `differs from the Word file` | Run `dv.py vplan extract` without `--check`, and commit the two files with the Word file |
| `differs from the release` | A file of UVM was changed. Move the directory away and fetch again |
| `gap G2: this kirimasim executable does not export the functions of svdpi.h` | Expected with the macOS archive of 0.6.2. See the [tool gaps](../notes/tool-gaps.md) |
| `cannot open DPI library` | `-sv_lib` takes the name without its suffix. The file ends in `.so` on Linux and in `.dylib` on macOS |
