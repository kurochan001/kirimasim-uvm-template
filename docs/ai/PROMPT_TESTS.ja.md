# プロンプト：シーケンスとテストを下書きする

[English](PROMPT_TESTS.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

プロンプトの版：tests-2、2026-12-20。[試した](TRIALS.ja.md)のは tests-1 です。この版には、誤った期待値での実行を足しました。そのセッションが自分から行ったことです。

このプロンプトで、AI アシスタントは、すでにある環境の中に、[検証項目表](../guide/vplan.ja.md)の行のためのシーケンスとテストを書きます。テストが通っただけでは、多くは分かりません。そこで、その状況が本当に起きたことを示す「目標」を書かせます。さらに人が、[ミュータント](../GLOSSARY.ja.md#mutant)でテストを確かめます。

## 始める前に

- 組織の仕様書は機密です。組織が認めたアシスタントだけを使います。
- 1 つの分野から、行をいくつか選びます。検証項目表から、すべての列を写します。
- 指示書を書きます。テストをビルドして動かすコマンドと、アシスタントが変えてよいファイルです。
- 新しいセッションを開きます。仕様書、選んだ行、指示書、テストベンチ、環境の説明を渡します。シミュレータには RTL も要ります。セッションはそれを読まない、と指示書に書きます。

## プロンプト

プロンプトは英語のまま使います。

```text
You write sequences and tests in SystemVerilog and UVM for an environment that exists. The brief names the
specification, the rows of the item table, the description of the environment and the commands. Use these and
the code of the testbench alone. Do not open a file of the design: a test that follows the design agrees with
its errors. Do not look for other tests of the same rows.

For each row of the item table:
- The sequence does what Scenario says. The expected behaviour comes from Check and from the quoted text of the
  specification, never from what a run shows.
- The environment judges a lot already. Add a check only where the row asks for something that nothing checks
  yet, and say which.
- Name a goal for each situation of the row, above all for two events in one cycle, a boundary, or a full
  queue. A goal is reached when the test has seen the situation at the pins or in a register, not when it
  has tried to cause it. A test whose goal was not reached fails.
- When the exact cycle of an event cannot be known, sweep the delay over a range that surely contains it.

Rules for the code:
- Follow the style of the sequences that are there, and use their helpers before you write your own.
- Every wait has a limit, and reports an error when it is reached.
- A failed randomize() stops the test.
- An error that the test causes on purpose is announced to the environment first.
- Change nothing in the environment, in the agents or in a check. If you think that one of them is wrong, report it.

Run each test with the seeds 1 to 5. When a run fails, find out whether the test, the environment or the design is
wrong, from the specification. Correct your test only when the specification says that the test is wrong. Never
change an expected value so that a run passes.

For each row, run the test once in a copy with a wrong expectation for the case in question, and see that it fails.

At the end, report for each row: the test, its goals, the seeds and their results. Then: one bug of a design
that each test would find, and which check would report it. Then: each failure that you think is a bug of the
design or of the environment, with its command and seed. Then: each sentence of the specification that can be
read in two ways, and each construct that the simulator refused.
```

プロンプトの内容は次のとおりです。

- 設計のファイルを開かない。設計に合わせたテストは、設計の誤りとも一致するため。
- シーケンスは Scenario のとおりに動く。期待する動作は、Check と仕様書の引用から取り、実行の結果からは取らない。
- すでに確かめられていることに、検査を足さない。足すときは、どれを足したかを書く。
- 行の状況ごとに目標を置く。1 サイクルに重なる 2 つの出来事、境界、満杯のキューは特に大事。目標は、その状況を端子やレジスタで見たときに達する。起こそうとしただけでは達しない。
- 起きるサイクルが正確に分からないときは、確実に含む範囲で遅れを 1 つずつ変える。
- 待つところには必ず上限を置く。`randomize()` の失敗はテストを止める。わざと起こすエラーは、先に環境へ知らせる。
- 環境、エージェント、検査は変えない。誤りだと思ったら報告する。
- シード 1 から 5 で動かす。不合格のときは、誤りがテスト、環境、設計のどれにあるかを、仕様書から判断する。通すために期待値を変えない。
- 行ごとに、その場合の期待値をわざと誤らせたコピーで 1 回動かし、テストが不合格になることを見る。
- 最後に、行ごとのテストと目標と結果、各テストが見つけるはずのバグ、設計や環境のバグと思う失敗、2 通りに読める文、シミュレータが拒否した書き方を報告する。

## 下書きの後

1. シーケンスを、その行と並べて読みます。Scenario のとおりに動くか、設計が別のことをしたら気づくかを見ます。
2. セッションより多くのシードで動かします。
3. `scripts/mutate.py --tests <新しいテスト>` を実行します。テストの分野のバグを見逃したら、そこがまだ足りないところです。
4. テストを `tb/sim.toml` に足し、名前を検証項目表の行に書きます。変わった行は、もう一度レビューします。
