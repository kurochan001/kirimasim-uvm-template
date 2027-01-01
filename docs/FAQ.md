# FAQ

[日本語](FAQ.ja.md) · This English text is the main version; where the two differ, this text holds.

The [approved tools and uses](https://github.com/kurochan001/kirimasim-uvm-template/blob/main/docs/OPEN_SOURCE_TOOLS.md) apply to the template itself. Check the derivative project’s own policy before using a result as evidence there.

Questions met while building and using the environment. Each milestone adds its own.

| Part | About |
| --- | --- |
| [General](#general) | what is here, what it can do, the licence |
| [Setting up](#setting-up) | tools, versions, systems, outputs, messages of `dv.py` |
| [Your own project](#your-own-project) | what stays and what you write, a new test, a new register, a new bus, a new command, a newer template |
| [Running tests](#running-tests) | pass and fail, failures, seeds, builds, speed |
| [Checks](#checks) | which kind of check answers what, the scoreboard, the model, assertions, an unclear specification |
| [Coverage](#coverage) | missed bins, exclusions, refused runs |
| [The item table and the plan](#the-item-table-and-the-plan) | quotes, editing in Excel, the TOML copies, the sign-off |
| [Formal checks and planted bugs](#formal-checks-and-planted-bugs) | bounded results, the whole design, planted bugs |
| [Limits of the tools](#limits-of-the-tools) | constructs that kirimasim refuses, and what to write instead |
| [AI assistants](#ai-assistants) | what to give, what not, and how to check it |
| [Contributing](#contributing) | issues, checks before a push, documents |

## General

### What can I do with this repository now?

Run the DMA example, compare its [performance](manual/USER_MANUAL.md#measure-the-performance) with the limits, check small blocks with the [formal tools](guide/formal-tools.md), and ask for each [point that no test reached](guide/unr.md) whether an input can reach it. A nightly regression runs all of it, and a [record](signoff/README.md) collects what a person needs for the sign-off. For your own design, start with [Use the template for your own design](ADAPTING.md).

### What do I do first after copying the template?

Run `python3 scripts/dv.py init --name <your block>`. It shows what it would remove and write, and `--apply` does it. Until then the example design is in the way: the commands find its workbooks beside yours, and the checks hold your files to the rules of this repository. The [user manual](manual/USER_MANUAL.md#make-a-project-from-a-copy) has the details. With a clone of the template itself, [`dv.py create`](manual/USER_MANUAL.md#make-a-project-in-a-new-directory) makes the project in a new directory instead.

### Is this ready for a real project?

It has been used for two small designs, and by nobody but its makers. The example has the whole way from the specification to the record for the sign-off, and a [second design](notes/m9-second-design.md) went the same way without a change of a script. [ADAPTING.md](ADAPTING.md) says where the template does not fit. Two things have not been tried yet: a large design, and the steps with "Use this template" on GitHub.

### Why is the example a DMA engine?

Many SoCs have blocks that take commands through queues in memory, move data and report completions. A small one has most of what is verified in practice: registers, a bus, queues, arbitration, data, interrupts, errors and performance. [cmd_dma at a glance](dut/overview.md) introduces it.

### Which simulators and tools do I need?

A single DMA test uses Python, kirimasim, UVM and a C++ compiler. A regression adds kirimasim-regress and a source checkout of kirimasim. See the [user manual](manual/USER_MANUAL.md#set-up) for the full list and the [formal guide](guide/formal-tools.md) for the two checkers.

### Can my design have several clocks or an asynchronous reset?

Not with this template as it is. The design has one clock, used at its rising edge, and a synchronous reset, because the formal tools and kirimasim-unr ask for it. Several clocks, asynchronous resets, CDC and low power are [out of scope](PLAN.md#19-out-of-scope) until the tools support them.

### Two documents disagree. Which one holds?

The specification in Word decides what the design does. For the documents, the English version holds over the Japanese one. A page that explains, such as the overview of cmd_dma or the course, never decides anything. Please report the difference.

### Under which licence can I use it?

`Apache-2.0 WITH LLVM-exception`, with the text in [LICENSE](../LICENSE). After `dv.py init`, the files of the template keep their two lines. The files that you write get the line of `--copyright`, or none. UVM has a licence of its own and is not part of the repository. This is no legal advice.

## Setting up

### Why is UVM not in the repository?

The plan keeps third-party libraries out. `dv.py fetch-uvm` fetches the release from Accellera and checks its SHA-256, so that everyone uses the same files.

### Why does UVM come from Accellera and not from GitHub?

The tags of `accellera-official/uvm-core` on GitHub ended at 2020.3.1 on 2026-12-19, and the template uses 2020.3.2.

### I cannot reach accellera.org. What can I do?

Download the archive on another machine from the [UVM page](https://www.accellera.org/downloads/standards/uvm), and pass it with `dv.py fetch-uvm --archive <file>`. The same SHA-256 is checked. Until then, the checks that need UVM say `PART`.

### `dv.py doctor` says `not found` for some tools. Is this a problem?

No. `not found` in small letters is a tool of a later milestone, or of a part of the checks alone. `MISSING` and `DIFFERS` are problems, and the command then ends with exit code 1.

### Can I use another version of kirimasim or UVM?

Yes. `dv.py doctor` reports `DIFFERS` for a different release. Coverage merging also checks the source commit under `KIRIMA_TOOLS`. When updating the template, follow the [release checklist](notes/kirimasim-0.7.4.md#when-changing-the-pin) to keep both workflows and the plan workbook in sync.

### Does it run on Windows?

Not directly. The tools need Linux x86-64 with glibc 2.38 or later, or macOS on Apple silicon, and the scripts lock a build in a way that Python has on Unix alone. Use Linux under WSL 2. Every check of `tools/local_ci.py` passed there on 2026-12-23, with Ubuntu 24.04. The whole regression passed there on the same day: 323 simulations, and 114 of the 117 items. The other three are reviews by a person. The [manual](manual/USER_MANUAL.md#the-commands-at-a-glance) has the times.

### Do I need Word and Excel?

Only to edit by hand. The scripts read and write the files themselves, so CI needs neither. LibreOffice opens the files too. How the bars of the schedule and the chart of the progress look there is not confirmed.

### Where do the outputs go, and may I delete them?

Under `work/`, which git ignores. You may delete all of it. The next run makes its [build](GLOSSARY.md#build) again. Keep the directory of a regression until its results are in the plan.

### `dv.py` does not find `vplan/` or a workbook. Why?

Start it from the top of the repository. Some defaults, such as `vplan/` and `work/assess/`, are paths below the current directory ([guide to dv.py](guide/dv-py.md#paths)). Elsewhere, name the files with `--workbook`, `--plan` and `--spec`.

### `dv.py` ended with exit code 3. Did it fail?

It did not pass either. A tool is missing, and the line `dv.py: not run:` says which one and how to get it. Get the tool and run the command again, or say in your report what was [not run](GLOSSARY.md#not-run). The [guide to dv.py](guide/dv-py.md#exit-codes) lists every exit code and where it comes from.

## Your own project

### Which parts stay, and which do I write?

`dv.py init` sorts the files for you:

| You keep | You write |
| --- | --- |
| The scripts and the checks, `scripts/` and `tools/` | The specification, the register description, the RTL |
| The agents for APB, AXI4 and the interrupt, `tb/agents/` | The environment, the sequences and the tests, with their list `tb/sim.toml` |
| Clock, reset, register accesses and goals, `tb/common/` | The reference model and the checkers |
| The empty workbooks, the prompts, the guides | The item table and the plan |

The [guide to building an environment](guide/building.md) goes through your part step by step.

### Can I undo `dv.py init --apply`?

Yes, before you commit: `git restore .`, and delete the new `docs/dut/<name>_spec.docx`. The command stages and commits nothing, and it refuses to start while there are changes that are not committed.

### Can I keep the example beside my design?

Better not. The commands look for one item table and one plan in `vplan/`, and find two. Keep a clone of the template beside your project to read the example. Links to removed files lead there.

### How do I add a test?

Five places, in this order:

| Where | What |
| --- | --- |
| `tb/seq/` | A sequence that gives the stimulus, and names its [goals](GLOSSARY.md#goal) at the start |
| `tb/tests/` | A class of the test that starts the sequence |
| `tb/sim.toml` | An entry `[[test]]` with name, build and kind ([format](manual/REFERENCE.md#testbenches-and-tests)) |
| The item table, sheet `plan` | In the row of the item: Test, Script `regress/runners/sim.py`, Args `--test <name>`, Seeds, Tags |
| `dv.py vplan check`, then `export` | The check finds a name that the sources do not have |

Run it alone with `dv.py sim --test <name>` first. Then plant a bug that it should find.

### How do I change a register?

In the register description first, and then run `scripts/gen_regs.py`. Change the table in the Word file too, and take it in with `vplan diff` and `vplan extract`. `dv.py vplan registers` corrects the generated rows, and `dv.py vplan check` compares the description with the specification.

### My design has a bus for which there is no agent. Where do I start?

With `python3 scripts/new_agent.py <name>`. It writes an agent for a handshake with valid and ready, and its two tests, which pass before you change anything. Then make the protocol yours, one step at a time, and run both tests after each step ([user manual](manual/USER_MANUAL.md#start-an-agent-for-a-new-bus)).

### How do I get a correction of the template into my project?

By hand. There is no command for it yet. Compare `scripts/`, `regress/runners/`, `tools/` and `tb/common/` with a newer copy ([ADAPTING.md](ADAPTING.md#take-in-a-later-version-of-the-template)).

### Which checks can I switch off?

The six about the form of the repository, such as the licence lines and the pairs of languages. A new project starts with them off. They are keys of `project.toml` ([reference](manual/REFERENCE.md#settings-of-the-repository)). The checks of the verification have no switch.

### Can I add a command to `dv.py`?

Yes. Write the work in a script of `scripts/`, and add to `dv.py` only a small function that calls it, with its parser. Raise `NotRun` for a missing tool, so that the command ends with exit code 3 and not with a pass. The [guide to dv.py](guide/dv-py.md#change-or-add-a-command) has the steps.

## Running tests

### My test ended with exit code 0. Did it pass?

Not necessarily. UVM reports an error as a message, and the run still ends with exit code 0. In the trials of M0, each of the three faulty designs ended with 0. Use [`scripts/verdict.py`](manual/USER_MANUAL.md#judge-a-run).

### Why does a run need `--max-time`?

A test that waits for something that never comes would not end. With `--max-time` the run stops with exit code 4 and the reason `time_limit`, and the verdict is a failure.

### Is `--uvm-dpi` the default?

Yes. UVM 2020.3.2 passed the trials with it, without a UVM warning. With `UVM_NO_DPI` the same tests pass too, with 2 warnings, and UVM says that it may drop that mode. It stays as a fallback ([results](notes/m0-probes.md#test-selection-and-uvms-dpi)).

### A run has failed. Where do I begin?

With the first reason that `dv.py sim` prints, and the first error in `run.log`. What comes after it is often a consequence. The [user manual](manual/USER_MANUAL.md#when-a-run-fails) has a figure that leads from the reason to the place to look, and the [description of the environment](guide/environment.md#where-an-error-shows) explains each message.

### How do I repeat a run exactly?

With the same test, seed, sources and tools. `dv.py sim` prints the command after a failure, with `--waves` added. `run.json` keeps the test, the seed and a digest of the sources and the tools, so you can see whether two runs had the same.

### When is the testbench built again?

When something that went into the build has changed: a source, an option, the version of kirimasim or the files of UVM. The scripts compare a digest, not the dates. Runs with and without `--cov` have a build each, so the first run of each kind takes longer.

### Can I start several runs at the same time?

Yes. They share one build, and a process that has to build waits until the others have ended. Give two runs of the same test and seed different directories with `--out`. `dv.py regress --jobs <n>` does all this for you.

### With what do I open `waves.fst`?

With any viewer that reads the format FST, such as [Surfer](https://gitlab.com/surfer-project/surfer). Write it for the runs that fail, and not for every run of a regression: `dv.py sim --waves` for one of them, and `dv.py regress --wave-rerun` for [each failure](manual/USER_MANUAL.md#get-the-waveforms-of-the-failures).

### Is `--tier=native` faster?

Little, for these tests. On 2026-12-20 a test of 1.0 s on the VM took 1.3 s, and one of 21 to 26 s took 19 to 25 s, on macOS arm64 while other programs ran. It also needs a C++20 compiler. So the default of kirimasim, the VM, is used.

### A test went on until the limit of time. What is wrong?

A wait without a limit. The design stopped, and the test waits for something that does not come. Each wait of the environment has a limit of 20000 cycles and reports `HANG`. Use `wait_done`, `wait_held` and `take` in place of a loop of your own.

### A job of the regression reached its limit of time, but the test passes alone. Why?

The computer was too busy. This limit is real time, `timeout` in the item table, and every other program makes a job slower. On a PC with 16 cores `t_sq_wrap_4sq` of the example reached the 25 minutes with 14 jobs beside other builds. With `--jobs 10` the whole regression passed. Use fewer jobs, end what else is running, and repeat. Raise the limit only when the test reaches it on a quiet computer too.

### Why does a simulation get slower the more data it keeps?

Passing a large array that is a member of a class by reference, or copying one, takes time for each element. The memory of the agent therefore keeps lines of 8 bytes and not single bytes, and the tests use the same places again ([description of the environment](guide/environment.md#the-memory)).

## Checks

### Which kind of check do I need?

Each kind answers another question. A design needs several of them, and none replaces another:

| Check | Its question | A pass means | It says nothing about |
| --- | --- | --- | --- |
| Simulation with a scoreboard | Is the result right in this run? | No difference in the cases that ran | Cases that no run has tried |
| Assertion in a simulation | Is the rule kept in each cycle? | The same, for the rule | The same, and a rule whose case never came |
| Coverage | Which cases have occurred? | The case has occurred | Whether the result was right then |
| Limit of the performance | Is it fast enough? | The value is within its limit, under the conditions of the specification | Other conditions |
| Formal check of properties | Can any input break the rule? | None within the depth, or none at all with an [invariant](GLOSSARY.md#invariant) | Later cycles, and what the assumptions forbid |
| [Equivalence check](GLOSSARY.md#equivalence-check) | Do two modules give the same outputs? | They do, for every input | Whether both are right |
| [UNR](GLOSSARY.md#unr) | Can this missed point be reached at all? | There is an answer: a way, or a proof that there is none | Whether the point matters |
| Planted bug | Would the checks notice? | They notice this bug | Other bugs |
| Review by a person | Is this what we want? | A person says so | It has to be done again after a change |

The [assessment](strategy/assessment-rules.md) drafts candidates for each block, and a person chooses in the sheet `strategy`.

### The scoreboard reports an error. Is the design wrong?

Not always. The design, the [scoreboard](GLOSSARY.md#scoreboard), the [reference model](GLOSSARY.md#reference-model) and the test can each be wrong. Compare all of them with the specification, which is the only judge. In M4 two assertions turned out to be too strict, and the design was right ([record](notes/m2-formal.md#properties-changed-in-m4)).

### Why does the scoreboard not read the expected data from the memory?

A wrong write of the design would be in the memory too, and would become the expected value. The scoreboard keeps its own record of what software wrote, and asks the model for the rest ([how it works](guide/environment.md#from-a-command-to-its-check)).

### Why does the reference model know nothing of time?

Because the specification leaves much of the timing open. A model with cycles would fail designs that are right. The times that the specification does fix are checked apart: by assertions, by tests and by the performance monitor.

### My assertion passes in every run. Is the rule proven?

No. It held in the cases that ran. If its condition never came true, it has checked nothing: this is a [vacuous pass](GLOSSARY.md#vacuous-pass). Put a cover beside it, and plant a bug that it has to find ([chapter 6 of the course](learn/06-assertions.md)).

### The specification does not say what should happen. What do I check?

Nothing yet. Write the case into the sheet `questions` of the item table, and ask the authors. Do not take the behaviour of the design as the answer. If the answer is "not specified", no test may check it.

## Coverage

### Why are 200 random values not enough for a small cross?

The solver does not spread values evenly. In the trial, a write of 1 to 64 bytes did not come once in 200 calls. Reach each possible combination with directed values too, and put the impossible ones in `ignore_bins` ([results](notes/m0-probes.md#constrained-randomization)).

### Do more seeds reach the bins that are left?

Only where the chance is fair. The solver gives the weights of a `dist` quite exactly: in three times 600 random commands, the four operations came 128 to 165 times each, and the four special lengths in 39 to 43 of 100 commands, where the weights give 40. But a value that has one chance in 4096 does not come. Give such a value a weight, or set it in a directed test ([chapter 7 of the course](learn/07-random.md)).

### The coverage is 100 percent. Are we done?

No. The cases that somebody named have happened. Whether a wrong result would have been noticed depends on the checks, and planted bugs show that. The plan says what else has to be reached, in the sheet `criteria`.

### May I leave out a bin that is hard to reach?

No. Only one that cannot be reached, with a sentence of the specification or a proof, and with the approval of a person. For a hard one, give the value a weight or write a [directed test](GLOSSARY.md#directed-test). The [figure in chapter 8](learn/08-coverage.md#how-to-read-the-report) has the three questions.

### Why does the coverage of a failed run not count?

After an error the design may have done things that it should not do. Its bins would hide holes of the good runs. `coverage.md` names the runs that were left out.

### `dv.py cov-report` refuses my runs. Why?

| Message | Reason |
| --- | --- |
| `have changed since its runs` | The sources changed after the runs, so their points may be others. Run again |
| `come from ... different builds` | The directories hold runs of two versions of the sources. Take the runs of one |
| `list different covergroups` | A test constructs covergroups that the others do not have. Keep them in the environment, which every test builds alike |
| `no run with coverage` | The runs were started without `--cov` |

### Why do the checkers not count for the code coverage of the design?

They stand below the design in the hierarchy, so the simulator counts them with it. Their lines run in every test and would hide holes. The summary lists them apart, and the property statements inside the design too ([reference](manual/REFERENCE.md#coverage-summary)).

## The item table and the plan

### Why does a requirement need an exact quote?

It lets a script find what people overlook: an invented requirement, a forgotten paragraph, and the rows that a new version of the specification touches. A paraphrase can do none of this ([guide](guide/vplan.md#why-a-table)).

### May I change the workbook in Excel?

Yes, the workbook is the master. Change the cells, move the columns, set colours, and add columns of your own: the scripts find a column by its heading. Do not sort the sheet `plan`, because a row without an ID is a further test of the item above it. Save and close it before a command writes to it. Then run `dv.py vplan check` and `dv.py vplan export`.

### Why are there TOML copies of the workbooks?

Git cannot show what changed in an Excel file, and the copies can. The regression reads one of them too, and a lost workbook can be written again from them. Never edit a copy: the next export writes over it.

### `vplan check` finds no error. Is the table finished?

It is ready for the review. No script can tell whether an item verifies its requirement, or what the specification forgot to say. `--signoff` also lists what is open: rows without a review, items without a test and questions without an answer.

## Formal checks and planted bugs

### Do I need the formal tools now?

Not for a simulation. The properties of the small blocks run there as assertions, in every test. `dv.py formal` needs both checkers, which you [build from source](guide/formal-tools.md#build-them). Without them the check `formal` of `tools/local_ci.py` says that it was not run.

### `dv.py formal` says `no answer within the limit of time`. Is the design wrong?

Nothing is known. An answer depends on the time that a checker gets, so run the target again with nothing else beside it, and then with a larger `--seconds`. When it still has none, the property may ask for too many samples. The [guide](guide/formal-tools.md#from-any-sound-state) has a way that needs only two.

### A bounded check found nothing. What do I know?

That no input breaks the property within the depth. A bug that needs more cycles is not excluded. So the report names the depth, and a [bounded check](GLOSSARY.md#bounded-check) is never counted as a proof.

The exception is a target that begins in any state of an [invariant](GLOSSARY.md#invariant), and shows this invariant itself. Its result holds after any number of cycles. The sheet `strategy` says which blocks are checked in this way.

### Can I check the whole design formally?

For a few cycles after the reset, with a model of the outside around it, the [wrapper](GLOSSARY.md#wrapper). In the example 24 samples are enough for one short command. This shows whether the blocks are connected as each of them asks. It does not replace the regression: long transfers, full queues and the data itself are out of sight. Begin with the small blocks. The [guide](guide/formal-tools.md#a-block-with-other-blocks-inside) has the steps.

### What are the planted bugs for?

They test the tests. A check that never fails may be right, or blind. The example has 40 [mutants](GLOSSARY.md#mutant), and the check aimed at each finds it ([record](notes/m8-regression.md)). Two of them show why one kind of check is not enough. One cannot be seen at the pins, and a property finds it ([record](notes/m4-environment.md)). Another only makes the design slow, and a limit of the item table finds it ([record](notes/m5-performance.md)).

### A test of the performance passes, and the design is too slow. Why?

The test only measures. The limit stands in the column Measurements of the item table, and the regression compares the two. Run `dv.py regress --tag perf`, as the [user manual](manual/USER_MANUAL.md#measure-the-performance) says.

### `mutate.py` says `MISSED`. What do I do?

Read why. The simulation passed, the patch does not fit the design any more, or the run failed for another reason than the patch names. If the simulation passed, add a check. Do not drop the bug, and do not weaken what the patch expects.

## Limits of the tools

### kirimasim stops with `unsupported` or `internal error`. What now?

Exit code 2 indicates an unsupported construct and 3 an internal error. The first two examples still fail on the 0.7.4 Linux release, and the others fail on versions up to 0.7.1. Check the [reproductions](notes/tool-gaps.md) against your installed version. A fix on the development branch may be newer than the release.

| Instead of | Write | Gap |
| --- | --- | --- |
| A slice of an array as an argument of DPI-C | An array of fixed size, and its length | G1 |
| An array of queues of unpacked structures | Packed structures | G3 |
| Up to 0.7.1: `value[index]` or a function call in an assertion | An `assign` outside, and its signal in the assertion | G4, G6 |
| Up to 0.7.1: `!$past(b)`, `!$rose(b)`, `!$stable(b)` | `$past(b) == 1'b0` and so on | G7 |
| Up to 0.7.1: `log[$].number` with unpacked structures | `log[log.size()-1].number` | G9 |

### Can I pass a dynamic array or a queue to DPI-C?

Yes, with the pinned kirimasim 0.7.4, as an `input` without a size. Up to 0.7.1 it ended with exit code 2 and `DPI-C open array actual without fixed unpacked storage`, and a slice such as `data[0:2]` still does. An array of fixed size works in every version. This is gap G1 in the [tool gaps](notes/tool-gaps.md).

### My DPI-C library does not load on macOS. Why?

The macOS archive of 0.6.2 lacked exports such as `_svGetArrElemPtr1`. They are present from 0.7.0. Check the binary named by `KIRIMASIM` and run the [DPI-C trials](notes/m0-probes.md). See [G2](notes/tool-gaps.md).

### kirimasim-unr refuses my simulation. What does it accept?

It reads the command line in the result file. It refuses options that it does not know, such as `--timescale`, and it needs to find the sources: with an absolute path in `--result`, the paths of the sources must be absolute too ([results](notes/m0-probes.md#input-form-of-kirimasim-unr)).

### Why is `randomize()` slow?

Each call starts a solver, which took about 20 ms in the trials before the plan ([result](PLAN.md#17-confirmed-trials-of-2026-12-19)). So randomize a command, and not each of its beats. Fields without a constraint need no solver: `post_randomize` fills them with `$urandom`.

## AI assistants

### What may I give to an AI assistant?

The specification and the files of the example are invented, so any assistant can work on them. A real design or specification goes only to an assistant that your organization approves for it. It never goes into this repository or an issue.

### May an assistant decide that a test passed?

No. Scripts and tools judge, and people approve. Section 2.1 of the [plan](PLAN.md#21-work-given-to-ai-assistants) lists what is and is not given to an assistant.

### Which assistant do I need?

None in particular, and none at all if you write by hand. The prompts are text and the checks are scripts. Only Claude has been tried here ([trials](ai/TRIALS.md)), so how others do is not confirmed. The checks treat every draft alike.

### The assistant says that everything passes. Is this enough?

No. Run the command yourself, or read its output in CI. Then read what no check can judge: whether the item verifies its requirement, and what the assistant was unsure about ([guide](guide/ai.md#steps-for-each-draft)).

### May one session write the design and its tests?

It can, and the result proves little. A misreading of the specification goes into both, and they agree. Use a new session for the model, the tests and the planted bugs, and show it nothing that it should not know ([table](guide/ai.md#keep-the-sessions-apart)).

## Contributing

### How do I propose a change?

Open an issue first when the [plan](PLAN.md) does not have it. [CONTRIBUTING.md](../CONTRIBUTING.md) has the rules: what may go in, how a commit looks, and which checks run before a push.

### `tools/local_ci.py` says `PART`. What does it mean?

A part was not run, because a tool is missing. The lines above the summary say which. It is no pass: CI runs the same checks with `--strict`, where it is a failure. Say in your report what was not run.

### CI shows a failure, but no step of the job ran. What happened?

GitHub had no machine for it. The page of the run then says `The job was not acquired by Runner of type hosted even after multiple attempts`. This has happened several times with macOS. It says nothing about your change, neither good nor bad. Start the failed job again, and count only a run whose steps have run.

### What does a change of a document need?

The English and the Japanese version in one commit, with the same headings. Figures are SVG, also in both languages, and are looked at before the commit. A new file needs a line in `init/files.toml`. `python3 tools/check_docs.py` finds broken links and missing pairs.
