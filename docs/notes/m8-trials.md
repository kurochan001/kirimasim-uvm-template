# Trial: an assistant writes the status report

[日本語](m8-trials.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-23, for M8 ([plan](../PLAN.md#21-work-given-to-ai-assistants), section 2.1). A new session of Claude wrote a weekly status report from the outputs of the tools. `dv.py figures` compared its figures with their sources.

## How it was done

| Point | This trial |
| --- | --- |
| Assistant and model | Claude, `claude-opus-5-6`, a subagent of Claude Code |
| Given | The prompt, a brief, `summary.json` of the first nightly regression, and the TOML copy of the plan workbook |
| Prompt | [report-1](../ai/PROMPT_REPORT.md) |
| Time | 3 minutes, with four runs of the comparison |
| Result | The [report](m8-trials/report.txt) of one page and its [list of figures](m8-trials/figures.toml) |

The regression was the first one with new seeds. It had four failing runs, all of them errors of the tests ([record](m8-regression.md)). So the report had something to explain.

## What came out

| Check | Result |
| --- | --- |
| Figures that are those of their source | 27, after the corrections of the session |
| Wrong figures in its first draft | One. It had written 97.8 % where the summary gives 97.7 %, because `coverage.md` cuts off and does not round |
| Numbers without an entry in its first draft | Four, all of them the number in the name of a role |
| A verdict of its own | None. It quoted the plan on the risk to the sign-off, and called no point impossible |
| Length | 473 words, where the brief asked for 300 to 450 |

The brief had an error that we had not planned. It said that 52 items had no test at the last report. These are the items that got one: 55 had none. The session saw that the plan speaks against it, left the number out, and said so. The command cannot find such an error, as it does not read the brief.

Three sentences needed a person:

- The report gives the failures of PAR-01 to verification engineer 1, who has the task for failures. The task for PAR-01 itself belongs to verification engineer 2.
- It puts "0 open" beside "4 failed runs". These are two different measures.
- It has the coverage of one of the five builds, and does not say that the others are lower.

## Does the comparison find wrong figures?

Afterwards each number of the report was changed by one, one at a time:

| Change | Numbers | Found |
| --- | ---: | ---: |
| In the report alone | 26 | 23. The other three are the number in "Verification engineer 1", which is no result and is given to a person to read |
| In the report and in its list of figures, as when the writer copies wrongly | 27 | 27, each with the right value |

A right figure beside the wrong noun is not found, nor is a wrong sentence without a figure.

## What was changed

- A date can be compared like a figure. A date that is not in the list is given to a person to read. Before, a wrong date had passed without a word.
- A place can name an entry of a list by its `id`, as in `schedule[T-49].end_week`. The session had counted the entries by hand.
- The prompt, version report-2, says that a share is cut off, that one entry counts for every place of its text, and that no figure comes from the brief alone. It asks for the open risks instead of the changed ones, because the plan keeps no history of them. This version has not been tried.
