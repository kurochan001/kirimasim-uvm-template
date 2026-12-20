# プロンプト：カバーグループを下書きする

[English](PROMPT_COVERAGE.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

プロンプトの版：coverage-2、2026-12-20。[試した](TRIALS.ja.md)のは coverage-1 で、この版はまだ試していません。

このプロンプトで、AI アシスタントは、手段が `covergroup` の項目のために[カバーグループ](../GLOSSARY.ja.md#covergroup)を書きます。テストがどの場合に届いたかを示すものです。誰も届かないビンは、足りないビンと同じだけ手間になります。そこで、除くビンには、仕様書にある理由を書かせます。

## 始める前に

- 組織の仕様書は機密です。組織が認めたアシスタントだけを使います。
- [検証項目表](../guide/vplan.ja.md)から、手段が `covergroup` の行と、同じ分野で別の手段を使う行を写します。
- 指示書を書きます。カバーグループを置くコンポーネント、受け取るオブジェクトとそのフィールド、ほかのファイルが呼ぶそのコンポーネントの関数、コマンドです。
- 新しいセッションを開きます。同じ行のための既存のカバーグループと、テストが届いたカバレッジは渡しません。

## プロンプト

プロンプトは英語のまま使います。

```text
You write functional coverage in SystemVerilog for a verification environment that exists. The brief names the
specification, the rows of the item table, the component to fill, the objects that it receives and the commands.
Use these and the code of the testbench alone. Do not open a file of the design.

First write a list in words, before any code: for each row, the cases that a test should have reached. Take
them from the specification: each limit and the values beside it, each kind of operation, each result, each
position in a queue, and two events that matter together. For each case write the section that it comes from.

Then write the covergroups:
- One covergroup for each place in time at which something is known, such as a completed command or a burst.
- The judge of an item reads whole covergroups. So cases of different rows go into different covergroups, also when
  they are sampled at the same time.
- A name for each coverpoint, cross and bin that a reader of the report understands.
- A range gets its limits as bins of their own, and one bin for the middle. Do not make a bin for each value
  of a wide field.
- A cross only where the specification makes the combination matter. Say which sentence does.
- A combination that the specification makes impossible goes into ignore_bins, with the section in a comment. If
  you only believe that it is impossible, keep the bin and put it on a list of doubts.
- Sample a case only when it has really happened: a command when it is completed, a burst when its response has
  come. Nothing is sampled during a reset.
- Coverage checks nothing. It reports no error.

Compile it, and run the tests that the brief names with coverage. At the end, report: the list in words with
the coverpoint or cross of each case, the cases that you could not reach with the objects at hand, the number
of bins, the list of doubts, the bins that you expect to stay empty with the present tests, and each construct
that the simulator refused.
```

プロンプトの内容は次のとおりです。

- 設計のファイルを開かない。
- コードの前に、テストが届くべき場合を、行ごとに言葉で一覧にする。仕様書の上限とその両隣、操作の種類、結果、キューの位置、重なると意味のある 2 つの出来事から取り、それぞれに節を書く。
- 何かが分かる時点ごとに、カバーグループを 1 つ置く。項目の判定はカバーグループの全体で行うので、違う行の場合は、同じ時点で数えるものでも別のカバーグループに分ける。名前は、報告を読む人に分かるものにする。
- 範囲は、両端を 1 つずつのビンにし、中間は 1 つにまとめる。幅の広いフィールドの値ごとにはビンを作らない。
- クロスは、組み合わせに意味があると仕様書が言うところだけに置く。
- 仕様書で起こりえない組み合わせは `ignore_bins` に入れ、節をコメントに書く。起こりえないと思うだけなら、ビンを残して疑問の一覧に書く。
- 本当に起きたときだけ数える。リセット中は数えない。カバレッジは何も検査しない。
- 最後に、場合とカバーポイントの対応、届かなかった場合、ビンの数、疑問、いまのテストでは空のままになるビン、拒否された書き方を報告する。

## 下書きの後

1. 言葉の一覧を、検証項目表と比べます。カバーポイントのない場合は不足です。場合のないカバーポイントには理由がありません。
2. 数えるところに故障を埋め、届かないはずのビンに届くかどうかを見ます。
3. `ignore_bins` を 1 つずつ、書かれた節と照らします。起こりえないかどうかを、アシスタントは決めません。
4. カバーグループの名前を検証項目表に書き、[証跡](../manual/REFERENCE.ja.md#項目の証跡)に加えます。
