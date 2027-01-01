# kirimasim-uvm-template

本プロジェクトの開発に AI を利用しています。人が仕様と変更の採否を判断します。[AI 開発方針](AI_POLICY.ja.md)

[English](README.md)

[クローンからの実行](docs/learn/00-run-template.ja.md) · [文書](docs/README.ja.md) · [開発計画](docs/PLAN.ja.md) · [引き継ぎ](HANDOFF.ja.md) · [マニュアル](docs/manual/USER_MANUAL.ja.md) · [初心者向け講座](docs/learn/README.ja.md) · [FAQ](docs/FAQ.ja.md) · [用語集](docs/GLOSSARY.ja.md)

[![Version: 0.0.0 pre-release](https://img.shields.io/badge/version-0.0.0%20pre--release-875400)](CHANGELOG.ja.md)
[![kirimasim 0.7.4](https://img.shields.io/badge/kirimasim-0.7.4-1f497d)](docs/notes/kirimasim-0.7.4.ja.md)
[![License: Apache-2.0 WITH LLVM-exception](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue)](LICENSE)

### 商用シミュレータおよびその他の商用EDAツールの取り扱い

商用製品のライセンス契約では、リバースエンジニアリング、競合製品の開発を目的とした利用、比較・評価結果の公開などが制限されている場合があります。

本プロジェクトでは、ライセンス契約への抵触を防ぎ、開発の独立性と検証の再現性を確保するため、個々の製品のライセンス条件にかかわらず、以下の行為を禁止します。

- 本プロジェクトの開発・調査・比較・検証を目的として、商用シミュレータやその他の商用EDAツールを実行すること
- これらの製品との動作・性能・実行結果の比較
- リバースエンジニアリングや内部動作の調査
- 上記の行為を第三者に依頼すること
- これらの製品の出力や診断情報を利用・投稿すること

第三者が取得した結果や、匿名化した抜粋・要約も禁止の対象です。ファイルの添付や外部リンクによる共有も禁止します。

実装や検証の根拠には、公開された規格・仕様、自作の最小再現例、解析解、独立した参照モデル、[プロジェクトが認めたオープンソースツール](docs/OPEN_SOURCE_TOOLS.ja.md)を使用してください。

## プロジェクトの概要

オープンソースのツールだけで動く、UVM の検証環境のテンプレートです。題材は、コマンドキューを持つ小さな DMA エンジンです。題材のまま動かすことも、自分の設計の[案件を作る](#自分の案件を始める)こともできます。

![仕様書からサインオフまでの作業](docs/diagrams/workflow.ja.svg)

図の作業を、最初から最後まで扱います。1 段階ずつの説明は、[環境構築の手引き](docs/guide/building.ja.md)にあります。

- Word の仕様書と、2 つの Excel ブック。1 つは検証項目表で、各項目に仕様書の引用が付きます。もう 1 つは検証計画で、手段、リスク、日程が入ります。互いに合っているかを、スクリプトが調べます。
- UVM の検証環境。APB、AXI4、割り込みのエージェント、レジスタモデル、C++ の参照モデルを使うスコアボード、カバレッジ、性能モニタがあります。
- 小さなブロックのフォーマル検査。設計の全体も、リセットから数サイクルについて調べます。検査器を 2 つ使い、反例はシミュレータで再生して確かめます。
- 小さなブロックで、どのテストも届かなかった点の調査。kirimasim-unr が見つけた場合に、届く入力か、届かないことの証明を出します。
- 毎晩、新しいシードで動かす回帰と、人がサインオフを判断するための 1 つの記録。
- テストが本当に誤りを見つけるかを確かめる、わざと入れたバグ。
- AI アシスタントに多くの作業を下書きさせるプロンプト。下書きはスクリプトが調べ、人が承認します。

題材は [cmd_dma の概要](docs/dut/overview.ja.md)で紹介しています。

## どこから始めるか

| やりたいこと | 最初に読むもの |
| --- | --- |
| UVM の検証環境がどんなものかを見る | [検証環境の説明](docs/guide/environment.ja.md) |
| 別の設計にエージェントを接続する | [APB](docs/apb-vip/usage.ja.md) · [AHB-Lite](docs/ahb-vip/usage.ja.md) · [AXI4](docs/axi4-vip/usage.ja.md) |
| テンプレートのまま動かす | [git clone から最初の UVM テスト、波形、スモーク回帰まで](docs/learn/00-run-template.ja.md)・[フォーマル検証と反例の再現](docs/learn/00-run-template.ja.md#7-フォーマル検証) |
| 制約付きランダム検証を試す | [4 KiB 境界の手前で COPY の長さをランダムに選び、カバレッジとシードの再現性を確認する](docs/learn/00-run-template.ja.md#9-制約付きランダム検証) |
| 未達のカバーを調べる | [kirimasim-unr の到達例から UVM に 1 ケース追加し、カバーを確認する](docs/learn/00-run-template.ja.md#8-unr-で未達の原因を調べて検証パターンを追加する)・[どの入力で、何サイクル目に、どのプロパティが破れるかを調べ、Surfer で波形を見る](docs/learn/00-run-template.ja.md#10-未達の場合がどのプロパティを破るかを調べる) |
| `scripts/dv.py` がコマンドで何をするかを知る | [dv.py の手引き](docs/guide/dv-py.ja.md) |
| 検証を最初から学ぶ | [初心者向けの講座](docs/learn/README.ja.md) |
| 自分の設計で始める | [自分の案件を始める](#自分の案件を始める)。次に[自分の設計でテンプレートを使う](docs/ADAPTING.ja.md) |
| 検査の種類を選ぶ | [どの種類の検査が要りますか](docs/FAQ.ja.md#どの種類の検査が要りますか) |
| 答えや言葉を探す | [FAQ](docs/FAQ.ja.md) と[用語集](docs/GLOSSARY.ja.md) |

[文書の案内](docs/README.ja.md)に、すべての文書を読者別と作業別に並べています。

## 最初のテストを動かす

Linux x86-64 か Apple シリコンの macOS、Python 3.12 以降、C++ コンパイラ、kirimasim のリリースが要ります。インストールの方法と、画面に出るはずの行は、[チュートリアル](docs/learn/00-run-template.ja.md)にあります。

```sh
export KIRIMASIM=/path/to/kirimasim-0.7.4-macos-arm64/bin/kirimasim   # Linux では kirimasim-0.7.4-linux-x86_64
python3 scripts/dv.py fetch-uvm
python3 scripts/dv.py doctor
python3 scripts/dv.py sim --test t_smoke --seed 1 --out work/first
```

最後の行に `pass  t_smoke  seed 1  work/first` と出ます。`doctor` が openpyxl と et-xmlfile を `MISSING` と表示しても、このテストは動きます。

GNU Make を使う場合は、リポジトリのルートで `make run TEST=t_smoke SEED=1 OUT=work/first` としても同じテストが動きます。どちらも `scripts/dv.py` を使います。[Makefile の使い方](docs/manual/USER_MANUAL.ja.md#makefile-の使い方)と `make help` にコマンドの一覧があります。

[Kirima UVM](https://github.com/kurochan001/kirima-uvm) も使えます。`make fetch-uvm UVM=kirima` で取得し、`make run TEST=t_smoke UVM=kirima` で試せます。既定は Accellera UVM です。[互換モードと修正モードの選び方](docs/manual/USER_MANUAL.ja.md#kirima-uvm-を使う)を参照してください。

[シンクロナイザーの段数を変える例](docs/manual/USER_MANUAL.ja.md#シンクロナイザーの段数を変える)は、`make run FILE=tests/sims/sync.toml TEST=t_sync SYNC_RANDOM=1 SEED=42` で実行できます。12 個の同期化回路がそれぞれ 1〜3 段を選びます。

## 自分の案件を始める

複製したばかりのリポジトリには、題材の設計とそのテスト、このリポジトリの決まりが残っています。`dv.py init` がそれを取り除きます。

1. GitHub で「Use this template」を選び、できたリポジトリを clone します。
2. 何が変わるかを見ます。要るのは Git と Python 3.12 以降だけです。`--apply` を付けなければ、何も書きません。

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

続きは[自分の設計でテンプレートを使う](docs/ADAPTING.ja.md)にあります。何を差し替え、何を残すか、どこでテンプレートが合わないかが分かります。

## 現状

[UVM テスト](docs/guide/environment.ja.md)は 91 本です。新しいシードでの最新の 3 回の夜間回帰と、決まったシードでの回帰では、どれもシミュレーション 323 回すべてと、検証項目 117 のうち 114 が合格しました（[記録](docs/notes/m8-regression.ja.md)）。114 のうち 27 はアサーションと cover 文で、8 はフォーマルで判定しています。これらの実行に使ったのは kirimasim 0.7.1 です。0.7.4 でも、323 回のシミュレーションと 27 項目が合格しました（[確認結果](docs/notes/kirimasim-0.7.4.ja.md)）。残る 3 項目は、人による RTL のレビューで、保守者が 2026-12-23 に[受け入れました](docs/reviews/rtl-2026-12-23.ja.md)。引き続き回避策が必要な書き方は[ツールの制限](docs/notes/tool-gaps.ja.md)で確認できます。

[計画](docs/PLAN.ja.md#15-マイルストーン)のマイルストーン M0 から M8 は、GitHub での 1 つの試行を除いて終わりました。残る試行は、「Use this template」で作った案件です。M9 では、[2 つ目の設計での試行](docs/notes/m9-second-design.ja.md)が済みました。版 0.0.0 は[プレリリース](CHANGELOG.ja.md)で、M9 の終わりに 0.1.0 をリリースします。題材は、[サインオフしていません](docs/signoff/README.ja.md#例)。未解決の点が記録にどう並ぶかを見せるため、わざとそのままにしています。

よく使うコマンドは次のとおりです。

| コマンド | すること |
| --- | --- |
| `scripts/dv.py doctor` | 手元のツールを、固定した版と比べる |
| `scripts/dv.py vplan check` | 2 つのブックを、仕様書や互いの内容と照らし合わせる |
| `scripts/dv.py sim` | テストを 1 つ動かす |
| `scripts/dv.py regress` | 検証項目表から回帰を動かし、カバレッジを出す |
| `scripts/dv.py formal`、`scripts/dv.py unr` | 小さなブロックを検査する。どのテストも届かなかった点を調べる |
| `scripts/dv.py signoff` | サインオフの記録を書く |
| `scripts/gen_regs.py` | レジスタブロック、レジスタモデル、レジスタの表を書く |
| `scripts/new_agent.py` | 新しいバスのエージェントのスケルトンを書く |
| `scripts/mutate.py` | 入れたバグを検査が見つけるかを調べる |
| `tools/local_ci.py` | リポジトリの検査をすべて動かす |

すべてのコマンドは[ユーザーマニュアル](docs/manual/USER_MANUAL.ja.md#コマンドの一覧)に、内部の動きは [dv.py の手引き](docs/guide/dv-py.ja.md)にあります。

## どこに何があるか

| ディレクトリ | 内容 | 自分の案件では |
| --- | --- | --- |
| `docs/` | 手引き、マニュアル、プロンプト、テンプレート、記録 | 題材についての部分を除いて残る |
| `rtl/` | 題材の設計と FIFO | 自分で書く。FIFO は残る |
| `tb/agents/`、`tb/common/` | APB、AHB-Lite、AXI4、割り込みのエージェント、クロック、リセット、補助の部品 | 残る |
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
| [kirimasim 0.7.4](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4) | SystemVerilog シミュレータ。UVM、DPI-C、アサーション、カバレッジ |
| [kirimasim-regress](https://github.com/kurochan001/kirimasim-regress) | 検証計画からの回帰と Excel の報告書 |
| [kirimasim-formal](https://github.com/kurochan001/kirimasim-formal)、[kirimasim-formal-native](https://github.com/kurochan001/kirimasim-formal-native) | アサーションとカバーの有界モデル検査 |
| [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr) | 未達のカバーの到達例と、検査した到達不能の証明 |
| [kirimasim-vscode](https://github.com/kurochan001/kirimasim-vscode) | 保存した結果を VS Code で見る |

Accellera UVM 2020.3.2 は、利用者が公式の配布元から取得します。このリポジトリには含めません。

## ライセンス

Apache License 2.0 with LLVM Exceptions（`Apache-2.0 WITH LLVM-exception`）。[LICENSE](LICENSE) を見てください。
