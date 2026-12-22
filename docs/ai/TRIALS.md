# Trials of AI assistants

[日本語](TRIALS.ja.md) · This English text is the main version; where the two differ, this text holds.

What was tried with an AI assistant in this repository, as section 2.1 of the [plan](../PLAN.md#2-the-work-covered-and-the-tools-used) lists it, and how it went. A result holds for the model and the prompt of its row alone.

| Work | Date | Assistant and model | Prompt | Result | Record |
| --- | --- | --- | --- | --- | --- |
| Draft the verification item table | 2026-12-19 | Claude, `claude-opus-5-5`, two sessions | [items-1](PROMPT_ITEMS.md) | Every quote exact. Two texts of 337 uncovered, through a gap in our guide. One false number found by reading. 22 different questions on the specification | [M1b](../notes/m1b-trial-items.md) |
| Write the reference model | 2026-12-19 | Claude, `claude-opus-5-5`, one session | [model-1](PROMPT_MODEL.md) | It agrees with the design in simulation, and showed one error of an earlier model | [M2](../notes/m2-trials.md) |
| Choose the bugs to plant | 2026-12-19 | Claude, `claude-opus-5-5`, one session | [mutants-1](PROMPT_MUTANTS.md) | 20 bugs, each of which the RTL can have. The checks of that time missed 7 | [M2](../notes/m2-trials.md) |
| Draft the verification plan | 2026-12-20 | Claude, `claude-opus-5-5`, one session | [plan-1](PROMPT_PLAN.md) | No error in the check, every block and item covered. Seven points wrong or open against the RTL and earlier experiments, which the session had not been given. The work is 5.5 days more than the team has, and the session said so | [M1c](../notes/m1c-trial-plan.md) |
| Write an agent for a bus | 2026-12-20 | Claude, `claude-opus-5-5`, one session | [agent-1](PROMPT_AGENT.md) | An agent for APB4 whose tests pass. One rule too strict for a shared bus. Its tests missed 7 of 22 planted faults, and three gaps of the tools were found | [M3](../notes/m3-trials.md) |
| Break the rules of two buses without seeing the assertions | 2026-12-20 | Claude, `claude-opus-5-5`, one session | A brief | 139 parts that break a rule and 58 legal ones. One rule of AXI4 was missing in the interface. No legal part was reported | [M3](../notes/m3-trials.md) |
| Write tests for rows of the item table | 2026-12-20 | Claude, `claude-opus-5-5`, one session | [tests-1](PROMPT_TESTS.md) | Six tests, taken in with small changes. They find three of the four mutants that the other tests had missed, and the fourth cannot be seen at the pins. One error of the scoreboard found | [M4](../notes/m4-trials.md) |
| Write covergroups | 2026-12-20 | Claude, `claude-opus-5-5`, one session | [coverage-1](PROMPT_COVERAGE.md) | 45 cases in 10 covergroups. 19 of the cases were missing in ours, and 11 were there in part. Kept as a draft, and taken in with [M7](../notes/m7-coverage.md) | [M4](../notes/m4-trials.md) |
| Sort failures and report bugs | 2026-12-20 | Claude, `claude-opus-5-5`, one session | [triage-1](PROMPT_TRIAGE.md) | 34 failing runs in three groups. Each of the three planted bugs was found, with the right line and a correct proposal | [M4](../notes/m4-trials.md) |
| Close the holes of the coverage | 2026-12-22 | Claude, `claude-opus-5-6`, one session | [holes-1](PROMPT_HOLES.md) | 51 of 129 missed points reached, with three seeds each. It called none of the other 78 impossible, and named the sentence that speaks for it. One error of our coverage found. No planted bug was tried in the session | [M7](../notes/m7-coverage.md) |
