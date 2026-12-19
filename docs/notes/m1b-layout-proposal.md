# Proposal: layout of the verification item table

[日本語](m1b-layout-proposal.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19. State: the maintainer approved all seven changes on 2026-12-19, and [section 6 of the plan](../PLAN.md#6-verification-item-table) has taken them in. This was the first step of M1b and a stop point of the [plan](../PLAN.md#15-milestones).

The layout of section 6.1 of the plan was tried with sample rows on kirimasim-regress at `ee3f6af` and openpyxl 3.1.5. This note says what the trial showed and which changes it suggests. The sheets that are not named here stay as the plan has them.

## What the trial showed

| Question | Result |
| --- | --- |
| Does `plan validate` accept the layout? | Yes: no error with the sample and with the empty table, with English and with Japanese headings. It warns of each column that it does not know |
| Must our columns stand at the right of `plan`? | No. regress finds each column by its heading |
| Does `plan export` write our columns, or can a mapping declare them? | Neither. The TOML copy leaves them out without a word about it, and a mapping that names one is an error. `dv.py vplan export` has to write them |
| Do the Excel tables and the lists of allowed values stay? | Yes, when openpyxl saves the workbook again and in the copy that `report` writes. The copy has the results in new columns at the right. Tried with a workbook written by openpyxl. One saved by Excel is not confirmed |
| What becomes of an item without a test? | Its verdict is `not run`, in the regression and in the report, but `run` still ends with exit code 0 |
| Can two items name the same test? | No. A test name stands once in a plan |
| Which priorities are read? | Whole numbers from 1. `run --priority N` selects 1 to N |

## Proposed changes

### 1. A column Statement in requirements

It says in one sentence what must hold. A quote such as a table row is hard to review alone, and the sentence shows how the assistant understood it. The quote still decides.

### 2. The form of a quote

- One passage on each line of the cell, so that a sentence and its list make one requirement.
- A table row is written with its cells joined by `|`, as in `vplan/spec.txt`. The check ignores the separators.
- A passage may be a part of a paragraph. A paragraph that nobody quotes is an error, and a sentence left out of a quoted paragraph is a warning. In the specification of cmd_dma, 60 paragraphs have more than one sentence.

### 3. One method for each item

A requirement that is checked by simulation and by a formal property gets two items. Each then has its own result, and the limits of each method stay visible.

### 4. The columns of plan

| Group | Columns | Filled |
| --- | --- | --- |
| What is verified | ID, Title, Priority, Refs, Method, Scenario, Check, To cover | In the draft |
| Review | Status, Drafted by, Reviewed by, Review date, Notes | In the draft and the review |
| How it runs | Test, Build, Script, Args, Seeds, Timeout, Tags, Coverage goals, Skip, Known issue | When the test exists, from M4 |

- Our columns move to the left, where the reviewer reads, and the columns of the tests to the right.
- To cover is new. It says in words what must have happened for a pass to count. Coverage goals takes the names of covergroups and covers, which do not exist before M4.
- Priority is 1 (needed for the first regression), 2 (needed for the sign-off) or 3 (wanted).

### 5. An item without a test stops the sign-off

As regress ends with 0, `dv.py vplan check` counts the items without a test, and the sign-off refuses them. An item can cite several requirements, so a test that checks many things needs one item. How an assertion or a covergroup, which many tests exercise, gives its item a result is decided in M4. A script that reads the saved results is one way.

### 6. The register rows

`dv.py vplan registers` writes one requirement for each of the 24 registers, which quotes its rows of the specification, and one item for each check: reset values, access types, limits on writes, refused accesses. One item for each register would need a test of its own for each.

### 7. Smaller points

- IDs: `RQ-ARB-01` for a requirement and `ARB-01` for an item. The middle part names the area. A number is never changed or used again, also when sections move.
- `spec_notes` gets Drafted by and Reviewed by, because a wrong note hides an omission.
- A new first sheet `guide` says what to write in each column, for people and for an assistant that sees the workbook alone.
- The allowed values stay in English in the Japanese template, so that the checks and the prompts are the same.
- Dates are text such as `2026-12-19`, as regress refuses a date cell in a field that it reads.
- In this repository, Reviewed by, Answered by and Run by hold a role such as `maintainer`, not a name (principle 7 of the plan).

## After the approval

The plan has taken these changes over, and the commands `template`, `registers`, `check`, `diff` and `export` of `dv.py vplan` are written for them. `diff` sets the Status of a row only with `--mark`, so that the changes can be read first.
