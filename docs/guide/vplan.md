# Guide to the verification item table

[日本語](vplan.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1.

How to go from a specification in Word to a table of verification items that somebody has approved, and how to keep the two together when the specification changes. It is written for a reader who does this for the first time. The [user manual](../manual/USER_MANUAL.md#keep-the-verification-item-table) has the commands with their options, and the [reference](../manual/REFERENCE.md#verification-item-table) every column.

## Why a table

A list of tests says what was done. It does not say what was forgotten. The table starts from the other end: it takes each sentence of the specification and asks what the design must do, and how you would notice if it did not.

| Word | Meaning | Example |
| --- | --- | --- |
| Requirement | One behaviour that the specification demands, with the exact words | "The engine serves the queues in turn", from section 5.3 |
| [Verification item](../GLOSSARY.md#verification-item) | How one or more requirements are checked: the method, the scenario, the check | Fill two queues, and compare the order of the commands with a model |
| Test | What runs. It comes later, and an item names it | A UVM test with its seeds |

An exact quote looks like extra work. It is what lets a script find an invented requirement, a forgotten paragraph, and the rows that a new version of the specification touches.

### One sentence, followed to its result

![From a sentence of the specification to a result](../diagrams/traceability.svg)

The figure follows a sentence of the example. Each arrow is a link that a script checks, so a broken link shows as soon as the check runs. Read it upwards too: for a failed test, it says which promise is broken.

## The work, step by step

| Step | Who | Result |
| --- | --- | --- |
| 1. Extract the specification | `dv.py vplan extract` | `vplan/spec.txt`, `vplan/spec.json` |
| 2. Start the workbook, with the register rows | `dv.py vplan template`, then `registers` | `vplan/<block>_items.xlsx` |
| 3. Draft the other rows | An AI assistant with the [prompt](../ai/PROMPT_ITEMS.md), or you | Rows with the status `draft` |
| 4. Check the draft | `dv.py vplan check` | A list of errors, to correct until none is left |
| 5. A second opinion, if wanted | Another assistant with the [review prompt](../ai/REVIEW.md#prompt-for-a-second-opinion) | Points for the reviewer |
| 6. Review and approve | A person, with the [checklist](../ai/REVIEW.md#checklist-for-the-person-who-approves) | Rows with the status `reviewed` |
| 7. Answer the questions | The authors of the specification | Answers in `questions`, or a new version |
| 8. Write the TOML copies and commit | `dv.py vplan export` | Three files in one commit |

Steps 3 and 6 are the work. The scripts of the others take seconds.

### The status of a row

![The status of a row](../diagrams/row_status.svg)

Only a person moves a row to `reviewed`. After any change of its content the row needs a new approval, also when the change looks small.

## How to write a good row

### A requirement

Take one behaviour. "A full queue takes no entry, and the writer waits" is one if the two always go together, and two if one half could fail alone.

The Statement says the same in your own words. If that is hard, the specification is unclear, and the row belongs in `questions` too.

### An item

Read the Check and imagine a design with the bug. Does the check fail? "Check that the arbitration works" fails for nobody. "The order of the fetched commands is that of the model" fails when a queue is skipped.

Then read it again and imagine a test that never reaches the case. It passes, and nothing was verified. To cover closes this hole: "both queues held a command at the moment of the choice, at least once for each queue".

### A method

| Choose | When | What it cannot say |
| --- | --- | --- |
| `simulation` | The behaviour takes many cycles, or data has to be compared | Anything about cases that did not run |
| `assertion` | A rule of signals must hold in every test | Nothing, if the situation never came. Add a cover |
| `covergroup` | A combination must have been seen | That the result was right |
| `formal property` | A small block with control logic, and a rule without exceptions | More than its depth, unless it is a proof |
| `equivalence` | Two descriptions of one function | That either is what the specification wants |
| `UNR` | A cover is never hit, and you think that it cannot be | It is used late, when coverage is there |
| `review` | No tool here can decide | It rests on the person |

### Limits of measured values

A limit of the specification belongs into the table, where a reviewer sees it, and not into the code of a test. The column Measurements takes it as JSON:

```json
{"manifest": "measurements.json", "rules": [{"name": "nop_latency", "unit": "cycles", "max": "40"}]}
```

The name and the unit are those that the test hands over ([format](../manual/REFERENCE.md#measured-values)). A rule has `min`, `max` or both, or `target` with `tolerance`. Each number is a text, so that no digit is lost. kirimasim-regress fails the run when a value is outside its limits, and calls it an error when the value or its unit is missing.

### A question

A question names the case and what hangs on it: "What does STATUS.BUSY read while the engine is halted? A test of the recovery waits for it." Do not write the answer that you expect into a requirement. If you are wrong, the test and the misunderstanding agree with each other.

## What the checks can and cannot do

`dv.py vplan check` finds a paraphrase, an omission, a reference that leads nowhere and a value outside the lists. The workbook of the example has passed when it prints no error:

```sh
python3 scripts/dv.py vplan check
```

It cannot tell whether an item verifies its requirement, and it cannot find what the specification does not say. A table without an error is ready for the review, not finished.

## When the specification changes

Run `dv.py vplan diff` on the new file before you extract it. It compares the new text with the old one and names the rows that rest on a changed text. A text that only moved within its section, because another was added before it, is not a change.

With `--mark`, those rows get the status `changed`. Correct each one, and have it reviewed again. A new paragraph has no row yet, so after `extract` the check reports it as a text that nobody quotes.

Nothing marks an item whose requirement kept its words while the meaning around it changed. Read the neighbours of each change.

## From the table to the plan

The table says what to verify. The plan workbook says with which methods, by whom, until when, and what must be reached at the end. Start it when the table is reviewed: a schedule drafted from items that still change is drafted twice. The [user manual](../manual/USER_MANUAL.md#keep-the-verification-plan) has the commands, and the [prompt](../ai/PROMPT_PLAN.md) is for an AI assistant. A [trial](../notes/m1c-trial-plan.md) with its first version gave a draft that passed the check and still had to be corrected: the session knew neither the RTL nor what the tools accept.

Three things only your team knows, and no assistant should invent them: who has how many days, when the RTL arrives, and how long such work took before. Write them down first.

After each regression, `dv.py vplan progress` adds a row to the sheet `progress`. Compare it with the schedule. The plan says when, and the tools say how far.

## How it was decided here

- The table and the plan for kirimasim-regress are one workbook, so that an item and its tests cannot drift apart. The columns of the tests stay empty until the tests exist.
- One requirement for each register and four items for all of them come from the [register description](building.md#step-2-the-register-description). Written by hand, 39 fields invite copying errors.
- A table without an error does not need every row reviewed. The sign-off does. Otherwise nobody could save a draft without breaking CI.
- The trial of the prompt on the example is recorded in the [notes](../notes/m1b-trial-items.md). Two drafts of the same specification raised 22 different questions, and only 11 of them in both. A second draft is worth its price for the questions alone.
