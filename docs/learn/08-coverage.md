# Chapter 8: coverage

[日本語](08-coverage.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.
After this chapter you can read a coverage report, add a [coverpoint](../GLOSSARY.md#covergroup), and close a hole.

## Three kinds

Coverage answers one question: what have the tests not done yet? It does not say that the design is right.

| Kind | Counts | Comes from |
| --- | --- | --- |
| Functional | The cases that people named: each operation, each length at a limit, each pair | Covergroups in `tb/env/cmd_dma_coverage.svh` |
| Code | Lines, branches and toggling bits of the RTL | The simulator |
| Assertion | How often the case of a rule happened | `cover property` beside each assertion |

Each of them is blind where another one sees. A line that the designer forgot to write is in no code coverage. A case that nobody named is in no covergroup.

## How to read the report

Run a test with `--cov`, add up the coverage of the runs in a directory, and open `coverage.md`:

```sh
python3 scripts/dv.py sim --cov --test t_backpressure --out work/read/1
python3 scripts/dv.py cov-report work/read --out work/read_coverage
```

Each covergroup has a line with its share and its missed bins. `cp_len[4]` is the fifth bin of the coverpoint `cp_len`, counted from 0 in the order of the source. Ask three questions for each missed bin:

![Three questions for a missed bin](../diagrams/missed_bin.svg)

1. Has no test tried it? Then write one, or change a constraint.
2. Has a test tried it, and the bin was not counted? Then the sampling is wrong.
3. Can it not happen? Then the specification has to say so, or a formal tool has to prove it. Nobody may leave it out because it is hard to reach.

For a missed `cover property`, [step 8 of the tutorial](00-run-template.md#8-use-unr-to-cover-a-missed-condition) shows how to use a UNR witness to add a UVM test case. The next exercise covers functional coverage bins.

## Exercise

Each command has a CID, a number of 16 bits that the engine copies into the completion entry. The [item table](../guide/vplan.md) asks in CMD-04 for the CIDs 0x0000 and 0xFFFF. The test `t_cid` gives them on purpose, and no coverpoint counts them yet. Here you look at what a random test does with them. Use a copy of the repository, or undo the changes at the end.

1. Add a coverpoint to `cg_cmd` in `tb/env/cmd_dma_coverage.svh`:

   ```systemverilog
   cp_cid: coverpoint t.cid { bins zero = {16'h0000}; bins others = {[16'h0001:16'hfffe]}; bins largest = {16'hffff}; }
   ```

2. Run a random test with coverage, and read the missed bins of `cg_cmd`:

   ```sh
   python3 scripts/dv.py sim --cov --test t_backpressure --out work/cid/1
   python3 scripts/dv.py cov-report work/cid --out work/cid_coverage
   ```

3. How many commands would you need to hit `zero` by chance?
4. Find the place in `tb/env/cmd_dma_item.svh` where the CID is chosen, and change it so that both limits come often.
5. Run the test again, and compare. Take a new directory, because the runs of two builds cannot be added up:

   ```sh
   python3 scripts/dv.py sim --cov --test t_backpressure --out work/cid_new/1
   python3 scripts/dv.py cov-report work/cid_new --out work/cid_new_coverage
   ```

## A solution

Step 3: one CID in 65536 is 0, so it takes 65536 commands on average. The 40 commands of this test have a chance of 0.06 %.

The CID is chosen in `post_randomize`. `randcase` chooses a branch by its weight:

```systemverilog
randcase
  1: cid = 16'h0000;
  1: cid = 16'hffff;
  8: cid = 16'($urandom);
endcase
```

The following run used 0.7.1 and seed 1 on 2026-12-22. The three new `cp_cid` bins increase the total for `cg_cmd` from 127 in chapter 7 to 130.

| Choice of CID | Bins hit in `cp_cid` | All of `cg_cmd` |
| --- | --- | ---: |
| Before | Only `others`. Neither 0 nor 65535 occurred | 73 / 130 |
| Weight the endpoints with `randcase` | All three bins, `zero`, `others` and `largest` | 85 / 130 |

The two empty bins before the change were `cp_cid[0]` and `cp_cid[2]`. The first `randcase` changes how the sequence consumes random numbers, so the counts for other coverpoints can change too.

## Questions

1. The covergroups are at 100 %. Is the verification finished?
2. The code coverage shows a line that no test reaches. Name two reasons.
3. Why does `cg_cmd` count a command when it is completed, and not when the test submits it?
4. Why is the coverage of a failed run not added?

## Answers

1. No. They say that the named cases happened. Whether somebody would have noticed a wrong result depends on the checks. [Mutants](../GLOSSARY.md#mutant) show that.
2. A case that the tests have not tried, or a line that nothing can reach. The second is a question for a formal tool, and perhaps for the designer.
3. A command that was submitted and never executed has tested nothing.
4. After an error the run may have done things that it should not have done. Its bins would hide holes of the good runs.
