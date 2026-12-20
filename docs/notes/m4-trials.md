# Trials: an assistant writes tests, writes covergroups and sorts failures

[日本語](m4-trials.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-20, for M4 ([plan](../PLAN.md#21-work-given-to-ai-assistants), section 2.1). Three new sessions of Claude worked at the same time, each in a directory of its own outside the repository. One wrote tests for six rows of the [item table](../guide/vplan.md), one wrote [covergroups](../GLOSSARY.md#covergroup) for eight rows, and one sorted the failures of a regression.

## How it was done

| Point | Tests | Covergroups | Failures |
| --- | --- | --- | --- |
| Assistant and model | Claude, `claude-opus-5-5`, a subagent of Claude Code | The same | The same |
| Given | The specification, six rows, the testbench and its description | The specification, eight rows, the testbench with an empty coverage component | The results of 67 runs, the specification, the testbench and the RTL |
| Not given | The name of any bug that the earlier tests had missed | Our covergroups, and the coverage that the tests had reached | That bugs had been planted. The brief said that the design is under development |
| Prompt | [tests-1](../ai/PROMPT_TESTS.md) | [coverage-1](../ai/PROMPT_COVERAGE.md) | [triage-1](../ai/PROMPT_TRIAGE.md) |
| Time | 19 minutes | 20 minutes | 11 minutes, with 60 simulations |

Claude Code puts the instructions of this repository into the context of a subagent, as in the earlier trials. The handoff among them names milestones and no bug. The first two sessions reported that they had opened no file of the design. The one for the tests looked at signals of the design in a waveform, to find the count that INT-10 asks for.

## The tests

The session wrote one test for each row. It also wrote a memory that holds back the end of a burst until the test lets it go. So a register write meets an event in a chosen cycle, and the test takes the distance from the pins afterwards.

| Check | Result |
| --- | --- |
| The six tests with the seeds 1 to 5, by the session | 30 of 30 pass, with every goal reached |
| The same tests in this repository, after our changes, with the seeds 1 to 3 | 18 of 18 pass |
| The four mutants that the tests of M4 had missed | Three are found: `regs_write_wins`, `regs_enable_while_busy` and `top_first_error` |
| Three more faults, planted by hand for the rows without a mutant | Each is found by its test: the beats of a read taken without their RID, an error log that a clear keeps closed, and an enable that hides the timer |

The fourth mutant is `irq_lost_completion`. Section 5.8 of the specification allows two results for a completion in the cycle of the timer, and the pins do not tell them apart. So no test at the pins can find it. It belongs to the item INT-08, whose method is a formal property, and `ap_kept` finds it.

The session suspected two errors in our scoreboard:

| Suspicion | Judgement |
| --- | --- |
| When a read and a write end with an error in one cycle, the scoreboard logs the write first | An error of the scoreboard. Section 6.5 says that the read is first. It is corrected, and the test of the scoreboard has a part for it |
| When an enable comes in the cycle in which the timer ends, the scoreboard expects CPL 0 | A limit, and no error. The pins do not show this cycle. A comment says so now |

What was changed in the draft: the file has another name, the test for two errors compares the registers with the scoreboard after each case, and a comment was corrected. The six tests are in `tb/seq/cmd_dma_race_vseqs.svh`.

The session had one failure of its own. A test waited for two outstanding data reads, which the specification does not promise. It corrected the wait and no expected value.

One thing stays open. When a register write and an event share a cycle, the scoreboard is right only if the monitor of APB runs before that of AXI. It did in the run that the session looked at, and nothing guarantees it.

## The covergroups

The session first listed 45 cases in words ([list](m4-trials/cases.txt)), and then wrote 10 covergroups with 522 bins ([draft](m4-trials/cmd_dma_coverage_draft.svh)). It had not seen ours. Compared with them:

| The cases of its list | Number |
| --- | --- |
| Our covergroups and covers have them | 15 |
| Ours have a part, such as the largest number of outstanding reads and not the smaller ones | 11 |
| Ours do not have them | 19 |

The 19 are in these areas: the reason of a refused access, the order in which a fetch and a data read end, the submission queues, the first choice of the arbiter, the place in a block of 4 KiB, and nearly everything about errors except the kind of the response.

| Result of its runs | Value |
| --- | --- |
| Runs with its component | 39, all passed |
| Bins that these runs reached, with two queues | 475 of 522 |
| Cases that it could not reach with the objects that the component gets | 2, and a part of 3 more. The reasons of refusals need the accesses on APB |

Every combination that it left out has a section of the specification. Those that our covergroups leave out too are the same.

The draft has not replaced our component. It looks at the state of the scoreboard in each cycle, and what this costs in time was not measured. No fault was planted in its sampling. The list is an input for M7, which closes the holes of the coverage.

Three weak points of the prompt and the tools were found:

- The prompt asks for one covergroup for each place in time. Then one covergroup has the cases of several rows, and `evidence.py` judges whole covergroups. Version coverage-2 asks for separate ones. It has not been tried.
- The brief did not say that another file calls a function of the component. The prompt asks for this now.
- The coverage file of kirimasim has numbers for the bins, and no names. So `coverage.md` shows `x_pair[7]`.

## The failures

Three mutants were in the design at the same time, and 34 of the 67 runs failed. The session found three causes, and no run was left over:

| Planted bug | Runs of its group | Place that the report names | Right |
| --- | --- | --- | --- |
| `rd_crc_of_3_bytes` | 11 | `rtl/cmd_dma_rd.sv`, the case of 3 bytes | Yes |
| `wr_data_stops` | 21 | `rtl/cmd_dma_wr.sv`, the condition of `send` | Yes |
| `irq_timer_runs_on` | 2 | `rtl/cmd_dma_irq.sv`, the condition of `by_time` | Yes |

Each proposal is the line of the good design. For each cause there was a copy with that one line changed, and all 34 runs pass in these copies. We compared the changed lines and the result files with what the reports say. The reports quote the sentence of the specification, give the smallest case, and name what was not looked at.

One report has more than the regression showed: the bug of the timer also breaks section 5.1, after an enable. The session found it with a small sweep.

Before the trial the material itself showed a weakness. With `wr_data_stops` three waits of our sequences had no limit, and one run went on for minutes. They have a limit now.

## What the trials say

- The rows without a test were the right place to look. Six tests for such rows found three of the four missed bugs.
- A session that does not know our checks finds gaps in them: one error of the scoreboard, and 19 cases that nothing counts.
- The bugs of the third trial were single changed lines. That says little about a cause that is spread over several blocks, or about a wrong specification.
- The results hold for one design, one model of an assistant and one run.

## Questions on the specification

The maintainer chose on 2026-12-20 that the specification says what the design does. The answers are in version 1.2 of the specification, and in the sheet `questions` of the item table as Q-26 and Q-27. The limit of 2 cycles in section 5.8 stays.

| Section | Question | What the design does |
| --- | --- | --- |
| 6.5 | A read error, a write error and the write that clears VALID come in one cycle. "This error does not set OVERFLOW" can mean the read alone, or both | The log has the read, and OVERFLOW is 1 |
| 4.1 and 5.8 | A bit of INT_STATUS may be set at the edge of the handshake or one edge later. Which of them is "the same cycle" for a write of 1 | The edge of the handshake |
