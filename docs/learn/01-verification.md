# Chapter 1: what verification is

[日本語](01-verification.ja.md) · This English text is the main version; where the two differ, this text holds.

After this chapter you can say what verification is for, name its parts, and turn a piece of a specification into a list of checks.

## Why it is needed

A chip cannot be repaired after it has been made. An error that a person finds at the desk costs an hour. The same error in silicon costs a new set of masks, and months.

Verification is the work of finding out whether a design does what its specification promises, before the design is built. It does not make the design better. It shows where the design is wrong, and how much has been looked at.

Two questions are easy to mix up:

- Does the design do what the specification says? This is verification.
- Does the specification say what the users need? This is validation. A perfect verification does not answer it.

## The parts

![From the specification to a verdict](../diagrams/verification.svg)

| Part | What it is | Here |
| --- | --- | --- |
| Specification | The promise, in words | [cmd_dma](../dut/cmd_dma_spec.docx), in Word |
| Design, also called [DUT](../GLOSSARY.md#dut) | What is checked | `rtl/` |
| [Verification items](../GLOSSARY.md#verification-item) | What has to be checked, each with the words of the specification behind it | [cmd_dma_items.xlsx](../../vplan/cmd_dma_items.xlsx) |
| Verification plan | With which methods, by whom, until when | [cmd_dma_plan.xlsx](../../vplan/cmd_dma_plan.xlsx) |
| Testbench | The program around the design. It drives the inputs and looks at the outputs | `tb/`, `tests/` |
| Check | Compares what happened with what should happen | Assertions and the [scoreboard](../GLOSSARY.md#scoreboard) |
| Coverage | Says which cases have happened at all | Covergroups and covers, in `tb/env/` and beside the assertions |

The design and the checks both come from the specification, on two different ways. This is the main idea. If the expected value were taken from the design, the check would always pass, also where the design is wrong. So the person who writes the checks reads the specification, and not the code of the design.

## A check and coverage

A check without coverage says little. A test that never fills the queue passes, whatever the design does with a full queue.

Coverage without a check says little too. It shows that the queue was full once. It does not say whether the design did the right thing.

You need both: the case has happened, and the result was right.

| A full queue | Nobody checks the result | A check compares the result |
| --- | --- | --- |
| It never happened | You know nothing | The test passes, and you still know nothing |
| It happened | You know that it can happen. A bug would go by unseen | You know that the design did the right thing this time |

The lower right cell is the only one that counts. The upper right one is the dangerous one, because it looks like a success.

## How a verification item is made

Take one sentence of the specification, section 5.2:

> The queue is empty when its head and its tail are equal. A queue therefore holds at most ENTRIES - 1 commands.

Ask three questions:

1. What exactly is promised? An empty queue is one with head = tail. At most ENTRIES - 1 commands fit.
2. Which situations can show an error? The fullest queue, the smallest queue, and a full queue at the end of the ring, where the index returns to 0.
3. What decides between pass and fail? Exactly ENTRIES - 1 commands are fetched, and after that none.

The answers are one row of the table: `SQ-02`, "Empty and full submission queue". The second question is where experience counts. Errors gather at the first value, at the last value, and where two things come in the same cycle.

## When is it finished?

Never by itself. There is always one more test. So the plan says beforehand when it is enough: every item has passed, the coverage has reached its target, and no known error is open. People who decide this on the last day decide it under pressure.

## Exercise

You need the text of the specification and, at the end, programs that open `.docx` and `.xlsx` files. Nothing has to run.

1. Read section 5.2, "Submission queues", of the [specification](../dut/cmd_dma_spec.docx). The same text is in [spec.txt](../../vplan/spec.txt), in the lines that start with `[5.2#`. Section 4.3 helps with the limits.
2. Write down what is promised, one line for each promise.
3. Write down what you would check. For each line: the situation, and what decides between pass and fail.
4. Compare your promises with the sheet `requirements` of the [draft](../notes/m1b-trial-items/draft.xlsx) that an AI assistant wrote, in the rows `RQ-SQ-01` to `RQ-SQ-08`.
5. Compare your checks with the sheet `plan` of the same draft, in the rows `SQ-01` to `SQ-05`. Then look at the same rows of the [reviewed table](../../vplan/cmd_dma_items.xlsx).

What to look for:

- The draft has eight requirements for this section, and so has the reviewed table. Did you find the rule about the index after the last entry, and the one about a disabled queue that still accepts a doorbell?
- Eleven items of the draft refer to this section, and twelve of the reviewed table. The new one is `ACC-07`. Six of them do not start with `SQ`, or seven in the reviewed table. Why does an error of a fetch, `ERR-08`, belong to the section on queues?
- The review changed the priority of four of these twelve items from 1 to 2. Too many items had the priority 1, and a priority that everything has helps nobody.
- Did you have a check that the table does not have? That is possible. Two sessions of the same assistant raised different questions about the same text.

## Questions

1. A test passes. What do you know, and what not?
2. Why should the person who writes the checks not read the code of the design first?
3. The coverage is 100 percent. Is the design right?
4. The specification does not say what happens when two events come in the same cycle. What do you do?

## Answers

1. The design did what the checks of this test expect, in the situations of this test. You know nothing of other situations, and nothing of what no check looks at.
2. The code suggests what to expect. An error in it then looks like the intended behaviour, and the check confirms it.
3. Not for this reason alone. Every case that somebody thought of has happened. Whether the results were right is what the checks say. A case that nobody thought of is in neither of them.
4. You ask the authors of the specification, and write down the question and the answer. Do not guess, and do not take the behaviour of the design as the answer. The sheet `questions` of the table holds such questions with their answers.

The question on `ERR-08`: after an error of a fetch the engine stops the queue. Software starts it again with a change of `ENABLE` from 0 to 1, and section 5.2 says what this change does to the queue.
