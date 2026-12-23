# kirimasim-uvm-template

[English](README.md) · [クローンからの実行](docs/learn/00-run-template.ja.md) · [文書](docs/README.ja.md) · [開発計画](docs/PLAN.ja.md) · [引き継ぎ](HANDOFF.ja.md) · [マニュアル](docs/manual/USER_MANUAL.ja.md) · [初心者向け講座](docs/learn/README.ja.md) · [FAQ](docs/FAQ.ja.md) · [用語集](docs/GLOSSARY.ja.md)

[![Status: M8 regression](https://img.shields.io/badge/status-M8%20regression-875400)](docs/PLAN.ja.md#15-マイルストーン)
[![kirimasim 0.7.1](https://img.shields.io/badge/kirimasim-0.7.1-1f497d)](docs/notes/kirimasim-0.7.1.ja.md)
[![License: Apache-2.0 WITH LLVM-exception](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue)](LICENSE)

kirimasim-uvm-template は、DMA エンジンの検証例を動かして学べる UVM 検証環境のテンプレートです。機能テストと性能の判定に加え、小さなブロックの[フォーマル検査](docs/guide/formal-tools.ja.md)と反例の再生もできます。新しい設計には `dv.py init` または `dv.py create` で[自分の案件を作ります](#自分の案件を始める)。

以下は[開発計画](docs/PLAN.ja.md)の範囲です。残っているのは、M9 の、別の設計での試行と最初のリリースです。

- Excel の検証計画書。シミュレーション、フォーマルの性質の検査、等価性の検査をどこに使うかを決める戦略、完了の基準、リスク、スケジュールを持ち、AI アシスタントで下書きして検査する
- Word の仕様書のテンプレートと、Excel の検証計画書（スケジュールを含む）と検証項目表のテンプレート（それぞれ記入例付き）
- Word の仕様書から、手で、または AI アシスタントで下書きし、仕様書の文に照らして検査し、レビューする Excel の検証項目表。要求をテスト、カバレッジ目標、アサーション、フォーマルの検査に結び付ける
- エージェント、レジスタモデル、C++ 参照モデルを使うスコアボード、機能カバレッジとコードカバレッジ、性能モニタを持つ UVM 環境
- 小さなブロックのフォーマル検査、反例の再生、カバレッジ未達の解析
- Excel の報告書を出す回帰と、サインオフの記録
- 多くの作業（計画、テスト、アサーション、ミュータント、失敗の解析、報告書）を下書きする AI アシスタント。下書きはスクリプトとツールで確かめ、人が承認する。プロンプトと試行の記録付き
- 文書：検証環境の説明、利用者マニュアル、検証環境を作るためのガイド、初心者向けの講座、FAQ、用語集

![仕様書からサインオフまでの作業](docs/diagrams/workflow.ja.svg)

図の段階は、[環境構築の手引き](docs/guide/building.ja.md)の段階です。

題材の設計は、多くの SoC にある種類のブロックである、コマンドキューを持つ小さな DMA エンジンです。[cmd_dma の概要](docs/dut/overview.ja.md)で紹介しています。

## どこから始めるか

| やりたいこと | 最初に読むもの |
| --- | --- |
| UVM の検証環境がどんなものかを見る | [検証環境の説明](docs/guide/environment.ja.md) |
| テンプレートのまま動かす | [git clone から最初の UVM テスト、波形、スモーク回帰まで](docs/learn/00-run-template.ja.md)・[フォーマル検証と反例の再現](docs/learn/00-run-template.ja.md#7-フォーマル検証) |
| 制約付きランダム検証を試す | [4 KiB 境界の手前で COPY の長さをランダムに選び、カバレッジとシードの再現性を確認する](docs/learn/00-run-template.ja.md#9-制約付きランダム検証) |
| 未達のカバーを調べる | [kirimasim-unr の到達例から UVM に 1 ケース追加し、カバーを確認する](docs/learn/00-run-template.ja.md#8-unr-で未達の原因を調べて検証パターンを追加する)・[どの入力で、何サイクル目に、どのプロパティが破れるかを調べ、Surfer で波形を見る](docs/learn/00-run-template.ja.md#10-未達の場合がどのプロパティを破るかを調べる) |
| `scripts/dv.py` がコマンドで何をするかを知る | [dv.py の手引き](docs/guide/dv-py.ja.md) |
| 検証を最初から学ぶ | [初心者向けの講座](docs/learn/README.ja.md) |
| 自分の設計で始める | [自分の案件を始める](#自分の案件を始める)。次に[環境構築の手引き](docs/guide/building.ja.md) |
| 答えや言葉を探す | [FAQ](docs/FAQ.ja.md) と[用語集](docs/GLOSSARY.ja.md) |

[文書の案内](docs/README.ja.md)に、すべての文書を読者別と作業別に並べています。

## 自分の案件を始める

複製したばかりのリポジトリには、題材の設計とそのテスト、このリポジトリの決まりが残っています。`dv.py init` がそれを取り除きます。

1. GitHub で「Use this template」を選び、できたリポジトリを clone します。
2. 何が変わるかを見ます。要るのは Python 3.11 以降だけです。`--apply` を付けなければ、何も書きません。

   ```sh
   python3 scripts/dv.py init --name my_block
   python3 scripts/dv.py init --name my_block --copyright "Copyright 2026 Example Corp." --apply
   ```

3. `git status` と `git diff` で変更を見て、コミットします。

テンプレートそのものの clone があれば、`dv.py create` が同じ案件を新しいディレクトリに作ります。clone は変わりません。

```sh
python3 scripts/dv.py create --name my_block --output ../my_block
python3 scripts/dv.py create --name my_block --output ../my_block --git-init --apply
```

プログラムから呼んで、JSON で答えを受け取ることもできます。kirimasim-vscode のソースには、これを使うボタンがあります（[連携の計画](docs/integration/PLAN.ja.md)）。

続きは[環境構築の手引き](docs/guide/building.ja.md)に、詳しいことは[ユーザーマニュアル](docs/manual/USER_MANUAL.ja.md#複製から案件を作る)にあります。

## 現状

kirimasim 0.7.1 で動く[UVM テスト](docs/guide/environment.ja.md)は 91 本です。新しいシードでの最新の 3 回の夜間回帰と、決まったシードでの回帰では、どれもシミュレーション 323 回すべてと、検証項目 117 のうち 114 が合格しました（[記録](docs/notes/m8-regression.ja.md)）。114 のうち 27 はアサーションと cover 文で、8 はフォーマルで判定しています。残る 3 項目は、人による RTL のレビューで、保守者が 2026-12-23 に[受け入れました](docs/reviews/rtl-2026-12-23.ja.md)。引き続き回避策が必要な書き方は[ツールの制限](docs/notes/tool-gaps.ja.md)で確認できます。

| マイルストーン | 内容 | 状態 |
| --- | --- | --- |
| M0 | 決まり、固定したツール、合否の判定、CI | 終わり |
| M1a、M1b、M1c | 仕様書、検証項目表、スケジュールの入った検証計画 | 承認済み |
| M2 | RTL、参照モデル、入れたバグ | 終わり |
| M3、M3b | エージェントと、複製から案件を作ること | M3 は終わり。M3b は書き終え、GitHub での手順はまだ試していない |
| M4 | 検証環境、テスト、最初の回帰 | 終わり |
| M5 | 性能モニタ | 終わり |
| M6 | フォーマル検査と等価性検査 | 完了 |
| M7 | 届かないカバレッジと UNR | 完了 |
| M8 | 回帰の全体、報告書、サインオフ | 完了。ただし、夜間のワークフローは GitHub でまだ動いていない。題材のサインオフは済んでいない |
| M9 | 別の設計での試行、最初のリリース | まだ |

[ユーザーマニュアル](docs/manual/USER_MANUAL.ja.md)のとおりに準備すると、いまは次のものが動きます。

- `scripts/dv.py init` は複製を自分の案件に変える。`scripts/dv.py create` は別のディレクトリに案件を作る
- `scripts/dv.py doctor` は、手元のツールを固定した版と比べる。`scripts/dv.py fetch-uvm` は、UVM を取得して確かめる
- `scripts/dv.py vplan extract` は、[Word の仕様書](docs/dut/cmd_dma_spec.ja.docx)の文章を取り出す。`scripts/gen_regs.py` は、1 つの記述から、レジスタブロック、レジスタモデル、[レジスタの表](docs/dut/registers.ja.md)を生成する
- `scripts/dv.py vplan` は、仕様書を引用する Excel のブックである[検証項目表](docs/guide/vplan.ja.md)を作り、検査する。仕様書の新しい版が影響する行も挙げる
- 同じコマンドは、戦略、スケジュール、進捗を入れるもう 1 つのブックである[検証計画](docs/manual/USER_MANUAL.ja.md#検証計画を管理する)も扱う。題材の[計画](vplan/cmd_dma_plan.xlsx)は承認済み
- `tests/sims/run.py` は、[題材の設計](rtl/cmd_dma_top.sv)を C++ の[参照モデル](tb/refmodel/cmd_dma_model.h)と比べながらシミュレーションする。`scripts/mutate.py` は、入れたバグが見つかることを示す
- `scripts/dv.py sim` は、UVM 環境の[テスト](docs/manual/USER_MANUAL.ja.md#テストを実行する)を 1 つ動かす。`scripts/dv.py regress` は、検証項目表から[回帰](docs/manual/USER_MANUAL.ja.md#回帰を実行する)を動かし、そのカバレッジをまとめる
- `tests/sims/run.py` は、[エージェント](docs/guide/environment.ja.md#エージェントのテスト)の自己テストも動かし、両方のバスの規則を 1 つずつ破る
- [初心者向けの講座](docs/learn/README.ja.md)の第 0～12 章。性能測定、フォーマル検証、届かないカバレッジ、夜間回帰の演習もある
- `scripts/dv.py assess` は、手段を選ぶために、各ブロックの事実を集める
- `scripts/dv.py unr` は、小さなブロックの[届かない点](docs/guide/unr.ja.md)に、そもそも届きうるのかを kirimasim-unr に尋ねる。判断は人がする
- `scripts/dv.py regress --tag nightly` は、検証項目表のすべての行を新しいシードで動かす。`scripts/dv.py signoff` は、結果と開いた点を[記録](docs/signoff/README.ja.md)にまとめる。判断は人がする
- `scripts/dv.py figures` は、[報告書](docs/ai/PROMPT_REPORT.ja.md)の数字を、その出どころのファイルと比べる
- `scripts/verdict.py` は、UVM の実行の合否を決める
- [M0 の試行](docs/notes/m0-probes.ja.md)は、最小の UVM 環境を kirimasim で動かし、故障のある 3 つの設計が不合格になることを示す
- `tools/local_ci.py` は、すべての検査を動かす

ツールがまだできないことは[ツールの不足](docs/notes/tool-gaps.ja.md)にあります。

## どこに何があるか

| ディレクトリ | 内容 | 自分の案件では |
| --- | --- | --- |
| `docs/` | 手引き、マニュアル、プロンプト、テンプレート、記録 | 題材についての部分を除いて残る |
| `rtl/` | 題材の設計と FIFO | 自分で書く。FIFO は残る |
| `tb/agents/`、`tb/common/` | APB、AXI4、割り込みのエージェント、クロック、リセット、補助の部品 | 残る |
| `tb/` のほかの部分 | 題材の検証環境、モデル、チェッカー、テスト | 自分で書く |
| `vplan/` | 検証項目表、計画、仕様書の文章 | 自分で作る |
| `mutants/` | 入れるバグ | 自分で書く。FIFO のものは残る |
| `scripts/`、`tools/`、`regress/` | コマンド、検査、ランナー | 残る |
| `tests/` | スクリプトと部品のテスト | 題材のものを除いて残る |
| `init/` | `dv.py init` と `dv.py create` が使うもの | 消える |
| `schemas/` | `dv.py create` の JSON Schema とサンプル | 消える |

## ツール

| ツール | 役割 |
| --- | --- |
| [kirimasim 0.7.1](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.1) | SystemVerilog シミュレータ。UVM、DPI-C、アサーション、カバレッジ |
| [kirimasim-regress](https://github.com/kurochan001/kirimasim-regress) | 検証計画からの回帰と Excel の報告書 |
| [kirimasim-formal](https://github.com/kurochan001/kirimasim-formal)、[kirimasim-formal-native](https://github.com/kurochan001/kirimasim-formal-native) | アサーションとカバーの有界モデル検査 |
| [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr) | 未達のカバーの到達例と、検査した到達不能の証明 |
| [kirimasim-vscode](https://github.com/kurochan001/kirimasim-vscode) | 保存した結果を VS Code で見る |

Accellera UVM 2020.3.2 は、利用者が公式の配布元から取得します。このリポジトリには含めません。

## ライセンス

Apache License 2.0 with LLVM Exceptions（`Apache-2.0 WITH LLVM-exception`）。[LICENSE](LICENSE) を見てください。
