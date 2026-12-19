# Reference

[日本語](REFERENCE.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.0.

The formats of the files that people and scripts share. The first part is the verification item table (M1b). Later milestones add the other formats. The [user manual](USER_MANUAL.md) shows the commands at work.

## Verification item table

An Excel workbook. An empty one comes from `dv.py vplan template --kind items`, and [docs/templates](../templates/items_template.xlsx) has it ready, also with [Japanese headings](../templates/items_template.ja.xlsx). The scripts find a column by its heading in either language, in any place. A column of your own gives a warning and stays.

### Sheets

| Sheet | One row for each | Read by |
| --- | --- | --- |
| `guide` | Column: what to write in it | People and assistants |
| `requirements` | Requirement of the specification | `dv.py` |
| `plan` | Verification item, and each further test of it | `dv.py` and kirimasim-regress |
| `spec_notes` | Text that states no requirement | `dv.py` |
| `questions` | Point that the specification leaves open | `dv.py` |
| `drafting` | Session that drafted rows | `dv.py` |
| `builds`, `defaults` | As kirimasim-regress has them | kirimasim-regress |
| `about` | Field: `name`, `source.spec`, `source.spec_sha256`, `source.registers` | `dv.py` and kirimasim-regress |

### Columns of requirements

| Column | Content | Needed |
| --- | --- | --- |
| Req ID | `RQ-<area>-<number>`. `RQ-REG-` is kept for generated rows | Yes |
| Section | The number of the section, and its heading | The number |
| Quote | Exact text of that section, one passage on each line of the cell. The cells of a table row are joined by `\|` | Yes |
| Statement | What must hold, in one sentence | Yes |
| Kind | `function`, `register`, `interface`, `error`, `reset`, `performance`, `configuration` | Yes |
| Status | `draft`, `reviewed`, `changed`, `out of scope` | Yes |
| Drafted by | The assistant with its model, the command, or the role of a person | Yes |
| Reviewed by, Review date | The person who approved the row, and a date such as `2026-12-19` | With `reviewed` |
| Notes | Free text | With `out of scope` |

### Columns of plan

| Column | Content | Needed |
| --- | --- | --- |
| ID | `<area>-<number>`. `REG-` is kept for generated rows. Empty for a further test of the item above | Yes |
| Title | What is verified | Yes |
| Priority | `1` first regression, `2` sign-off, `3` wanted | Yes |
| Refs | Req IDs, separated by `;` | Yes |
| Method | `simulation`, `assertion`, `covergroup`, `formal property`, `equivalence`, `UNR`, `review` | Yes |
| Scenario | What the stimulus does | Not for `equivalence`, `UNR`, `review` |
| Check | What decides between pass and fail | Yes |
| To cover | What must have happened for a pass to count | No |
| Status, Drafted by, Reviewed by, Review date, Notes | As in `requirements` | As there |
| Test, Build, Script, Args, Seeds, Timeout, Tags, Coverage goals, Skip, Known issue | As kirimasim-regress reads them, when the test exists | No |

### Columns of the other sheets

| Sheet | Columns | Rules |
| --- | --- | --- |
| `spec_notes` | Section, Paragraph, Reason, Drafted by, Reviewed by | Paragraph is the exact start of one text of the section. Empty, it covers the section and those below it. The section `0` is the text before the first heading |
| `questions` | ID, Section, Question, Raised by, Answer, Answered by | An answer needs Answered by |
| `drafting` | Date, Assistant, Model and version, Sections, Prompt version, Run by | Date, Assistant and Run by are needed |

### Checks

`dv.py vplan check` prints the sheet and the cell of each problem, or the number of a text of the specification in brackets.

| Level | Problem |
| --- | --- |
| Error | A quote that the section does not have, or that fits several of its texts |
| Error | A text of the specification that nobody quotes and no note covers. Headings, captions and header rows do not count |
| Error | A requirement without an item, and a reference without a requirement. An item that is out of scope does not count |
| Error | An ID used twice, an empty cell that is needed, a value outside the lists, a formula |
| Error | A generated row that is missing or was edited, and a register table that differs from the register description |
| Error | A workbook, an extracted text and a Word file of different versions |
| Error | What `plan validate` of kirimasim-regress calls an error |
| Warning | A sentence of a quoted paragraph, or a cell of a quoted row, that is in no quote |
| Warning | A note on a text that a requirement quotes |
| Warning | A column that the template does not have, and rows outside the Excel table |
| Error with `--signoff` | A row without a review, an item without a test, a question without an answer. An item with the method `review` needs no test |

Quotes are compared after Unicode normalization (NFKC), with one space for any white space, plain quotation marks and dashes, and without `|`. Capital letters count.

## Text of a specification

`dv.py vplan extract` writes `spec.json` with the schema `kirimasim-uvm-template.spec/1`, and the same content for people in `spec.txt`.

| Key | Content |
| --- | --- |
| `source`, `source_sha256` | The Word file and its hash |
| `sections` | `number`, `title`, `level`, `path` (the headings above it) |
| `items` | `id` such as `5.3#2`, `kind`, `section`, `text`, `sha256`. A table row also has `table`, `cells` and `header` |
| `left_out` | What the text does not hold, with counts |
| `comments` | The number of comments in the file |

The kinds are `paragraph`, `list`, `caption`, `footnote`, `title`, `header` and `row`. The number in an `id` changes when a text is added before it, so cite the section and the words, not the `id`.

## Text copies of the workbook

| File | Content |
| --- | --- |
| `<workbook>.txt` | Every row of every sheet but `guide`, one line for each cell, with English headings. Written by `dv.py vplan export` |
| `<workbook>.toml` | The plan as kirimasim-regress reads it, without the columns that only this template has. Written by `kirimasim-regress plan export`, which the same command calls |

Both are for git and for readers. The workbook is the master.

## Head of a mutant

A file `mutants/<name>.patch` starts with four lines, each with one key, and then has the patch in the unified format, with paths from the top of the repository.

| Key | Content |
| --- | --- |
| `What` | The bug, in one sentence |
| `Block` | The block of `blocks.toml` that it changes |
| `Check` | The simulation of `tests/sims/run.py` that must fail |
| `Expects` | The label of the property, or a part of the message, that must report it |

## Block assessment

`dv.py assess` writes `assess.json` with the schema `kirimasim-assess/1`. The [rules of the assessment](../strategy/assessment-rules.md#format-of-assessjson) describe it, together with the facts and their states.
