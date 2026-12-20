# Prompt: draft covergroups

[日本語](PROMPT_COVERAGE.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: coverage-2, 2026-12-20. Version coverage-1 was [tried](TRIALS.md), and this one has not been.

With this prompt an AI assistant writes [covergroups](../GLOSSARY.md#covergroup) for the items with the method `covergroup`. They say which cases the tests have reached. A bin that nobody can reach costs as much as a missing one, so the prompt asks for a reason from the specification for each bin that is left out.

## Before you start

- A specification of your organization is confidential. Use only an assistant that the organization approves for it.
- Copy the rows with the method `covergroup` out of the [item table](../guide/vplan.md), and the rows of the same area that are tested in another way.
- Write the brief: the component that holds the covergroups, the objects that it gets and their fields, the functions of the component that other files call, and the commands.
- Open a new session. Do not give it existing covergroups for the same rows, or the coverage that the tests have reached.

## The prompt

```text
You write functional coverage in SystemVerilog for a verification environment that exists. The brief names the
specification, the rows of the item table, the component to fill, the objects that it receives and the commands.
Use these and the code of the testbench alone. Do not open a file of the design.

First write a list in words, before any code: for each row, the cases that a test should have reached. Take
them from the specification: each limit and the values beside it, each kind of operation, each result, each
position in a queue, and two events that matter together. For each case write the section that it comes from.

Then write the covergroups:
- One covergroup for each place in time at which something is known, such as a completed command or a burst.
- The judge of an item reads whole covergroups. So cases of different rows go into different covergroups, also when
  they are sampled at the same time.
- A name for each coverpoint, cross and bin that a reader of the report understands.
- A range gets its limits as bins of their own, and one bin for the middle. Do not make a bin for each value
  of a wide field.
- A cross only where the specification makes the combination matter. Say which sentence does.
- A combination that the specification makes impossible goes into ignore_bins, with the section in a comment. If
  you only believe that it is impossible, keep the bin and put it on a list of doubts.
- Sample a case only when it has really happened: a command when it is completed, a burst when its response has
  come. Nothing is sampled during a reset.
- Coverage checks nothing. It reports no error.

Compile it, and run the tests that the brief names with coverage. At the end, report: the list in words with
the coverpoint or cross of each case, the cases that you could not reach with the objects at hand, the number
of bins, the list of doubts, the bins that you expect to stay empty with the present tests, and each construct
that the simulator refused.
```

## After the draft

1. Compare the list in words with the item table. A case without a coverpoint is a gap. A coverpoint without a case has no reason.
2. Plant a fault in the sampling, and see whether a bin that cannot be hit gets hit.
3. Check each `ignore_bins` against the section that it names. The assistant does not decide that a case cannot happen.
4. Name the covergroups in the item table, and add them to the [evidence](../manual/REFERENCE.md#evidence-for-an-item).
