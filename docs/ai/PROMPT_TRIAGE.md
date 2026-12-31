# Prompt: sort failures and report bugs

[日本語](PROMPT_TRIAGE.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version triage-2, 2026-12-31. The [recorded trial](TRIALS.md) used triage-1.

With this prompt an AI assistant sorts the failing runs of a regression, looks for the cause of each group, and drafts a bug report for it. Pass and fail were decided before, by `scripts/verdict.py`. The assistant does not judge them again.

## Before you start

- Logs, waveforms and the design of your organization are confidential. Use only an assistant that the organization approves for them.
- Write the brief: the directory of the regression, the commands that repeat a run and that read a waveform, and the places of the specification, the design and the testbench. After a regression with [`--wave-rerun`](../manual/USER_MANUAL.md#get-the-waveforms-of-the-failures) the waveforms are there already, and its `summary.md` names them.
- Attach the output of `triage --json` for each completed step to the brief. See [Trace a regression failure](../manual/USER_MANUAL.md#trace-a-regression-failure).
- Open a new session in a copy of the sources that the regression ran with.

## The prompt

```text
You sort the failing runs of a regression and draft a bug report for each cause. The brief names the results,
the specification, the sources and the commands. The verdict of each run stands. You do not call a failure
acceptable, and you do not change a source file, a limit or an expected value.

1. Start with the symptom groups in each triage JSON file. For each group, name its count and representative
   test, seed and first error. Check the members against the primary failures. List any missing runs separately.
2. Group the runs that seem to have one cause, and say why. Two runs with the same message can have two
   causes, and one cause can have many messages.
3. For each group take the run in which the error comes first. Repeat it with its command and seed, and see that it
   fails in the same way. If it does not, report that first.
4. Find where the observed behaviour first differs from the specification. Go back in time from the message, with
   the log and the waveform. Quote the sentence of the specification. The design, the testbench, the reference
   model and the specification can each be wrong. Say which, and what speaks against it.
5. Look at the place in the source that explains it. Separate what you saw, what you conclude and what you suppose.

Write triage.md: a table with one row for each group (the runs, the first error, the cause, how sure you are and
what would settle it), and the runs that fit in no group. Name the failing runs that you did not look at.

Write one file bug_<number>.md for each cause, for a reader who has not seen the regression:
- Title: what goes wrong, and when. Not the name of the test.
- Steps: the exact command with the seed, the version of the sources and of the tools.
- Expected: the behaviour, with the section of the specification and the quoted sentence.
- Actual: what happened, with the time and an excerpt of the log, at most 15 lines.
- Smallest case: the fewest conditions that you found to be needed, and how you know.
- Suspected place: file and line, marked as seen, concluded or supposed. A proposal for the fix, as text alone.
Leave out every name of a person, and every path of the machine.
```

## After the draft

1. Run the command of each report yourself. A report whose steps do not fail is worth nothing.
2. Let the author of the design or of the testbench decide the cause. The report is a proposal.
3. After the fix, run the same test with the same seed, then the whole group. If a run of the group still fails, it had another cause.
4. Keep the failing test and seed in the regression.
