# Trial: an assistant drafts the item table

[日本語](m1b-trial-items.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19, for M1b ([plan](../PLAN.md#65-the-trial-on-the-example-m1b), section 6.5). Two new sessions of Claude each drafted the [item table](../manual/REFERENCE.md#verification-item-table) of cmd_dma: one from the English specification, one from the Japanese. The drafts are kept as they came: [English](m1b-trial-items/draft.xlsx), [Japanese](m1b-trial-items/draft.ja.xlsx).

## How it was done

| Point | Value |
| --- | --- |
| Assistant and model | Claude, `claude-opus-5-5`, as two subagents of Claude Code, at the same time |
| Files given | The specification in Word (version 1.0), the workbook with the register rows of `dv.py vplan registers`, and the [prompt](../ai/PROMPT_ITEMS.md), version items-1, in the language of the specification. The page has version 2 now, with the changes below |
| Time | 11 minutes for the English draft, 13 for the Japanese |
| Tools of the sessions | Python with openpyxl. Both typed the rows themselves, wrote them with a script, and compared their quotes with the specification before they saved |

Two things differ from the plan. The sessions were not those of the Claude app. And Claude Code puts the instructions of this repository into the context of a subagent, among them [HANDOFF.md](../../HANDOFF.md), which names the design. They were told to use the three files alone, and both reported that they had.

## What the first check found

| Measure | English | Japanese |
| --- | --- | --- |
| Requirements, items, notes, questions drafted | 139, 109, 31, 18 | 151, 99, 27, 15 |
| Texts of the specification | 337 | 337 |
| Quotes that are not in the specification | 0 | 0 |
| Texts without a quote and without a note | 2 | 2 |
| Values outside the lists, wrong references, IDs used twice | 0 | 0 |
| Generated rows that were changed | 0 | 0 |
| Errors of `dv.py vplan check`, warnings | 4, 0 | 4, 0 |
| Sheets, headings, Excel tables and lists kept | All | All |

The four errors have one cause, and it was ours. Two lines stand before the first heading of the specification. The sheet `guide` did not say which section they have, so both sessions left the cell empty. They have the section `0`.

## What reading the English draft found

This reading was done before the maintainer's review. Claude Code, which wrote the specification and the prompt, read all requirements and items of the English draft against the specification. The Japanese draft was measured, and only its questions and the titles of its items were read.

- One false statement: the item PORT-01 names 42 ports, and the table of section 2.1 has 45. No check can find this.
- 74 of the 109 items have the priority 1, "needed for the first regression". That is too many to set an order of work. The prompt gave no measure for it, and version 2 gives one.
- No requirement was found that the specification does not state. Where it leaves something open, the draft has a question and the item avoids the case.

## The questions

Each session found gaps in a specification that had been reviewed and approved.

| Found by | Questions |
| --- | --- |
| Both sessions | 11 |
| The English session alone | 7 |
| The Japanese session alone | 4 |

That makes 22. The note has 23, because one question of the Japanese session asks more than its counterpart and was split. A second draft found gaps that the first one missed. The questions are in a [note](m1b-questions.md) with their answers.

## What was unclear to the sessions

| Point | Both or one | What follows |
| --- | --- | --- |
| The section of a text before the first heading | Both | The guide says `0` |
| A sentence that introduces a list belongs to several requirements | Both | The prompt allows quoting it again |
| Permissions ("may") and texts that leave something open | Both | The prompt names them as notes |
| Paragraph of a note on a table row | Japanese | The guide says how |
| Who raised a question, and the form of Sections in `drafting` | Japanese | The guide says what to write |
| Whether an assertion may look at signals inside the block | English | The prompt allows it, with a word in Notes |

## What changed after the trial

Two decisions of 2026-12-19 changed the English draft:

- The maintainer approved the [answers](m1b-questions.md) to all questions. 20 of them changed the specification, and with it the rows that rest on it.
- Priority 1 now stands for the basic case of each function: 30 of 117 items, instead of 78 of 113.

The maintainer approved the table on 2026-12-20 and changed no row. The approval was given for the table as a whole. It does not say that each row was read with the [checklist](../ai/REVIEW.md).

## What this does not show

- How another assistant, or the Claude app, does with the same files.
- How it goes with a specification that is not as regular as this one. The specification was written from a template that asks for short sentences and tables.
- Whether the items are the right ones. The approval changed none, so this trial cannot say what a review row by row would find. The tests and the planted bugs of the later milestones will show what is missing.
