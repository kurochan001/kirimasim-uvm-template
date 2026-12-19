# Proposal: layout of the verification plan workbook

[日本語](m1c-layout-proposal.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19. State: the maintainer approved all nine changes and the example of two engineers over 20 weeks, one of them for half the time, on 2026-12-20. They are in section 5.2 of the [plan](../PLAN.md#52-the-verification-plan-workbook-and-the-schedule). [What was decided while writing](#decided-while-writing) stands at the end.

The layout of section 5.2 of the plan was tried with sample rows on openpyxl 3.1.5. This note says what the trial showed and which changes it suggests. What is not named here stays as the plan has it.

## What the trial showed

| Question | Result |
| --- | --- |
| Can bars be drawn from the start and end weeks? | Yes, with conditional formatting: one column for each week, and one rule for each colour. The rules stay when openpyxl loads and saves the workbook |
| Can formulas show the dates? | Yes. A script that reads the workbook gets no value from them until Excel has saved it. So a script has to compute a date from the week itself |
| Does the chart of progress stay? | Yes, with its title and its three series. It can name rows that are still empty, so a new snapshot needs no change of the chart. Changed on 2026-12-20: the script ends the chart at the last snapshot, so that the lines use its whole width |
| Do tables and lists of allowed values stay? | Yes, as in the item table |
| How does it look in Excel and in LibreOffice? | Not confirmed. LibreOffice is not on the machine of the trial, and the maintainer opens the files in Excel |

## Proposed changes

### 1. The weeks stand outside of the table

In `schedule` the columns of the task are an Excel table, as in the item table. The weeks W1, W2 and so on stand to the right of it, so that sorting and filters work on the tasks and no week becomes a field. The template has 52 weeks.

### 2. Four colours for the bars

Done, late, in progress and planned. The colour follows Status, and the status is also there as a word. Late is not computed: a person sets it, because the script does not know the week of today in a project without dates.

### 3. One row for each owner and week in a sheet of its own

A new sheet `team` has Owner (a role, such as `verification engineer 1`), person-days for each week, and Notes. The check compares the sum of the efforts with it. The plan takes five person-days for everyone, which is wrong for a person who works half the time.

### 4. Covers names blocks, items or areas

117 item IDs do not fit into the cells of a schedule. `ARB-*` stands for every item whose ID starts with `ARB-`. The check lists each item that no task covers, and each pattern that fits nothing.

### 5. Milestones are rows of the schedule

A milestone is a task with the effort 0 and the same start and end week. Its dependencies say what it needs. So the column Milestone goes away, and the check needs one rule for both.

### 6. The strategy names the rule and the decision apart

| Column | Content |
| --- | --- |
| Block or feature | A name of `blocks.toml`, or a feature in words |
| Methods | From the list of the item table, separated by commas |
| Candidates | What `dv.py assess` drafted, such as `simulation (S1)`. Written by a script |
| Open facts | The facts that the assessment lacked. Written by a script |
| Reason | Why these methods, and why a candidate was not followed |
| Limits | What the methods do not show |

Then come Owner, Status, Drafted by, Reviewed by and Review date, as in the item table. `dv.py vplan assess` copies Candidates and Open facts from `assess.json`, and changes no other column.

### 7. Review columns on every sheet that a person decides

`strategy`, `criteria`, `risks` and `schedule` get Status, Drafted by, Reviewed by and Review date. With `--signoff` the check refuses a row without a review.

### 8. The measure of a criterion comes from a list

`regression`, `functional coverage`, `code coverage`, `UNR`, `formal`, `mutants`, `review`, `questions` and `manual`. Target is a number with a unit or a word, such as `100 %` or `0 open`.

### 9. Smaller points

- IDs: `T-01` for a task, `C-01` for a criterion, `R-01` for a risk.
- A first sheet `guide`, as in the item table, says what to write in each column.
- The first week in `overview` is a Monday, as a date. It may stay empty, and the template and the example leave it empty.
- `progress` has the columns Date, Week, Run, Items planned, Items with a test, Items passed, Functional coverage, Code coverage, Open questions, Open failures. A value that was not measured stays empty and is never 0.
- The names of people stay out of this repository. A real project may write them in its own copy.

## Questions for the maintainer

1. Do the nine changes hold? The recommendation is to take all.
2. Who plans the example? The plan has an imagined project of two engineers. The recommendation is to keep this, with 20 weeks, one of them for half the time, so that the check of the sheet `team` has something to find.

## After the approval

The plan takes the changes over. Then come the template in both languages, the checks of section 5.2, the prompt `PROMPT_PLAN.md`, `dv.py vplan progress` and the example. The example is drafted from the reviewed item table, so it waits for that review.

## Decided while writing

| Point | Choice | Reason |
| --- | --- | --- |
| Status in `risks` and `schedule` | `open`, `accepted`, `closed`, and `planned`, `in progress`, `late`, `done`. The review is Reviewed by with Review date alone | One column cannot say both how a task stands and whether somebody approved the row. The colour of the bar follows the state of the task |
| Separator in Methods, Covers and Depends on | `;` as in the item table, not a comma | One rule for both workbooks |
| The verdict of an item in `progress` | Read from `kirimasim-regress report`, which checks the saved files first | The script does not judge by itself |
| Coverage in `progress` | Functional: bins that reached their threshold, of all bins. Code: one share for each kind. Rounded down | 100.0 % means every one |
| An empty schedule | One error, and not one for each item without a task | 117 lines would hide the others |
