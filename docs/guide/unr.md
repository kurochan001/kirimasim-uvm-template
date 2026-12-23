# Points that no test reached

[日本語](unr.ja.md) · This English text is the main version; where the two differ, this text holds.

How to ask kirimasim-unr whether a missed point can be reached at all, read its answers, and decide what to do with each point. For the idea, see the [plan](../PLAN.md#9-coverage-closure-and-unr), section 9. [Step 8 of the tutorial](../learn/00-run-template.md#8-use-unr-to-cover-a-missed-condition) does the same by hand for one point. [Step 10](../learn/00-run-template.md#10-find-which-property-a-missed-case-breaks) goes on from the answer `REACHABLE`: it looks for a property that breaks in the case that was missed.

## What you need

| Tool | For |
| --- | --- |
| kirimasim | The simulation of the block, and the replay of each way to a point |
| kirimasim-unr, with Python 3.12 or later | The plan, the comparison and the verdict |
| [Both formal checkers](formal-tools.md#build-them) | The search for a way to the point |
| The checkers of certificates | A proof that there is no way. Without them no point can get the answer `UNREACHABLE` |

The checkers of certificates are AIGER, Certifaiger and Kissat, all under the MIT licence. The commits are in [tools.lock.json](../../tools.lock.json). A script of kirimasim-unr fetches and builds them in a new directory:

```sh
"$KIRIMA_TOOLS/kirimasim-unr/tools/build-proof-tools.sh" "$KIRIMA_TOOLS/proof-tools"
```

It needs git, make, a C compiler and a C++23 compiler. Its messages are in Japanese, and it stops when the directory exists. `dv.py unr` finds the directory below `KIRIMA_TOOLS`, or where `PROOF_TOOLS` points. This was run on macOS arm64 and on Linux x86-64.

## Ask

```sh
python3 scripts/dv.py regress --tag functional --out work/regression
python3 scripts/dv.py unr --coverage work/regression --out work/unr
```

`dv.py regress` and `dv.py cov-report` list the points that no run of any build reached, at the end of `coverage.md`. `dv.py unr` takes the covers of each formal target from there. `--block <name>` asks about some blocks only. Without `--coverage` it asks about every cover of a block. A block that the design of the regression does not use is left out with a line that says so. Named with `--block`, it is an error.

kirimasim-unr reads the simulation of one block, not the regression of the whole design. So `dv.py unr` writes a small testbench for each block, which gives a reset and then nothing, and matches the points by file, line and label.

One line for each block counts the answers. `unr.md` has them all, with the inputs of each way:

```text
cmd_dma_irq      2 REACHABLE
cmd_dma_log      13 REACHABLE, 1 UNREACHABLE
cmd_dma_stat     3 UNSUPPORTED
for a person to review: cmd_dma_log.started_q_0_fall
```

## Read the answers

![From a missed point to what to do with it](../diagrams/unr_answers.svg)

| Answer | What it means | What to do |
| --- | --- | --- |
| `REACHABLE` | A checker found a way, and kirimasim reached the point on it, on the unchanged block | Write a test. The inputs in `unr.md` are the idea for it |
| `UNREACHABLE` | There is no way under the assumptions of the block. Other programs have checked the proof | A person reviews it. Nothing is excluded before that |
| `INCONCLUSIVE` | No way within the depth, and no proof. With `SHELL_COVERED` there is a way, but a longer one: the reason has its number of samples | It stays a hole. Try a greater depth (`formal_covers` in [blocks.toml](../strategy/blocks.toml), at most 256), or a test |
| `UNSUPPORTED`, `NOT_GIVEN` | The tool does not take this kind of point: a cover of several cycles, or a block with a property in a generate block | It stays a hole for UNR. `dv.py formal` can still show that the cover is reached |
| `ERROR`, `DISAGREEMENT`, `INCONSISTENT`, `MAPPING_ERROR` | Two programs contradict each other, or something is wrong with the plan | The answer does not count. Repair it first. The command ends with 1 |

One `ERROR` is no mistake of yours: `REPLAY_SIGNAL_MISSING`, for a block with a memory such as `sync_fifo`. It is the [tool gap G19](../notes/tool-gaps.md#g19-a-way-to-a-cover-of-a-block-with-a-memory). The point stays open, and the command does not count it as a problem. Reach such a point by a test.

The column Review of `unr.md` says for each `UNREACHABLE` point whether it is a candidate, and which assumptions the proof needs. A point that is none has a reason, such as `UNINITIALIZED_STATE` ([G22](../notes/tool-gaps.md)).

Three traps:

- The answer is about the block alone. A way inside the block may need inputs that the rest of the design never gives. `addr_q[0]` of `cmd_dma_log` is `REACHABLE`, but every address that reaches it is aligned. In that case the hole belongs to the design, and a person has to say why.
- A proof is worth as much as the assumptions of the block. With `--coverage`, the covers that the regression reached have to stay possible under them, or no proof counts. Without it nothing says what the design needs, and a point that fails this comparison is no candidate.
- No answer is a reason to change the RTL or an assumption so that a point disappears. If the design should reach the point and cannot, that is a bug.

## Ask about a register

Covers need nothing but a label. For the toggles of a register a person writes the condition of each step, because the tool has to compare it with what the simulator counts. [cmd_dma_log](../../unr/cmd_dma_log/toggles.toml) is the example:

```toml
[[toggle]]
signal = "sq_q"
bits = [0, 1]
rise = "!sq_q[{n}] && rst_n && open && valid_set && (fetch_error ? fetch_sq[{n}] : sq[{n}])"
```

1. Create `unr/<block>/toggles.toml`. The condition is true in the cycle whose clock edge changes the bit.
2. Write `unr/<block>/tb.sv`, a testbench of the block alone. Without a plusarg it stays idle, and with `+events` it drives the block at random within its assumptions. A condition is trusted only when its count equals that of the simulator in both runs.
3. Run `dv.py unr --block <block> --out <directory>`. A wrong condition gives `MAPPING_ERROR`.

Only registers that an `always_ff` at the rising edge of the clock writes can be asked in this way, not inputs and not the nets of an `assign`. Ask for the rise of a register whose reset value is 0. Its fall gives no answer: before the first reset the register is X in the simulation, but a checker may begin with a 1 there ([G20](../notes/tool-gaps.md)).

## Review

An `UNREACHABLE` point becomes a candidate. Nothing is excluded from the coverage: a person writes the decision into the record in `docs/reviews/`, with the reason and the condition under which it holds. A change of the RTL or of an assumption makes the decision void.

1. Read the assumptions in the plan of the block, `<out>/<block>/plan.json`. Does the design keep each of them? They are assertions in simulation, so a regression shows it as far as its tests go.
2. Read in the column Review which of them the proof needs. If it needs none, the block alone rules the point out. If it needs one, the point is as impossible as the assumption is right.
3. Decide: dead code to remove, a configuration that is not built, a bug, or a point to accept.

The record of the example is [the review of 2026-12-22](../reviews/unr-2026-12-22.md).
