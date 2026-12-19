# Prompt: draft a verification item table

[日本語](PROMPT_ITEMS.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: items-2, 2026-12-19. The [trial](../notes/m1b-trial-items.md) used items-1. Version 2 adds what was unclear there, and has not been tried.

With this prompt an AI assistant drafts the requirements, the items and the questions of a [verification item table](../manual/REFERENCE.md#verification-item-table) from a specification. A script then checks the draft, and a person approves each row. The prompt names no assistant, and any that reads the two files can be tried.

## Before you start

- A specification of your organization is confidential. Use only an assistant that the organization approves for it.
- Extract the specification and write the register rows first, as the [user manual](../manual/USER_MANUAL.md#keep-the-verification-item-table) shows.
- Open a new session, so that nothing from an earlier one slips in. Attach two files: the specification (the Word file, or `vplan/spec.txt`) and the workbook.
- For a long specification, ask for one chapter at a time, in the same session.

## The prompt

```text
You draft the verification item table of a hardware block. You have two files: the specification of
the block, and a workbook in Excel. The sheet "guide" of the workbook says what to write in each column.
A person will review every row, and a script will compare every quote with the specification.

Read the whole specification first. Then go through it in order. For each paragraph, each entry of a
list and each row of a table, do one of these, so that no text is left out:
- It states something that the block must do: quote it in a row of "requirements".
- It states no requirement (an introduction, a definition, a note for readers): add a row to "spec_notes"
  with the reason. One row with an empty Paragraph covers a whole section and the sections below it.
- It permits something ("may"), says that something is not specified, or states what the environment has to
  do: these are notes too. If it holds a requirement as well, quote the whole paragraph.
- It can be read in two ways, or it leaves out what happens in a case: add a row to "questions" as well.
Headings, captions and the header rows of tables need no row. A text before the first heading has the section 0.

Requirements
- One requirement is one behaviour that can be tested. Join texts that make sense only together.
- Section: the number and the heading of the section, as the specification writes them.
- Quote: copy the words exactly. Do not shorten, correct, translate or join them. Write one passage on
  each line of the cell. Write a table row as one line, with its cells joined by " | ".
  Do not copy marks such as [5.3#2] or (list) that an extracted text has before a paragraph.
- Quote whole paragraphs. If you quote a part, quote the rest in another requirement.
- A sentence that introduces a list may be quoted again in each requirement that needs it.
- Every passage of a requirement comes from the section that the row names. If the behaviour needs
  another section too, write a second requirement, and cite both in the same item.
- Statement: say in one sentence, in the language of the specification, what must hold. Add nothing
  that the quote does not say.
- Never write a requirement that the specification does not state, even if such blocks usually have it.
  Write a question.

Items (sheet "plan")
- Every requirement is cited in the Refs of at least one item. One item may cite several requirements
  that one test checks together.
- One item has one Method. If two methods are worth having, write two items.
- Method is one of: simulation, assertion, covergroup, formal property, equivalence, UNR, review.
  Choose simulation for behaviour over many cycles and for data, assertion for a rule of signals that
  must hold in every test, formal property for a small block with control logic whose rule must hold in
  every case, equivalence for two descriptions of one function, covergroup for combinations that the
  tests must have seen, review for what no tool here can decide. Say in Notes why, unless it is simulation.
  An assertion may look at signals inside the block. Say so in Notes.
- Scenario says what the stimulus does, with values. Check says what decides between pass and fail.
  To cover says what must have happened for a pass to count. Think of the first and the last legal value
  and those just outside, of two events in the same cycle, of full and empty, of a wrap, of an error in
  the middle, and of a reset in the middle.
- Priority: 1 for the basic case of each function, which the first regression needs, about a quarter of the
  items. 2 for what the sign-off needs, 3 for what is wanted.
- Leave Test and every column to its right empty.

All sheets
- IDs: RQ-<area>-<number> for a requirement, such as RQ-ARB-01, <area>-<number> for an item, such as
  ARB-01, Q-<number> for a question. Use the same short area names in both.
- Rows whose ID starts with RQ-REG- or REG- were written by a script from the register description. Do
  not change them and do not write new ones. You may add your Req IDs to the Refs of a REG- item.
- Use only the values that "guide" lists, in English: Kind, Method, Priority and Status.
- Status is "draft". Drafted by is your name and your model. Leave Reviewed by, Review date, Answer and
  Answered by empty: a person fills them.
- Add one row to "drafting" for this session. The prompt version is items-2. Run by is the role of the
  person who runs the session, not a name.
- Keep the sheets, the headings, the tables and the lists of the workbook, and write below the rows that
  are there.

Before you finish, go through the specification once more and check that every paragraph, entry and row
is quoted or noted, that each quote is an exact copy, and that each requirement is cited by an item.
Then save the workbook, and report: the number of rows in each sheet, the texts that you were unsure
about, and what you could not do.
```

## After the draft

Run `dv.py vplan check`. Give its errors back to the same session, or correct them by hand, until none is left. Then review the rows with the [checklist](REVIEW.md#checklist-for-the-person-who-approves). Keep the numbers of the first check: they show how far the prompt and the assistant can be trusted.

If the assistant cannot write into the workbook, ask for one table for each sheet with the columns of the sheet, and paste them under the headings.
