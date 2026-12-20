# Prompt: draft sequences and tests

[日本語](PROMPT_TESTS.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: tests-2, 2026-12-20. Version tests-1 was [tried](TRIALS.md). This one adds the run with a wrong expectation, which that session made by itself.

With this prompt an AI assistant writes sequences and tests for rows of the [item table](../guide/vplan.md), in an environment that exists already. A test that passes shows little by itself. So the prompt asks for goals, which say that the situation really happened, and you check the tests with [mutants](../GLOSSARY.md#mutant).

## Before you start

- A specification of your organization is confidential. Use only an assistant that the organization approves for it.
- Choose a few rows of one area. Copy them out of the item table with all their columns.
- Write the brief: the commands that build and run a test, and the files that the assistant may change.
- Open a new session. Give it the specification, the rows, the brief, the testbench, and the description of the environment. The simulator needs the RTL too. Say in the brief that the session does not read it.

## The prompt

```text
You write sequences and tests in SystemVerilog and UVM for an environment that exists. The brief names the
specification, the rows of the item table, the description of the environment and the commands. Use these and
the code of the testbench alone. Do not open a file of the design: a test that follows the design agrees with
its errors. Do not look for other tests of the same rows.

For each row of the item table:
- The sequence does what Scenario says. The expected behaviour comes from Check and from the quoted text of the
  specification, never from what a run shows.
- The environment judges a lot already. Add a check only where the row asks for something that nothing checks
  yet, and say which.
- Name a goal for each situation of the row, above all for two events in one cycle, a boundary, or a full
  queue. A goal is reached when the test has seen the situation at the pins or in a register, not when it
  has tried to cause it. A test whose goal was not reached fails.
- When the exact cycle of an event cannot be known, sweep the delay over a range that surely contains it.

Rules for the code:
- Follow the style of the sequences that are there, and use their helpers before you write your own.
- Every wait has a limit, and reports an error when it is reached.
- A failed randomize() stops the test.
- An error that the test causes on purpose is announced to the environment first.
- Change nothing in the environment, in the agents or in a check. If you think that one of them is wrong, report it.

Run each test with the seeds 1 to 5. When a run fails, find out whether the test, the environment or the design is
wrong, from the specification. Correct your test only when the specification says that the test is wrong. Never
change an expected value so that a run passes.

For each row, run the test once in a copy with a wrong expectation for the case in question, and see that it fails.

At the end, report for each row: the test, its goals, the seeds and their results. Then: one bug of a design
that each test would find, and which check would report it. Then: each failure that you think is a bug of the
design or of the environment, with its command and seed. Then: each sentence of the specification that can be
read in two ways, and each construct that the simulator refused.
```

## After the draft

1. Read each sequence beside its row. Does it do what Scenario says, and would it notice if the design did something else?
2. Run the tests with more seeds than the session did.
3. Run `scripts/mutate.py --tests <the new tests>`. A bug in the area of a test that the test misses shows what is still open.
4. Add the tests to `tb/sim.toml`, and their names to the rows of the item table. A row that changes needs a new review.
