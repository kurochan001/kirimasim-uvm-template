# Chapter 12: regression, reports, progress and sign-off

[日本語](12-regression.ja.md) · This English text is the main version; where the two differ, this text holds.

Run on 2026-12-23 with kirimasim 0.7.1 and kirimasim-regress `ee3f6af`. The CRC exercise at the end was tried on 2026-12-31 with kirimasim 0.7.4, kirimasim-regress 0.1.0 and UVM 2020.3.2.

After this chapter you can run a regression, say what its report shows and what it does not, repeat a failure from it, and add its result to the plan.

## From a run to a regression

A single run answers one question: did this test pass with this [seed](../GLOSSARY.md#seed)? Nobody can sign off a design on such answers. A [regression](../GLOSSARY.md#regression) runs all tests with all their seeds under the same rules, and gathers the results. The [item table](../guide/vplan.md) says which tests these are, so each result leads back to a sentence of the specification.

There are two kinds, and you need both:

| | Fixed seeds | New seeds |
| --- | --- | --- |
| Command | `dv.py regress --tag functional` | `dv.py regress --tag nightly` |
| When | After each change | Every night |
| A new failure means | The change broke something | The change broke something, or the seed found a case that nobody had tried |
| A pass means | What worked before still works | The same, and a few more cases have been tried |

![Fixed seeds repeat, new seeds explore](../diagrams/night_seeds.svg)

Each box stands for all the cases that could occur, and each dot for a run. The fixed seeds try the same cases on each day. The new seeds add cases, and the open dots are those of the nights before.

The seeds of a night come from one number, the [master seed](../GLOSSARY.md#master-seed). Write it down and you can repeat the night.

## What a report says, and what it does not

`summary.md` begins with the items. Each has one of these verdicts:

| Verdict | Meaning |
| --- | --- |
| `pass` | Every test of the item passed with every seed |
| `fail` | At least one did not |
| `not run` | A test of the item has no result |
| `not selected` | The tags of this regression name none of its tests |

Only the first is good news, and it is news about the cases that were tried. A report with no failure and many items `not run` looks calm and says little. So read the number of items that passed together with the number of items in the plan.

The sheet `progress` of the plan workbook keeps one row for each regression. A single report shows a state. The rows show a direction: do the items that pass go up as fast as the plan needs?

## Sign-off

At the end a person decides that the verification is enough. The decision rests on the criteria that were written down at the start, when nobody was in a hurry. `dv.py signoff` puts the criteria, the results and everything that is still open into one [record](../signoff/README.md). It gives no verdict. "No open point" means that the scripts found none.

## Exercise

Use a copy of the repository, because you will plant a bug and write into the plan workbook. You need the tools of the [regression](../manual/USER_MANUAL.md#run-a-regression).

1. Plant a bug. In `rtl/cmd_dma_check.sv`, change the condition `opcode > CRC` so that it leaves out one bit:

   ```systemverilog
   if ({opcode[7:6], opcode[4:0]} > 7'(CRC))
   ```

   Section 5.4.3 of the specification calls every operation code above 3 invalid. Which codes does the design accept now?
2. Run the short tests, first with the seeds of the item table, then with new ones. Each regression takes about half a minute:

   ```sh
   python3 scripts/dv.py regress --tag smoke --out work/fixed
   python3 scripts/dv.py regress --tag smoke --master-seed 1 --out work/night1
   python3 scripts/dv.py regress --tag smoke --master-seed 2 --out work/night2
   ```

   Which of them find the bug? Read `summary.md` of each. How many items passed, and how many have no result?
3. Take the failure from `work/night2/summary.md`. Say from the message alone which command went wrong and what the design did. Then run the command that the report gives for it.
4. Undo the change of step 1. Repeat the failing run, and then the whole night with the same master seed, into `work/night2_good`.
5. Add the good regression to the plan, and look at the last row of the sheet `progress`:

   ```sh
   python3 scripts/dv.py vplan progress work/night2_good/sim --coverage work/night2_good/coverage/summary.json
   ```

   It says `no week: the cell stays empty`, because the plan of the example does not name its first week.

6. Write a sign-off record, and read its section State:

   ```sh
   python3 scripts/dv.py signoff --regression work/night2_good --out work/record.md
   ```

   Which of the open points could you close by running something, and which need a person?
7. Undo the change of the plan workbook with `git checkout -- vplan/cmd_dma_plan.xlsx`.

## A solution

Step 1: the design leaves out bit 5, so it takes 0x20 to 0x23 for NOP, COPY, FILL and CRC. These are 4 of the 252 invalid codes.

Step 2 gave this in our run:

| Regression | Simulations | Items passed | Items failed |
| --- | --- | --- | --- |
| `fixed` | 11 of 11 passed | 6 | 0 |
| `night1` | 11 of 11 passed | 6 | 0 |
| `night2` | 10 of 11 passed | 5 | 1 |

`t_bad_cmd` tries the codes 0x04, 0x80 and 0xFF, which look like a good choice and miss this bug. `t_multi_sq` draws its invalid codes at random. With the seeds 1 to 3 of the table it does not meet one of the four, with the first master seed neither, and with the second it does. 108 of the 117 items were not selected, because `smoke` is a small part of the table. 3 have no result in any regression: they are reviews of the RTL, and a person does them. The report says at its top that the regression is partial.

Step 3: the message is

```text
[SCB_ENTRY] word 3 of the completion entry is 00019381 instead of 01019381: SQ 0 CID 0x9381 opcode 35 LEN 24 ...
```

Word 3 has the status in its upper byte. The design reported 0, success, where 1, an invalid operation code, was due. The code is 35, which is 0x23, and without bit 5 it is 3, a CRC. The run with the same seed fails in the same way. In `run.log` the assertion of line 51 of `cmd_dma_check.sv` reports it too. `dv.py formal --block cmd_dma_check` ([chapter 10](10-formal.md)) finds this bug in a second and without luck, because it looks at every code. So a small block with a clear rule is better checked there, and the nightly seeds are for what is too large for a formal check.

Step 4: both pass. A pass of this one seed shows that this failure is gone. The night with the same master seed shows that no other test of it needs the bug.

Step 5: the row is called `night2_good (partial)` and has 6 items passed of 117. The row above it, from a whole regression, has more. Nothing has become worse: a partial regression shows less. So the plan gets the rows of whole regressions only.

Step 6: the section State of our record:

```text
4 points are open:

- The regression did not run every test of the item table
- 108 items: not selected (REG-RESET, REG-LIMITS, ...)
- No result of the mutants was given
- dv.py vplan check --signoff: 1 × is not reviewed (REG-REFUSED)
```

You can close the first three by running something: the whole regression, and `scripts/mutate.py`. The last one needs a person who reviews the row. Yours may not have it: it depends on the state of the item table.

## Find the commit that broke the CRC

Start at the root of the original template with the tools and Accellera UVM set up as in the manual. Use absolute paths for `KIRIMA_TOOLS` and `KIRIMASIM`. The clone below takes only committed changes. In this separate copy, find the first of three commits that makes the test fail.

```sh
export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
lab=$(mktemp -d) &&
git clone --local . "$lab/template" &&
cd "$lab/template" &&
git config user.name Trial &&
git config user.email noreply@users.noreply.github.com &&
good=$(git rev-parse HEAD) &&
git commit --allow-empty -m "Mark the first trial" &&
git apply mutants/crc_lost_term.patch &&
git add rtl/crc/crc32c_x64.v &&
git commit -m "Omit a CRC input bit" &&
git commit --allow-empty -m "Mark the last trial" &&
bad=$(git rev-parse HEAD) &&
python3 scripts/dv.py regress --tag smoke --jobs 2 --wave-rerun --out work/bad
```

The final command should fail. In the same terminal follow [Trace a regression failure](../manual/USER_MANUAL.md#trace-a-regression-failure). Check that the commit from `bisect` matches `git rev-parse "$bad~1"` and that nine jobs pass on replay. Explain why the original run had eleven jobs.

## Questions

1. The nightly regression has passed for ten nights. Is the design correct?
2. A test fails with one new seed. A colleague starts the regression again, it passes, and the colleague goes home. What is wrong with this?
3. Why does the failing seed of step 3 belong into the item table, although the bug is corrected?
4. The report says "0 failures", and the number of items that passed has gone down since last week. What do you look at?

## Answers

1. Nobody knows. Ten nights show that the tests found nothing in the cases that they tried. What they never try, the coverage and the planted bugs have to show.
2. The second regression had other seeds, so it says nothing about the first failure. The failure is still there. It has to be repeated with its own seed, and its cause found.
3. It is the only one that is known to find this bug. A later change can bring the bug back, and the fixed seeds 1 to 3 would miss it again. A directed case is better still: the code 0x20 in `t_bad_cmd`.
4. The items without a result. A test that no longer runs, a build that failed or another tag make the failures disappear together with the passes.
