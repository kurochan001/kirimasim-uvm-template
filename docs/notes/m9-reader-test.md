# Reader test: four sessions follow the documents

[日本語](m9-reader-test.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-23, for M9 ([plan](../PLAN.md#142-documents), section 14.2). Four new sessions of Claude, which had not seen the work, followed the documents from fresh copies and wrote down each place where they got stuck or had to guess. The documents and the scripts were corrected from their records.

## How it was done

| Point | This trial |
| --- | --- |
| Assistant and model | Claude, `claude-opus-5-6`, four subagents of Claude Code, each in a session of its own |
| Given | A brief with the role of the reader, the pages to follow, and the form of the record. No hint on known weak places |
| Copies | Clones at `5b9d0a6`. The fourth reader made a project from one with `dv.py create` |
| Machine | macOS arm64, kirimasim 0.7.1, UVM 2020.3.2 |
| Not done by them | The builds of the formal checkers and of the checkers of certificates, which were there ready-made. They only read those steps. No program with a window was opened, so nobody looked at Surfer, Word or Excel |

| Reader | Role | Followed | Time |
| --- | --- | --- | --- |
| 1 | New to verification, reads Japanese | The README, steps 1 to 7 and 9 of the tutorial, chapters 1 to 6 of the course | 12 minutes |
| 2 | New to formal checks and coverage | The README, steps 1 to 4, 8 and 10 of the tutorial, chapters 7 to 12 | 11 minutes |
| 3 | A user of the commands | The whole user manual | 17 minutes |
| 4 | A verification engineer with a design of their own | [ADAPTING.md](../ADAPTING.md) and the guide to building an environment, with the new design `evt_count` | 21 minutes |

The times are those of an assistant. They say nothing about how long a person needs.

## What came out

| Weight | Reader 1 | Reader 2 | Reader 3 | Reader 4 | Sum |
| --- | ---: | ---: | ---: | ---: | ---: |
| Stopped the reader | 0 | 1 | 0 | 0 | 1 |
| Lost time | 5 | 2 | 5 | 7 | 19 |
| Unclear | 23 | 14 | 12 | 7 | 56 |
| Slip | 8 | 12 | 13 | 8 | 41 |
| Sum | 36 | 29 | 30 | 22 | 117 |

The one that stopped a reader: chapter 12 wrote into a directory that chapter 7 had already made, and the command refuses such a directory. Each chapter had been tried alone, and never one after the other.

The places that cost time fall into four groups:

| Group | Examples |
| --- | --- |
| A step rests on something that an earlier page did not make | A command of chapter 8 adds up runs with coverage, and chapter 2 makes them without. A new terminal has lost the variables of the tutorial |
| The page is right, and the message of the tool is not enough | An unknown tag was noticed only after all builds. A failed item without a simulation had no reason in `summary.md` |
| An example that does not fit the text beside it | The preview of `dv.py create` had other options than the command that writes, so its `planId` was refused |
| Something that only the sources said | How the generated register block answers a wrong access. How a row of the item table names a formal target. Twelve messages of the testbench |

## The design of the fourth reader

`evt_count` counts events in windows of a given length and hands each result over with `valid` and `ready`. The reader wrote everything, from the specification in Word to the sign-off record:

| What | Result |
| --- | --- |
| Specification and registers | 74 texts, 7 registers |
| Item table | 23 requirements, 12 items. 11 pass, and the last one is a review by a person |
| Simulations | 16 of 16 pass |
| Coverage | Lines and branches 100 %, toggles 87.0 %, covergroups 82.9 % |
| Formal, the core | 11 of 11 assertions hold and 5 of 5 covers are reached, with both checkers |
| Planted bugs | 6 of 6 found in simulation. The checkers find all 5 with a formal property |
| Nightly regression | The third night failed, through a test that had compared nothing. After its correction three nights in a row passed |
| Shared files that had to change | None |

One session wrote the RTL, the model, the tests and the planted bugs. The guide advises against this, so the design shows that the template can be used, and not that `evt_count` is right. It is not in this repository.

## What was changed

- The documents, wherever a finding is about one of them: the README, the tutorial, all chapters of the course, the user manual, the reference, the guides, ADAPTING.md and the glossary.
- The scripts, where the message or the behaviour was the cause:
  - `dv.py regress` refuses an unknown tag before it builds, and lists the tags that there are;
  - `summary.md` has the reason and the log of a failed item of the evidence or of the formal targets;
  - `dv.py unr` reports the [tool gap G19](tool-gaps.md) as an open point and no longer as an error;
  - `dv.py doctor` and the other messages about a missing tool name the command that helps;
  - `dv.py signoff` says when only some of the mutants ran, writes no link to a Japanese record that is not there, and puts messages of one kind on one line;
  - `scripts/mutate.py` accepts the label of an assertion for the tests of an item;
  - `scripts/gen_regs.py` needs no Japanese texts when no Japanese table is asked for;
  - `dv.py vplan export` writes all copies or none.
- A test compares the table of messages in the [description of the environment](../guide/environment.md#where-an-error-shows) with the sources.

The corrected commands were run again, those of reader 4 in a copy of the project. No new reader has followed the corrected pages from the beginning.

## What worked well

- Nearly every figure that a reader could compare was the same as in the documents.
- Reader 2 learned the most from the exercises that break something on purpose.
- Commands that write refuse what is there already, and say so in one line.
- `vplan check` names the cell and the reason. It found all five wrong values that reader 3 had planted.
- "Nothing was compared, so it is no pass" showed reader 4 a test that was too weak.

## What this does not show

- A session of an assistant reads fast, forgets nothing on the page, and does not get tired. A person may stop at other places. No person has done this test yet.
- The builds of the checkers, Linux and the programs with a window were not part of it.
