# Trial: an assistant drafts the verification plan

[日本語](m1c-trial-plan.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-20, for M1c ([plan](../PLAN.md#15-milestones), section 15). A new session of Claude drafted the [plan workbook](../manual/REFERENCE.md#verification-plan-workbook) of cmd_dma. The draft is kept [as it came](m1c-trial-plan/draft.xlsx). The example, [cmd_dma_plan.xlsx](../../vplan/cmd_dma_plan.xlsx), is this draft with the corrections below. The maintainer [approved it](#the-review) on 2026-12-20.

## How it was done

| Point | Value |
| --- | --- |
| Assistant and model | Claude, `claude-opus-5-5`, as a subagent of Claude Code |
| Files given | The specification in Word (version 1.1), the reviewed item table, `assess.md`, the brief below, and the plan workbook with the rows of `dv.py vplan sources` and `dv.py vplan assess`. The [prompt](../ai/PROMPT_PLAN.md) was version plan-1. The page has version 2 now |
| Time | 12 minutes |
| Tools of the session | Python with openpyxl. It did not run `dv.py vplan check` |

As in the [trial of M1b](m1b-trial-items.md), Claude Code puts the instructions of this repository into the context of a subagent, among them HANDOFF.md. The session was told to use the five files alone, and reported that it had.

The brief describes an imagined project. Claude Code wrote it from section 5.2 of the plan. The weeks in which the RTL arrives and the scope are its assumptions.

```text
People: verification engineer 1, 5 person-days in each week from W1 to W20. Verification engineer 2, 2.5 person-days in each week from W1 to W20.
Weeks: 20 weeks. The sign-off is in W20.
Design: the RTL of sync_fifo, cmd_dma_arb, cmd_dma_burst, cmd_dma_cq, cmd_dma_irq, crc32c_ref, crc32c_x64 and cmd_dma_regs is there in W1. cmd_dma_fetch, cmd_dma_rd, cmd_dma_wr and cmd_dma_top arrive in W4.
Fixed points: the specification and the item table are reviewed before W1. No other date is fixed.
Effort: not known. The team has no figures of its own yet.
Scope: synthesis, timing, power and the gate-level netlist are not verified here, and neither are the processor and the memory around the block. Who verifies them is not known.
Tools: open-source tools only. The sheet environment of the plan lists them. No tool for equivalence of netlists is available yet.
```

## What the first check found

| Measure | Result |
| --- | --- |
| Rows drafted | Strategy 19, criteria 17, risks 17, team 2, schedule 49 (45 tasks and 4 milestones) |
| Errors of `dv.py vplan check` | 0 |
| Warnings | 15. All of them name a week in which a role has too much work |
| Blocks and items covered by a task | 12 of 12, 117 of 117 |
| Tasks that start too early | 0 |
| Cells of the scripts that were changed | 0 |
| Sheets, tables, lists, bars and chart kept | All |

## What reading the draft found

Claude Code read every row against the RTL, the [experiments of M2](m2-formal.md) and the development plan. The session had none of the three. It marked most of these points itself as open or as an assumption.

| Point | Draft | Correction |
| --- | --- | --- |
| UNR | On nine blocks | kirimasim-unr takes the cover properties of the five formal targets alone |
| Completion queue | No formal property, because no item asks for one | It is a formal target of the plan (section 4.4). One task of 4 days was added |
| Error log and counters | In `cmd_dma_regs`, after Figure 1 of the specification | Their logic is in `cmd_dma_top` |
| Checks of a command, CRC of a short last beat | Place not known | In `cmd_dma_top` and in `cmd_dma_rd` |
| Equivalence of the CRC | Whether a checker can finish is not known | With both checkers at 16 bits. At 64 bits by the argument of the 97 inputs |
| Reach of the formal checkers | Open | The five formal targets have results to 16 samples. Other blocks are [refused](m2-formal.md#other-blocks) by at least one checker |
| Planted bugs | 12, made by hand | `scripts/mutate.py` and the patches of `mutants/` |

In all, 14 rows of the strategy, 6 criteria, 6 risks and 11 tasks were corrected, and a criterion and a task were added. No estimate was changed.

The trial also found an error of ours: 52 priorities of the item table were stored as text and the others as numbers. This is repaired, without a change of a value.

## The work does not fit

The draft has 155.5 person-days of work, and the corrected plan 159.5. The team has 150. The prompt asks for such an overload to be left and reported, and the session did so.

Verification engineer 1 alone has 107 days of work at 5 days a week. With the tasks moved and no estimate changed, a search over 4,000 orders found no schedule whose last work ends before W22. More days for verification engineer 2 do not help unless work moves too.

The maintainer chose on 2026-12-20 to move the sign-off from W20 to W24. The team then has 180 days. The tasks to W6, the tests of performance (W9 and W10) and the first regression (W11) stay where they were. All other work ends in W22, the final regression and the report are in W23, and no week has more work than days. No estimate was changed.

Every estimate rests on the judgement of the session, because the brief has no figures. The session said so in each row.

## What was unclear to the session

| Point | What follows |
| --- | --- |
| May a task start in the week in which the one before it ends? | Yes, as the check has it. The prompt and the sheet `guide` say so now |
| The Measure of an equivalence | The guide says formal |
| What to do without figures for the effort | The prompt asks for one rate for each kind of task |
| Covers of a task that covers none | The prompt says empty |
| Sections in `drafting`, the form of `version` | The guide says what to write |
| `accepts.native` and the rule S1 in `assess.md` | The [rules of the assessment](../strategy/assessment-rules.md) are attached too |
| Where a logic stands, and what the checkers take | The brief asks for what is already known about the blocks |

## The review

The maintainer approved the sheets `strategy`, `criteria` and `risks` on 2026-12-20, in the version before the sign-off moved. The approval was given for each sheet as a whole. It does not say that each row was read with the [checklist](../ai/REVIEW.md#checklist-for-the-plan).

The move changed no row of `strategy` and `criteria`, so all 19 and 18 rows are marked as reviewed. It changed a week or the sign-off in eight risks: R-01, R-04, R-06, R-07, R-10, R-12, R-13 and R-15. The maintainer approved these eight and the 50 rows of the new `schedule` later on the same day, as committed in `50a7c62`, again as a whole.

## Open points for later milestones

CMD-09, LOG-06 and STAT-04 ask for a formal property on logic that stands inside `cmd_dma_top`, and the plan does not make this block a formal target. Either each of these parts gets a module of its own, or the method of the item changes. ACC-02 asks for one on `cmd_dma_regs`, which one of the two checkers refuses. M6 needs a decision on both.

## What this does not show

- How far the estimates are from the days that the work takes. The project is imagined.
- How another assistant does with the same files, and how version 2 of the prompt does.
- Whether the plan is the right one. The approval changed no row, and the project is imagined.
