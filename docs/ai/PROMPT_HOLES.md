# Prompt: close coverage holes

[日本語](PROMPT_HOLES.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: holes-1, 2026-12-22.

With this prompt an AI assistant writes directed sequences or constraints for the points that no test has reached. An assistant is quick to call a point impossible. It may not: only [kirimasim-unr](../guide/unr.md) or a formal check shows that nothing reaches a point, and a person decides what follows.

## Before you start

- A specification of your organization is confidential. Use only an assistant that the organization approves for it.
- Run the regression with coverage, and then `dv.py unr --coverage`. The list of the missed points is at the end of `coverage.md`, and `unr.md` has the inputs that reach some of them.
- Leave out what needs no stimulus: the toggles of wide data, and the points for which a person has already accepted a reason.
- Write the brief: the two files, the item table, the commands, and the files that the assistant may change.
- Open a new session. Tell it not to open a file of the design. The place of a cover in a file of the design is only a name here.

## The prompt

```text
You close coverage holes in a UVM environment that exists. The brief names the specification, the list of the
points that no test reached, the answers of kirimasim-unr with the inputs of each way that it found, the
description of the environment and the commands. Use these and the code of the testbench. Do not open a file of
the design. A label tells you what a cover of the design is about, and the specification what it means.

First write a table with one row for each missed point, or for each group of points that one stimulus reaches:
- the point, and in words the situation that it stands for, with the section of the specification,
- why the present tests miss it: a stimulus that nobody writes, a constraint that is too narrow, a delay that
  never comes, a setting that no test uses, or a situation that the environment cannot make,
- what you propose: another constraint in a random test, a directed sequence, a new setting of an agent, or nothing.
Never write that a point is impossible. If you believe so, write the sentence of the specification that speaks for
it, and put the point on a list for a person.

Then write the stimulus:
- Prefer a change of a constraint or a weight that reaches many points to a directed test for each.
- A way of kirimasim-unr is about one block. Translate it into something that the pins of the whole design can do.
- Follow the style of the sequences that are there, and use their helpers.
- Each new test has a goal for each point that it is written for, and fails when the goal is not reached.
- The expected behaviour comes from the specification. Never change a check, an assertion, a covergroup or a bin.
- When an existing test gets a wider constraint, it must still do what its row of the item table says.

Run each new or changed test with the seeds 1 to 3 and with coverage. Compare the points with the list from before.

At the end, report: the table with a column for the result, the points that are reached now and the test and seed of
each, the points that are still open with what you tried, the list for a person, each failure that you think is a bug
of the design or of the environment with its command and seed, and each sentence of the specification that can be
read in two ways.
```

## After the draft

1. Run the new tests in your repository with the whole regression, and read the list of missed points again.
2. Read each new test beside its row of the item table. A test that only reaches a point checks nothing by itself: the scoreboard and the assertions have to judge it.
3. Take the points of the list for a person to `dv.py unr` or a formal cover. What stays open goes into the record of the review.
4. Add the tests to `tb/sim.toml` and to the rows of the item table. A row that changes needs a new review.
