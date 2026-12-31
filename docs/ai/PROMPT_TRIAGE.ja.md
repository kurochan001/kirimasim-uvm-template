# プロンプト：失敗を分け、バグを報告する

[English](PROMPT_TRIAGE.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

プロンプトの版は triage-2（2026-12-31）です。[試行の記録](TRIALS.ja.md)は triage-1 のものです。

このプロンプトで、AI アシスタントは、回帰で失敗した実行を分け、組ごとに原因を探し、バグ報告を下書きします。合否は、`scripts/verdict.py` が先に決めています。アシスタントは合否を決め直しません。

## 始める前に

- 組織のログ、波形、設計は機密です。組織が認めたアシスタントだけを使います。
- 指示書を書きます。回帰のディレクトリ、実行を繰り返すコマンドと波形を読むコマンド、仕様書と設計とテストベンチの場所です。[`--wave-rerun`](../manual/USER_MANUAL.ja.md#不合格の波形を残す) を付けた回帰なら、波形はもう残っていて、場所は `summary.md` にあります。
- [回帰の失敗を追う](../manual/USER_MANUAL.ja.md#回帰の失敗を追う)の手順で、実行した段階ごとの `triage --json` の出力を指示書に添えます。
- 回帰を動かしたソースの写しで、新しいセッションを開きます。

## プロンプト

プロンプトは英語のまま使います。

```text
You sort the failing runs of a regression and draft a bug report for each cause. The brief names the results,
the specification, the sources and the commands. The verdict of each run stands. You do not call a failure
acceptable, and you do not change a source file, a limit or an expected value.

1. Start with the symptom groups in each triage JSON file. For each group, name its count and representative
   test, seed and first error. Check the members against the primary failures. List any missing runs separately.
2. Group the runs that seem to have one cause, and say why. Two runs with the same message can have two
   causes, and one cause can have many messages.
3. For each group take the run in which the error comes first. Repeat it with its command and seed, and see that it
   fails in the same way. If it does not, report that first.
4. Find where the observed behaviour first differs from the specification. Go back in time from the message, with
   the log and the waveform. Quote the sentence of the specification. The design, the testbench, the reference
   model and the specification can each be wrong. Say which, and what speaks against it.
5. Look at the place in the source that explains it. Separate what you saw, what you conclude and what you suppose.

Write triage.md: a table with one row for each group (the runs, the first error, the cause, how sure you are and
what would settle it), and the runs that fit in no group. Name the failing runs that you did not look at.

Write one file bug_<number>.md for each cause, for a reader who has not seen the regression:
- Title: what goes wrong, and when. Not the name of the test.
- Steps: the exact command with the seed, the version of the sources and of the tools.
- Expected: the behaviour, with the section of the specification and the quoted sentence.
- Actual: what happened, with the time and an excerpt of the log, at most 15 lines.
- Smallest case: the fewest conditions that you found to be needed, and how you know.
- Suspected place: file and line, marked as seen, concluded or supposed. A proposal for the fix, as text alone.
Leave out every name of a person, and every path of the machine.
```

プロンプトの内容は次のとおりです。

- 合否は変えない。失敗を許容できるとは言わない。ソース、上限、期待値を変えない。
- 失敗した実行を、テスト、シード、時間の上で最初のエラーとともに並べる。後のエラーは、多くの場合その結果にすぎない。
- 原因が同じと思う実行を組にし、理由を書く。同じメッセージに 2 つの原因があることも、1 つの原因が多くのメッセージを出すこともある。
- 組ごとに、エラーが最も早い実行を選び、同じコマンドとシードで繰り返す。同じように失敗しなければ、まずそれを報告する。
- 動作が仕様書から最初に外れたところを、ログと波形で、メッセージからさかのぼって探す。仕様書の文を引用する。設計、テストベンチ、参照モデル、仕様書のどれも誤りうる。どれが誤りか、それに反する証拠は何かを書く。
- ソースの中の、説明になる場所を見る。見たこと、結論したこと、推測したことを分ける。
- `triage.md` に、組ごとの表と、どの組にも入らない実行と、見なかった実行を書く。
- 原因ごとに、`bug_<番号>.md` を 1 つ書く。題名、手順、期待する動作、実際の動作、最小の条件、疑わしい場所。人の名前とマシンのパスは書かない。

## 下書きの後

1. 各報告のコマンドを、自分で実行します。手順どおりにしても失敗しない報告に、価値はありません。
2. 原因は、設計やテストベンチの作者が決めます。報告は提案です。
3. 直したら、同じテストを同じシードで動かし、次に組の全体を動かします。まだ失敗する実行があれば、その原因は別です。
4. 失敗したテストとシードを、回帰に残します。
