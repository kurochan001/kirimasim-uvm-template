# Reference

[日本語](REFERENCE.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1.

The formats of the files that people and scripts share. Later milestones add theirs. The [user manual](USER_MANUAL.md) shows the commands at work.

## Settings of the repository

`project.toml` says what the repository is, and which of its own rules the checks enforce. `dv.py init` and `dv.py create` write it for a project. A missing key, an unknown one and a value of another type are errors, so that no check gets weaker in silence.

| Key | Content |
| --- | --- |
| `schema` | `kirimasim-uvm-template.project/1` |
| `name` | The name of the repository |
| `role` | `template`, or `project` for a repository made from it. The template keeps every rule |
| `authors` | The author that the scripts write into a workbook |
| `[template]` `repository` | The address of the template. Links to files that a project does not have go there |
| `[licence]` `header` | The first lines of each source file of your own, without the marks of a comment. The generators write them too. With an empty list, a generated file starts without them |

The keys of `[checks]` are `true` or `false`:

| Key | Rule | Check | In a new project |
| --- | --- | --- | --- |
| `licence_lines` | A source file starts with `header`, or with the two lines of the template | `licence` | On with `--copyright` |
| `office_names` | A Word or Excel file names no person and no company | `content` | Off |
| `noreply_address` | The addresses of a commit are noreply addresses | `commits` | Off |
| `commit_messages` | The first line has at most 72 characters, and two trailers are not used | `commits` | Off |
| `language_pairs` | Each document has an English and a Japanese version with the same headings | `docs` | Off |
| `no_bold` | The documents have no bold text | `docs` | Off |

No other check can be switched off here. Links, paths of one machine, the checks of the workbooks, simulations and mutants hold in every project.

## A project in a new directory

`dv.py create` makes a project from a clone of the template ([how](USER_MANUAL.md#make-a-project-in-a-new-directory)).

| Option | Meaning |
| --- | --- |
| `--name <name>` | The name of the design: small letters, digits and `_`, with a letter first. Needed |
| `--output <directory>` | The new directory. It must not exist, its parent must, and it lies outside of the template. `~` is not expanded. Needed |
| `--copyright <line>` | The first line of your source files. Without it the rule `licence_lines` is off |
| `--apply` | Make the project. Without it the command shows what it would do |
| `--expect-plan-id <planId>` | Stop with `TEMPLATE_CHANGED` when the plan is not the one of a preview |
| `--git-init` | Make a Git repository of the project. Nothing is staged or committed |
| `--list` | Name every file |
| `--json` | Write one JSON document to the standard output. Messages go to the standard error output |

An option has to be written in full. The exit code is 0 for a preview and for a project that was made, 1 when it could not be made, 2 for a wrong argument, and 3 when Git, Python 3.12 or a fitting system is missing. The [contract](../integration/create-json.md#errors) lists the codes of the errors, and the [JSON Schema](../../schemas/create-1.schema.json) is its master.

## Verification item table

An Excel workbook. An empty one comes from `dv.py vplan template --kind items`, and [docs/templates](../templates/items_template.xlsx) has it ready, also with [Japanese headings](../templates/items_template.ja.xlsx). The scripts find a column by its heading in either language, in any place. A column of your own gives a warning and stays.

### Sheets

| Sheet | One row for each | Read by |
| --- | --- | --- |
| `guide` | Column: what to write in it | People and assistants |
| `requirements` | Requirement of the specification | `dv.py` |
| `plan` | Verification item, and each further test of it | `dv.py` and kirimasim-regress |
| `spec_notes` | Text that states no requirement | `dv.py` |
| `questions` | Point that the specification leaves open | `dv.py` |
| `drafting` | Session that drafted rows | `dv.py` |
| `builds` | As kirimasim-regress has it. The runners of this template do not need it | kirimasim-regress |
| `defaults` | Field: `timeout` (`25m`), `out_arg` (`--out`), `junit` (`junit.xml`), `seed_arg` (`--seed={seed}`), `wave_arg` (`--waves`). They hold for every test whose row says nothing else. The runners need the last four as they are | kirimasim-regress |
| `about` | Field: `name`, `source.spec`, `source.spec_sha256`, `source.registers` | `dv.py` and kirimasim-regress |

### Columns of requirements

| Column | Content | Needed |
| --- | --- | --- |
| Req ID | `RQ-<area>-<number>`. `RQ-REG-` is kept for generated rows | Yes |
| Section | The number of the section, and its heading | The number |
| Quote | Exact text of that section, one passage on each line of the cell. The cells of a table row are joined by `\|` | Yes |
| Statement | What must hold, in one sentence | Yes |
| Kind | `function`, `register`, `interface`, `error`, `reset`, `performance`, `configuration` | Yes |
| Status | `draft`, `reviewed`, `changed`, `out of scope` | Yes |
| Drafted by | The assistant with its model, the command, or the role of a person | Yes |
| Reviewed by, Review date | The person who approved the row, and a date such as `2026-12-19` | With `reviewed` |
| Notes | Free text | With `out of scope` |

### Columns of plan

| Column | Content | Needed |
| --- | --- | --- |
| ID | `<area>-<number>`. `REG-` is kept for generated rows. Empty for a further test of the item above | Yes |
| Title | What is verified | Yes |
| Priority | `1` first regression, `2` sign-off, `3` wanted | Yes |
| Refs | Req IDs, separated by `;` | Yes |
| Method | `simulation`, `assertion`, `covergroup`, `formal property`, `equivalence`, `UNR`, `review` | Yes |
| Scenario | What the stimulus does | Not for `equivalence`, `UNR`, `review` |
| Check | What decides between pass and fail | Yes |
| To cover | What must have happened for a pass to count | No |
| Status, Drafted by, Reviewed by, Review date, Notes | As in `requirements` | As there |
| Test, Build, Script, Args, Seeds, Timeout, Tags, Coverage goals, Skip, Known issue | As kirimasim-regress reads them, when the test exists | No |
| Measurements | The [limits of measured values](../guide/vplan.md#limits-of-measured-values) as JSON. A table from before this column is still read | No |
| Formal | For an item with the runner `formal.py`: `{"manifest": "formal.json"}`. The report of kirimasim-regress then lists each property with its status and its depth. A table from before this column is still read | No |
| Functional coverage | For `sim.py` enter `coverage-cases.json`. It lists the result files of the tests | No |
| Experiment evidence | For `sim.py` enter `experiment.json`. It identifies the build inputs and simulator version for comparisons | No |

On the first row of an item, enter a JSON array in Coverage goals, for example `[{"group":"apb_agent_pkg::apb_coverage::transfers","percent":100}]`. With goals in the plan, `dv.py regress` passes `--coverage` to the simulation step. Each build must reach the goal using only the tests of that item. An item can fail its goal even when all its tests pass. See the missed bins in `sim/summary.md` and `sim/report.xlsx`. Older tables without the new columns remain readable.

### Rows with a test

The column Script names one of the runners in `regress/runners/`. Three examples:

| Runs | Test | Script | Args | Seeds | Tags | Formal |
| --- | --- | --- | --- | --- | --- | --- |
| A simulation | `t_regs` | `regress/runners/sim.py` | `--test t_regs` | `3` | `functional; smoke` | |
| Assertions and covers in the coverage of the regression | `e_ports` | `regress/runners/evidence.py` | `--assert ap_widths --cover cp_compared` | | `evidence` | |
| Properties of a formal target | `f_arb` | `regress/runners/formal.py` | `--block my_arb --assert ap_onehot --cover cp_both` | | `formal` | `{"manifest": "formal.json"}` |

- A name in the column Test stands once in the sheet. When one test serves several items, give the test to one item, and split it or write a further one for the others.
- Seeds is a number of seeds, from 1 on, or a list in brackets with semicolons: `[1; 7]`. A nightly regression draws new seeds for a number. It keeps a list as it is.
- An item with a second test gets a row below its own, with an empty ID.

### Columns of the other sheets

| Sheet | Columns | Rules |
| --- | --- | --- |
| `spec_notes` | Section, Paragraph, Reason, Drafted by, Reviewed by | Paragraph is the exact start of one text of the section. Empty, it covers the section and those below it. The section `0` is the text before the first heading |
| `questions` | ID, Section, Question, Raised by, Answer, Answered by | An answer needs Answered by |
| `drafting` | Date, Assistant, Model and version, Sections, Prompt version, Run by | Date, Assistant and Run by are needed |

### Checks

`dv.py vplan check` prints the sheet and the cell of each problem, or the number of a text of the specification in brackets.

| Level | Problem |
| --- | --- |
| Error | A quote that the section does not have, or that fits several of its texts |
| Error | A text of the specification that nobody quotes and no note covers. Headings, captions and header rows do not count |
| Error | A requirement without an item, and a reference without a requirement. An item that is out of scope does not count |
| Error | An ID used twice, an empty cell that is needed, a value outside the lists, a formula |
| Error | A generated row that is missing or was edited, and a register table that differs from the register description |
| Error | A workbook, an extracted text and a Word file of different versions |
| Error | What `plan validate` of kirimasim-regress calls an error |
| Error | A test, an assertion, a cover or a covergroup in Args that the sources do not have, and a Script that does not exist |
| Warning | A sentence of a quoted paragraph, or a cell of a quoted row, that is in no quote |
| Warning | A note on a text that a requirement quotes |
| Warning | A column that the template does not have, and rows outside the Excel table |
| Error with `--signoff` | A row without a review, an item without a test, a question without an answer. An item with the method `review` needs no test |

Quotes are compared after Unicode normalization (NFKC), with one space for any white space, plain quotation marks and dashes, and without `|`. Capital letters count.

## Verification plan workbook

An Excel workbook with the strategy, the completion criteria, the risks and the schedule. An empty one comes from `dv.py vplan template --kind plan`, and [docs/templates](../templates/plan_template.xlsx) has it ready, also with [Japanese headings](../templates/plan_template.ja.xlsx).

### Sheets of the plan

| Sheet | One row for each | Columns |
| --- | --- | --- |
| `guide` | Column | What to write in it |
| `overview` | Field | `name`, `version`, `source.spec`, `source.spec_sha256`, `source.items`, `source.items_sha256`, `scope.in`, `scope.out`, `first_week`, `signoff_week`. Only `first_week` may be empty |
| `strategy` | Block or feature | Block or feature, Methods, Candidates, Open facts, Reason, Limits, Owner, Status |
| `criteria` | Completion criterion | ID, Criterion, Measure, Target, Source, Status |
| `risks` | Risk | ID, Risk, Impact, Likelihood, Mitigation, Owner, Status |
| `environment` | Tool of `tools.lock.json` | Name, Version, Role |
| `team` | Owner | Owner, Notes. Beside the table, the person-days under W1 to W52 |
| `schedule` | Task or milestone | ID, Task, Covers, Depends on, Effort, Basis, Owner, Start week, End week, Status. Beside the table, two dates and the bars. Without rows there are no bars |
| `progress` | Snapshot of a regression | Date, Week, Run, Items planned, Items with a test, Items passed, Functional coverage, Code coverage, Open questions, Open failures. Beside the table, a chart of the items up to the last row |
| `drafting` | Session that drafted rows | As in the item table |

`strategy`, `criteria`, `risks` and `schedule` also have Drafted by, Reviewed by and Review date.

| Column | Values |
| --- | --- |
| Methods | Those of the item table, separated by `;` |
| Measure | `regression`, `functional coverage`, `code coverage`, `UNR`, `formal`, `mutants`, `review`, `questions`, `manual` |
| Status of `strategy` and `criteria` | `draft`, `reviewed`, `changed`, `out of scope` |
| Status of `risks` | `open`, `accepted`, `closed` |
| Status of `schedule` | `planned`, `in progress`, `late`, `done`. It gives the bar its colour |
| Impact, Likelihood | `low`, `medium`, `high` |
| Covers | Names of blocks, IDs of items, and areas of items such as `ARB-*`, separated by `;` |
| ID | `C-01`, `R-01`, `T-01` and so on |

### Values of progress

| Column | Where the value comes from |
| --- | --- |
| Date, Run | The end of the regression, in UTC, and the name of its directory. `(partial)` when some runs were not selected |
| Week | `--week`, or the date and `first_week`. Empty without either |
| Items planned, Items with a test | The item table, without the items out of scope |
| Items passed | The verdicts of kirimasim-regress, whose required coverage goals count too |
| Functional coverage | `--coverage`: the share of counted bins that reached their threshold. Of a [summary](#coverage-summary), those of its first build |
| Code coverage | `--coverage`: the points with a count, of all points, for `line`, `branch` and `toggle` apart. Points that kirimasim lists as unmeasured are in neither number. Of a summary, the code of the design alone |
| Open questions | The questions of the item table without an answer |
| Open failures | The tests that failed, ended in error or ran out of time, with the known failures |

A share is rounded down to one decimal, so `100.0 %` means every one. An empty cell was not measured, and is not 0.

### Checks of the plan

| Level | Problem |
| --- | --- |
| Error | A block of [blocks.toml](../strategy/blocks.toml) without a row in `strategy` |
| Error | A block or an item that no task covers, and a name in Covers that fits nothing |
| Error | A task that depends on one that does not exist or ends later, and a cycle |
| Error | A task after the week of the sign-off, and no milestone in that week |
| Error | A milestone, which has the effort 0, over more than one week. An effort without a basis |
| Error | An owner that `team` does not have |
| Error | A version that differs from `tools.lock.json`. A specification or an item table that is not the current one |
| Error | An ID used twice, an empty cell that is needed, a value outside the lists, a formula in a table |
| Warning | An owner with more work in a week than the person-days in `team`. The effort of a task spreads evenly over its weeks |
| Listed | A row of `strategy` whose methods differ from the candidates. It is no fault |
| Error with `--signoff` | A row without a review |

## Text of a specification

`dv.py vplan extract` writes `spec.json` with the schema `kirimasim-uvm-template.spec/1`, and the same content for people in `spec.txt`.

| Key | Content |
| --- | --- |
| `source`, `source_sha256` | The Word file and its hash |
| `sections` | `number`, `title`, `level`, `path` (the headings above it) |
| `items` | `id` such as `5.3#2`, `kind`, `section`, `text`, `sha256`. A table row also has `table`, `cells` and `header` |
| `left_out` | What the text does not hold, with counts |
| `comments` | The number of comments in the file |

The kinds are `paragraph`, `list`, `caption`, `footnote`, `title`, `header` and `row`. The number in an `id` changes when a text is added before it, so cite the section and the words, not the `id`.

## Register description

`scripts/gen_regs.py` reads a file `rtl/regs/<name>_regs.toml` with the schema `kirimasim-uvm-template.regs/1`. An unknown key is an error.

| Part | Content |
| --- | --- |
| `[block]` | `name` in small letters, and `address_width`, the number of address bits |
| `[outputs]` | The paths of the five files that it writes: `rtl`, `uvm`, `header`, `document` and `document_ja`. The last one may be left out |
| `[parameters.<NAME>]` | `default`, `min` and `max` of a parameter that gives the number of copies of a register. Optional |
| `[conditions.<name>]` | When a write is accepted. It holds while every field of `all_zero` is 0, or while a field of `any_one` is 1. `text` and `text_ja` say it in words. Optional |
| `[[register]]` | `name`, `offset` and the list `field`. With `count`, the name of a parameter, and `stride`, the register has several copies |

The keys of a field:

| Key | Content |
| --- | --- |
| `name` | Upper-case letters, digits and underscores |
| `bits` | `"7"` or `"7:0"` |
| `access` | `RW`, `RO`, `W1C` (hardware sets, software writes 1 to clear, and a set in the same cycle wins) or `WO` (a doorbell: a strobe and a value, nothing is stored) |
| `reset` | The value after reset. A `WO` field has none |
| `constant` | `true` for an `RO` field that is always its reset value |
| `min`, `max` | The values that a write may have |
| `less_than` | The field, as `REGISTER.FIELD`, that a written value must stay below. In a register with copies, it is the field of the same copy |
| `writable` | The condition under which a write is accepted |
| `set_when` | The condition under which a write may change a field of one bit from 0 to 1 |
| `rise` | `true` gives the RTL an output that is 1 in the cycle that ends with a change from 0 to 1 |
| `text`, `text_ja` | The description for the register table. `text_ja` is needed when `[outputs]` has `document_ja` |

A write that one of these limits refuses completes with [PSLVERR](../GLOSSARY.md#pslverr) and changes nothing. A register with a limit on its values, with `set_when` or with a doorbell stays out of UVM's bit-bash sequence.

### What the generated block does

The register block speaks APB4 with 32 bits of data. Your specification needs these rules before the block is there:

| Access | What happens |
| --- | --- |
| Every access | PREADY is always 1, so there are no wait states. A write takes effect at the rising edge that ends the access phase |
| An address without a register, also one that is no multiple of 4 | PSLVERR. A read returns 0 |
| A write with PSTRB other than 0xF | PSLVERR, and nothing changes |
| A write that a limit or a condition refuses | PSLVERR, and nothing changes |
| A write to an `RO` field or a reserved bit | It is ignored, without PSLVERR |
| A read of a `WO` field or a reserved bit | 0 |

A register is written as a whole: when one of its fields refuses the value, the other fields keep theirs too. The ports toward your logic have the name of the register and the field in small letters, such as `ctrl_enable`:

| Access | Ports |
| --- | --- |
| `RW` | `ctrl_enable_o`, and `ctrl_enable_rise_o` with `rise` |
| `RO` | `ctrl_enable_i`, and none with `constant` |
| `W1C` | `ctrl_enable_set_i`, `ctrl_enable_o`, and `ctrl_enable_clear_o` |
| `WO` | `ctrl_enable_o` with the value, and `ctrl_enable_we_o`, which is 1 for the cycle of the write |

## TOML copies of the workbooks

| File | Content |
| --- | --- |
| `<name>_plan.toml` | Every row of every sheet of the plan but `guide`. Written by `dv.py vplan export` |
| `<name>_items.sheets.toml` | The same for the item table |
| `<name>_items.toml` | The items as kirimasim-regress reads them, without the columns that only this template has. Written by `kirimasim-regress plan export`, which the same command calls |

They are for git and for scripts. The workbook is the master. The first two have this form (schema `kirimasim-uvm-template.sheets/1`):

| Part | Meaning |
| --- | --- |
| `schema`, `kind`, `headings` | The form of the file, `items` or `plan`, and the language of the headings of the workbook, `en` or `ja` |
| `[[<sheet>]]` | One row, in the order of the sheet |
| Keys | The English heading in small letters, with `_` for each space: `id`, `depends_on`, `reviewed_by`. This holds for a workbook with Japanese headings too. An empty cell has no key |
| Values | A number where the cell holds a number, else a text. Values separated by `;` stay one text |
| `days` in `[[team]]` | The person-days of each week, such as `{ W1 = 5, W2 = 2.5 }` |

The dates beside the schedule are formulas, and the template has them.

## Testbenches and tests

`tb/sim.toml` lists them. `dv.py build`, `dv.py sim` and the runner of the regression read it, so no script names a design. `--file` names another list, such as that of the second design in `tests/reuse/`. An unknown key, a name used twice and a file that does not exist are errors.

Each `[[build]]` is a testbench:

| Key | Content |
| --- | --- |
| `name` | Letters, digits and `_` |
| `base` | A build that stands above. This one takes all its keys, and changes those that it names |
| `top` | The top module |
| `design` | A block of [blocks.toml](../strategy/blocks.toml). Its files come first, and their code coverage is that of the design |
| `files` | The other files, in the order of compilation |
| `include` | Directories for `` `include `` |
| `defines` | Macros, such as `NUM_SQ=4` |
| `dpi` | C++ sources of the DPI-C functions |
| `scope` | The instance below which code coverage is measured. The default is `top` |
| `fails` | A text. This build has to stop with an error that contains it, and it has no tests. A build that succeeds, or that stops for another reason, is a failure |

Each `[[test]]` is a test of UVM:

| Key | Content |
| --- | --- |
| `name` | The class of the test |
| `build` | The testbench |
| `kind` | `uvm`, `register` or `scoreboard`: which [lines of the log](#lines-of-a-log) it needs |
| `max_time` | The limit of simulated time. The default is `50ms` |
| `inputs` | Optional table of plusarg names and project-relative files read at run time |

For example, add the following line to a `[[test]]` entry whose testbench loads a memory image.

```toml
inputs = { image = "images/hello.hex", expected = "vectors/hello.txt" }
```

The runner passes `+image=images/hello.hex` and `+expected=vectors/hello.txt` as separate arguments. The testbench can read each path with `$value$plusargs`. Keep input data outside the directories scanned for build sources, such as the include and DPI directories. Then replacing an image reuses the saved design.

Use a unique name of letters, digits or underscores. Names beginning with `UVM_` and the names `PERF_FILE`, `DV_SYNC_RANDOM` and `DV_SYNC_SEED` are reserved. Use regular files inside the project. Paths are relative to the project root even with `--file`. Do not use `..` or links that lead outside the project. Only the selected test needs its files to be present.

When a test declares inputs, `run.json` adds `inputs` and `inputs_sha256`. Each entry such as `inputs.image` records the path and SHA-256 of the file. The second field hashes the complete table including the names and paths. The runner checks the files before and after simulation. Do not edit them during the run.

Use `dv.py sim --expect-inputs <inputs_sha256>` with the original test and seed to check a replay. The printed retry command includes the digest. A missing file or a changed input stops the retry before the simulator starts. A regression wave retry checks the first attempt's record. If the job timed out before writing it, the runner checks `inputs.json` instead. To test new firmware intentionally, omit `--expect-inputs` and choose a fresh `--out`.

The regression starts a script of `regress/runners/` for each job. The column Script of the item table names it, and Args has its options:

| Script | Options | What it does |
| --- | --- | --- |
| `sim.py` | `--test <name> ...`, `--build <name>` | Runs one or more tests with the seed of the job. `--build` runs them on another build than their own. The job passes when every test passes. With `--waves` each test writes its waveforms |
| `build.py` | `--build <name> ...` | Makes the builds. A build with the key `fails` passes when it is refused as the key says |
| `evidence.py` | [Evidence for an item](#evidence-for-an-item) | Reads the coverage of the regression |
| `formal.py` | [Formal properties for an item](#formal-properties-for-an-item) | Asks both checkers |

Do not write `--waves` into the column Args. The second run of a failed job gets it from `wave_arg` ([manual](USER_MANUAL.md#get-the-waveforms-of-the-failures)). Each runner takes it, and only `sim.py` does something with it.

## Lines of a log

The test prints them in its report phase, and `scripts/verdict.py` reads them. A missing line is a failure.

| Line | Kind | A pass needs |
| --- | --- | --- |
| `SCOREBOARD: expected <n> completed <n> extra <n> missing <n> duplicate <n>` | `scoreboard` | At least one expected transaction, all completed, and 0 for the other three |
| `REGISTERS: operations <n> failed <n>` | `register` | At least one operation, and none failed |

`GOALS: named <n> reached <n>` is for people. A goal that was not reached is an error of UVM too, which fails the run.

## Files of a run

`dv.py sim` and the runner of the regression write them into the directory of the run.

| File | Content |
| --- | --- |
| `run.log` | The output of kirimasim |
| `result.json` | The result file of kirimasim |
| `inputs.json` | For tests with runtime files, the input table written before simulation |
| `run.json` | The schema `kirimasim-uvm-template.run/1`: test, build, `uvm`, seed, `passed`, the reasons of a failure, the IDs of the errors of UVM, whether coverage was measured, and the digest of the build |
| `coverage.json` | With `--cov`: the coverage file of kirimasim |
| `waves.fst` | With `--waves`: the waveforms |
| `perf.json` | From a testbench that measures: the [measured values](#measured-values) |
| `measurements.json` | The same values in the form that kirimasim-regress reads |
| `junit.xml` | From the runner: a test case for each test of the job, for kirimasim-regress |

The digest covers the options, the versions of the tools and the content of every file of the build. `dv.py cov-report` uses it to refuse runs of other sources.

The build scans each `include` directory and each directory containing a DPI source, including their subdirectories. Keep them separate from `work/build`. For instance, use `include = ["rtl"]` and `dpi = ["dpi/ref.cpp"]`. The project root would include the build's own output, so `include = ["."]` and a DPI source at the root are rejected before compilation. The same check applies through directory symlinks. If the inputs change while the build runs, let the edits finish and retry.

In `run.json`, `uvm` is `accellera`, `kirima` or `kirima-fix`. The flag `sync_random` records the request and `sync_stages` maps IDs to depths. When requested, the runner passes `+DV_SYNC_RANDOM +DV_SYNC_SEED=<n>` with the same number as `--seed`. Each model emits one line `DV_SYNC id=<key> seed=<n> stages=<depth>`. Without the flag the depth is two and the map is empty.

The simulation runner writes `coverage-cases.json` in the job directory unless given `--no-cov`. Each case names its result in `run`, relative to that directory. One test uses `result.json` and several use `<test>/result.json`. The `design_fingerprint` in `experiment.json` is normally the build digest. For several builds or declared runtime inputs, it hashes the sorted test names with their build and input digests. If the results cannot establish a common simulator version, the runner omits the evidence and the comparison stays unverified.

### Runner exit codes

The scripts in `regress/runners/` use the following codes. The simulator and `dv.py` each have their own exit codes.

| Code | Meaning |
| --- | --- |
| 0 | All checks passed |
| 1 | A check ran and failed. This includes a build that should have been refused and was accepted |
| 2 | Invalid command line |
| 3 | A tool or the UVM library is missing |
| 4 | A build failed or another setup problem, such as invalid input, prevented a check from starting |

For codes 3 and 4, `junit.xml` includes a case named `setup`. Its `<error>` element has the first line of the diagnostic in the `message` attribute and the details in its text. Earlier completed cases of the job remain in the file. A check that ran and failed has a `<failure>` element.

New item tables set `error_exit_codes` to `3; 4` in `defaults` so kirimasim-regress classifies both as `error`.

## Summary of a regression

See the [JSON Schema](../../schemas/regression-1.schema.json) and [example with failures](../../schemas/examples/regression-1/failures.json). Paths are relative to the directory containing `summary.json`. Older files may omit the new fields. Show `again` for a person to review. A reader must never execute it.

`dv.py regress` writes these files into the directory of `--out`. They have no absolute path.

| File | Content |
| --- | --- |
| `summary.json` | The schema `kirimasim-uvm-template.regression/1`, below |
| `summary.md` | The same for people, with the failures first |
| `junit.xml` | The jobs of all steps, for a CI system. With `--wave-rerun` the second run of a failed job is a case of its own, such as `t_smoke/1/attempt-2` |
| `sim/report.xlsx`, and the same in `evidence` and `formal` | The Excel report of kirimasim-regress for each step |

| Key | Content |
| --- | --- |
| `run`, `date` | The name of the directory and the day |
| `source.commit`, `source.changed` | The commit at the start, and whether a file differed from it. Both are `null` outside Git |
| `tools` | The version of each tool |
| `master_seed` | The number from which the new seeds come, or `null` when the seeds are those of the item table |
| `sync_random.requested`, `.active` | Simulations that requested random depths, and how many of them reported at least one depth |
| `parts.<step>` | The tags, the start and the end, `jobs`, and `results` with the number of jobs of each class. No number of this file counts the second run of a failed job |
| `partial` | Whether a part of the regression did not finish |
| `items` | The verdict of each item, over all steps |
| `simulations.runs`, `.passed` | The number of simulations. A job with several tests has several |
| `formal` | For assertions and covers, how many got each answer |
| `coverage.<build>` | The number of runs, and pairs of points reached and all points: `covergroups`, `covers`, `line`, `branch`, `toggle` |
| `groups` | Symptoms from `triage` by part, with `id`, `signature`, `count` and a `representative` item, test, seed and attempt. A symptom may have several causes |
| `failures[].attempt`, `.directory`, `.log` | Attempt number, attempt directory (`null` if missing) and job log (empty string if missing) |
| `failures[].runs[]` | `test`, `build` and `seed` of a failing simulation, with `run`, `reason` and `again` for display. `log`, `result` and `waves` name `run.log`, `result.json` and `waves.fst` when present |
| `failures` | The step, item, test, seed, result and reason of each failed job, and the command that repeats each run |
| `failures[].rerun` | With `--wave-rerun`: `result`, the class of the second run, and `waves`, the paths of its waveforms from the directory of this file. A test that passed both times is not named. Otherwise `null` |
| `seeds` | The seeds of each test |

## Measured values

A testbench gets the plusarg `+PERF_FILE=<file>`, and may write there what it measured. `dv.py perf <directory>` shows it. The schema is `kirimasim-uvm-template.perf/1`:

| Key | Content |
| --- | --- |
| `values` | A list of objects with `name`, `unit` and `value`, each a text. The value is a decimal number without a sign. A name stands there once |
| `stages` | The names of the stages in their order. The first one is the start. In the example they are `ring`, `fetch`, `first_read`, `last_write`, `done` and `notice`. Needed with `commands` |
| `commands` | A list with one object for each completed unit of work, such as a command or a packet. It has the edge of the clock of each stage, or 0 for a stage that it does not have. Other whole numbers may stand beside them, such as `len` |

A file that does not have this form fails the run. From the values `dv.py sim` and the runner write `measurements.json`, with the schema `kirimasim-regress.measurements/1`. kirimasim-regress compares it with the column Measurements.

## Coverage summary

`dv.py cov-report` writes `summary.json` with the schema `kirimasim-uvm-template.coverage-summary/1`, `coverage.md` for people, and one merged file of kirimasim for each build. Only passing runs are merged.

The functional coverage totals and the lists of missed bins exclude `default` bins (`coverpoint-default-bin`) and bins of coverpoints and crosses with `option.weight` set to zero. Each bin with a positive weight counts once. The merged files retain the excluded rows. `dv.py vplan progress` applies the same rules when reading a kirimasim file directly. To update the counts in an older `summary.json`, repeat `dv.py cov-report` on the original runs.

| Key | Content |
| --- | --- |
| `runs` | Each run with its test, seed, build and `passed`. `assertions` has the labels of the assertions that a failing run reported |
| `builds.<name>.runs`, `.merged` | The number of merged runs, and the name of the merged file |
| `.groups.<covergroup>` | `hit` and `bins`, and `missed` with the bins below their threshold |
| `.covers` | How often each cover statement matched |
| `.code.design` | For `line`, `branch` and `toggle`: the points that were reached, and all points |
| `.code.properties`, `.code.checkers` | The same for the properties inside the design, and for modules attached with `bind`. They do not count for the design. The properties are the property statements and everything below the line `// Properties ---` of a file |
| `.missed` | The points of the design that no run reached, for each instance |
| `covers` | Every cover statement of all the builds with its place, and `successes` added over the builds |
| `never.bins`, `never.covers`, `never.code` | The bins of each covergroup, the cover statements and the points of the design that no run of any build reached, the latter two with their places. `dv.py unr` starts from them |

kirimasim also supports expression and FSM coverage. The template selects `--code-coverage=line,branch,toggle` in `scripts/sim.py`. The summary has no expression or FSM totals. In 0.7.4 a concurrent assertion that stands in a module has no line point. In 0.7.1 it had one, which stayed at zero although its cover matched. To check an assertion, use its own results and covers. A line count alone cannot tell whether the antecedent occurred.

## Evidence for an item

`regress/runners/evidence.py` judges an item that no single test shows. It reads the summary above.

| Option | A pass needs |
| --- | --- |
| `--assert <label> ...` | The assertion is in the sources, and no run reported it. It needs a `--cover` beside it |
| `--cover <label> ...` | The cover matched in at least one passing run |
| `--group <name> ...` | One build reached every counted bin of the covergroup |
| `--summary <file>` | The summary. Without it the variable `DV_COVERAGE`, which `dv.py regress --evidence` sets |

A label in a loop that generates hardware carries its scope, such as `last_strobes[1].cp_last`.

## Formal properties for an item

`regress/runners/formal.py` judges an item by the properties of a [formal target](../guide/formal-tools.md). It runs both checkers.

| Option | Content |
| --- | --- |
| `--block <target> ...` | The targets: a block with the key `formal`, or an equivalence. Every property of a target has to pass, also one that the item does not name |
| `--assert <label> ...` | The assertions that the item rests on. It needs a `--cover` beside it. Not for an equivalence. In a target with other blocks inside, a label stands after the path that `dv.py formal` prints, as in `u_fifo.am_push` for a contract |
| `--cover <label> ...` | The covers that have to be reached. A label in a generate loop has its scope before it, as in `bursts[2].cp` |
| `--depth <n>` | The least number of samples that the item asks for |

It writes `formal.json` and `junit.xml`. The exit code is 3 when a checker is missing.

## Answers of kirimasim-unr

`dv.py unr` writes `unr.json` with the schema `kirimasim-uvm-template.unr/1`, and `unr.md` for people. The [guide to missed points](../guide/unr.md#read-the-answers) explains the answers.

| Key | Content |
| --- | --- |
| `tools` | The commits of kirimasim-unr and of both checkers |
| `asked` | `what the regression missed`, or `every cover` without `--coverage` |
| `blocks[].state` | `done`, `nothing` when no cover was missed, `left out` with the reason in `detail`, `refused` or `error` |
| `.missed` | The labels of the covers that no run reached. Null without `--coverage` |
| `.proof` | `tried`, or why no proof was tried |
| `.points[]` | `id`, `kind` (`cover` or `toggle`), `place` (file and line), `regression` (the names of the point in the regression), `verdict`, `reason`, and `said` with the words of kirimasim-unr, which are in Japanese |
| `.points[].way` | For `REACHABLE`: the inputs at each sample up to the point. `sample` has the number of the last one |
| `.points[].candidate` | True for a point that a person has to review. `withheld` says why a proved point is none, and `needs` names the assumptions without which the proof fails |

`<out>/<block>/` has the source, the testbench, `plan.json` and, in `analysis/`, everything that kirimasim-unr wrote. `plan2.json` and `analysis2/` are there when it was asked a second time: without `--coverage`, a cover that nothing reaches would otherwise void every proof of the block.

An entry of `unr/<block>/toggles.toml`:

| Key | Content |
| --- | --- |
| `signal` | A register that an `always_ff` at the rising edge of the clock writes |
| `bits` | The numbers of its bits |
| `rise`, `fall` | The condition of the step, in the values just before the edge. `{n}` stands for the number of the bit. At least one of the two |

## Head of a mutant

A file `mutants/<name>.patch` starts with four lines, each with one key, or five, and then has the patch in the unified format, with paths from the top of the repository.

| Key | Content |
| --- | --- |
| `What` | The bug, in one sentence |
| `Block` | The block of `blocks.toml` that it changes |
| `Check` | The simulation of `tests/sims/run.py` that must fail. Or the ID of an item, whose tests kirimasim-regress must judge as failed, with their limits. The formal targets of the item do not run |
| `Expects` | The label of the property, or a part of the message, that must report it. A label counts in a simulation and in the tests of an item |
| `Formal` | Not in every patch: the assertion for which `mutate.py --formal` must find a counterexample. `<target>/<label>` names a target other than the block, such as the pair of an equivalence. The label of an inner block has its path, such as `my_top/u_fifo.am_push` |

`mutate.py` writes `mutants.json` into the directory of `--out`, with the schema `kirimasim-uvm-template.mutants/1`: `source` as in the [summary of a regression](#summary-of-a-regression), and in `mutants` the name, the bug, the check and the state of each mutant. The state is `detected`, `missed` or `not run`.

## Sign-off record

`dv.py signoff` writes a record in Markdown, in English and in Japanese. With `language_pairs = false` in `project.toml` it writes the English one alone. The [guide](../signoff/README.md) has its sections.

| Option | Meaning |
| --- | --- |
| `--regression <directory>` | The regression on which the sign-off rests, an output of `dv.py regress` |
| `--nightly <directory> ...` | Nightly regressions, the oldest first. The record says how many passed in a row at the end |
| `--mutants <file>` | `mutants.json` |
| `--out <file>` | The record. Its name ends in `.md`, and the Japanese one gets `.ja.md` |

The exit code is 0 also when points are open: the record is there to show them.

## Figures of a report

`dv.py figures` reads a list in TOML with `schema = "kirimasim-uvm-template.figures/1"`.

| Entry | Key | Content |
| --- | --- | --- |
| `[[figure]]` | `text` | The words of the report around the figure |
| | `value` | The figure as it stands there |
| | `source` | The name of a file, as given with `--source <name>=<file>`. JSON or TOML |
| | `at` | The place in the file |
| `[[plain]]` | `text`, `why` | A number that is no result, and why. The command prints it for a person to read |

| Place | Value |
| --- | --- |
| `simulations.runs`, `progress[-1].items_passed` | The value at this path. `[-1]` is the last entry of a list |
| `schedule[T-49].end_week` | The value in the entry of a list whose `id` is `T-49` |
| `count(items)`, `count(items, pass)` | The number of entries, or of the entries with this value |
| `share(coverage.<build>.line)` | The percentage of a pair of points reached and all points, cut off after one decimal as in `coverage.md`. So 100.0 % means every one |

Code, and numbers inside a name such as C-01, need no entry. Every other number does. A date can be a figure. The command prints a date without an entry for a person to read.

## Block assessment

`dv.py assess` writes `assess.json` with the schema `kirimasim-assess/1`. The [rules of the assessment](../strategy/assessment-rules.md#format-of-assessjson) describe it, together with the facts and their states.
