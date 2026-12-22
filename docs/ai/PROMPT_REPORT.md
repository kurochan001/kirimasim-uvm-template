# Prompt: write a status report

[日本語](PROMPT_REPORT.ja.md) · This English text is the main version; where the two differ, this text holds.

Prompt version: report-2, 2026-12-23. The [trial](../notes/m8-trials.md) used report-1. Version 2 adds what was unclear there, and has not been tried.

With this prompt an AI assistant writes a weekly report, or the summary for the sign-off, from the outputs of the tools. A wrong figure in such a report is hard to see, because it reads as well as a right one. So the assistant copies every figure and says where it comes from, and `dv.py figures` compares each of them with its source.

## Before you start

- Results of a project of your organization are confidential. Use only an assistant that the organization approves for them.
- Run the regression, add its snapshot to the plan workbook with `dv.py vplan progress`, and write its TOML copy with `dv.py vplan export`.
- Write the brief: who reads the report, its language, its length, Word or Markdown, and the files below. Say what changed since the last report, as the files do not tell why. No command checks the brief, so read its own figures twice.
- Give these files: `summary.json` of the regression, the TOML copy of the plan workbook, and the sign-off record when there is one. Give no log and no source code.

## The prompt

```text
You write a status report of a verification project. The brief names the readers, the language, the length, the
format and the files. Use these files alone.

Write for a reader who has three minutes and does not know the tools:
- First the state in two or three sentences: what is reached, what is open, and what the plan says about the risk to
  the sign-off.
- Then the results, the open points with who has to act on each, the open risks that these results touch, and the next
  steps of the schedule.
- Say what a figure means where a reader could take it for more than it is. An item without a verdict is not a pass.
  A bounded result is no proof. Coverage says what happened, and not that it was right.
- Write "not in the files" for what they do not tell, also where the brief says otherwise. Do not guess a reason, a
  date or an effort.
- Give no verdict of your own. Do not write that the design is ready, that a failure can be accepted or that a point
  cannot be reached.

Every figure is a copy:
- Take each figure from a file, and none from the brief alone. Do not add, subtract, average or round. When you need a
  sum that no file has, leave it out and say so at the end.
- Beside the report write figures.toml, with an entry [[figure]] for each figure: text, the words of the report
  around it, value, the figure as it stands there, source, the name of the file from the brief, and at, its place.
  The places are paths such as simulations.runs or progress[-1].items_passed. count(items, pass) counts the entries
  with a value, share(coverage.<build>.line) is the percentage of a pair, cut off after one decimal, and
  schedule[T-49] is the entry of a list with this id. A date and a week of the plan are figures too.
- A number that is no result, such as a section or a limit of the specification, gets an entry [[plain]] with text
  and why. One entry counts for every place where its text stands. A number inside a name, as in C-01, needs none.
- Then run the command of the brief that compares them, and correct the report until it finds no problem.

At the end, list what the reader could ask and the files do not answer.
```

## After the draft

1. Run the comparison yourself. The names after `--source` are those of the brief:

   ```sh
   python3 scripts/dv.py figures report.docx --figures figures.toml \
     --source regression=work/nightly/summary.json plan=vplan/my_block_plan.toml
   ```

2. Read the lines `to read`. They are the numbers that the assistant did not take for results, and the dates that nothing was compared with.
3. Read the report beside its sources. The command finds a wrong figure, but no wrong sentence: "all tests pass" has no figure, and "2 of 3" can stand beside the wrong noun.
4. A person sends the report. What it says about the sign-off is the decision of a person.
