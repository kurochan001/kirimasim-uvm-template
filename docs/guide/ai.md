# Giving work to an AI assistant

[日本語](ai.ja.md) · This English text is the main version; where the two differ, this text holds.

An AI assistant can draft much of the work of a verification project. It also makes mistakes that look like good work. This guide says which work fits, which does not, and how each draft is checked. The template depends on no assistant: the prompts are text, the checks are scripts, and nothing here calls an AI service.

## Before anything else

A real specification or design is confidential. Give it only to an assistant that your organization approves for it. The example design is invented, so you can try any assistant on it.

## What to give, and what checks it

| Work | Prompt | What checks the draft |
| --- | --- | --- |
| [Verification items](vplan.md) from a specification | [PROMPT_ITEMS](../ai/PROMPT_ITEMS.md) | `dv.py vplan check` compares each quote, then a person reviews each row |
| A second opinion on the items | [REVIEW](../ai/REVIEW.md) | A person compares each point with the specification |
| The [reference model](../GLOSSARY.md#reference-model) | [PROMPT_MODEL](../ai/PROMPT_MODEL.md) | Its unit tests, and the comparison with the RTL in simulation |
| The bugs to plant as [mutants](../GLOSSARY.md#mutant) | [PROMPT_MUTANTS](../ai/PROMPT_MUTANTS.md) | `scripts/mutate.py`: the good design passes, and the check aimed at the bug fails |
| An [agent](../GLOSSARY.md#agent) for a bus | [PROMPT_AGENT](../ai/PROMPT_AGENT.md) | Its self-test and its rule test, planted faults, and a second session that breaks the rules without having seen them |
| Sequences and tests for rows of the item table | [PROMPT_TESTS](../ai/PROMPT_TESTS.md) | The tests run on the good design with several seeds, and find [mutants](../GLOSSARY.md#mutant) that the session does not know |
| [Covergroups](../GLOSSARY.md#covergroup) | [PROMPT_COVERAGE](../ai/PROMPT_COVERAGE.md) | Each goal is in the coverage summary. A person compares each excluded bin with the specification |
| Tests for the points that no test reached | [PROMPT_HOLES](../ai/PROMPT_HOLES.md) | A new run reaches the points. Only [kirimasim-unr](unr.md) or a formal check may say that nothing reaches a point |
| A weekly report, or the summary for the sign-off | [PROMPT_REPORT](../ai/PROMPT_REPORT.md) | `dv.py figures` compares each figure with the output of the tool. A person reads the sentences |
| Sorting the failures of a regression, and bug reports | [PROMPT_TRIAGE](../ai/PROMPT_TRIAGE.md) | The steps of a report reproduce the failure, and the fix makes the same test pass with the same seed |
| The register description from the register table | None yet | The unit tests compare it with the tables of the specification |

The plan has its own [prompt](../ai/PROMPT_PLAN.md). Later milestones add the counterexamples and the reports ([plan](../PLAN.md#21-work-given-to-ai-assistants), section 2.1).

## What not to give

- Whether a test passed, which failure is acceptable, what is excluded, and the sign-off. Scripts judge, and people approve.
- The meaning of an unclear sentence. It becomes a question to the authors of the specification.
- A change of an expected value or of a limit so that a test passes.
- A claim that a case can never happen. A formal tool has to prove it.

## Keep the sessions apart

An assistant does not judge its own work. If one session writes the design and the model, a misreading goes into both, and they agree. So the work is split:

| Session | Sees | Does not see |
| --- | --- | --- |
| Writes the design | The specification | |
| Writes the reference model | The specification and the header of the model | The design, the tests |
| Chooses the bugs to plant | The specification and the list of blocks | The design, the tests, the properties |
| Writes an agent | The signals and the role of the agent | The design |
| Breaks the rules of the bus | The signals alone | The assertions |
| Writes tests | The specification, the rows and the testbench | The design, the planted bugs |
| Writes covergroups | The specification, the rows and the testbench | The design, the coverage reached so far |
| Sorts failures | The results, the specification, the design and the testbench | What others think is the cause |
| Reviews | The specification and the draft | The reasons of the session that wrote the draft |

The easy way is a directory that holds the inputs and nothing else, and a new session that starts there. Some assistants read the instructions of a repository by themselves, so a directory outside the repository is better.

## Steps for each draft

![The way of a draft](../diagrams/draft_loop.svg)

1. Put the inputs together. Take the text that a script extracted, so that the assistant and the check read the same words.
2. Start a new session with the prompt. Do not tell it what you expect.
3. Run the checks before you read the draft. Keep their first numbers: they say how far you can trust the next draft.
4. Read what no check can judge: whether an item verifies its requirement, and what the assistant was unsure about.
5. Record the assistant, the model, the date and the version of the prompt. In this repository a commit has `Assisted-by`, and a workbook has the sheet `drafting`.

When a check fails, give its message back to the session, and not your guess of the cause. When a draft needs the same correction twice, change the prompt and raise its version.

## What the trials found

[TRIALS](../ai/TRIALS.md) has one row for each trial, with links to the records. They hold for one design and one model of an assistant.

What was wrong in the drafts is worth more than what was right. Each of these looked like good work:

| Draft | What was wrong | What found it |
| --- | --- | --- |
| Item table | One item named 42 ports, and the specification has 45 | Reading. No script can know this |
| Item table | 74 of 109 items had the highest priority, so it set no order | Reading. The prompt now says what the priority 1 means |
| Plan | It gave UNR to nine blocks, and the tool takes five of them | Comparing with the RTL and with earlier experiments |
| Agent for APB | A rule that is too strict for a bus with several completers | Reading |
| Tests of that agent | They missed 7 of 22 faults | Planting the faults |
| The checks of that time, written by the session of the RTL | They missed 7 of 20 bugs that another session had chosen | Planting the bugs |

None of these showed up in `dv.py vplan check`, or in tests that passed. So the review and the planted bugs are no formality.
