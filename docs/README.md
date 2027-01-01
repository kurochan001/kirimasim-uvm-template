# Documentation guide

[日本語](README.ja.md) · This English text is the main version; where the two differ, this text holds.

[Tools and uses approved for the template](https://github.com/kurochan001/kirimasim-uvm-template/blob/main/docs/OPEN_SOURCE_TOOLS.md)

A map of the documents: what to read first, by reader and by task. Documents that a later milestone writes are listed at the end.

## By reader

| You are | Start with |
| --- | --- |
| New to the repository | [Run the template from a fresh clone](learn/00-run-template.md), then the [user manual](manual/USER_MANUAL.md) |
| New to verification | The [course for beginners](learn/README.md), with the [glossary](GLOSSARY.md) |
| New to the example design | [cmd_dma at a glance](dut/overview.md), then the [specification](dut/cmd_dma_spec.docx) |
| Using or changing the testbench | The [description of the environment](guide/environment.md) |
| Changing the scripts | The [guide to dv.py](guide/dv-py.md), then [CONTRIBUTING.md](../CONTRIBUTING.md) |
| Starting a project with a copy of the template | [Use the template for your own design](ADAPTING.md), then the [user manual](manual/USER_MANUAL.md#make-a-project-from-a-copy) |
| Building an environment for a new design | [Use the template for your own design](ADAPTING.md), then the [guide to building an environment](guide/building.md) and the [plan](PLAN.md), sections 4 to 10 |
| Calling the template from another program, such as kirimasim-vscode | [Calling dv.py create from VS Code](integration/vscode.md), then [its JSON](integration/create-json.md) |
| Contributing | [CONTRIBUTING.md](../CONTRIBUTING.md), then [HANDOFF.md](../HANDOFF.md) |
| An AI assistant | [AGENTS.md](../AGENTS.md), then [HANDOFF.md](../HANDOFF.md) and the [plan](PLAN.md) |

## By task

| Task | Document |
| --- | --- |
| Find the command for a task | [User manual](manual/USER_MANUAL.md#the-commands-at-a-glance) |
| Understand what `dv.py` does inside, read its exit codes, or add a command | [Guide to dv.py](guide/dv-py.md) |
| Install the tools and check their versions | [User manual](manual/USER_MANUAL.md#set-up) |
| Make a project out of a copy of the template | [User manual](manual/USER_MANUAL.md#make-a-project-from-a-copy) |
| Make a project in a new directory, from a clone of the template | [User manual](manual/USER_MANUAL.md#make-a-project-in-a-new-directory) |
| Choose which rules of the repository the checks enforce | [Reference](manual/REFERENCE.md#settings-of-the-repository) |
| Write a specification | The template in Word, in [English](templates/spec_template.docx) and [Japanese](templates/spec_template.ja.docx) |
| Understand the example design quickly | [cmd_dma at a glance](dut/overview.md) |
| Read the specification of the example design | [cmd_dma](dut/cmd_dma_spec.docx) in Word, its [text](../vplan/spec.txt), its [registers](dut/registers.md) |
| Extract the text of a specification | [User manual](manual/USER_MANUAL.md#extract-a-specification) |
| Write or draft verification items | [Guide to the verification item table](guide/vplan.md), the empty workbook in [English](templates/items_template.xlsx) and [Japanese](templates/items_template.ja.xlsx), the [prompt](ai/PROMPT_ITEMS.md) |
| Plan the verification and its schedule | [User manual](manual/USER_MANUAL.md#keep-the-verification-plan), the empty workbook in [English](templates/plan_template.xlsx) and [Japanese](templates/plan_template.ja.xlsx), the [prompt](ai/PROMPT_PLAN.md) |
| Review verification items, or a plan | [Checklists and prompt](ai/REVIEW.md) |
| Look up a column, a check or a file format | [Reference](manual/REFERENCE.md) |
| Change a register | [User manual](manual/USER_MANUAL.md#generate-the-register-files) |
| Draft the methods for each block | [User manual](manual/USER_MANUAL.md#assess-the-blocks), [rules of the assessment](strategy/assessment-rules.md) |
| Drive or watch a bus, set the delays and errors of the memory | [Description of the environment](guide/environment.md#the-settings) |
| Run a test, or a regression with its coverage | [User manual](manual/USER_MANUAL.md#run-a-test) |
| Run everything every night with new seeds | [User manual](manual/USER_MANUAL.md#run-the-nightly-regression), [chapter 12 of the course](learn/12-regression.md) |
| Prepare the sign-off, or read a record | [Guide to sign-off records](signoff/README.md) |
| Write a status report, and check its figures | [Prompt](ai/PROMPT_REPORT.md), [user manual](manual/USER_MANUAL.md#compare-the-figures-of-a-report) |
| Understand why a run failed | [User manual](manual/USER_MANUAL.md#when-a-run-fails), [description of the environment](guide/environment.md#where-an-error-shows), [chapter 5 of the course](learn/05-scoreboard.md) |
| Measure the performance, or explain a missed limit | [User manual](manual/USER_MANUAL.md#measure-the-performance), [chapter 9 of the course](learn/09-performance.md) |
| Choose between simulation, assertions, formal checks and the others | [FAQ](FAQ.md#which-kind-of-check-do-i-need) |
| Check a block formally, or add a formal target | [Guide to the formal checkers](guide/formal-tools.md), [chapter 10 of the course](learn/10-formal.md) |
| Ask whether a missed point can be reached | [Guide to points that no test reached](guide/unr.md), [chapter 11 of the course](learn/11-unr.md) |
| Start an agent for a new bus | [User manual](manual/USER_MANUAL.md#start-an-agent-for-a-new-bus), [step 8 of the guide](guide/building.md#step-8-the-agents), the [prompt](ai/PROMPT_AGENT.md) |
| Simulate a part, or check with planted bugs | [User manual](manual/USER_MANUAL.md#simulate-the-parts) |
| Give work to an AI assistant | [Guide to AI assistants](guide/ai.md), the prompts for [items](ai/PROMPT_ITEMS.md), a [plan](ai/PROMPT_PLAN.md), a [reference model](ai/PROMPT_MODEL.md), an [agent](ai/PROMPT_AGENT.md), [tests](ai/PROMPT_TESTS.md), [covergroups](ai/PROMPT_COVERAGE.md), [coverage holes](ai/PROMPT_HOLES.md), [planted bugs](ai/PROMPT_MUTANTS.md), [failures](ai/PROMPT_TRIAGE.md) and [status reports](ai/PROMPT_REPORT.md), the [trials](ai/TRIALS.md) |
| Decide whether a run passed | [User manual](manual/USER_MANUAL.md#judge-a-run) |
| See what to run after a change | [User manual](manual/USER_MANUAL.md#after-a-change) |
| Run every check before a push | [User manual](manual/USER_MANUAL.md#run-every-check) |
| Look up a term, or tell two terms apart | [Glossary](GLOSSARY.md), with its [table of words that are easily mixed up](GLOSSARY.md#words-that-are-easily-mixed-up) |
| Find out why something does not run | [FAQ](FAQ.md), with a [table of constructs to avoid](FAQ.md#kirimasim-stops-with-unsupported-or-internal-error-what-now), then the [tool gaps](notes/tool-gaps.md) |
| Follow or test the integration with kirimasim-vscode | [Plan](integration/PLAN.md), [acceptance tests](integration/acceptance.md) |
| Extend the AXI4 memory agent into reusable verification IP | [Proposed scope, priorities and acceptance tests](axi4-vip/PLAN.md) |
| Extend the APB requester into reusable verification IP | [Approved plan and acceptance tests](apb-vip/PLAN.md) |
| Build reusable AHB verification IP starting with AHB-Lite | [Approved plan and acceptance tests](ahb-vip/PLAN.md) |
| Read the proposal of a project for a DDR memory controller | [Plan](ddr/PLAN.md) |
| Check a simulator upgrade and reproduce the results | [kirimasim 0.7.4](notes/kirimasim-0.7.4.md), [tool gaps](notes/tool-gaps.md) |
| See what was tried, with the results | [Trials of M0](notes/m0-probes.md), of the formal checkers in [M2](notes/m2-formal.md) and [M6](notes/m6-formal.md), [of AI assistants](ai/TRIALS.md), of a [second design](notes/m9-second-design.md) and of [readers](notes/m9-reader-test.md), [trials before the plan](notes/probes-2026-12-19/README.md) |
| See why the plan is as it is | [Review of plan 0.2](notes/review-2026-12-19.md), [review of plan 0.4](notes/review-2026-12-19-plan-0.4.md) |

## Figures

Some questions are answered faster by a figure:

| Figure | In |
| --- | --- |
| The work from a specification to the sign-off | [Guide to building an environment](guide/building.md#the-steps-at-a-glance) |
| From a sentence of the specification to a result | [Guide to the item table](guide/vplan.md#one-sentence-followed-to-its-result) |
| The status of a row of the workbooks | [Guide to the item table](guide/vplan.md#the-status-of-a-row) |
| The parts of the environment | [Description of the environment](guide/environment.md#the-parts) |
| From a command to its check, in the order of time | [Description of the environment](guide/environment.md#from-a-command-to-its-check) |
| One register access through an agent | [Description of the environment](guide/environment.md#an-agent) |
| The commands of `dv.py`, their scripts and tools | [Guide to dv.py](guide/dv-py.md#the-parts) |
| The way of one command, and its exit code | [Guide to dv.py](guide/dv-py.md#the-way-of-a-command) |
| Which checks run on each system | [User manual](manual/USER_MANUAL.md#run-every-check) |
| What has to follow a change, and with which command | [User manual](manual/USER_MANUAL.md#after-a-change) |
| Where to look first when a run has failed | [User manual](manual/USER_MANUAL.md#when-a-run-fails) |
| What a regression reads, runs and writes | [User manual](manual/USER_MANUAL.md#run-a-regression) |
| What you write, what the commands make, and what stays | [Use the template for your own design](ADAPTING.md#what-to-replace-and-what-to-keep) |
| One run of `dv.py formal`, and what each answer leads to | [Guide to the formal checkers](guide/formal-tools.md#run-the-checks) |
| From a reset, or from any sound state | [Guide to the formal checkers](guide/formal-tools.md#add-a-target) |
| How much the invariant of a block may say | [Guide to the formal checkers](guide/formal-tools.md#from-any-sound-state) |
| The contract of a block, alone, in its parent and in a wrapper | [Guide to the formal checkers](guide/formal-tools.md#a-block-with-other-blocks-inside) |
| From a missed point to what to do with it | [Guide to points that no test reached](guide/unr.md#read-the-answers) |
| From the facts about a block to its methods | [Rules of the assessment](strategy/assessment-rules.md) |
| What goes into a sign-off record, and who decides | [Guide to sign-off records](signoff/README.md#what-a-record-holds) |
| The calls between a program and `dv.py create` | [Calling dv.py create from VS Code](integration/vscode.md#the-flow) |
| The bench of a DDR memory controller, and one C driver for the block and the chip top | [Plan of a DDR memory controller project](ddr/PLAN.md#the-bench) |
| The way of a draft of an assistant | [Guide to AI assistants](guide/ai.md#steps-for-each-draft) |
| The blocks, the queues, the bursts, the interrupt and the errors of the example | [cmd_dma at a glance](dut/overview.md) |
| The map of the course, verdict, evidence, phases, register values, a planted bug, weights, seeds, the spans of the limits, write rate, `\|->` and `\|=>`, missed bins | [Course for beginners](learn/README.md) |
