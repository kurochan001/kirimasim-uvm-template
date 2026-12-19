# Prompt: choose the bugs to plant

[日本語](PROMPT_MUTANTS.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: mutants-1, 2026-12-19.

With this prompt an AI assistant lists bugs that a designer could make while reading the specification. Each becomes a [mutant](../GLOSSARY.md#mutant), a patch of the RTL that a check must find. The session sees neither the tests nor the properties: bugs chosen by someone who knows the tests are the bugs that the tests find.

## Before you start

- A specification of your organization is confidential. Use only an assistant that the organization approves for it.
- Open a new session. Attach the specification (`vplan/spec.txt`) and the list of the blocks with one line on each.

## The prompt

```text
You choose bugs to plant in a hardware block, to see whether its verification finds them. You have two files:
the specification of the block, and the list of its sub-blocks. Use these two files alone. Do not look for the
design, its tests or its properties, and do not ask for them.

Read the whole specification. Then list 20 bugs that a designer who read it in a hurry could really make, and
that a reader of the code could miss. Cover every sub-block. Prefer bugs that show only in a special case: two
events in one cycle, a boundary, a wrap, a full queue, an error in the middle, a setting that changes while
the block works. Leave out typing errors that any run finds.

Write a table in Markdown with one row for each bug and these columns:
- Number, from 1 on, the most valuable first.
- Sub-block.
- Bug: what the design does instead, in one sentence.
- Section: where the specification says otherwise.
- Shows when: the smallest situation in which the behaviour at the pins or in a register differs.
- Seen as: what is wrong then, at the pins or in a register.

A bug that breaks no sentence of the specification is not a bug. Leave it out. If a sentence can be read in
two ways, and the bug is right in one of them, write that below the table as a question.
```

## After the list

Write the patches, one for each bug that the RTL can have, with the check that should find it. Then run `scripts/mutate.py`. A mutant that no check finds is the result that the work is for: add the check. Do not drop the mutant.
