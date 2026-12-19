# Trials: an assistant drafts the reference model and chooses the bugs

[日本語](m2-trials.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19, for M2 ([plan](../PLAN.md#21-work-given-to-ai-assistants), section 2.1). Two new sessions of Claude worked at the same time, each in a directory of its own outside the repository. One wrote the [reference model](../GLOSSARY.md#reference-model), the other chose the bugs for the [mutants](../GLOSSARY.md#mutant).

Why they were needed: the session that wrote the RTL had also written a first model, a first set of tests for it and 17 mutants. The plan forbids that for the model, as one misreading would go into both. The first model is no longer used.

## How it was done

| Point | Model | Bugs |
| --- | --- | --- |
| Assistant and model | Claude, `claude-opus-5-5`, a subagent of Claude Code | The same |
| Files given | `spec.txt` of version 1.1, the header of the model | `spec.txt` of version 1.1, a list of the blocks with one line on each |
| Prompt | [model-1](../ai/PROMPT_MODEL.md) | [mutants-1](../ai/PROMPT_MUTANTS.md) |
| Time | 3 minutes | 4 minutes |

As in M1b, Claude Code puts the instructions of this repository and a list of changed file names into the context of a subagent. Both were told to use the given files alone, and both reported that they had. The header came from the session that wrote the RTL, and its comments name sections of the specification, so the model is independent in its code and not in its interface.

## The model

| Check | Result |
| --- | --- |
| Compiles without warnings | Yes |
| Tests of the session on its own model | 408,955 checks, no failure |
| First model against the new one, 400,000 random commands with many boundary values | No difference in fields, status, CRC, bytes or written data |
| The same for the words of a completion entry | Different whenever the status was not OK |
| The design against the new model in simulation, with 1, 2 and 4 submission queues | No difference |

The one difference was an error of the first model. Section 5.7 of the specification says that the CRC of an entry is 0 when the status is not OK. The first model passed on the CRC that the caller gave, and its own test expected that. The testbench gave 0, so no run had shown it. The new model sets it to 0.

The session asked seven questions. Six are about the interface, such as what `entry` does with a queue number above 3, and the header could answer them. One is about the specification: byte 0 of PATTERN is taken as its bits 7:0. Outside the model it noticed one more thing:

- The specification is version 1.1, and the register field `ID.MINOR`, "Minor version of the specification", still reads 0. It reads 1 since the maintainer's decision of 2026-12-20.

## The bugs

The session listed [20 bugs](m2-trials/bugs.txt), with each block at least once, and one question. Each bug became a patch of the RTL. Number 6 was there already. Before any check was added, the simulations `regs_access`, `blocks` and `dma_2` ran on each of them:

| Result | Bugs |
| --- | --- |
| Found | 13 of 20 |
| Missed by every check | 7 of 20: numbers 4, 8, 12, 13, 16, 18 and 19 |

The checks of that time found 16 of the 17 bugs that the session of the RTL had chosen for itself. The second list shows better what the checks could not see. Each gap was closed with a check, and no bug was dropped:

| Bug missed | Why | Check added |
| --- | --- | --- |
| 4: the index is put into the low bits of the base address | Each base address of the test was a multiple of 64 KiB | The base addresses of all queues are now off by one entry |
| 8: a write of 1 wins over an error of the same cycle | The test tried this for one bit of `INT_STATUS` only | It tries each bit of `INT_STATUS` and `ERR_INFO` |
| 12, 19: a turn of the arbiter is cut short | The properties had an upper limit for a turn and no lower one | The property `ap_turn_kept` |
| 13: the status is that of the first error | No test had a write error before a read error | A COPY with both |
| 16: data goes out before its address | The memory of the test delayed both channels alike | A phase in which the write addresses alone are slow |
| 18: `CQ_FULL` is 1 although no entry waits | Each full queue of the test had an entry that waited | A queue that is exactly full |

With these checks the good design passes and all 35 mutants are found: 16 from the session of the RTL and 19 from this list. One of the first 17, which left a term out of the CRC, was replaced by number 11, which is the same kind of bug and harder to see.

## Questions for the maintainer

The maintainer approved both recommended answers on 2026-12-20. They are in version 1.1 of the specification, and in the sheet `questions` of the item table as Q-24 and Q-25.

| Question | Recommended answer |
| --- | --- |
| The specification is version 1.1. Should `ID.MINOR` read 1? | Yes, and take it into version 1.1, which is not approved yet. Otherwise the register contradicts its own description |
| Section 5.8 says that a completion "in the cycle in which the timer sets the count to 0 is not lost". The bit may rise from TIMEOUT to TIMEOUT + 2 cycles after the first completion. May a completion in this window still belong to the group that the timer ends? | Yes, say so in version 1.1. Nobody can see the cycle of the timer at the pins. The environment then accepts both, and the property of the block checks the exact cycle |

## What the trial says

- A second session finds what the first one cannot think of. The seven gaps were in checks that looked complete to the session that wrote them.
- One session of a few minutes was enough for each. Writing the patches and the checks took longer than the list.
- The result holds for one design, one model of an assistant and one run.
