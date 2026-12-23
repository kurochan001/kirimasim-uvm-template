# Chapter 7: random stimulus and seeds

[日本語](07-random.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.
After this chapter you can say what a constraint decides, and why a run needs its [seed](../GLOSSARY.md#seed).

## Why random

Somebody who writes tests by hand tests what they think of. The bugs are often in what nobody thought of. So the test lets a random generator choose the values, within limits. The limits are called constraints:

```systemverilog
constraint c_len { soft len dist {1 := 2, [2:7] :/ 3, 8 := 2, [9:63] :/ 3, 64 := 1, [65:4095] :/ 3, 4096 := 1}; }
```

`dist` gives weights. `1 := 2` gives the value 1 the weight 2, and `[2:7] :/ 3` gives the weight 3 to the whole range. `soft` means that a test may overrule it.

What do the weights do? Their sum is 15, so the length 1 comes in 2 of 15 commands. The table compares this with equal chances for all 4096 lengths. The numbers are computed, and not measured:

| Length | Share with the weights | Share with equal chances | At least once in 40 commands, weights | At least once in 40 commands, equal |
| --- | --- | --- | --- | --- |
| 1 | 13.3 % | 0.02 % | 99.7 % | 1.0 % |
| 2 to 7 | 20.0 % | 0.15 % | over 99.9 % | 5.7 % |
| 8 | 13.3 % | 0.02 % | 99.7 % | 1.0 % |
| 9 to 63 | 20.0 % | 1.34 % | over 99.9 % | 41.8 % |
| 64 | 6.7 % | 0.02 % | 93.7 % | 1.0 % |
| 65 to 4095 | 20.0 % | 98.41 % | over 99.9 % | over 99.9 % |
| 4096 | 6.7 % | 0.02 % | 93.7 % | 1.0 % |

The second and the third column as a chart. Without the weights nearly every command has a length between 65 and 4095, and the edges stay empty:

![Share of each range of lengths, with the weights and with equal chances](../diagrams/length_weights.svg)

Random does not mean without a plan:

- The legal values and the interesting ones are chosen by people, in the constraints.
- Nobody knows in advance what came out. So the [coverage](../GLOSSARY.md#covergroup) measures it.
- Nobody knows the right answer in advance either. So random stimulus needs a scoreboard.

The seed is the start of the generator. The same seed, with the same sources and the same tools, gives the same run. A change of the test can change every value that comes after it.

[Step 9 of the tutorial](00-run-template.md#9-constrained-random-verification) uses `randomize() with` to generate copies near a 4 KiB boundary and repeats a run with the same seed. The exercise below changes the weights on lengths.

## Exercise

`t_backpressure` gives 40 random commands. You change the constraint of their length, and see what the coverage loses. Use a copy of the repository, or undo the change at the end.

1. Run the test with the seeds 1, 2 and 3:

   ```sh
   python3 scripts/dv.py sim --cov --test t_backpressure --seed 1 --out work/before/1
   python3 scripts/dv.py sim --cov --test t_backpressure --seed 2 --out work/before/2
   python3 scripts/dv.py sim --cov --test t_backpressure --seed 3 --out work/before/3
   ```

2. Add the coverage of the first run alone, and then of all three. Read the line `cg_cmd` in both files `coverage.md`:

   ```sh
   python3 scripts/dv.py cov-report work/before/1 --out work/before_1
   python3 scripts/dv.py cov-report work/before --out work/before_3
   ```

   After the share, the line names the bins that were missed. `cp_len[0]` is the first bin of the coverpoint `cp_len`. A name with `x_` is a [cross](../GLOSSARY.md#cross) of two coverpoints.

3. In `tb/env/cmd_dma_item.svh`, change the constraint of the length to this one:

   ```systemverilog
   constraint c_len { soft len inside {[1:4096]}; }
   ```

   It is the same set of values. Write down what you expect to change.

4. Repeat steps 1 and 2 with `after` in place of `before`, and compare.

The run on 2026-12-22 with 0.7.1 reproduced the counts of 2026-12-20.

| Runs | `cg_cmd` before | `cg_cmd` after |
| --- | --- | --- |
| Seed 1 | 56.6 % (72 of 127 bins) | 51.9 % (66) |
| Seeds 1 to 3 | 76.3 % (97) | 64.5 % (82) |

After the change the missed bins of three runs include `cp_len[0]`, `cp_len[2]`, `cp_len[4]` and `cp_len[6]`. These are the lengths 1, 8, 64 and 4096.

## What this shows

- With equal chances, length 1 occurs once in 4096 commands on average. The 120 commands in this experiment missed that bin. At the edges of a range something changes in the design, so they are the values that matter.
- More seeds help where the chance of a case is fair. They do not help where it is almost zero.
- Some bins stay empty in both columns, such as `cp_status[1]`, the status for an invalid opcode. The constraint `c_opcode` allows only valid ones. Another test, `t_bad_cmd`, is there for this.

## Questions

1. A run fails. What do you have to know to repeat it?
2. A test has passed with 1000 seeds. What does this say about the bugs that are left?
3. `randomize()` returns 0. What has happened, and why does the environment stop the test?
4. Would it be better to give every bin the same weight?

## Answers

1. The test, the seed, the version of the sources and the version of the tools, with the options. `dv.py` prints the command of a failed run, and `run.json` has a digest of the sources.
2. Not much by itself. The thousand runs can all have avoided the same case. The coverage says which cases they reached, and [mutants](../GLOSSARY.md#mutant) say whether the checks would notice.
3. The constraints contradict each other, so no value fits them. The variables keep their old values. A test that goes on would repeat the last command, and look healthy.
4. No. Weights are a means to reach the cases that matter. Combinations that the specification does not connect need no equal share.
