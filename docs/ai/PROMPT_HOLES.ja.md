# プロンプト：カバレッジの穴を埋める

[English](PROMPT_HOLES.md) · 英語版が正です。違いがあるときは英語版に従います。

プロンプトの版：holes-1、2026-12-22。

このプロンプトで、どのテストも届かなかった点のための、方向を決めたシーケンスや制約を AI アシスタントに書かせます。アシスタントは、点を「届かない」とすぐに決めつけがちですが、それは許しません。何も届かないことを示せるのは [kirimasim-unr](../guide/unr.ja.md) かフォーマル検査だけで、その後の扱いは人が決めます。

## 始める前に

- 組織の仕様書は機密です。その仕様書について組織が認めたアシスタントだけを使います。
- カバレッジ付きの回帰を実行し、続けて `dv.py unr --coverage` を実行します。取りこぼした点の一覧は `coverage.md` の終わりに、そのいくつかに届く入力は `unr.md` にあります。
- 刺激の要らない点は外します。幅の広いデータのトグルと、人がすでに理由を認めた点です。
- 指示書を書きます。2 つのファイル、検証項目表、コマンド、アシスタントが変えてよいファイルです。
- 新しいセッションを開きます。設計のファイルを開かないように伝えます。設計のファイルにある cover の位置は、ここでは名前にすぎません。

## プロンプト

プロンプトは英語のまま使います。

```text
You close coverage holes in a UVM environment that exists. The brief names the specification, the list of the
points that no test reached, the answers of kirimasim-unr with the inputs of each way that it found, the
description of the environment and the commands. Use these and the code of the testbench. Do not open a file of
the design. A label tells you what a cover of the design is about, and the specification what it means.

First write a table with one row for each missed point, or for each group of points that one stimulus reaches:
- the point, and in words the situation that it stands for, with the section of the specification,
- why the present tests miss it: a stimulus that nobody writes, a constraint that is too narrow, a delay that
  never comes, a setting that no test uses, or a situation that the environment cannot make,
- what you propose: another constraint in a random test, a directed sequence, a new setting of an agent, or nothing.
Never write that a point is impossible. If you believe so, write the sentence of the specification that speaks for
it, and put the point on a list for a person.

Then write the stimulus:
- Prefer a change of a constraint or a weight that reaches many points to a directed test for each.
- A way of kirimasim-unr is about one block. Translate it into something that the pins of the whole design can do.
- Follow the style of the sequences that are there, and use their helpers.
- Each new test has a goal for each point that it is written for, and fails when the goal is not reached.
- The expected behaviour comes from the specification. Never change a check, an assertion, a covergroup or a bin.
- When an existing test gets a wider constraint, it must still do what its row of the item table says.

Run each new or changed test with the seeds 1 to 3 and with coverage. Compare the points with the list from before.

At the end, report: the table with a column for the result, the points that are reached now and the test and seed of
each, the points that are still open with what you tried, the list for a person, each failure that you think is a bug
of the design or of the environment with its command and seed, and each sentence of the specification that can be
read in two ways.
```

## 下書きの後

1. 新しいテストを、自分のリポジトリの回帰に加えて実行し、取りこぼした点の一覧をもう一度読みます。
2. 新しいテストを、検証項目表の行と並べて読みます。点に届くだけのテストは、それだけでは何も確かめません。判定するのはスコアボードとアサーションです。
3. 人のための一覧の点を、`dv.py unr` かフォーマルの cover で調べます。決まらないものは、レビューの記録に残します。
4. テストを `tb/sim.toml` と検証項目表の行に加えます。変わった行は、もう一度レビューが要ります。
