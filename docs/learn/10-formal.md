# Chapter 10: formal checks

[日本語](10-formal.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1.
The two checkers were those of [tools.lock.json](../../tools.lock.json).

After this chapter you can run a formal check of a small block, read its counterexample, and say what its result covers.

## Every order of events

The block `cmd_dma_irq` decides when the interrupt comes. It collects completions until there are enough of them, or until a time has passed. The count has 8 bits and the time 16, so there are more than 16 million pairs of settings, and a completion may come in any cycle. Tests try some of them.

A [formal check](../GLOSSARY.md#formal-verification) takes the assertions of [chapter 6](06-assertions.md) and looks for inputs that break one of them. If it finds such inputs, it shows them: a [counterexample](../GLOSSARY.md#counterexample). If there are none, the assertion holds for every input that the [assumptions](../GLOSSARY.md#assumption) allow.

| | Simulation | Formal check |
| --- | --- | --- |
| Inputs | Those that the test gives | All that the assumptions allow |
| Size | The whole design | Small blocks. The whole design for a few cycles after the reset |
| Length | Thousands of cycles | A few samples |
| A pass means | This run has found nothing | No input breaks the assertion within these samples |

## Where the check begins

"Within these samples" is the weak point. From a reset, 16 samples never see the end of a timeout of 1000 cycles.

![Two ways to begin: from a reset, or from any sound state](../diagrams/formal_start.svg)

The right side of the figure is a way around it. Describe what is true of the state of the block at all times, an [invariant](../GLOSSARY.md#invariant). While completions wait with stable settings and the timeout enabled, `age_q + timer_q == timeout_q + 1`. The wait starts with `age_q` at 1 and `timer_q` at the configured timeout. See the [example in the tutorial](00-run-template.md#7-formal-verification). Two checks establish the invariant.

1. A reset leads to a state that fits the description.
2. From each state that fits, one cycle leads to another one that fits.

It is like a staircase. If you can reach the first step, and from each step the next one, you can reach every step. So a property that holds in all states that fit holds after any number of cycles, and 2 samples are enough to show it. In the file the description is the signal `sound`. `am_first` lets the checker begin in it, and `ap_sound` shows the two points.

## Two checkers

Two programs use different solvers. Check the notes in the report to see whether both gave an answer. For example, only kirimasim-formal checks the 18 assertions of `cmd_dma_regs`. The pinned native checker rejects the two packed dimensions of its ports. When one says "holds" and the other shows a counterexample, one of them is wrong, and the block does not pass. Each counterexample is also repeated in the simulator, which knows nothing of the checkers.

## Blocks together

A block that is right can still be connected wrongly. Each small block says what it asks of its surroundings: its [contract](../GLOSSARY.md#contract), such as "no push into a full FIFO". In the check of the block alone the contract is taken as given. Somebody has to check it, and there are two places for that:

![The contract of a block, alone, inside its parent, and in a wrapper](../diagrams/contract.svg)

- In every simulation. The assumptions of the block run there as assertions, for the cases that the tests bring.
- In a formal check of the parent. The contracts are assertions there, for every input, but only for a few cycles after the reset.

The example has both. `cmd_dma_rd` and `cmd_dma_wr` are checked with their inner blocks, and `cmd_dma_top` with all blocks and a model of the bus master and the memory around it ([guide](../guide/formal-tools.md#a-block-with-other-blocks-inside)). To see it on a design that fits on one page, run this and read [pair.sv](../../tests/formal/pair.sv):

```sh
python3 scripts/dv.py formal --blocks tests/formal/blocks.toml --block pair --out work/formal_pair
```

## Exercise

Use a copy of the repository, and build the checkers with the [guide](../guide/formal-tools.md#build-them).

1. Check the block as it is:

   ```sh
   python3 scripts/dv.py formal --block cmd_dma_irq --out work/formal_good
   ```

2. Plant a bug, and check again:

   ```sh
   git apply mutants/irq_early.patch
   python3 scripts/dv.py formal --block cmd_dma_irq --out work/formal_bug
   ```

   Which assertion breaks, and at which sample?

3. Read the table below these lines. It is also in `work/formal_bug/cmd_dma_irq/replay_ap_not_early/counterexample.txt`. The column of sample 0 is the first state of the counterexample, in hexadecimal. Write down `timeout`, `age_q` (the cycles that have passed) and `timer_q` (the cycles that are left). Explain with the changed line why the interrupt comes too early.
4. Undo the bug with `git apply -R mutants/irq_early.patch`.
5. Now make the description too weak. In `rtl/cmd_dma_irq.sv`, take the comparison of the sum out of `sound`, so that only `timer_q != 16'd0` is left beside `timeout_q == 16'd0`. Check again with another directory for `--out`. The design has not changed. What breaks?
6. Look at the first state in `replay_ap_in_time/counterexample.txt`. Can the block get there?
7. Undo the change.

## A solution

Step 1 prints `2 samples  8 of 8 assertions hold, 5 of 5 covers are reached`. The 2 samples are those of the assertions. The covers of this block get 3, because one is used up by the reset.

Step 2 prints two lines below the target, and then the table:

```text
ap_not_early: violated at sample 0, and in the replay with kirimasim too
cp_count_before_time: unreached within 3 samples
```

In our run the first state had a timeout of 256, 255 cycles that have passed, and 2 that are left. The solver chooses the values, so yours may differ. The bug ends the time when 3 cycles or fewer are left. In this state the interrupt comes after 255 cycles and not after 256, one cycle early. From a reset it comes two cycles early, because the block is then already done when 3 are left. The checker may begin in any state that fits the description, and not only in those that the faulty block reaches.

The cover asks for a completion that reaches the count while 2 cycles are left and the time has not ended. With the bug the time has always ended by then, so nothing reaches it.

In step 5 `ap_in_time`, `ap_not_early` and `ap_at_time` break. In our run the first state of `ap_in_time` had a timeout of 1 and 65536 cycles that have passed. The block never gets there: the interrupt would have come long before. The counterexample speaks about the description, and not about the design. `ap_sound` still holds, because the weaker description is kept in each cycle too. It just says too little.

The exercise made the case on the right of this figure:

![How much sound says, and what the check shows](../diagrams/sound_strength.svg)

## Questions

1. The timeout can be 65535 cycles. Why do 2 samples show that it is right?
2. An assertion holds, and its cover is unreached. What do you know?
3. One checker says that an assertion holds, and the other has no answer in time. Is this a pass? And when neither has one?
4. All 8 assertions of `cmd_dma_irq` hold. Can the interrupt of the whole design still be wrong?
5. The check of the whole design passes with 24 samples. Why does the project still check the small blocks alone?

## Answers

1. The check begins in every state that fits the description, also in those just before the end of a long time. `ap_sound` shows that the block never leaves these states.
2. Little. The case that the assertion speaks of may never happen under the assumptions, and then the assertion holds without having said anything. Look at the assumptions and at the number of samples first.
3. The first is a pass with a note, because nothing confirms the one answer. The second is none: nothing is known. Run the target again with nothing else beside it.
4. Yes. The check sees the block alone. The wires around it, the registers that hold the settings, and the moment in which a completion is announced belong to other blocks. The tests on the whole design look at them, and the check of `cmd_dma_top` does so for its first cycles.
5. 24 samples hold one short command and the beginning of the next one. A timeout of 1000 cycles or a transfer of 33 bursts is out of sight there. The small blocks that begin in any sound state have no such limit.
