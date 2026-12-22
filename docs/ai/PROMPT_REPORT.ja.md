# プロンプト：状況報告を書く

[English](PROMPT_REPORT.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

プロンプトの版：report-2、2026-12-23。[試行](../notes/m8-trials.ja.md)で使ったのは report-1 です。版 2 には、そこで分かりにくかったことを加えました。版 2 はまだ試していません。

このプロンプトで、AI アシスタントは、週報やサインオフの要約を、ツールの出力から書きます。報告書の間違った数字は、正しい数字と同じように読めるので、なかなか気づけません。そこで、アシスタントは数字をすべて書き写し、それぞれの出典を示します。`dv.py figures` が、一つずつ出典と比べます。

## 始める前に

- 組織のプロジェクトの結果は秘密です。その組織が認めたアシスタントだけを使います。
- 回帰を実行します。`dv.py vplan progress` でスナップショットを計画ブックに加え、`dv.py vplan export` で TOML の写しを書きます。
- 指示書を書きます。報告書を読む人、言語、長さ、Word か Markdown か、下のファイルを書きます。前回の報告から何が変わったかも書きます。理由はファイルからは分からないからです。指示書そのものを検査するコマンドはないので、指示書に書いた数字は二度読みます。
- 渡すファイルは、回帰の `summary.json`、計画ブックの TOML の写し、あればサインオフ記録です。ログとソースコードは渡しません。

## プロンプト

プロンプトは英語のまま使います。日本語の報告書が要るときは、指示書に「日本語で書く」と書きます。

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

## 下書きの後で

1. 自分でも比べます。`--source` の後の名前は、指示書に書いたものです。

   ```sh
   python3 scripts/dv.py figures report.docx --figures figures.toml \
     --source regression=work/nightly/summary.json plan=vplan/my_block_plan.toml
   ```

2. `to read` の行を読みます。アシスタントが結果ではないと判断した数と、何とも比べていない日付です。
3. 報告書を、出典と並べて読みます。このコマンドは間違った数字を見つけますが、間違った文は見つけません。「すべてのテストが合格」に数字はなく、「3 件のうち 2 件」が別のものの隣に書かれているかもしれません。
4. 報告書を送るのは人です。サインオフについて何を書くかは、人が決めます。
