# Review of a drafted item table

[日本語](REVIEW.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: review-1, 2026-12-19.

`dv.py vplan check` finds a wrong quote and a forgotten paragraph. It cannot tell whether an item really verifies its requirement, or what the specification forgot to say. This page is for that part: a checklist for the person who approves, and a prompt for a second opinion.

## Checklist for the person who approves

Start when `dv.py vplan check` shows no error. Read the specification beside the workbook, one section at a time.

For each requirement:

- Does the Statement say what the Quote says, with nothing added and nothing left out, such as a condition or an exception?
- Is it one behaviour? Could one half fail while the other holds?
- If it is out of scope: is the reason in Notes one that you would defend at the sign-off?

For each item:

- Would the Check fail if the design did the opposite of each cited requirement? If you can think of a wrong design that passes, the item is too weak.
- Could the test pass without the case ever happening? To cover must name it.
- Does the Method fit? A rule that must hold in every test is an assertion, not one test.
- Are the values given: the first and the last legal one, and those just outside?

For each note in `spec_notes`:

- Does the text really state no requirement? Look for "must", "only", "never", "until" and for numbers. A wrong note hides an omission.

For what no row mentions, ask of the specification:

- What happens when a reset comes in the middle of it? When the software disables it in the middle?
- What happens when two of these events come in the same cycle?
- What happens when the counter wraps, the queue is full, the length is 0 or the largest?
- What happens on a second error, before the first one is handled?
- What may the software do at the wrong time, and does the specification say what follows?

Write what the specification does not answer into `questions`, for its authors.

When a row is right, fill Reviewed by (your role, or your name where your organization wants it) and Review date, and set Status to `reviewed`. Change a row that is wrong, and then approve it. `dv.py vplan check --signoff` lists what is still open.

## Checklist for the plan

For the [plan workbook](PROMPT_PLAN.md), when `dv.py vplan check` shows no error:

- Strategy: would you defend each Reason at the sign-off? Is a candidate that was not followed explained? Does Limits name what can still go wrong?
- Strategy: does each statement on a block agree with the RTL, and with what was measured? An assistant that has seen neither can only assume.
- Criteria: can each Target be missed? A target that is always met decides nothing.
- Risks: does each Mitigation stand in the schedule as a task, or is it a wish?
- Schedule: does each Basis rest on figures of the team? Read every estimate of an assistant as a guess.
- Schedule: is there time for the failures that the regression will find, and for the late block?
- Overload: the check spreads the effort evenly. Look at the weeks before a milestone yourself.

Fill Reviewed by and Review date as above. The Status of a task and of a risk says how far it is, so it stays as it is.

## Prompt for a second opinion

Use another assistant, or a new session of the same one, with the same two files. It writes nothing into the workbook. The person who approves decides on each point.

```text
You review the verification item table of a hardware block. You have two files: the specification of the
block, and a workbook in Excel whose sheets "requirements", "plan", "spec_notes" and "questions" were
drafted by someone else. The sheet "guide" explains the columns. Do not change the workbook.

Read the whole specification first, and form your own view of what must be verified. Then compare it with
the workbook. Report only what would let a faulty design pass, or would reject a correct one:
1. Requirements whose Statement says more, less or something else than the Quote.
2. Notes in "spec_notes" on a text that does state a requirement.
3. Items that could pass although a cited requirement is broken. Describe the faulty design that passes.
4. Items that could pass without the described case ever happening.
5. Cases that no item covers: limits, full and empty, a wrap, two events in the same cycle, an error after
   an error, a reset or a disable in the middle.
6. Points that the specification leaves open and that "questions" does not have.
For each point give the ID or the section, the exact words of the specification that it rests on, and the
change that you propose. If you are unsure, say so. Do not report style. Say which sections you compared.
```
