# 文書の案内

[English](README.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

[テンプレートで認められたツールと用途](https://github.com/kurochan001/kirimasim-uvm-template/blob/main/docs/OPEN_SOURCE_TOOLS.ja.md)

文書の地図です。最初に読むものを、読者別と作業別にまとめます。後のマイルストーンで書く文書は最後に載せます。

## 読者別

| 読者 | 最初に読むもの |
| --- | --- |
| このリポジトリが初めての人 | [git clone からテンプレートをそのまま動かす](learn/00-run-template.ja.md)、次に[ユーザーマニュアル](manual/USER_MANUAL.ja.md) |
| 検証が初めての人 | [初心者向けの講座](learn/README.ja.md)と[用語集](GLOSSARY.ja.md) |
| 題材の設計が初めての人 | [cmd_dma の概要](dut/overview.ja.md)、次に[仕様書](dut/cmd_dma_spec.ja.docx) |
| テストベンチを使う人、変える人 | [検証環境の説明](guide/environment.ja.md) |
| スクリプトを変える人 | [dv.py の手引き](guide/dv-py.ja.md)、次に [CONTRIBUTING.ja.md](../CONTRIBUTING.ja.md) |
| テンプレートの複製で案件を始める人 | [自分の設計でテンプレートを使う](ADAPTING.ja.md)、次に[ユーザーマニュアル](manual/USER_MANUAL.ja.md#複製から案件を作る) |
| 新しい設計の環境を作る人 | [自分の設計でテンプレートを使う](ADAPTING.ja.md)、次に[環境構築の手引き](guide/building.ja.md)と[計画](PLAN.ja.md)の 4 節から 10 節 |
| kirimasim-vscode など、別のプログラムからテンプレートを呼ぶ人 | [VS Code から dv.py create を呼ぶ](integration/vscode.ja.md)、次に[その JSON](integration/create-json.ja.md) |
| 貢献する人 | [CONTRIBUTING.ja.md](../CONTRIBUTING.ja.md)、次に [HANDOFF.ja.md](../HANDOFF.ja.md) |
| AI アシスタント | [AGENTS.ja.md](../AGENTS.ja.md)、次に [HANDOFF.ja.md](../HANDOFF.ja.md) と[計画](PLAN.ja.md) |

## 作業別

| 作業 | 文書 |
| --- | --- |
| 作業に使うコマンドを探す | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#コマンドの一覧) |
| `dv.py` の中で起きることを知る、終了値を読む、コマンドを足す | [dv.py の手引き](guide/dv-py.ja.md) |
| ツールを入れ、版を確かめる | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#導入) |
| テンプレートの複製から案件を作る | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#複製から案件を作る) |
| テンプレートの複製から、新しいディレクトリに案件を作る | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#新しいディレクトリに案件を作る) |
| 検査が守らせるリポジトリの決まりを選ぶ | [リファレンス](manual/REFERENCE.ja.md#リポジトリの設定) |
| 仕様書を書く | Word のテンプレート。[日本語](templates/spec_template.ja.docx)と[英語](templates/spec_template.docx) |
| 題材の設計を短い時間でつかむ | [cmd_dma の概要](dut/overview.ja.md) |
| 題材の設計の仕様書を読む | Word の [cmd_dma](dut/cmd_dma_spec.ja.docx)、英語版から取り出した[文章](../vplan/spec.txt)、[レジスタ](dut/registers.ja.md) |
| 仕様書の文章を取り出す | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#仕様書の文章を取り出す) |
| 検証項目を書く、下書きさせる | [検証項目表の手引き](guide/vplan.ja.md)、空のブック（[日本語](templates/items_template.ja.xlsx)、[英語](templates/items_template.xlsx)）、[プロンプト](ai/PROMPT_ITEMS.ja.md) |
| 検証の計画とスケジュールを立てる | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#検証計画を管理する)、空のブック（[日本語](templates/plan_template.ja.xlsx)、[英語](templates/plan_template.xlsx)）、[プロンプト](ai/PROMPT_PLAN.ja.md) |
| 検証項目や計画をレビューする | [チェックリストとプロンプト](ai/REVIEW.ja.md) |
| 列、検査、ファイルの形式を調べる | [リファレンス](manual/REFERENCE.ja.md) |
| レジスタを変える | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#レジスタのファイルを生成する) |
| ブロックごとの手段を下書きする | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#ブロックを評価する)、[評価の規則](strategy/assessment-rules.ja.md) |
| バスを駆動する、観測する、メモリの遅れとエラーを設定する | [検証環境の説明](guide/environment.ja.md#設定) |
| テストを動かす、回帰を動かしてカバレッジを見る | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#テストを実行する) |
| 毎晩、新しいシードですべてを動かす | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#夜間回帰を実行する)、[講座の第 12 章](learn/12-regression.ja.md) |
| サインオフを準備する、記録を読む | [サインオフ記録の手引き](signoff/README.ja.md) |
| 状況報告を書き、数字を確かめる | [プロンプト](ai/PROMPT_REPORT.ja.md)、[ユーザーマニュアル](manual/USER_MANUAL.ja.md#報告書の数字を照合する) |
| 実行が不合格になった理由を調べる | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#実行が不合格のとき)、[検証環境の説明](guide/environment.ja.md#エラーの現れ方)、[講座の第 5 章](learn/05-scoreboard.ja.md) |
| 性能を測る、上限を外れた理由を説明する | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#性能を測る)、[講座の第 9 章](learn/09-performance.ja.md) |
| シミュレーション、アサーション、フォーマルの検査などから選ぶ | [FAQ](FAQ.ja.md#どの種類の検査が要りますか) |
| ブロックをフォーマルで検査する、フォーマルの対象を増やす | [フォーマル検査器の手引き](guide/formal-tools.ja.md)、[講座の第 10 章](learn/10-formal.ja.md) |
| 取りこぼした点に届くことができるかを尋ねる | [どのテストも届かなかった点の手引き](guide/unr.ja.md)、[講座の第 11 章](learn/11-unr.ja.md) |
| 新しいバスのエージェントを始める | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#新しいバスのエージェントを始める)、[ガイドの段階 8](guide/building.ja.md#段階-8エージェント)、[プロンプト](ai/PROMPT_AGENT.ja.md) |
| 部品をシミュレーションする、入れたバグで確かめる | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#部品をシミュレーションする) |
| AI アシスタントに作業を頼む | [AI アシスタントの手引き](guide/ai.ja.md)、[検証項目](ai/PROMPT_ITEMS.ja.md)・[計画](ai/PROMPT_PLAN.ja.md)・[参照モデル](ai/PROMPT_MODEL.ja.md)・[エージェント](ai/PROMPT_AGENT.ja.md)・[テスト](ai/PROMPT_TESTS.ja.md)・[カバーグループ](ai/PROMPT_COVERAGE.ja.md)・[カバレッジの穴](ai/PROMPT_HOLES.ja.md)・[入れるバグ](ai/PROMPT_MUTANTS.ja.md)・[失敗の切り分け](ai/PROMPT_TRIAGE.ja.md)・[状況報告](ai/PROMPT_REPORT.ja.md)のプロンプト、[試行](ai/TRIALS.ja.md) |
| 実行の合否を決める | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#実行を判定する) |
| 変更した後に実行するものを知る | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#変更した後にすること) |
| プッシュの前にすべてのチェックを実行する | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#すべてのチェックを実行する) |
| 用語を調べる、似た言葉を区別する | [用語集](GLOSSARY.ja.md)と、その中の[混同しやすい言葉の表](GLOSSARY.ja.md#混同しやすい言葉) |
| 動かない理由を調べる | [FAQ](FAQ.ja.md)と、その中の[避ける書き方の表](FAQ.ja.md#kirimasim-が-unsupported-や-internal-error-で止まりますどうしますか)、次に[ツールの不足](notes/tool-gaps.ja.md) |
| kirimasim-vscode との連携の進みを見る、試験する | [計画](integration/PLAN.ja.md)、[受け入れ試験](integration/acceptance.ja.md) |
| AXI4 メモリエージェントを汎用の検証 IP に拡張する | [対象範囲、優先順、受け入れ試験の提案](axi4-vip/PLAN.ja.md) |
| APB の要求側を汎用の検証 IP に拡張する | [承認済みの計画と受け入れ試験](apb-vip/PLAN.ja.md) |
| AHB-Lite から汎用 AHB 検証 IP を開発する | [承認済みの計画と受け入れ試験](ahb-vip/PLAN.ja.md) |
| DDR メモリコントローラの案件の提案を読む | [計画](ddr/PLAN.ja.md) |
| シミュレータの更新手順と再現方法を調べる | [kirimasim 0.7.4 の確認結果](notes/kirimasim-0.7.4.ja.md)、[ツールの制限](notes/tool-gaps.ja.md) |
| 試したことと結果を見る | [M0 の試行](notes/m0-probes.ja.md)、フォーマルの検査器の実験（[M2](notes/m2-formal.ja.md)、[M6](notes/m6-formal.ja.md)）、[AI アシスタントの試行](ai/TRIALS.ja.md)、[2 つ目の設計](notes/m9-second-design.ja.md)、[読者テスト](notes/m9-reader-test.ja.md)、[計画前の試行](notes/probes-2026-12-19/README.ja.md) |
| 計画がこうなった理由を見る | [計画0.2のレビュー](notes/review-2026-12-19.ja.md)、[計画0.4のレビュー](notes/review-2026-12-19-plan-0.4.ja.md) |

## 図

図の方が早く分かることもあります。

| 図 | ある場所 |
| --- | --- |
| 仕様書からサインオフまでの作業 | [環境構築の手引き](guide/building.ja.md#段階の一覧) |
| 仕様書の 1 文から結果まで | [検証項目表の手引き](guide/vplan.ja.md#1-つの文を結果まで追う) |
| ブックの行の状態 | [検証項目表の手引き](guide/vplan.ja.md#行の状態) |
| 検証環境の部品 | [検証環境の説明](guide/environment.ja.md#部品) |
| コマンドがチェックされるまで | [検証環境の説明](guide/environment.ja.md#コマンドがチェックされるまで) |
| 1 回のレジスタアクセスがエージェントを通る道 | [検証環境の説明](guide/environment.ja.md#エージェント) |
| `dv.py` のコマンドと、そのスクリプトとツール | [dv.py の手引き](guide/dv-py.ja.md#部品) |
| 1 つのコマンドが通る道と、その終了値 | [dv.py の手引き](guide/dv-py.ja.md#コマンドが通る道) |
| OS ごとの検査範囲 | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#すべてのチェックを実行する) |
| 変更を先へ伝えるコマンド | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#変更した後にすること) |
| 実行が不合格のとき、最初に見るところ | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#実行が不合格のとき) |
| 回帰が読むもの、動かすもの、書くもの | [ユーザーマニュアル](manual/USER_MANUAL.ja.md#回帰を実行する) |
| 自分で書くもの、コマンドが作るもの、残るもの | [自分の設計でテンプレートを使う](ADAPTING.ja.md#差し替えるものと残すもの) |
| `dv.py formal` の 1 回の実行と、答えごとの行き先 | [フォーマル検査器の手引き](guide/formal-tools.ja.md#検査を走らせる) |
| リセットから始めるか、健全な状態のどれからでも始めるか | [フォーマル検査器の手引き](guide/formal-tools.ja.md#対象を増やす) |
| ブロックの不変条件の強さ | [フォーマル検査器の手引き](guide/formal-tools.ja.md#健全な状態から始める) |
| ブロックの契約。単体、親の中、包みの中 | [フォーマル検査器の手引き](guide/formal-tools.ja.md#中に別のブロックを持つブロック) |
| 届かなかった点から、することまで | [どのテストも届かなかった点の手引き](guide/unr.ja.md#答えを読む) |
| ブロックの事実から、手段を選ぶまで | [評価の規則](strategy/assessment-rules.ja.md) |
| サインオフ記録に入るものと、決める人 | [サインオフ記録の手引き](signoff/README.ja.md#記録の内容) |
| プログラムと `dv.py create` のやり取り | [VS Code から dv.py create を呼ぶ](integration/vscode.ja.md#流れ) |
| DDR メモリコントローラの検証環境と、ブロックとチップトップで 1 つの C のドライバー | [DDR メモリコントローラの案件の計画](ddr/PLAN.ja.md#検証環境) |
| アシスタントの下書きが通る道 | [AI アシスタントの手引き](guide/ai.ja.md#下書きごとの手順) |
| 題材のブロック、キュー、バースト、割り込み、エラー | [cmd_dma の概要](dut/overview.ja.md) |
| 講座の地図、合否まで、証拠、重み、シード、上限の測り方、書き込みの速さ、フェーズ、レジスタの値、入れたバグ、`\|->` と `\|=>`、届かないビン | [初心者向けの講座](learn/README.ja.md) |
