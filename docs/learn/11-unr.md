# Chapter 11: missed coverage and UNR

[日本語](11-unr.ja.md) · This English text is the main version; where the two differ, this text holds.

Run on 2026-12-22 with kirimasim 0.7.1, kirimasim-unr `c29566a`, kirimasim-formal-native `1cecfc1` and kirimasim-formal `5cca453`.

After this chapter you can say of a missed coverage point whether a test is missing or whether nothing can reach it, and what such an answer rests on.

## Two reasons for a hole

A regression ends, and some points of the [coverage](08-coverage.md) are still at zero. Each of them has one of two reasons:

- No test has tried the case. Then a test is missing.
- No input leads there. Then the point is noise, or it shows a mistake in the design.

The number is zero in both cases, so the coverage cannot tell them apart. People guess, and they are often wrong: "that never happens" is the usual comment on a case that nobody has thought through. The analysis of [unreachability](../GLOSSARY.md#unr) (UNR) gives the question to the formal checkers of [chapter 10](10-formal.md).

| Answer | How it is shown | What you do |
| --- | --- | --- |
| `REACHABLE` | A checker shows the inputs, and the simulator reaches the point with them | Write a test |
| `UNREACHABLE` | A proof, which other programs have checked | A person decides |
| `INCONCLUSIVE` | Neither was found | The hole stays open |

The figure has the two other answers too. They say something about the tools and nothing about the point:

![From a missed point to what to do with it](../diagrams/unr_answers.svg)

`INCONCLUSIVE` is the answer that people misread. "Nothing found" is not "nothing there".

## What the answer is about

UNR looks at one small block and not at the whole design. The [assumptions](../GLOSSARY.md#assumption) of the block say what its surroundings will never do. This cuts both ways:

- A way inside the block may need inputs that the rest of the design never gives. So `REACHABLE` is an idea for a test and not a promise that one exists.
- A proof uses the assumptions. When an assumption forbids something that the design does, the proof is right and its conclusion is wrong.

The first costs you an hour. The second hides a hole. So the exercise is about the second.

## Exercise

Use a copy of the repository with the tools of the [guide to missed points](../guide/unr.md#what-you-need), and the UVM library.

1. Add four covers to `rtl/cmd_dma_irq.sv`, below `cp_time_at_clear`:

   ```systemverilog
   cp_above: cover property (@(posedge clk) rst_n && from_reset_q && pending_q != 8'd0 && pending_q > count);
   cp_alone: cover property (@(posedge clk) rst_n && from_reset_q && set && pending_q == 8'd0 && !cpl);
   cp_no_count: cover property (@(posedge clk) rst_n && from_reset_q && cpl && count == 8'd0);
   cp_most: cover property (@(posedge clk) rst_n && from_reset_q && by_count && pending_q == 8'd254);
   ```

   They ask for more waiting completions than the limit, an interrupt with nothing to report, a completion with the limit 0, and the largest limit. Write down for each what you expect.
2. Run one test with coverage, and look for `u_irq` in `work/one-report/coverage.md`:

   ```sh
   python3 scripts/dv.py sim --test t_smoke --seed 1 --cov --out work/one
   python3 scripts/dv.py cov-report work/one --out work/one-report
   ```

3. Ask about the points that this test missed. It takes about half a minute:

   ```sh
   python3 scripts/dv.py unr --block cmd_dma_irq --coverage work/one-report --out work/unr_one
   ```

   Compare `work/unr_one/unr.md` with what you wrote down. Which assumption does one of the proofs need, and who sees to it that the design keeps it?
4. For `cp_most` the answer is `INCONCLUSIVE`. Read its reason. Then let a test decide:

   ```sh
   python3 scripts/dv.py sim --test t_irq_coalesce --seed 1 --cov --out work/most
   python3 scripts/dv.py cov-report work/most --out work/most-report
   grep 'u_irq.cp_most":' work/most-report/summary.json
   ```

5. Now add an assumption that is too strong, above `ap_below`, and ask again with another directory for `--out`. Keep the coverage of step 2:

   ```systemverilog
   am_no_clear: assume property (@(posedge clk) rst_n |-> !clear);
   ```

   Which answer has changed?
6. Run `t_smoke` again as in step 2, with another directory. What does the simulation say to the assumption?
7. Undo the changes.

## A solution

Step 3 gave these answers in our run:

| Point | Answer | Why |
| --- | --- | --- |
| `cp_above` | `REACHABLE` | One completion waits with the limit 128, and then the limit becomes 0. The block does not care that its settings change. Section 5.8 of the specification leaves open what the design does then, so a test has nothing to compare |
| `cp_alone` | `UNREACHABLE` | `set` needs a completion that waits or one that comes. The proof needs no assumption |
| `cp_no_count` | `UNREACHABLE` | The proof needs `am_count`, which says that no completion comes with the limit 0. The register block keeps it: it refuses a write of COUNT below 1, and COUNT is 1 after the reset |
| `cp_most` | `INCONCLUSIVE` | The reason is `SHELL_COVERED, 256 samples` |
| `cp_both`, `cp_by_time`, `cp_count_before_time`, `cp_time_at_clear` | `REACHABLE` | `t_smoke` is a short test |

`unr.md` says `no candidate: UNINITIALIZED_STATE` for the two proved points. This is a [gap of the tool](../notes/tool-gaps.md) (G22) and no doubt about the proof.

In step 4 the search looked at 3 samples, and the shortest way has 256, one reset and 255 completions. The prover saw that there is a way, but nobody has replayed it. `t_irq_coalesce` reached the point twice. Whoever reads `INCONCLUSIVE` as "cannot happen" would have been wrong here.

In step 5 `cp_time_at_clear` has turned from `REACHABLE` to `UNREACHABLE`, and the proof needs `am_no_clear`. The block is the same. The answer is correct, and useless.

Step 6 fails:

```text
rtl/cmd_dma_irq.sv:64: error: Assertion failed [tb_top.u_dut.u_irq @ 325000ps]
```

The simulator checks each assumption like an assertion, and this one breaks as soon as the test switches the engine on. So look at the column Review first, and then ask whether the regression has tried what the assumption forbids.

## Questions

1. A colleague wants to exclude a point because it has been at zero for a year. What do you ask for?
2. A point is `UNREACHABLE`, and the specification has a section on that case. What has happened?
3. A proof needs an assumption, and no test of the regression has ever broken it. Is the point impossible?
4. The RTL of a block changes. What happens to the points that a person has excluded there?

## Answers

1. The answer of UNR or of a formal check, the assumptions that it needs, and a person who has read both. Time shows only that nobody has tried.
2. Either the design has a bug and does not do what the specification asks, or an assumption is wrong. In neither case is the point excluded.
3. Not for certain. The tests have not refuted the assumption, and they have not proved it either. Look for the part of the design that keeps it, as in step 3, and show it there with an assertion.
4. Each decision is void until UNR has given the same answer for the new RTL. The proof was about the old one.
