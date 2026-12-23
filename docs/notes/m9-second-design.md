# The template on a second design

[日本語](m9-second-design.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-23. State: the template at `784e6dd`

M9 applies the template to another small design in a working directory, and records what had to change ([plan](../PLAN.md#141-using-the-template), section 14.1). [ADAPTING.md](../ADAPTING.md) has what follows from it for your own design.

## The design

`pkt_sum` adds the bytes of packets. An 8-bit stream brings the bytes, a second stream takes the results, and registers on APB set the limit of bytes to add, from 1 to 256. An interrupt tells of a result and of a packet over the limit. The RTL has 117 lines in two files, and the generated register block 143. It has nothing of the example but the APB and the interrupt.

The session that made the template wrote this design too, from its specification to the plan. It knew every script. Whether somebody finds the way with the documents alone is the question of the [reader test](m9-reader-test.md), and not of this trial.

## How it was done

1. `dv.py create --name pkt_sum --git-init --apply` made the project. Its checks passed before anything was added.
2. The steps of the [guide](../guide/building.md) followed, from the specification in Word to the nightly regression and the record for the sign-off.
3. What was wrong or missing in the template was corrected in the template, with a test.
4. The project was made once more from the corrected template. Only the files of the design were copied into it, and the two agents were written again by `new_agent.py`. The results below are those of this second project.

## What the design needed

66 files came from the design:

| Files | Number | From |
| --- | --- | --- |
| Agents of the two streams with their tests | 32 | `scripts/new_agent.py`, without a change by hand |
| Register block, register model, C header, register table in two languages | 5 | `scripts/gen_regs.py` |
| Text of the specification, TOML copies of the workbooks | 5 | `dv.py vplan extract` and `export` |
| Planted bugs | 9 | By hand |
| Specification, register description, RTL, block list, environment, reference model, tests, `tb_top`, `sim.toml`, the two workbooks | 15 | By hand |

Three of them were in the new project already and were changed: the specification, `docs/strategy/blocks.toml` and `tb/sim.toml`. No file of `scripts/`, `tb/common/`, `tb/agents/apb/`, `tb/agents/irq/`, `regress/runners/` or `tools/` changed.

Both streams are handshakes with valid and ready, as the skeleton has them. A bus with another protocol needs work by hand. That has not been tried with the skeleton.

## What was wrong in the template

| What happened | Cause | Correction |
| --- | --- | --- |
| No test of the regression started | An empty item table had an empty sheet `defaults`, and no document said what belongs there | `dv.py vplan template` fills the sheet |
| A test with a scoreboard had to call itself `dma` | The kind of test had the name of the example | The kind is `scoreboard` |
| `dv.py perf` stopped at a measurement | The stages of a command of the example stood in the script | `perf.json` names its stages in the key `stages` |
| A generated row of the item table spoke of a queue | The text was that of the example | It speaks of a copy of a register |
| `dv.py unr --coverage` stopped at the directory of a regression | Since M8 `dv.py regress` writes a `summary.json` of its own, which was read in place of that of the coverage | The coverage below the directory is read first |
| `dv.py unr` ended with an error for the FIFO | The FIFO stays in the block list, and this design does not use it | A part that the design does not use is left out with a line that says so |

The fifth error was there for the example too. No check had called the command this way since M8.

## The assessment

`scripts/assess.py` needed no change. The entries of the three new blocks in `docs/strategy/blocks.toml` were enough. It read all four blocks, gave the ports, the parameters, the bits of state and the answers of the checkers, and drafted candidates.

This is the condition of section 5.1 of the plan for a repository of its own. The maintainer decides.

## Results

The project made from the corrected template, on macOS arm64 with the [pinned tools](../../tools.lock.json):

| What | Result |
| --- | --- |
| `tools/local_ci.py --strict` | 11 checks pass. `init` and `unr` have nothing to look at there, and `licence` and `commits` are off in a new project |
| `dv.py regress --tag functional --evidence --formal` | 12 of 13 items pass, in 17 s with 17 runs. The last one is a review by a person |
| `dv.py regress --tag nightly` | The same 12 items pass with new seeds |
| Code coverage | Lines 80 of 80, branches 50 of 50, toggles 685 of 922 |
| Functional coverage | 80 of 123 bins. The covergroup of the design has all 17. The others are those of the agents, such as the waits of an APB completer that never waits |
| `dv.py formal` | `pkt_sum_core`: 6 of 6 assertions and 4 of 4 covers with both checkers. `pkt_sum_regs`: 6 of 6 and 2 of 2 with kirimasim-formal alone |
| `dv.py unr` | The two covers that the regression missed are reachable, each with inputs that were replayed |
| `scripts/mutate.py` | 10 of 10 planted bugs found |
| `dv.py vplan check` | No error in either workbook |
| `dv.py signoff` | The record in both languages, with every row that nobody has reviewed as an open point |

The holes in the coverage of the agents were not closed, because the trial is about the template.

## What the work showed about the design itself

- The specification gives the sum modulo 65536. These words never take effect: the largest limit is 256 bytes, and 256 bytes of 255 give 65280. A cover for a sum that wraps showed it.
- Four of the nine planted bugs counted as missed in the first run. Three of them did make a test fail, but with another message than the one written beside the bug. The fourth passed the item that it was aimed at, and another item found it. The lines beside the bugs were corrected, not the tests.
- An assumption about an input failed in the first sample, before the reset. `rst_n |->` in front of it was missing.

## What stays as it is

- [G24](tool-gaps.md#g24-an-assignment-to-a-part-of-a-vector-in-combinational-logic): one of the two checkers refuses each generated register block.
- [G25](tool-gaps.md#g25-a-random-variable-or-a-default-bin-of-more-than-64-bits): `new_agent.py` takes no signal of more than 64 bits.
- A formal target had one source file, so the top of the design could not be one. This has [changed](formal-files-proposal.md) since. Nobody has tried it on this design.
- `new_agent.py` writes one agent for each set of signals. Two streams with different widths are two agents.

## Not confirmed

- Whether the steps suit a design with several clocks, an asynchronous reset or no registers. How to check: apply the template to such a design.
- Whether the assertions of the APB agent agree with the text of the specification of Arm. This design used the agent as it is. How to check: a person compares them.
