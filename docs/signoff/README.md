# Sign-off records

[日本語](README.ja.md) · This English text is the main version; where the two differ, this text holds.

At the sign-off a person decides that the verification of a design is enough. A sign-off record puts what this decision rests on in one place. `dv.py signoff` writes it from the outputs of the tools, and a person fills in the decisions. The [user manual](../manual/USER_MANUAL.md#write-the-sign-off-record) has the command.

## What a record holds

| Section | Content | Where it comes from |
| --- | --- | --- |
| State | Every point that is open, as far as a script can see it | All the others |
| What is signed off | The specification with its SHA-256, the commit, the regression, the versions of the tools | The item table, `summary.json` |
| Results | The verdicts of the items, the coverage of each build, the formal results, the planted bugs, the nightly regressions | `summary.json`, `mutants.json` |
| Completion criteria | Each criterion of the plan workbook with its target and what the tools found | The sheet `criteria` |
| Known failures | Each failure that the item table names as known | The column Known issue |
| Requirements | Each requirement in scope with its items and their verdicts | The item table |
| Decision | Empty cells for the decision, its conditions, the name and the date | A person |

## Before the record

1. Finish the item table and the plan workbook. Every row has a review, every question an answer. `dv.py vplan check --signoff` counts what is missing.
2. Decide each row of the records in `docs/reviews/`: the points that nothing can reach, and the reviews of the code.
3. Commit everything. The record names the commit, and says so when a file differed from it.
4. Run the whole regression on this commit, then the nightly regressions with new seeds, then `scripts/mutate.py`.
5. Write the record with `dv.py signoff`.

## Read and decide

- Begin with State. An empty list does not mean that the design is ready. It means that the scripts found nothing open.
- Fill in Met for each criterion. The column Found has the figures that belong to its measure. Whether they meet the target is your decision, because a target can hold conditions that no script reads.
- A bounded formal result holds for its number of cycles alone. The criterion C-11 of the example asks a person to accept the reason why the depth is enough.
- Go through the requirements whose state is not `pass`. `not run` has no result at all. `review` rests on a person.
- Write the conditions down: what is accepted although it is open, why, and who follows it up.
- An assistant may explain a record. It does not fill in Met, Decision, By or Date.

A record belongs to one commit. After a change of the design, the tests or the specification, write a new one under another name. The command refuses to write over a record.

## The example

`cmd_dma.md` in this directory is a record of the example design at the end of M8. It is not signed off. Its State names no open point, and yet the criterion C-08 is not met: a script does not compare a figure with its target. So read each row of the criteria.
