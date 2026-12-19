# Prompt: draft a verification plan and its schedule

[日本語](PROMPT_PLAN.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: plan-2, 2026-12-20. The [trial](../notes/m1c-trial-plan.md) used plan-1. Version 2 adds what was unclear there, and has not been tried.

With this prompt an AI assistant drafts the strategy, the completion criteria, the risks and the schedule of a verification plan workbook. It drafts from the specification, the reviewed item table, the block assessment and a brief from the team. A script then checks the draft, and a person approves each row.

## Before you start

- A specification of your organization is confidential. Use only an assistant that the organization approves for it.
- Review the item table first. A schedule drafted from items that still change is drafted twice.
- Write the empty workbook, then fill what a script knows. `dv.py vplan template --kind plan` writes the workbook, `dv.py assess` gathers the facts, and `dv.py vplan sources` and `dv.py vplan assess` copy them into it.
- Write the brief below. The assistant does not know your team, and it must not invent it.
- Open a new session, so that nothing from an earlier one slips in. Attach the specification, the item table, `assess.md`, the [rules of the assessment](../strategy/assessment-rules.md), the brief and the workbook.

## The brief

Answer each line. Write "not known" where you do not know.

```text
People: the roles, without names, and the person-days that each can give in each week.
Weeks: the length of the project, and the week of the sign-off.
Design: the week in which each block of the RTL arrives.
Blocks: what is already known and stands in no other file, such as which block holds which logic, and what a checker has shown.
Fixed points: reviews, freezes and deliveries, with their weeks.
Effort: figures of your own from earlier projects, such as days for an agent or for a block.
Scope: what is not verified here, and who verifies it.
Tools: what may not be used, what is not available yet, and which blocks a tool does not take.
```

## The prompt

```text
You draft the verification plan of a hardware block. You have six files: the specification of the block,
its verification item table in Excel, the assessment of its blocks, the rules of this assessment, a brief
from the team, and an empty plan workbook in Excel. The sheet "guide" of the plan workbook says what to write in each column.
A person will review every row, and a script will check the workbook.

Read all the files first. Then fill the sheets in this order.

overview
- Fill version, scope.in, scope.out and signoff_week. Leave first_week empty unless the brief gives a date.
  A script has written the fields that start with source.

strategy
- One row for each block of the assessment. Add a row for a feature that spans blocks, such as performance
  or recovery from errors.
- Candidates and Open facts were written by a script. Do not change them. A candidate is a suggestion:
  follow it or not, and say why in Reason.
- Never read an open fact as a good or a bad result. It was not measured.
- Choose simulation for data and long sequences, formal property for small control logic whose rule must
  hold in every case, equivalence for two descriptions of one function, UNR to decide whether a missed
  point can be reached. Give UNR only to a block that the tool takes, as far as the files say.
- Where an item asks for a formal property on one part of the design, say which block holds this part, or
  that the files do not say it.
- Limits says what the methods do not show. A bounded check says nothing beyond its depth. A number of
  seeds is no proof.

criteria
- Say when the verification is complete. Each row has one Measure of the list and a Target that can be
  compared with it. Use manual only when no tool reports the value. An equivalence counts as formal.

risks
- Look at unclear parts of the specification, at two events in one cycle, at errors, at performance, at
  late deliveries of the design and at gaps in the tools. Mitigation says what is done, and when.

team
- One row for each role of the brief. Write its person-days under each week, as the brief gives them.

schedule
- Every block and every item in scope is in Covers of at least one task. ARB-* stands for every item whose
  ID starts with ARB-. Leave Covers empty for a task that covers none, such as the trial of a tool.
- A task is something that one role finishes in a few weeks. Two roles need two tasks.
- Effort is in person-days, and Basis says where the number comes from. Use the figures of the brief first.
  Without figures, use one rate for each kind of task, and write the rate in Basis. Where you estimate,
  write "estimate" and what it assumes. Never present an estimate as a measurement.
- No task starts before the tasks in Depends on end. It may start in the week in which they end. No test of
  a block comes before its RTL arrives.
- A milestone is a task with the effort 0 and the same start and end week. The sign-off is a milestone in
  the week of signoff_week, after every task.
- The effort of a task is spread evenly over its weeks. Keep each role within its days of the sheet team.
  If the work does not fit, do not shorten the estimates. Leave the overload, and report it with the week in
  which the work would fit.
- Leave time for failures that the regression will find, for the review of coverage and for the reports.
- Status is "planned".

All sheets
- IDs: T-01 for a task, C-01 for a criterion, R-01 for a risk.
- Use only the values that "guide" lists, in English.
- In strategy and criteria, Status is "draft". In risks it is "open".
- Drafted by is your name and your model. Leave Reviewed by and Review date empty: a person fills them.
- Name roles, never people.
- Leave environment and progress as they are: scripts write them.
- Add one row to "drafting" for this session. The prompt version is plan-2. Run by is the role of the
  person who runs the session, not a name.
- Keep the sheets, the headings, the tables, the lists and the cells beside the tables. Write no formula.

Before you finish, check that every block and every item in scope is covered, that no task starts too early
and that each role stays within its days. Then save the workbook, and report: the number of rows in each
sheet, each estimate that rests on nothing but your judgement, the weeks in which a role has too much work,
what the brief did not say, and what you could not do.
```

## After the draft

Run `dv.py vplan check`. Give its errors back to the same session, or correct them by hand, until none is left. Its warnings name the weeks in which a role has more work than days. Solve them with the team, by moving a task, by adding people or by cutting the scope. Then read each row with the [checklist](REVIEW.md#checklist-for-the-plan).

The numbers of the first draft show how far the estimates can be trusted. Keep them, and compare them with the days that the work really took.
