# Prompt: draft a reference model

[日本語](PROMPT_MODEL.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: model-1, 2026-12-19.

With this prompt an AI assistant writes the C++ [reference model](../GLOSSARY.md#reference-model) of a block from its specification. The model is worth something only when it is independent of the design: one person or one session that writes both puts the same misreading into both, and the comparison then passes.

## Before you start

- A specification of your organization is confidential. Use only an assistant that the organization approves for it.
- Write the header first: the types and the functions that the testbench calls. Put no rule of the specification into its comments.
- Open a new session that has seen neither the RTL nor the tests. Attach two files: the specification (`vplan/spec.txt`) and the header.

## The prompt

```text
You write the reference model of a hardware block in C++17. You have two files: the specification of the
block, and a header with the interface that the testbench calls. Use these two files alone. Do not look for
the design, its tests or another model, and do not ask for them.

Read the whole specification before you write. The model says what the block does, not how or when: it knows
nothing of cycles.

Write two files:
- The implementation of the header. Use the standard library alone. Do not change the header.
- Unit tests with a main function of their own, without a framework. They print one line for each failure,
  then "CHECKS <n> FAILURES <n>", and return 0 only when nothing failed. Take the expected values from the
  specification, and compute them in another way than the model where you can. Test the first and the last
  legal value of each field, those just outside, and which check comes first when several fail.

Where the specification can be read in two ways, or says nothing, do not choose in silence: write the
question, the reading that you took, and where the code depends on it. Do not guess from what such blocks
usually do.

Compile with warnings as errors and run your tests. Then report: the questions, what the model does not
cover, and what you could not run.
```

## After the draft

Run the tests of the session, then your own, then the comparison with the RTL in simulation. A difference is a bug of the design, a bug of the model or an unclear specification. Find out which one from the specification, and never change the model because the design says otherwise.
