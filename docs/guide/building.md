# Guide to building an environment

[日本語](building.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.

How this verification environment is built, step by step, in the order in which you would build one for your own design. Each step says what to do, what was decided here and why, and how it was checked. [ADAPTING.md](../ADAPTING.md) is the short map: what to replace, what to keep, and where the template does not fit.

## The steps at a glance

![The work from a specification to the sign-off](../diagrams/workflow.svg)

| Step | You need | You get | What checks it |
| --- | --- | --- | --- |
| [0](#step-0-a-project-from-a-copy-of-the-template) | A copy of the template | A project of your own | `tools/local_ci.py` |
| [1](#step-1-the-specification) | The people who know what the design must do | The specification in Word, and its text in `vplan/` | `dv.py vplan extract --check` |
| [2](#step-2-the-register-description) | The register table of step 1 | One description, and from it the RTL, the model, the C header and the table | `gen_regs.py --check` |
| [3](#step-3-the-blocks) | The structure of the design | The list of the blocks | `dv.py assess` |
| [4](#step-4-the-verification-item-table) | Steps 1 and 2 | The item table: what to verify | `dv.py vplan check`, then a review |
| [5](#step-5-the-verification-plan) | Steps 3 and 4, and the days of the team | The plan: how, by whom and until when | `dv.py vplan check`, then a review |
| [6](#step-6-the-design-and-its-properties) | The RTL | Properties in the small blocks, and a first directed test | `tests/sims/run.py` |
| [7](#step-7-the-reference-model-and-the-planted-bugs) | The specification alone | The reference model, and bugs to plant | `scripts/mutate.py` |
| [8](#step-8-the-agents) | The signals and the role of each bus | The agents | Their self-tests and rule tests |
| [9](#step-9-the-environment-the-tests-and-the-first-regression) | All of the above | The environment, the tests and the first regression | `dv.py regress`, and the planted bugs |
| [10](#step-10-the-performance) | Step 9, and limits in the specification | Measured values, judged against the limits | `dv.py regress`, and a bug that is only slow |
| [11](#step-11-the-formal-checks-of-the-small-blocks) | Steps 3, 6 and 7, and both formal checkers | Results for every order of events, with replayed counterexamples of the planted bugs | `dv.py formal`, `mutate.py --formal` |
| [12](#step-12-the-missed-coverage) | Steps 9 and 11, and kirimasim-unr | Tests for the cases that nobody had tried, and a decision for each point that stays open | `dv.py regress --evidence`, `dv.py unr`, then a review |
| [13](#step-13-the-regression-the-reports-and-the-sign-off) | All of the above | One regression with new seeds every night, and one record that a person can decide on | `dv.py regress --tag nightly`, `mutate.py`, `dv.py signoff`, then a decision |
| [14](#step-14-a-second-design) | A finished environment, and another small design | Shared parts that belong to no design | The checks and the regression of the second design, with the shared files unchanged |

The order is that of the dependencies, and not a timetable. Steps 6, 7 and 8 can go on side by side. A question to the authors of the specification can come out of any step.

## Step 0: a project from a copy of the template

Skip this step when you only read along with the example.

### What to do

1. On GitHub, choose "Use this template", and clone the new repository. [Set up the tools](../manual/USER_MANUAL.md#set-up).
2. Look at what `dv.py init` would do, and then let it. The name is that of your block:

   ```sh
   python3 scripts/dv.py init --name my_block
   python3 scripts/dv.py init --name my_block --copyright "Copyright 2026 Example Corp." --apply
   ```

3. Read the changes with `git status` and `git diff`, and commit them.
   With a clone of the template itself, `dv.py create` makes the same project in a new directory instead of steps 1 to 3 ([how](../manual/USER_MANUAL.md#make-a-project-in-a-new-directory)).
4. Run `python3 tools/local_ci.py`. `none` beside a check means that there is nothing of that kind yet.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| What happens to the example? | It is removed, and links lead to the repository of the template | Its workbooks, tests and blocks would stand beside yours, and the commands could not tell them apart |
| Which rules stay? | Those about the verification. Those about the form of the repository are off | A company has rules of its own for licences, addresses and languages |
| What does the command never do? | Touch a file of yours, stage or commit | You decide what becomes of it |

### How it was checked

The check `init` of `tools/local_ci.py` makes a project out of a copy of the template, and runs the checks there. It also adds files such as a company writes them, and follows the commands of steps 1, 2, 4 and 5 up to the empty workbooks.

## Step 1: the specification

Everything that follows is checked against the specification. A gap found here costs a question. Found later, it costs a wrong test.

### What to do

1. If your design has a specification in Word, use it. If it has none, start from the [template](../templates/spec_template.docx). Its green paragraphs tell what each chapter needs.
2. Read it with these questions, and settle each answer with its authors:
   - What happens on each error: what stops, what is reported, and how does software go on?
   - What happens when two things come in the same cycle?
   - What are the first and the last legal values, and what happens just outside them?
   - What may the environment do, and what must it never do?
   - From which event to which event is each time measured?
3. Write down what is deliberately not specified. A test must not check it.
4. If step 2 generates the register block, take its [behaviour on the bus](../manual/REFERENCE.md#what-the-generated-block-does) into the specification: which accesses it refuses, and what a read of a reserved bit gives.

### What was decided here

The [specification of cmd_dma](../dut/cmd_dma_spec.docx) is written from the template. These decisions shape the environment:

| Question | Decision | Why |
| --- | --- | --- |
| How many commands run at once? | One executes, and one more may be fetched ahead | The order of memory accesses is defined, so the [scoreboard](../GLOSSARY.md#scoreboard) can predict the memory. The fetch ahead still makes reads of two IDs overlap |
| May the read data of the two IDs be interleaved? | Yes, beat by beat | It is legal in AXI4, and routing by RID costs little. The memory agent can then exercise it |
| What does a failed fetch do? | It stops its queue. The same entry is fetched again after software enables the queue | The command ID is not known, so no completion can report it |
| What does a failed completion write do? | It halts the engine until software enables it again | The completion queue cannot report its own failure |
| What does the destination hold after an error, or when source and destination overlap? | Not specified inside the range. Nothing changes outside it | The check that matters is the one outside the range |
| How exact are the times? | Exact for the registers, a range of cycles for the interrupt, a limit for the performance | An exact cycle number would turn each change of the pipeline into a false failure |

One gap was found while the registers were written. The doorbell of the completion queue was first accepted only while the engine was enabled. Software that disabled the engine with a full completion queue could then never make room, and the engine would stay busy for ever. It is now accepted also while the engine is busy. A question such as "what if it is disabled while it waits?" finds gaps of this kind in any specification.

### How it was checked

`dv.py vplan extract` reads the Word file and writes its text to [vplan/spec.txt](../../vplan/spec.txt) and `vplan/spec.json`, with a number for each paragraph and each table row:

<!-- run: example -->
```sh
python3 scripts/dv.py vplan extract docs/dut/cmd_dma_spec.docx --check
```

With `--check` it compares the files and writes nothing. CI runs it, so the text in the repository is always that of the Word file, and git shows what a new version of the specification changes. A file with tracked changes is refused, because a script cannot know which version of the text holds. Figures are counted and not read, so a behaviour must not stand in a figure alone.

## Step 2: the register description

The same registers appear in the RTL, in the [register model](../GLOSSARY.md#register-model) of UVM, in the C code and in the documents. Written by hand, the copies drift apart.

### What to do

1. Write the registers once, in a TOML file. [cmd_dma_regs.toml](../../rtl/regs/cmd_dma_regs.toml) is an example, and [timer_regs.toml](../../tests/reuse/timer_regs.toml) a smaller one, which every project has. The [reference](../manual/REFERENCE.md#register-description) explains the keys. An AI assistant can draft it from the register table of the specification.
2. Generate the rest:

   ```sh
   python3 scripts/gen_regs.py rtl/regs/cmd_dma_regs.toml
   ```

3. Commit the generated files, and never edit them.

### What was decided here

- The access types are RW, RO, W1C and WO. If your registers need another type, add it to the generator with its tests.
- The limits on writes are in the description: ranges of values, and the conditions under which a write is accepted. The RTL refuses other writes with [PSLVERR](../GLOSSARY.md#pslverr), the register model draws its random values within the ranges, and the documents show them.
- Registers with such limits stay out of UVM's bit-bash sequence, which writes any value. The model has a function for this, `exclude_from_bit_bash()`. These registers need tests of their own.
- SystemRDL and IP-XACT are not used, so that no dependency is added.

### How it was checked

<!-- run: example -->
```sh
python3 scripts/gen_regs.py rtl/regs/cmd_dma_regs.toml --check
```

- The unit tests compare the register table and the limits of both Word files with the description, cell by cell.
- `tests/sims/run.py` simulates the generated RTL by itself, and then with the generated model and UVM's reset and bit-bash sequences.
- Eleven faults were planted in the generated RTL, one at a time, such as a clear that wins over a set and a limit that is wrong by one. The simulation without UVM found each of them. This was done once, by hand. Step 7 makes such checks part of every run.

## Step 3: the blocks

### What to do

1. List the blocks of the design, with the sources, the clock and the reset of each, as in [blocks.toml](../strategy/blocks.toml).
2. Look for small blocks with control logic, such as an arbiter or a pointer with a full flag. Keep each in a file of its own without packages, so that the formal tools can take it. A block that contains others can be a target too, once its small blocks are.
3. Leave the choice of methods open until the facts are there. The [rules of the assessment](../strategy/assessment-rules.md) show which facts count and why.

### What was decided here

The blocks come from section 4.4 of the [plan](../PLAN.md#44-blocks-and-size). The assessment drafts candidates and never decides. A tool that refused a block or ran out of time is recorded as that, not as "unsuitable".

### How it was checked

A unit test checks the list. `dv.py assess` uses `kirimasim inspect` to gather ports, parameters and instances. With [both checkers](formal-tools.md) built, it also records their results for the formal targets. Otherwise those results are marked `not_run`.

## Step 4: the verification item table

Before a test is written, the table says what has to be verified, and from which words of the specification that follows. The [guide to the table](vplan.md) explains the work in full. This step says what was done for the example.

### What to do

1. Write an empty workbook, and the register rows from the register description of step 2. The text of the specification from step 1 has to be there. A design without registers needs the first command alone:

   ```sh
   python3 scripts/dv.py vplan template --kind items --name my_block --out vplan/my_block_items.xlsx
   python3 scripts/dv.py vplan registers --registers rtl/regs/my_block_regs.toml
   ```

2. Draft the other rows, by hand or with an AI assistant and the [prompt](../ai/PROMPT_ITEMS.md).
3. Run `dv.py vplan check` and correct the rows until no error is left.
4. Review each row with the [checklist](../ai/REVIEW.md), and answer the questions with the authors of the specification.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Where do the requirements live? | In the same workbook as the items and the tests | One file to review, and references that a script can follow |
| How is a requirement tied to the specification? | By an exact quote and its section, not by the number of a paragraph | The number changes when a text is added. The words do not |
| What happens to text that states no requirement? | A note says why | Otherwise a forgotten paragraph looks the same as an unimportant one |
| How many methods has an item? | One | Each result, and the limits of each method, stay visible |

### How it was checked

- The unit tests give the checks a small table without an error, and then one fault at a time. Sixteen faults were planted in the scripts themselves, once, by hand. The unit tests found fourteen. Tests for the other two were added.
- The committed templates are compared with the command that writes them, and kirimasim-regress reads both:

<!-- run: openpyxl kirimasim-regress -->
```sh
python3 scripts/dv.py vplan template --kind items --out docs/templates/items_template.xlsx --check
python3 scripts/dv.py vplan template --kind items --out docs/templates/items_template.ja.xlsx --headings ja --check
```

## Step 5: the verification plan

The table says what to verify. The plan says how, by whom and until when. The plan of the example, [cmd_dma_plan.xlsx](../../vplan/cmd_dma_plan.xlsx), belongs to an imagined project. A new session of Claude drafted it, and it was corrected after that ([record](../notes/m1c-trial-plan.md)). The maintainer approved it on 2026-12-20.

### What to do

1. Write an empty workbook, and let the scripts fill in what they know. They read the block list of step 3 and the item table of step 4. `dv.py assess` reads the sources too, so list only blocks whose files are there:

   ```sh
   python3 scripts/dv.py vplan template --kind plan --name my_block --out vplan/my_block_plan.xlsx
   python3 scripts/dv.py assess
   python3 scripts/dv.py vplan sources
   python3 scripts/dv.py vplan assess
   ```

2. Write down what only the team knows: the days of each person, the weeks in which the RTL arrives, the effort of earlier work, and what is already known about the blocks.
3. Draft the strategy, the criteria, the risks and the schedule, by hand or with the [prompt](../ai/PROMPT_PLAN.md).
4. Run `dv.py vplan check`, correct the rows, and review each one with the [checklist](../ai/REVIEW.md#checklist-for-the-plan).

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Who chooses the methods? | A person. The candidates of the assessment stand beside the choice | A difference between the two has to be explained |
| How is a week written? | As a number, W1, W2 and so on | A project that starts later changes one cell |
| Who says how far the work is? | kirimasim-regress, through `dv.py vplan progress` | A person who reports progress from memory is too kind |

### How it was checked

The unit tests give the checks a small plan without an error, and then one fault at a time. One test runs a small regression and adds it to a plan. The maintainer looked at the bars and the chart in Excel, in a sample with made-up rows. How they look in LibreOffice is not confirmed.

The draft of the example passed the check without an error, and still had to be corrected. It gave a method to blocks that the tool does not take, and placed logic in the wrong block. The check sees neither. Someone who knows the RTL has to read the strategy.

## Step 6: the design and its properties

You have a design already. This step is about what to add to it. For the example, the design was written here too.

### What to do

1. Keep the blocks that a formal tool should read in files of their own, without packages or interfaces.
2. Write the rules of each such block as [SVA](../GLOSSARY.md#sva), next to the code. Give each a label. Assertions start with `ap_`, what the block expects of its inputs with `am_`, and covers with `cp_`.
3. Add the assumption that the first sample is in reset. A formal tool starts from any state.
4. Simulate each of these blocks with random inputs that meet its `am_` rules. `dv.py formal --block <name>` then says for each cover whether it can be reached. Which covers the tests reach stands in the coverage of the regression.
5. Simulate the whole design with a short directed test before you build an environment around it.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Where do the properties stand? | In the module, behind the logic | Simulation and the formal tools then read one file. The [trial](../notes/m2-formal.md) confirmed this for both formal tools |
| Who controls the order of a command? | The top alone, with three states | Each other block has one task and few signals |
| When may a COPY start a write burst? | When the reads for all its beats have been asked for | Otherwise a write burst could wait for data that the read side cannot fetch |
| How is the CRC computed? | XOR matrices for 64 bits, written by a script, with a second form built from steps of one bit | The two forms can be compared. An error in the script would have to be in both |

### How it was checked

- `tests/sims/run.py` runs `blocks`, with random inputs for four blocks and for the CRC, and `sync_fifo`, which compares the FIFO with a queue. The CRC first gets 97 fixed inputs, zero and each input bit alone. As both forms are built from XOR alone, this shows that they agree on every input. It also runs `dma_1`, `dma_2` and `dma_4`, with the whole design. The memory of the test answers with changing delays and can give errors.
- The test found a real bug in the first version. After an error of the memory, the flag that stops the transfer was still set when the next command began, and its data was lost. An `am_` rule of the burst block would have found it earlier, so it was added.
- The limits of chapter 7 of the specification were estimates. The design meets them in simulation: 4096 bytes take 515 cycles of the 640 allowed.
- Two formal tools read the five small blocks to the depth of 16 samples, and compared the two forms of the CRC for 8 and 16 bits ([record](../notes/m2-formal.md)). Where both had an answer, it was the same. Two properties of the burst block had an answer from one tool alone.

## Step 7: the reference model and the planted bugs

### What to do

1. Write the header of the [reference model](../GLOSSARY.md#reference-model): the functions that the testbench calls.
2. Let someone who has not seen the design write the model, from the specification alone. With an assistant, use a new session and the [prompt](../ai/PROMPT_MODEL.md).
3. Let someone who has not seen the tests choose the bugs to plant, with the [prompt](../ai/PROMPT_MUTANTS.md).
4. Write each bug as a patch, with the check that has to find it, and run `scripts/mutate.py`.
5. When a planted bug is missed, add a check. Do not drop the bug.

### What was decided here

- The model knows nothing of cycles. The time limits are measured apart from it.
- The data goes through [DPI-C](../GLOSSARY.md#dpi-c) as arrays of 4096 bytes with a length, because kirimasim did not take arrays of a changing size before 0.7.2 (G1 of the [tool gaps](../notes/tool-gaps.md)).
- A planted bug counts as found only when the property or the message named in its patch reports it. A test that fails for another reason proves nothing.

### How it was checked

- A session that saw the specification and the header alone wrote the model. It agrees with the design in simulation with 1, 2 and 4 submission queues.
- `scripts/mutate.py` plants 40 bugs, and each is found by the check aimed at it.
- A bug can be found by luck. Only 4 of 12 seeds found `cq_no_wait_for_response`. With a direct check of the end of each completion entry, every seed tried finds it. So try a planted bug with several seeds.
- The bugs came from two sessions. The checks found 16 of the 17 that the session of the RTL had chosen, and 13 of the 20 that a session without sight of the design had chosen. The seven others showed real gaps, such as a test whose base addresses were all round numbers. The [record](../notes/m2-trials.md) has each gap and the check that closed it.

## Step 8: the agents

An [agent](../GLOSSARY.md#agent) plays the other side of one bus, and watches it. The [description of the environment](environment.md) shows the three agents of the example and their settings.

### What to do

1. For APB and AXI4, take the agents of `tb/agents/`. They name no design. Change the widths in `axi4_pkg.sv` if yours differ.
2. For another bus, write the signals, the role, the settings and what may be left out on one page. Start from the skeleton of [`scripts/new_agent.py`](../manual/USER_MANUAL.md#start-an-agent-for-a-new-bus), whose tests pass before you change anything. Change it by hand, or with an AI assistant and the [prompt](../ai/PROMPT_AGENT.md).
3. Write the interface first, with the rules of the bus as assertions. Then the driver and the monitor.
4. Test the agent without your design. A self-test plays the other side, and a rule test breaks each assertion.
5. Plant faults in the agent, above all in what it reports: an unknown value, an error response, a transfer without an end.
6. Let someone who has not seen the assertions break the rules of the bus.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Where do the rules of the bus stand? | In the interface, as assertions | They check every use of the bus, also without UVM |
| What has a sequencer? | The agent for APB alone | The memory answers what the design asks. It has settings, and no sequence |
| How fast can the memory answer? | In the cycle after the request | Section 7.1 of the specification measures the performance with such a memory |
| What limits the waiting? | A setting of the driver for APB, and no assertion | The protocol has no limit |
| What does data look like that comes with an error? | The memory inverts it | A design that uses it by mistake is found |
| How is a test of rules judged? | Each part announces in the log which labels must fail, and `tests/sims/run.py` compares | A part where nothing fails, or something else, is an error |

Two rules were wrong at first and are worth a look in any interface. An assertion that is switched off with `rst_n` alone still reports an error after a reset of one cycle, because `rst_n` is 1 again when the assertion is evaluated. And PENABLE without PSEL is no error on a bus with more completers.

For an APB register model, choose one prediction path. If refused accesses leave the device unchanged, create an [apb_reg_predictor](../../tb/agents/apb/apb_reg_predictor.svh) in the build phase. In the connect phase, set the register map's sequencer and adapter, call `map.set_auto_predict(0)`, assign `predictor.map` and `predictor.adapter`, then call `agent.ap.connect(predictor.bus_in)`. The monitor rejects unknown samples even if the driver later sees a valid response. Automatic prediction can update the mirror in that case. For a device with side effects on error, model those effects separately and resynchronize by a safe read when possible.

### How it was checked

- `tests/sims/run.py` runs the self-tests `apb`, `axi4_mem`, `irq` and `ahb`. The rule tests `apb_rules` and `axi4_rules` break each of the 39 assertions on those two buses. `ahb_rules` checks all 14 assertions of the AHB-Lite profile.
- `apb_shared` selects between two peripherals and checks conflicting assertion settings. `apb_ral` checks automatic and explicit prediction in separate runs. See the [APB interface contract](../apb-vip/contract.md) for the outcomes.
- 57 faults were planted in the agents, once, by hand. The first versions of the tests missed 15 of them. The tests were extended, and find all now.
- A session without sight of the assertions wrote 139 parts that break a rule. Two were not reported, because a rule on AxCACHE was missing. It was added. None of its 58 legal parts was reported ([record](../notes/m3-trials.md)).
- `regs_model` drives the generated registers through `apb_agent`. Its own small driver is gone.
- The simulation `new_agent` writes two skeletons, and runs both tests of each. 41 faults were planted in one, once, by hand. The first version of its self-test missed one, a sink that is ready in a reset, and finds it now.

## Step 9: the environment, the tests and the first regression

Now the parts come together: the agents, the register model and the reference model under one [scoreboard](../GLOSSARY.md#scoreboard), with tests that the [item table](vplan.md) names. The [description of the environment](environment.md) shows the result.

### What to do

1. List the testbench in `tb/sim.toml`: the files, the top module and the tests ([format](../manual/REFERENCE.md#testbenches-and-tests)). The scripts know your design from this file alone.
2. Write the scoreboard first, and one test with one command. Let the scoreboard fail on everything that it did not expect.
3. Write the checkers of the ports from the specification, and attach them with `bind`. Give each assertion a cover.
4. Write a test for each item with the priority 1. Name the situations that it needs as goals, and let the test fail when one was not reached.
5. Put the name of each test, its seeds and its tags into the item table ([examples](../manual/REFERENCE.md#rows-with-a-test)), and export it. Run `dv.py regress`.
6. Test the checks themselves: a played engine that makes one fault at a time, and the mutants against the tests alone.
7. Draft further tests or covergroups with an AI assistant, if you like, with the prompts for [tests](../ai/PROMPT_TESTS.md) and [coverage](../ai/PROMPT_COVERAGE.md).

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Where does the scoreboard take the expected order from? | From the fetches on the bus, checked against the rules | The specification leaves the moment of a fetch open |
| When does a run fail that has no wrong data? | When a goal was not reached, when nothing was checked, or when a wait reaches its limit | A test that does nothing also has no error |
| How does an item get a result that many tests show, such as an assertion? | A second step after the simulations reads the added coverage: no run reported the assertion, and its cover matched | One test cannot say it for all of them |
| Which runs count for the coverage? | The passing ones | After an error the rest of a run says little |
| Which code counts for the design? | Its lines without the property statements and without the attached checkers | The checks would otherwise hide holes of the design |
| Do the scripts know the design? | No. They read `tb/sim.toml`, the block list and the item table | A project changes these files, and no script |

### How it was checked

- The functional tests of the example pass with the seeds of the item table: `dv.py regress --tag functional --evidence`.
- A played engine makes 38 faults and variations before the scoreboard, without the design. Each message of the scoreboard has a part that provokes it, and the script refuses one that has none.
- The 35 planted bugs ran against the functional tests alone, with one seed. The first 29 tests found 31. Three of the other four were cases of items that had no test yet, and tests for these items find them. The last one cannot be seen at the pins, and a property finds it.
- A second small design in `tests/reuse/` runs a register test with the shared parts, the same scripts and no change in them.
- Two assertions were too strict, and the tests showed it ([record](../notes/m2-formal.md#properties-changed-in-m4)). Three waits of the tests had no limit. With a bug that stops the engine, these runs went on until the limit of time. So try the tests on a design that hangs.

## Step 10: the performance

A design can be right and too slow. The scoreboard does not see that, so the time needs a check of its own. [Chapter 9 of the course](../learn/09-performance.md) explains the words with an example.

### What to do

1. Take each limit from the specification with its two events and its conditions. If one of them is missing, ask the authors. "Fast" cannot be checked.
2. Write a monitor that notes the edges of these events. Let it watch the conditions too, in each cycle of the measurement.
3. Let the monitor count what the statistics registers of the design count, and compare each read with its own count.
4. Write one test for each limit, with fixed delays of the memory. It hands its value over and knows no limit.
5. Put the limit into the column Measurements of the item table ([how](vplan.md#limits-of-measured-values)).
6. Plant a bug that leaves the data right and makes the design slow. The regression has to fail with the limit.
7. Break each condition once, and see that the monitor says so.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Where does the limit stand? | In the item table | A reviewer sees it, and a change of it needs a new approval |
| Who compares? | kirimasim-regress | The same tool judges every item, and its report keeps the value |
| What does a test do when the memory was slower than the limit assumes? | It fails with a message of its own | The value would say nothing about the limit |
| Where does the monitor take the busy cycles from? | From the pins, by the definition of the specification | With the register itself, a wrong counter would confirm itself |
| When does the monitor look? | In the middle of each cycle | Every other monitor has reported the edge by then, so no order of processes matters |

### How it was checked

- The three limits of the example hold: 11 of 40, 515 of 640 and 4993 of 7168 cycles.
- With the bug `wr_half_rate` the test itself passes, and the regression fails with 1026 cycles.
- Eight ways to break a condition were tried by hand, and the monitor named each ([record](../notes/m5-performance.md)).
- Every test of the example reads the statistics at its end, and the monitor compares them. The test with a short pulse on the reset found an error of the new monitor: it had taken the pulse for a reset.

## Step 11: the formal checks of the small blocks

A test shows what happened in one order of events. Some small blocks have to be right in every order. The [guide to the formal checkers](formal-tools.md) has the commands, and [chapter 10 of the course](../learn/10-formal.md) the idea, with an exercise.

### What to do

1. Choose the blocks. `dv.py assess` names candidates, and the sheet `strategy` has the choice with its reason. Good targets are small and have control logic. Data paths and long sequences stay with the simulation.
2. Build both checkers, and give them the properties of step 6 unchanged.
3. Ask for each property whether the case that it speaks of fits into the number of samples. A limit of 45 choices does not show in 16 samples. Where it does not fit, describe the sound states and start from any of them ([how](formal-tools.md#from-any-sound-state)).
4. Give each rule a cover, so that a property that never applies does not pass for one that holds.
5. Compare generated or rewritten logic with a plain reference. Write down what the comparison rests on.
6. Name in each planted bug the property that must break. Let the checkers find the counterexample, and replay it.
7. Link the items of the table to the runner, and run `dv.py regress` with `--formal`.
8. When the small blocks pass, take a block that contains them. Their assumptions are then checked against the way in which it connects them ([how](formal-tools.md#a-block-with-other-blocks-inside)).
9. Compare the choice of the strategy with the assessment again, and write a reason for each difference.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Where do the properties stand? | In the module | Simulation and both checkers read one file, so there is no copy that could differ |
| What if one checker has no answer? | The answer of the other counts, with a note | The report names who gave it. Two different answers never pass |
| What if neither has one in time? | The target fails | Nothing is known, and a larger limit is tried with nothing else running |
| How does the arbiter show that nobody waits for more than 45 choices? | From any sound state, with 2 samples | From a reset it would need more than 45 samples, and the checkers have no answer there in time |
| How are the two forms of the CRC compared at 64 bits? | On single bits, for each number of bytes | Both are built from XOR alone. A unit test sees this, as the argument rests on it |
| What counts as a counterexample? | One that the simulation repeats, at the same sample | A fault of a checker or of its translation would not repeat |

### How it was checked

- The 15 targets of the example pass. The [record](../notes/m6-formal.md) has the checker behind each answer of the first 12.
- 33 of the planted bugs name a property. Each gives a counterexample, and the simulation repeats each of them.
- Three planted bugs of the completion queue broke no property at first. The queue had none for the phase bit, for CQ_TAIL after an error, and for the full queue without a waiting entry. It has them now.
- In 0.7.0 a property held on both checkers, but a ternary expression stopped the build with branch coverage. The [G14 example](../notes/tool-gaps.md) runs on 0.7.1. After a change to a property, run the regression with coverage too.

## Step 12: the missed coverage

A point that no run reached is a question: did the tests never try the case, can it not happen, or does the environment count it wrongly? Each of the three has happened here. The [guide to missed points](unr.md) has the commands, and [chapter 11 of the course](../learn/11-unr.md) the idea, with an exercise.

### What to do

1. Look for cases that have no bin at all. The list of missed points cannot show them. Let a second person, or a session of an assistant that has not seen your covergroups, list the cases of the specification, and compare.
2. Run the whole regression with `--evidence`. It adds up the coverage and lists what no build reached.
3. Write for each missed point what has to happen at the pins, before any test. The [prompt for holes](../ai/PROMPT_HOLES.md) does this from the specification.
4. Write a test for each case that the specification allows. Give it goals, so that a pass shows that the case came.
5. Plant a bug that only this case shows, and see that the test finds it. A test that reaches a point and checks nothing raises the number alone.
6. Ask kirimasim-unr about the points inside the small blocks that are left, with `dv.py unr --coverage`.
7. Let a person decide on each candidate, and write the decision into a record in `docs/reviews/`.
8. Link the new tests to the items of the table. Run the whole regression again, and add its snapshot with `dv.py vplan progress`.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Does a script exclude a point from the coverage? | Never | The number keeps the hole, and the record has the reason. A wrong exclusion would hide a case for good |
| Who writes the tests for the holes? | A session that has not opened the RTL | A test written from the RTL shows what the design does, and not what it should do |
| Random or directed? | Directed, where two events have to share a cycle | The 94 runs of the earlier tests had not brought these cases |
| What if the block can reach a point and the design cannot? | The point stays open, with the sentence of the specification that speaks against it | kirimasim-unr knows the block alone. It does not know that every address in the log is aligned, for example |
| What if a proof makes other covers impossible? | It counts for nothing | Then an assumption says more than the design keeps ([guide](unr.md#read-the-answers)) |
| Which bins count for an item of the table? | A whole covergroup, in one build | An item that asks for "every bin" is judged by `evidence.py --group`, so an open bin shows |

### How it was checked

- The regression passes with 111 runs, ten items that rest on assertions and covers, and eight that rest on a formal target. In the build with two queues the covergroups went from 89.1 % to 96.2 %, with six new ones among them. Of the 129 points on the first list 51 are reached.
- Two sets of covergroups, written apart from each other, counted the same 38 runs. Each showed a mistake of the other or of its own: ours had taken an interrupt of the timer for one of the count, and had missed some pairs of reads.
- The new tests find 15 of 17 planted bugs of `mutants/` in their area, and the older tests the other two. They also find nine more bugs that were planted by hand for the new cases.
- The [record](../notes/m7-coverage.md) has the points that are open, with the reason for each group.

## Step 13: the regression, the reports and the sign-off

The parts are there: tests, evidence, formal targets, planted bugs. This step makes one regular run of them, and one record that a person can decide on. The [user manual](../manual/USER_MANUAL.md#run-the-nightly-regression) has the commands, and [chapter 12 of the course](../learn/12-regression.md) an exercise.

### What to do

1. Give every item of the table a row that a tool can judge. `dv.py vplan check --signoff` lists the items without a test. What only a person can judge, such as a rule for writing the RTL, gets the method `review` and a record in `docs/reviews/`.
2. Run the whole table with new seeds, several times: `dv.py regress --tag nightly`. The tests that passed with their fixed seeds now meet cases that you did not choose.
3. Find the cause of each failure, in the design or in the test. A test that fails now and then teaches people to ignore failures, so correct it at once. Repeat it with the same seed, and add the seed to the table.
4. Let the regression run every night. Set the variable `NIGHTLY` of the repository to `on`.
5. Run `scripts/mutate.py` on the final tests: each planted bug has to be found.
6. Add the snapshot to the plan with `dv.py vplan progress`, and compare it with the plan of the week.
7. Commit, repeat the regressions on this commit, and write the record with `dv.py signoff`. Let a person [read and decide](../signoff/README.md#read-and-decide).
8. For a weekly report, let an assistant write from the files with the [prompt](../ai/PROMPT_REPORT.md), and compare its figures with `dv.py figures`.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Fixed or new seeds? | Both. The seeds of the table for each change, new ones each night | Fixed seeds tell a change of the design from a change of luck. New ones go on finding cases |
| Which seed does a report name? | The master seed, and the seed of each failure | One number repeats the night, one repeats the failure |
| When does the nightly regression look for the checkers? | At its start | A night that ends with "a tool is missing" is lost |
| Does the record give a verdict? | No. It lists what is open, and leaves the cells for the decision empty | A script cannot weigh a risk. An empty list would be read as a yes |
| Who computes the figures of a report? | The tools. The assistant copies them, and a script compares them | A wrong figure reads as well as a right one |
| Does a new project run every night from the first day? | No. The variable switches it on | A workflow that fails each night because there is no test yet is soon switched off for good |

### How it was checked

The [record of M8](../notes/m8-regression.md) has the runs, the failures that the new seeds found, and the times.

## Step 14: a second design

You need this step when you keep parts for the next project, or change the template itself. A project that uses the template once can leave it out.

### What to do

1. Choose a small design that differs from the first: another bus, no memory, another kind of result.
2. Make a project for it in a directory outside the repository, with `dv.py create`, and run its checks before you add anything.
3. Go through steps 1 to 13 with it. Write down each shared file that you have to change, and each text that speaks of the first design.
4. Correct these in the shared parts, with a test for each, and not in the second project.
5. Make the project again from the corrected parts, and copy only the files of the design into it. Compare the shared files: none may differ.
6. Run the checks, the regression and the planted bugs there. Then run the regression of the first design again.

### What was decided here

| Question | Decision | Why |
| --- | --- | --- |
| Which design? | `pkt_sum`: two streams, registers, an interrupt, no memory | The parts that it shares with the example, APB and the interrupt, are those that a next design will share too |
| Does it stay in the repository? | No, only the [record](../notes/m9-second-design.md) | A second example needs care with every change. The timer in `tests/reuse/` already checks the shared parts of the testbench every time |
| Who does it? | The session that made the template | The aim was to find what is tied to the example. Whether the documents are enough is the question of the reader test |
| When does it count as passed? | When the second project, made again, passes without a change of a shared file | A correction in the project alone would help nobody else |

### How it was checked

The [record of the second design](../notes/m9-second-design.md) has the numbers. Six errors of the shared parts came up, one of which the example had too. `scripts/assess.py` needed no change.

## Read more

[ADAPTING.md](../ADAPTING.md) has the short way for your own design, and the [user manual](../manual/USER_MANUAL.md) each command.
