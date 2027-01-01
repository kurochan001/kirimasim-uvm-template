# kirimasim-uvm-template 開発の引き継ぎ

[English](HANDOFF.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

2027-01-01 · Claude Code と Codex 向け

## バス VIP の作業を引き継ぐ方へ

計画を含む `71e95eb` の後、最終検証記録の `ad80941` までの開発コミット 45 件は `git log --oneline 71e95eb..ad80941` で確認できます。再開時に `git fetch origin`、`git status -sb`、`git branch -a --contains ad80941` を実行し、現在の状態を確認してください。最後のコマンドの出力に `main` と `remotes/origin/main` の両方があるかを確認します。新しいクローンには後述のローカル実行ログは含まれません。

承認済みの実装工程は完了しました。次は変更点のレビューと、未完了の規格照合から着手することを勧めます。従来のテンプレートのマイルストーンは後段に残しています。

| 範囲 | 確認する内容 | 関連資料 |
| --- | --- | --- |
| APB P0〜P5 | APB4 はデータ幅 8・16・32 ビット、APB3 は 32 ビット。要求側、応答側、受動監視、レジスタ予測、バイトごとの更新。 | [計画](docs/apb-vip/PLAN.ja.md) · [仕様と検証結果](docs/apb-vip/contract.ja.md) · [使い方](docs/apb-vip/usage.ja.md) |
| AHB-Lite H0〜H5 | マネージャ 1 個、データ幅 32・64 ビット。パイプライン転送、バースト、メモリ、受動監視。`4689e83` で両方の幅についてレジスタの自動予測と明示的な予測を試験。 | [計画](docs/ahb-vip/PLAN.ja.md) · [仕様と検証結果](docs/ahb-vip/contract.ja.md) · [使い方](docs/ahb-vip/usage.ja.md) |
| AXI4 V0〜V5 | メモリマップ方式のマネージャ、メモリ応答側、受動監視。番地・データ・ID の幅は 32/32/1、32/64/4、64/128/8。ID ごとの順序、バックプレッシャー、リセットを確認。 | [計画](docs/axi4-vip/PLAN.ja.md) · [仕様と検証結果](docs/axi4-vip/contract.ja.md) · [使い方](docs/axi4-vip/usage.ja.md) |

### おすすめのレビュー順

1. `e0e470f` と `0922e91` を [AXI4 の順序試験](tests/sims/agents/tb_axi4_order.svh)と照合します。応答 ID が不定のときは ID 0 の未完了要求を保持します。要求 ID または番地が不定のときはメモリを更新せず、応答も返しません。拒否した AW に属する W は順番に消費します。この回復方法は長さが確定し LAST が正しい場合を前提とします。
2. 各仕様説明が参照する Arm 規格の版と、3 種類の規則表を照合します。人によるレビューは未完了です。検証範囲は 1 ビルドで各プロトコルにつき 1 種類の幅です。AHB5 拡張、AXI4 の排他アクセス、AXI4-Lite、AXI4-Stream は対象外です。
3. 再利用の確認は `3bb8ee2` の[同時動作の接続例](tests/sims/agents/tb_vip_together.sv)と[実行スクリプト](tests/sims/sims_vip.py)から始めます。独立した 3 バスで番地 0x80 を使い、共通リセット後も各バスが固有の値を保持することを確認します。共有ファイルは[初期化時の分類表](init/files.toml)に登録します。初期化でガイドが消える問題は `756517f` で修正し、`71258dd` で試験を追加しました。

### 検証を再現する手順

[固定版のツール](tools.lock.json)を使います。記録した実行環境は macOS arm64、kirimasim 0.7.4、UVM 2020.3.2 です。リポジトリ直下で、未使用の出力先を指定してください。元のマシンには環境設定 `work/vip-shift-20270101/env.sh` があります。一時ディレクトリのパスが有効か確認してから読み込みます。別の環境では [README の準備手順](README.ja.md)に従ってください。

```sh
python3 scripts/dv.py doctor
python3 tests/sims/run.py --only axi4_order ahb_ral apb_profiles vip_together --out work/vip-review
```

試験、検証環境、RTL を変更した場合は[最初の作業](#最初の作業)に従い、検証計画のブックに進捗を記録します。全件回帰の実行例は `python3 scripts/dv.py regress --tag functional --evidence --formal --jobs 6 --out work/vip-review-full` です。形式検証中は他の処理を走らせません。初期の 12 並列実行で `t_sq_wrap_4sq` がタイムアウトしましたが、制限時間を変えずに単独実行と以降の 6 並列実行で合格しました。

| 検証記録 | 2027-01-01 の結果 |
| --- | --- |
| `3bb8ee2` の `vip-together-full` | シミュレーション 217 ジョブ、実行数 323/323、検証資料 27/27、形式検証 8/8 が合格。形式検証には有界検査を含みます。 |
| `ad80941` の[検証計画の進捗](vplan/cmd_dma_plan.toml) | cmd_dma の 117 項目中 114 項目が合格。PORT-02、CLK-01、PAR-02 は自動試験の割り当てがなく未実行です。[RTL レビュー](docs/reviews/rtl-2026-12-23.ja.md)を参照してください。 |
| `ad80941` の `python3 tools/local_ci.py --strict` | 全 15 項目が合格。別の作業コピーを `vip_demo` として初期化し、cmd_dma がない状態で VIP 試験 21 件が合格。`vip_together` の 24 構成を含みます。 |

手元の `work/vip-shift-20270101/` に `vip-together-full/summary.md`、`together-strict.log`、`vip-delivery-tests.log`、`seed-sweep.log` があります。追加の 30 回は乱数シード 3・17・31 で実行しました。途中の回帰の個別カバレッジは各出力先の `individual-coverage.zip` にあります。これらの出力は手元に残し、コミットしません。

`ff218b7` でも厳格なローカル CI の全 15 項目が合格しました。プッシュしたコミットの結果は [GitHub Actions](https://github.com/kurochan001/kirimasim-uvm-template/actions) で確認してください。リリースとサインオフは別途判断します。

## 現在地

保守者は 2026-12-19 に計画 0.9 を承認し、[計画](docs/PLAN.ja.md)の 16 節のすべての行でおすすめを選びました。計画 0.10 にこれを、計画 0.11 に検証項目表のレイアウトを、計画 0.12 に計画のブックのレイアウトを、計画 0.13 に 2 つの検査器の実験を、計画 0.14 に 2 つのブックの TOML の写しを、計画 0.15 に記入例の 24 週を、計画 0.16 にどのエージェントがドライバとシーケンサを持つかを、計画 0.17 にマイルストーン M3b を、計画 0.18 に M4 の結果を、計画 0.19 に M5 の結果を、計画 0.20 に新しい 3 つのフォーマルの対象を、計画 0.21 に M6 の結果を、計画 0.22 にコマンド `dv.py create` を、計画 0.23 に 12 節のコマンドの表を記録しています。計画 0.24 ではシミュレータの版と CI の説明を更新しました。計画 0.25 には M7 の結果を記録し、計画 0.26 では M8 から UNR のランナーを外しました。計画 0.27 では、コマンド `signoff` と `figures`、オプション `--master-seed` を加えました。計画 0.28 には M8 の結果を記録しました。保守者は 2026-12-23 に両方を承認しました。計画 0.29 には、同じ日の保守者の求めで、WSL2 での検査の結果を記録しました。計画 0.30 には M9 の結果を、計画 0.31 には、中に別のブロックを持つフォーマルの対象を、計画 0.32 には、WSL2 での回帰の全体の結果を記録しました。計画 0.33 では `cmd_dma_wr` を、計画 0.34 では `cmd_dma_top` を、計画 0.35 では `cmd_dma_rd` を、フォーマルの対象にしました。計画 0.36 には、kirima-meta への登録の決定を記録しました。計画 0.37 では、オプション `--wave-rerun` を加えました。計画 0.38 では、固定する版を kirimasim 0.7.4 に移しました。計画 0.39 と 0.40 には、`kirimasim-main.yml` の最初の 2 回の実行の結果を記録しました。

M0 は終わりました。決まり（[CONTRIBUTING.ja.md](CONTRIBUTING.ja.md)）、[tools.lock.json](tools.lock.json)、`scripts/dv.py`（`doctor` と `fetch-uvm`）、`scripts/verdict.py`、`scripts/toolchain.py`、`tools/check_docs.py`、`tools/local_ci.py`、CI のワークフロー、単体試験、最初の文書（[案内](docs/README.ja.md)）、[M0 の試行](docs/notes/m0-probes.ja.md)があります。検査と試行は、UVM 2020.3.2 を使って、macOS arm64 と ubuntu-24.04 の [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50440874326) で通ります。macOS でオープン配列の試行にソースビルドが必要だったのは 0.6.2 のときです（G2）。

M1a を書きました。保守者は 2026-12-19 に、4 つの Word ファイルを Word で開いて保存し、cmd_dma の仕様の 1.0 版（コミット `26113b8`）を承認しました。7 章の限度は見積もりでしたが、M2 の RTL がシミュレーションで満たします。検査は、M1a のファイルを含めて、macOS arm64 と ubuntu-24.04 の [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50445431901) で通ります。できているものは次のとおりです。

- Word の cmd_dma の仕様書（[英語](docs/dut/cmd_dma_spec.docx)、[日本語](docs/dut/cmd_dma_spec.ja.docx)）。計画の 4.5 節の決定を入れた。もとにした[テンプレート](docs/templates/spec_template.ja.docx)もある。最初の版は `tests/docx_writer.py` で作った
- [レジスタ記述](rtl/regs/cmd_dma_regs.toml)と `scripts/gen_regs.py`。RTL のレジスタブロック、レジスタモデル、C のヘッダー、レジスタの表を書く
- `dv.py vplan extract`（`scripts/vplan.py`）と、`vplan/` に取り出した仕様書の文章
- `tests/sims/run.py`。生成したレジスタブロックとモデルをシミュレーションする
- 評価の設計。[ブロックの一覧](docs/strategy/blocks.toml)と、[規則と assess.json の形式](docs/strategy/assessment-rules.ja.md)
- [環境構築の手引き](docs/guide/building.ja.md)の最初の 3 段階

Word が保存したファイルから `dv.py vplan extract` が読み取る文章は、保存前と同じです。いまは Word のファイルが正本です。

[ツールの不足](docs/notes/tool-gaps.ja.md)が 2 つ見つかりました。kirimasim は DPI-C の動的配列とキューを拒否します（G1。0.7.0 でも未解決）。0.6.2 の macOS 用アーカイブは `svdpi.h` の関数を公開していませんでした（G2。0.7.0 のアーカイブで解消）。固定する版は、保守者の依頼で 2026-12-19 に 0.6.2 から 0.7.0 に上げました。

M1b は終わりました。保守者は 2026-12-20 に、検証項目表と計画のブックを Excel で保存しました。セル、テーブル、入力規則、グラフはすべて残り、コマンドは保存後のファイルを読み書きできます。`dv.py vplan` の `template`、`registers`、`check`、`diff`、`export`、`restore`（`scripts/items.py`、`scripts/items_check.py`、`scripts/copies.py`）、`docs/templates/` の空のブック、[手引き](docs/guide/vplan.ja.md)、[リファレンス](docs/manual/REFERENCE.ja.md)、[プロンプト](docs/ai/PROMPT_ITEMS.ja.md)を書きました。Claude の 2 つのセッションでプロンプトを試しました（[記録](docs/notes/m1b-trial-items.ja.md)）。英語の下書きを少し直したものが `vplan/cmd_dma_items.xlsx` です。要求 172、検証項目 117（うち優先度 1 は 30）です。保守者は 2026-12-20 に表全体を承認し、変えた行はありません。最初の 25 の質問には、保守者が 2026-12-19 と 2026-12-20 に承認した回答が入っています（[ノート](docs/notes/m1b-questions.ja.md)）。回答を入れた両方の Word ファイルの 1.1 版は、保守者が 2026-12-20 に Word で保存し、承認しました（コミット `8bc0d16`）。ブックには openpyxl が要るので、検査は `requirements.txt` のパッケージを入れた Python で動かします。

M1c は終わりました。計画のブックの[レイアウト](docs/notes/m1c-layout-proposal.ja.md)は、保守者が 2026-12-20 に承認しました。`dv.py vplan` の `template --kind plan`、`sources`、`assess`、`progress`、`check`、`export` がこれを扱います（`scripts/plan.py`、`scripts/plan_check.py`、`scripts/progress.py`）。`docs/templates/` の空のブック、[マニュアル](docs/manual/USER_MANUAL.ja.md#検証計画を管理する)、[リファレンス](docs/manual/REFERENCE.ja.md#検証計画のブック)、[プロンプト](docs/ai/PROMPT_PLAN.ja.md)もあります。記入例は、2026-12-20 に Claude の新しいセッションが下書きしました（[記録](docs/notes/m1c-trial-plan.ja.md)）。RTL と M2 の実験に照らして直したものが `vplan/cmd_dma_plan.xlsx` です。戦略 19 行、基準 18、リスク 17、作業 50 で、`vplan check` のエラーも警告も 0 です。仕事が収まらなかったので、保守者は 2026-12-20 にサインオフを W20 から W24 に移し、シート `strategy`、`criteria`、`risks` を承認しました。この承認の後、サインオフを移したことで 8 つのリスクが変わりました。この 8 つと新しい `schedule` は、保守者が同じ日に `50a7c62` の内容で承認しました。

M2 は終わりました。できているものは次のとおりです。

- `rtl/` の RTL。小さなブロックのプロパティはモジュールの中にある。2 つの CRC モジュールは `scripts/gen_crc.py` が書く
- `tb/refmodel/` の参照モデル。RTL を見ていないセッションが書いた
- `tests/sims/run.py`。小さなブロックに乱数の入力を与え、設計全体を直接のテストで動かす。`mutants/` の 35 個のバグと `scripts/mutate.py`
- `dv.py assess`。各ブロックのポート、パラメータ、インスタンスを集める
- [2 つの試行の記録](docs/notes/m2-trials.ja.md)、[AI アシスタントの手引き](docs/guide/ai.ja.md)、環境構築の手引きの段階 6 と 7

M2 の実験は、2 つの検査器の両方で、macOS arm64 で行いました（[記録](docs/notes/m2-formal.ja.md)）。どちらも、フォーマルの対象の 5 つの RTL のファイルを読めます。両方が答えを出したところでは、結果は一致します。E1 は 8 ビットと 16 ビットで終わり、状態のビット数はどちらからも分かります。CRC の 64 ビットは、保守者が 2026-12-20 に選んだとおり、シミュレーションを 97 個の決まった入力から始めます。M2 で最後に残っていた記入例の `strategy` のシートは、保守者が 2026-12-20 に承認しました。M2 の検査は、macOS arm64 と、ubuntu-24.04 の [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50509656937) で通ります。

M3 は終わりました。保守者は 2026-12-20 に、M3 に進むことを認めました。できているものは次のとおりです。

- `tb/agents/` のエージェント `apb`、`axi4_mem`、`irq`。インターフェースに合わせて 40 のアサーションがある。テストは `tests/sims/agents/` にある。`tests/sims/run.py` が、テストの各部分の予告と、報告されたことを比べる
- [検証環境の説明](docs/guide/environment.ja.md)、[初心者向けの講座](docs/learn/README.ja.md)の第 1 章と第 3 章、環境構築の手引きの段階 8、3 つの図
- [エージェントのプロンプト](docs/ai/PROMPT_AGENT.ja.md)と[2 つの試行の記録](docs/notes/m3-trials.ja.md)。1 つのセッションが APB のエージェントを書いた。別のセッションが、アサーションを見ずに両方のバスの規則を破り、AxCACHE の規則が抜けていることを見つけた
- 新しい[ツールの不足](docs/notes/tool-gaps.ja.md) 4 つ（G6 から G9）。どれにも回避策がある。保守者の承認を得て、2026-12-20 に kirimasim の Issue #308 から #311 にした

エージェントに手作業で埋めた 57 の故障は、すべて見つかります。M3 の検査は macOS arm64 で通ります。2026-12-20 に `d418277` としてプッシュしました。その CI の実行は、順番を待つ間に M3b のプッシュで置き換わり、取り消されました。

M3b を書きました。テンプレートの複製を、自分の案件に変えられます。保守者は、[レビュー](docs/notes/review-2026-12-20.ja.md)の後、2026-12-20 にこれを認めました。できているものは次のとおりです。

- [project.toml](project.toml)。リポジトリの役割と、案件で無効にできる 6 つの決まりを書く。読むのは `scripts/project.py`
- `dv.py init`（`scripts/init.py`）。全ファイルの分類は `init/files.toml` に、案件の最初の文書は `init/` にある
- 別のファイルに分けた題材の試験。`tests/test_cmd_dma.py` と `tests/sims/sims_cmd_dma.py`。FIFO には単独のテストベンチがある
- `tools/local_ci.py` の状態 `none` と `off`、検査 `init`（`tests/init_trial.py`）。この検査は、複製から案件を作り、そこで検査を実行する
- README、[マニュアル](docs/manual/USER_MANUAL.ja.md#複製から案件を作る)、[手引き](docs/guide/building.ja.md)に書いた複製の手順

M3b の検査は macOS arm64 で通ります。2026-12-20 に `97798e8` としてプッシュしました。M3 の分も含む最初の [CI の実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50571438348)でも、ubuntu-24.04 で検査が通ります。`init/README.md.tmpl` のライセンスの文面は、同じ日に保守者が承認しました。GitHub の「Use this template」での手順は、まだだれも試していません。

M4 は終わりました。保守者は 2026-12-20 に、CI を待たずに始めることを認めました。できているものは次のとおりです。

- `tb/` にある cmd_dma の検証環境。35 のテスト、スコアボード、カバレッジ、端子とレジスタのアクセスを見る 2 つのチェッカがある（[説明](docs/guide/environment.ja.md)）。スコアボード自体のテストは `tests/sims/scoreboard/` にある
- ビルド、実行、カバレッジの集計、kirimasim-regress での回帰をする `dv.py` のコマンド（`scripts/sim.py`、`scripts/cov_report.py`、`regress/runners/`）。ビルドとテストの一覧は `tb/sim.toml` にある。`tools/local_ci.py` には検査 `smoke` を加えた
- `tests/reuse/` の 2 つ目の設計（タイマー）。そのレジスタテストは、共有の部品だけを使う
- 講座の第 2 章と第 4 章から第 8 章、手引きの段階 9、テスト・カバーグループ・失敗の切り分けのプロンプト
- [回帰の記録](docs/notes/m4-environment.ja.md)。85 回の実行と、アサーションと cover で示す 7 つの項目が合格した。テストだけで、35 のミュータントのうち 34 が見つかる。計画のブックのシート `progress` の最初の記録でもある
- [3 つの試行の記録](docs/notes/m4-trials.ja.md)。1 つのセッションは、テストのうち 6 つを書き、スコアボードの誤りを 1 つ見つけた。1 つはカバーグループを書いた。これは M7 のための下書きとして残した。1 つは、そのために入れた 3 つのバグを見つけた
- 新しい[ツールの不足](docs/notes/tool-gaps.ja.md) 6 つ（G10 から G15）。どれにも回避策がある。2026-12-20 に、保守者の承認を得て、kirimasim の Issue #316 から #321 として出した
- [cmd_dma の概要](docs/dut/overview.ja.md)と 14 の図。用語集、FAQ、マニュアル、手引き、講座も書き足した。2026-12-20 に保守者の依頼で書いた。このセッションには UVM のライブラリがなく、講座の演習は動かし直していない。計画の 14.2 節の表には、まだ概要が載っていない

M4 の初めの部分は、2026-12-20 に `21f98ec` としてプッシュしました。このプッシュから、CI は macOS（`macos-26`）でも動きます。その[実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50580851216)では、両方のシステムで検査が通ります。試行、6 つのテスト、進捗の記録は、同じ日に `9e7c7e4` としてプッシュしました。その[実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50595195338)でも、両方のシステムで検査が通ります。仕様書の 1.2 版は、このプッシュの後のものです。[試行の質問](docs/notes/m4-trials.ja.md#仕様書への質問) 2 つへの答えが入っています。保守者は 2026-12-20 に、コミット `b959c47` の内容を承認しました。

M5 は終わりました。保守者は 2026-12-20 に、始めることを認めました。できているものは次のとおりです。

- 性能モニタ `tb/env/cmd_dma_perf_monitor.svh`。時間と量を測り、すべてのテストで統計レジスタを自分の数と比べ、仕様書の 7.1 節の条件を見張る（[説明](docs/guide/environment.ja.md#性能モニタ)）
- PERF-01 から PERF-03、STAT-02、STAT-03 の 5 つのテストと、`tb/seq/cmd_dma_perf_vseqs.svh` のシーケンス
- `scripts/perf.py` と `dv.py perf`。検証項目表に加えた、上限を書く「測定値」の列。kirimasim-regress が判定する
- 3 つのミュータント。`scripts/mutate.py` は、表の項目とその上限でもミュータントを判定できるようになった。`wr_half_rate` は上限だけが見つける
- 講座の第 9 章、ガイドの段階 10、[記録](docs/notes/m5-performance.ja.md)。94 回の実行と、アサーションと cover で示す 7 項目が合格した。シート `progress` の 3 行目

M5 は 2026-12-20 に `1954ebd` としてプッシュしました。その [CI の実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50598533563)は、両方のシステムで、検査 `mutants` だけが失敗しました。表の項目で判定する 3 つのミュータントは、設計の写しの中で UVM のテストを動かします。その写しから UVM のリリースが見つかりませんでした。`UVM_HOME` を設定したマシンでは、この失敗は現れません。`ecff2e7` で直しました。`9c20c05` と一緒にプッシュし、その [CI の実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50601595404)では、両方のシステムで検査が合格しました。この実行は、3 つの測定値を表示しません。

M6 は終わりました。この実行が通ったら始めることを、保守者が先に承認していました。できているものは次のとおりです。

- `dv.py formal`（`scripts/formal.py`、`scripts/replay.py`）。[blocks.toml](docs/strategy/blocks.toml) の 12 のフォーマルの対象を 2 つの検査器に渡し、答えを比べ、反例をすべて kirimasim で再生する。検査器のビルドは[手引き](docs/guide/formal-tools.ja.md)にある。
- `cmd_dma_arb`、`cmd_dma_burst`、`cmd_dma_irq` の不変条件。これで、結果は何サイクル後でも成り立つ。`cmd_dma_cq` とレジスタブロックにもプロパティを足した。
- モジュール `cmd_dma_check`、`cmd_dma_log`、`cmd_dma_stat`、`cmd_dma_crc`。`cmd_dma_top` と `cmd_dma_rd` の一部だったもので、論理は同じ。
- `mutate.py --formal`。24 のミュータントが、`Formal` の行が名指しするプロパティを破り、どれも再生で同じ結果になる。
- 検証項目表の列「フォーマル」と `regress/runners/formal.py`。8 つの項目がフォーマルの対象に結び付き、`dv.py regress --formal` が判定する。
- 検査器の事実を加えた `dv.py assess` と、それと照らし合わせたシート `strategy`。
- `tools/local_ci.py` の検査 `formal` と、ワークフロー `.github/workflows/formal.yml`。ワークフローは、最初の[実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728489)で、ubuntu-24.04 で合格した。
- 講座の第 10 章、手引きの段階 11、[記録](docs/notes/m6-formal.ja.md)。94 回の実行、アサーションと cover で示す 7 項目、フォーマルの対象で示す 8 項目がすべて合格し、シート `progress` の 5 行目になった。

計画 0.21 は決まりを 2 つ変えます。保守者が 2026-12-20 に承認しました。フォーマルの対象が、自分で示す不変条件を仮定してよいこと（8.1 節）と、CRC の 1 段を、検査のために独立したモジュールにしたこと（8.2 節）です。同じ日に保守者は、M6 で変えた 2 つのブックの行も、コミット `c2036e2` の内容で承認しました。8 つの項目と、計画のブックの `strategy` の 11 行、C-12、R-03、R-05、T-19 です。

M6 は 2026-12-20 に `c2036e2` とともにプッシュしました。[CI の実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728452)では、ubuntu-24.04 で検査 `tests` が `PART` になり、`--strict` はこれを不合格とします。3.11 より古い Python がそこになく、`dv.py create` の新しい試験が 1 件飛ばされたためです。今の試験は、古い Python がなくても動きます。ubuntu-24.04 のほかの検査と、macOS（`macos-26`）のすべての検査は合格しています。その後の [1518a13 の CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50753837671) は 0.7.0 で両方の OS とも合格し、M6 は完了しました。

kirimasim-vscode との連携には、U0 から U9 の段階を持つ独立した[計画](docs/integration/PLAN.ja.md)があります。2026-12-20 に保守者が依頼したもので、マイルストーンは変えません。U0 から U3 は完了です。保守者は 2026-12-23 に、kirimasim-vscode の記録（[結果](docs/integration/acceptance.ja.md#結果)）を見て、U2 と U3 を受け入れました。新しい案件の仕様書を Word で開く確認は、まだだれもしていません。取り決め、U0 から U3 の段階、[ほかの点](docs/integration/PLAN.ja.md#承認)を、保守者が 2026-12-20 に承認しました。

- `dv.py create`（`scripts/create.py`）。テンプレートの最後のコミットから、新しいディレクトリに案件を作る。分類と書き換えは `init` と共有し、テンプレートは変えない。
- プログラムとの取り決め。[schemas/create-1.schema.json](schemas/create-1.schema.json) とサンプル、その[説明](docs/integration/create-json.ja.md)、[拡張機能の開発者向けの文書](docs/integration/vscode.ja.md)。
- `tests/test_create.py` と[受け入れ試験](docs/integration/acceptance.ja.md)。

保守者は 2026-12-20 に、前の承認の後で変わった 2 つのブックの行をすべて、コミット `9c20c05` の内容で承認しました。検証項目表の項目 48 と要求 3、計画のブックの `strategy` の 5 行、リスク R-17、作業 4 つです。

さらに 2 つの[ツールの不足](docs/notes/tool-gaps.ja.md)、G16 と G17 では、kirimasim 0.7.0 がメッセージなしで異常終了しました。0.7.1 ではどちらも期待値を確認しました。2026-12-20 に、保守者の承認を得て、kirimasim の Issue #324 と #325 として出しました。この 2 つの書き方は、ここでは使っていません。

[dv.py の手引き](docs/guide/dv-py.ja.md)は、2 つの図とともに、各コマンドの中で起きることを説明します。呼ぶスクリプト、起動するツール、読み書きするファイル、各終了値の出どころです。2026-12-21 に保守者の求めで書きました。`dv.py` のコマンドを変えたら、同じコミットで手引きも変えます。

[チュートリアルの手順 10](docs/learn/00-run-template.ja.md#10-未達の場合がどのプロパティを破るかを調べる)は、2026-12-23 に保守者の求めで加えました。UNR が到達できる未達のカバーを 1 つ選び、入力、サンプル、破れるプロパティを調べ、反例を再生して Surfer で開きます。kirimasim-formal-tests の `73d3581` と Surfer 0.7.0 を使います。必要とするのはチュートリアルだけなので、同じ日の保守者の決定により、どちらも `tools.lock.json` には入れません。macOS arm64 で実行しました。保守者が同じ日に、2 つの波形の Surfer での表示を見て、正しいことを確かめました。

同じ日に保守者は、どの回路でもフォーマル検査を使えるようにする 3 段階のうち、最初の段階を認めました。`dv.py formal` と `scripts/mutate.py --formal` は、再生で確かめた反例ごとに、サンプルの表と Surfer 用のコマンドファイルを書きます（[手引き](docs/guide/formal-tools.ja.md#反例を読む)）。どちらも `scripts/replay.py` が作ります。次の段階は、複数のファイルからなる対象です。保守者の決定により、M9 の後に始めます。kirimasim-formal-tests は、検査器の試験集のまま残します。

この段階を始めました。保守者は 2026-12-23 に、[提案](docs/notes/formal-files-proposal.ja.md)の 7 つの質問のすべてでおすすめを選びました。提案には、段階 F1 から F4 があります。F1 は終わりました。できているものは次のとおりです。

- 対象のソースを 1 つのファイルにつなぐ `scripts/joined.py`。中のブロックの入力の仮定は、そこではアサーションになるので、それを破る親が分かる。`blocks.toml` に、キー `formal_wrapper` と `formal_assumed` が増えた（[手引き](docs/guide/formal-tools.ja.md#中に別のブロックを持つブロック)）。
- `tests/formal/` の小さな設計。わざと入れた 6 つの誤りを、`tests/formal/run.py` が見つける。検査 `formal` が実行する。
- kirimasim-formal-native の[ツールの不足](docs/notes/tool-gaps.ja.md) G26〜G29。保守者の了承を得て、2026-12-23 に同リポジトリの Issue #16〜#19 として提出した。

F1 のプッシュと F2 の開始は、保守者が同じ日に認めました。F1 は `d50ef08` としてプッシュし、ワークフロー [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51304349672) が合格しました。

F2 は終わりました。`cmd_dma_wr` は、中のブロックを持ったままフォーマルの対象になりました。自分のプロパティは 14、サンプル数は 12 です（[記録](docs/notes/formal-files-proposal.ja.md#段階-f2cmd_dma_wr)）。`b8bf7a3` で文を変えましたが、論理は同じです。このブロックに入れてある 4 つのバグのうち、3 つがプロパティを破ります。そこでの回帰は合格しました。シミュレーション 323 回と、117 項目のうち 114 で、シート `progress` の記録 `f2-1` です。F2 は `4fe1257` としてプッシュしました。保守者は同じ日に、シート `strategy` の `cmd_dma_wr` の行とリスク R-03 を、`ad67af4` の内容で承認しました。[RTL のレビュー](docs/reviews/rtl-2026-12-23.ja.md#cmd_dma_wr-を変えた後)と[届かなかったコードのレビュー](docs/reviews/code-2026-12-23.ja.md#cmd_dma_wr-を変えた後)の新しい行も受け入れました。フォーマルの対象を名指しする基準 C-10 には、F4 の後に、新しい対象をまとめて 1 回で足すと決め、F3 の開始を認めました。

F3 は終わりました。設計の全体 `cmd_dma_top` が、外側のモデル [cmd_dma_top_env.sv](tb/formal/cmd_dma_top_env.sv) に包まれて、フォーマルの対象になりました（[記録](docs/notes/formal-files-proposal.ja.md#段階-f3cmd_dma_top)）。24 サンプルで、中のブロックの契約 32 と、ポートのプロパティ 11 が成り立ちます。新しく 4 つのバグが、プロパティを名指しするようになりました。RTL、テスト、検証環境は変えていないので、回帰 `f2-1` の結果はそのまま使えます。F3 は、下に書いた文書と一緒に `6e0eed8` としてプッシュしました。その [CI の実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51335946563)で、検査は両方の OS で合格しています。同じ日に保守者が、シート `strategy` の `cmd_dma_top` の行を、`a134932` にコミットした内容で承認し、F4 の開始を認めました。

最後の段階 F4 も終わりました。`cmd_dma_rd` は、中のブロックを持ったままフォーマルの対象になりました。自分のプロパティは 15、サンプル数は 9 です（[記録](docs/notes/formal-files-proposal.ja.md#段階-f4cmd_dma_rd)）。`c171c3d` で文を変えましたが、論理は同じです。このブロックに入れてある 2 つのバグは、どちらもプロパティを破ります。`cmd_dma_top` の検査での契約は 36 になりました。フォーマルの 15 対象は、すべて合格します。そこでの回帰も合格しました。シミュレーション 323 回と、117 項目のうち 114 で、シート `progress` の記録 `f4-1` です。届かないコードの点は、前と同じです。保守者は同じ日に、シート `strategy` の `cmd_dma_rd` の行、リスク R-03、基準 C-10 を、`c37e2d6` の内容で承認しました。C-10 には、`cmd_dma_rd`、`cmd_dma_wr`、`cmd_dma_top` を足しています。[RTL のレビュー](docs/reviews/rtl-2026-12-23.ja.md#cmd_dma_rd-を変えた後)と[届かなかったコードのレビュー](docs/reviews/code-2026-12-23.ja.md#cmd_dma_rd-を変えた後)の新しい行も受け入れました。F4 は `6eb509c` としてプッシュし、そこでの [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51351484406)（両方の OS）とワークフロー [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51351484700) の実行で、検査は合格しています。

同じ日に、保守者の依頼で、文書に図を 15 種と、新しい表を足しました。`dv.py formal` と `dv.py unr` の流れ、ブロックの契約、講座の地図、[検査の種類](docs/FAQ.ja.md#どの種類の検査が要りますか)、[フォーマルの対象](docs/dut/overview.ja.md#フォーマルの検査が示すこと)がそれぞれ示すことなどです。図の一覧は [docs/README.ja.md](docs/README.ja.md#図) にあります。どの図も、日本語と英語の両方を描画して目で確かめました。フォーマルの 14 対象は、macOS arm64 でもう一度すべて合格しました。3 分でした。

WSL2 の別のセッションにも、同じときに同じ依頼がありました。そちらからは、足りなかったものだけを足しました。[変更した後にすること](docs/manual/USER_MANUAL.ja.md#変更した後にすること)の節、マニュアルの表 3 つ、FAQ の答え 2 つ、図 3 種です。手順、上限、ワークフローを変えたら、その表と図も見直します。図の中の文字とスクリプトを比べる検査はありません。

`bb9da14` の [CI の実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51311186153)では、ubuntu-24.04 で検査 `tests` が不合格になりました。`dv.py create` が、一時ディレクトリを作った瞬間に止める信号を受けると、それを残していたためです。`17963ac` で直し、テストも足しました。

2026-12-22 にシミュレータを [0.7.1](docs/notes/kirimasim-0.7.1.ja.md) に更新しました。`gaps` では従来失敗した 9 例が正常に動くことを検査します。進捗の 6 回目の記録 `full-071` には、機能回帰 94 回、証跡 7 項目、フォーマル 8 項目から得られた 53 項目の合格を記録しました。回帰のランナーは項目表の実時間の上限に従います。回避策を外す前に、使用するリリースで[残る制限](docs/notes/tool-gaps.ja.md)を確認してください。

M7 は終わりました。保守者は 2026-12-22 に開始を認め、同じ日に、証明書の検査器（AIGER、Certifaiger、Kissat）を依存として認めました。できているものは次のとおりです。

- `dv.py unr`（`scripts/unr.py`）。フォーマルの対象の届かなかった点を、kirimasim-unr に尋ねる。`unr/cmd_dma_log/` に、テストベンチとレジスタの条件がある。`dv.py assess --unr` も加えた。手順は[手引き](docs/guide/unr.ja.md)にある。
- 誰も数えていなかった場合のための、6 つのカバーグループと 6 つの cover。新しいテスト 11 本。テストは全部で 51 本になった。
- データとキューを、アドレス空間の全体に散らした。ほぼすべてのデータがいつも同じ 2 MiB にあったことを、届かなかったトグルが示していた。
- カバレッジの穴を埋めるための[プロンプト](docs/ai/PROMPT_HOLES.ja.md)とその試行、講座の 11 章、環境構築の手引きの段階 12。
- [記録](docs/notes/m7-coverage.ja.md)。111 回の実行と、アサーションと cover で判定する 10 項目、フォーマルで判定する 8 項目が合格した。項目は全部で 62。シート `progress` の記録 `m7-3` である。
- [届かなかった点のレビュー](docs/reviews/unr-2026-12-22.ja.md)。保守者は 2026-12-22 に、提案のある 6 つのまとまりを受け入れた。3 つは開いたままである。
- kirimasim-unr と kirimasim-formal の新しい[ツールの不足](docs/notes/tool-gaps.ja.md) 5 つ、G18 から G22。保守者の了解を得て 2026-12-22 に出した、kirimasim-unr の Issue #2 から #6 と、kirimasim-formal の #8 である。

M7 は、2026-12-22 に `ae02b45` として、2026-12-23 に `16c6d68` としてプッシュしました。その間のコミットには、M7 の質問から保守者が 2026-12-22 に選んだものが入っています。2 通りに読めた 2 つの場合について、設計の動作を書いた仕様書の 1.3 版（[記録](docs/notes/m7-coverage.ja.md#仕様書への質問)）、テスト `t_sq_wrap_4sq`、レビューの判断、計画のブックの C-06 と C-09 の数、計画 0.26 です。保守者は 2026-12-23 に、`e96c51d` の 1.3 版と、M7 と 1.3 版で変わった 2 つのブックの行のすべてを、`16c6d68` の内容で承認しました。18 の項目と 3 つの要件、計画のブックでは `strategy` の 9 行、C-06、C-09、R-12 です。1.3 版の 2 つの Word ファイルは、保守者が同じ日に Word で保存しました。取り出した文章は同じなので、承認はそのまま有効です。`16c6d68` の検査は、[CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51095577857) とワークフロー [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51095577871) の両方で合格しました。

M8 は終わりました。保守者は 2026-12-23 に開始を認めました。できているものは次のとおりです。

- 新しいテスト 40 本（全部で 91 本）、2 つのチェッカー、9 つのカバーグループ、NUM_SQ のそれぞれの正しい値のビルドと、拒まれるべき 2 つのビルド。これで、RTL の 3 つのレビューを除くすべての項目に、判定するものがある。
- `dv.py regress --tag nightly`。検証項目表のすべての行を新しいシードで動かし、1 つの要約、JUnit のファイル、Excel の報告を書く（`scripts/regression.py`）。ワークフロー `nightly.yml` と `kirimasim-main.yml` もある。
- `dv.py signoff`（`scripts/signoff.py`）。結果、基準、開いた点を[記録](docs/signoff/README.ja.md)にまとめる。判断は人がする。
- `dv.py figures`（`scripts/figures.py`）。報告書の数字を出典と比べる。状況の報告書の[プロンプト](docs/ai/PROMPT_REPORT.ja.md)と、その[試行](docs/notes/m8-trials.ja.md)もある。
- PORT-02、CLK-01、PAR-02 のレビューの[下書き](docs/reviews/rtl-2026-12-23.ja.md)、講座の第 12 章、環境構築の手引きの段階 13、ツールの不足 G23（保守者の了承を得て、2026-12-23 に kirimasim の Issue #345 として提出した）。
- [記録](docs/notes/m8-regression.ja.md)。`db035c2` での夜間回帰が、続けて 3 回、不合格なしで終わった（C-03）。その後の、表のシードでの回帰では、シミュレーション 323 回と、117 項目のうち 114 が合格した。シート `progress` の記録 `m8-2` である。残る 3 項目はレビューで、保守者が同じ日にその行を受け入れた。`scripts/mutate.py` は、40 のバグすべてを見つける。
- 題材の[サインオフ記録](docs/signoff/cmd_dma.ja.md)。サインオフは済んでいない。保守者は 2026-12-23 に、判断を空けたまま見本として残すと決めた。M8 の成果物は、これで足りる。C-17 をはじめとする[理由](docs/signoff/README.ja.md#例)は、そこにある。
- C-08 のための[届かなかったコードのレビュー](docs/reviews/code-2026-12-23.ja.md)。すべての行に判断がある。下書きで、テストの穴が見つかった。統計の上位ビットが PRDATA に出るまでの経路を、どの検査も見ていなかった。テスト `t_stat_wrap` がこの穴を閉じた。

それより前の夜間回帰では、6 つのテストとスコアボードに誤りが見つかり、設計の誤りはありませんでした。夜間回帰が不合格になったら、まず記録を見てください。それぞれをどう見つけたかを書いてあります。

M8 の最初の部分は、2026-12-23 に `6f8982f` としてプッシュしました。検査は、両方のシステムの [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51125158327) と、ワークフロー [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51125158296) で合格しました。このファイルだけを変えた `c7ac6c6` の[実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51133813842)では、GitHub に macOS のマシンの空きがなく、ubuntu-24.04 だけが合格しました。`nightly.yml` の最初の[実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51235899899)は、同じ日に `33d0495` で手動で始め、合格しました。シミュレーション 323 回と、117 項目のうち 114 が合格し、50 分かかりました。小さなブロックで届かなかった点は、すべて受け入れ済みのレビューにあります。`kirimasim-main.yml` の最初の[実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51998828306)は、2026-12-27 に `0d1e4fc` で動き、217 のジョブがすべて合格した後で不合格になりました。`cov-report` が、固定した版の kirimasim のソースしか受け付けなかったためです。同じ日に保守者が修正を認めたので、直しました。2 回目の[実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/52054164597)は、同じ日に `fae6a85` で手動で始め、固定した版ではない kirimasim で合格しました。シミュレーション 323 回と、117 項目のうち 107 が合格し、87 分かかりました（[計画の 17 節](docs/PLAN.ja.md#17-確認済みのこと2026-12-19-の試行)）。同じ日の保守者の了承により、これで M8 を閉じました。

M8 は、2026-12-23 に `63202a3` としてプッシュしました。保守者は同じ日に、M8 が変えた行を、そのコミットの内容で承認しました。52 項目と、計画のブックの C-06 です。また、C-06 と C-08 が 100 % を求めるのは、キュー 2 本のビルドだけだと決めました。2 つの行にそう書きました。保守者は、同じ日にその文を承認し、届かなかった点のレビューの最後の 2 行を受け入れました。

届かなかったコードのレビューの下書きは、2026-12-23 に `6e6f736` としてプッシュしました。その [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51195333582) は、両方のシステムで合格しました。保守者は同じ日に、「受け入れる」を提案した 16 行を受け入れ、テストを足すと決めました。このテストで変わった項目 STAT-04 は、保守者が同じ日に、`db035c2` の内容で承認しました。

2026-12-23 に、`tools/local_ci.py` のすべての検査が、WSL2 でも合格しました。x86-64 の Ubuntu 24.04.4 と、固定した版のツールを使いました（[計画](docs/PLAN.ja.md)の 17 節）。回帰の全体も、同じ日に WSL2 で、`ca32532` で合格しました。シミュレーション 323 回と、117 項目のうち 114 です。カバレッジは macOS と同じです。その前に、ほかの重い処理と並べて動かした回は、`t_sq_wrap_4sq` が制限時間の 25 分に達して合格しませんでした。16 コアなら `--jobs 10` のように、PC に余裕を残してください。

M9 は書き終えました。保守者は 2026-12-23 に、開始を認めました。できているものは次のとおりです。

- 作業用のディレクトリに作った [2 つ目の設計](docs/notes/m9-second-design.ja.md) `pkt_sum`。共有の部品の誤りが 6 つ見つかり、直した。新しい設計のためにスクリプトや共有のエージェントを変える必要は、もうない。
- テスト付きのエージェントのスケルトンを書く `scripts/new_agent.py`。
- [ADAPTING.ja.md](docs/ADAPTING.ja.md) と、環境構築の手引きの段階 14。
- 整えた README、FAQ と用語集のレビュー、すべての図の確認。
- [読者テスト](docs/notes/m9-reader-test.ja.md)。この作業を見ていない 4 つのセッションが、コース、マニュアル、ADAPTING.ja.md をたどった。117 か所の指摘があり、文書とスクリプトを直した。4 人目は、自分の設計 `evt_count` を作った。
- [変更履歴](CHANGELOG.ja.md)。版 0.0.0 が入っている。
- 新しい[ツールの不足](docs/notes/tool-gaps.ja.md) 2 つ。kirimasim-formal-native の G24 と、kirimasim の G25 である。保守者の了承を得て、2026-12-23 に kirimasim-formal-native の Issue #14 と kirimasim の Issue #349 として提出した。
- シート `progress` の回帰 `m9-1`。シミュレーション 323 回と、117 項目のうち 114 が合格した。M8 の後と同じである。スクリプトを最後に変えた後の `72e81ec` でも、同じ数になった。

M9 は、承認済みの検証項目表の行を 1 つ変えました。REG-REFUSED の To cover にある "a queue" が、"a copy of a register" になりました。生成する行は、どの設計にも合う必要があるためです。保守者は 2026-12-23 に、`784e6dd` の内容でこの行を承認しました。

M9 は、2026-12-23 に `5d3c40b` としてプッシュしました。`tools/local_ci.py` の 15 の検査は、このコミットの macOS arm64 ですべて合格しました。その [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51258485719) の ubuntu-24.04 と、ワークフロー [formal](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51258485707) は合格しています。macOS の分は、プレリリースをプッシュするまでに、GitHub のマシンが空きませんでした。

保守者の 2026-12-23 の依頼で、版 0.0.0 を[プレリリース](https://github.com/kurochan001/kirimasim-uvm-template/releases/tag/v0.0.0)として公開しました。タグは `7a97d85` に付けた `v0.0.0` です。検査は、その [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51267790132) で両方のシステムに合格しました。macOS は 2 回目の実行での合格です。1 回目は GitHub のマシンが空かず、最初のステップの前に取り消されました。

2026-12-26 に、保守者が、DDR メモリコントローラを題材にした計画を依頼しました。[提案](docs/ddr/PLAN.ja.md)には、D0 から D10 の段階と、8 つの[質問](docs/ddr/PLAN.ja.md#保守者への質問)があります。このリポジトリの外での試行にもとづくもので、マイルストーンは変えません。2026-12-27 に、保守者が 8 つの質問のすべてにおすすめの答えを選び、段階 D0 と D1 の開始を了承しました。案件は、専用のリポジトリ `kirimasim-uvm-ddr` で進めています。このリポジトリは今は非公開で、計画の第 2 版があります。ここにある提案は、書いたときのまま、第 1 版として残します。

2026-12-27 に、保守者が [issue 1](https://github.com/kurochan001/kirimasim-uvm-template/issues/1) の実施を認めました。`dv.py regress --wave-rerun` は、シミュレーションの不合格のジョブをもう一度実行し、その波形を書きます（[マニュアル](docs/manual/USER_MANUAL.ja.md#不合格の波形を残す)）。1 回目の結果が残り、まとめに波形の場所が載ります。そのために、検証項目表のシート `defaults` に項目 `wave_arg` を加えました。承認のある行は変えていません。最初の試行には UVM 2020.3.1 を使いました。2026-12-31 に macOS と固定版の UVM 2020.3.2 で [計画の 17 節](docs/PLAN.ja.md#17-確認済みのこと2026-12-19-の試行)の `smoke` の試行を繰り返し、初回の集計が変わらず、不合格 9 件の波形が残ることを確認しました。ワークフローは、このオプションを使いません。

同じ日に、保守者の了承を得て、シミュレータを [0.7.4](docs/notes/kirimasim-0.7.4.ja.md) に移しました。検査 `gaps` は、14 の例を動くもの、2 つの例を拒否されるものとして扱います。Linux と UVM 2020.3.1 で、323 回のシミュレーションと、アサーションと cover で判定する 27 項目が合格し、カバレッジは前と同じでした。残っていることは、記録の[最後の節](docs/notes/kirimasim-0.7.4.ja.md#未確認)にあります。最初に確かめるのは、第 7 章と第 8 章の表です。固定版の UVM があるマシンが要ります。

## 最初の作業

1. [AGENTS.md](AGENTS.ja.md) と[計画](docs/PLAN.ja.md)の全体を読みます。
2. M1a を閉じます。残っているのは、Word が保存した小さなファイルだけです。
   - Word が保存した小さなファイルを取り出しの試験に加え、計画の 18 節からその行を消す。
   - Word のファイルを変えるたびに、`dv.py vplan extract docs/dut/cmd_dma_spec.docx` と `tools/local_ci.py` を動かす。`content` の検査は、人の名前が入った Word ファイルを拒否する。
   保守者が求めた変更は、日英両方の Word ファイルに入れます。レジスタに関わるときは、レジスタ記述にも入れます。`tests/docx_writer.py` でファイルを作り直してはいけません。
3. 検証項目表を正しく保ちます。Excel は、保存した人の名前をファイルに書き込みます。検査 `content` は、そのようなファイルを拒否します。ファイルのバイト列も変わるので、`dv.py vplan sources` をもう一度動かす必要があります。
   はっきりした言葉がないまま、保守者の代わりにレビュー、レビュー日、回答、回答者の欄を埋めてはいけません。承認の後に変えた行には、新しい承認が要ります。ブックに書き込むのは、Excel で閉じられているときだけにします。
   ブックを変えるたびに `dv.py vplan check` と `dv.py vplan export` を動かし、3 つのファイルを一緒にコミットします。
4. 計画のブックを正しく保ちます。承認の後に変わった行には、新しい承認が要ります。計画のブックを変えるたびに `dv.py vplan check` と `dv.py vplan export` を動かし、TOML の写しと一緒にコミットします。検証項目表や仕様書を変えた後は、先に `dv.py vplan sources` を動かします。RTL を変えた後は、`mutants/` のパッチがまだ当たることを確かめます。当たらないものは `scripts/mutate.py` が拒否します。
5. M3b を閉じます。M9 はプッシュしたので、いつでもできます。保守者は 1 回、「Use this template」で作ったリポジトリで README の手順を試します。
   新しいファイルには、`init/files.toml` の行が要ります。題材のファイルは分類 `example` に入れます。共通のファイルがそれを必要としてはいけません。
6. M8 の実行を見守ります。`kirimasim-main.yml` は、2026-12-27 から GitHub で合格しています。これが M8 で最後に残っていた点でした。このワークフローか夜間回帰が不合格になったら、先にそれを見ます。
   テストか環境か RTL を変えたら、回帰の全体をもう一度動かします。`dv.py regress --tag functional --evidence --formal` の後に `dv.py vplan progress` です。フォーマルの検査と同時に、ほかのものを動かしてはいけません。
7. M9 を閉じます。下にある、保守者を待つ点を済ませ、その後で版 0.1.0 を用意します。プレリリース 0.0.0 の依頼は、0.1.0 の了承ではありません。保守者の了承なしに、タグを付けたり公開したりしてはいけません。
8. 複数のファイルでできたフォーマルの対象は、[段階](docs/notes/formal-files-proposal.ja.md#段階) F1 から F4 まで終わりました。`cmd_dma_fetch` のように対象を増やすときは、先に提案が要ります。
9. 連携は、その[計画](docs/integration/PLAN.ja.md)のとおりに進めます。U0 から U3 は完了で、U4 から U9 は、それぞれ先に提案が要ります。オプション、コード、JSON の項目を変えるときは、コマンド、スキーマ、サンプル、試験、`docs/integration/` の日英の文書を一緒に変えます。意味を変えるなら、取り決めの第 2 版が要ります。
10. [DDR の案件](docs/ddr/PLAN.ja.md)の作業は、ここでは行いません。専用のリポジトリがあります。それが公開されたら、保守者の了承を得て、ここの提案をそのリポジトリへの案内に置き換えます。

## ツールの入手先

- kirimasim：0.7.4 のリリースアーカイブ（Linux x86-64 は glibc 2.38 以降、macOS arm64）。kirimasim の USER_MANUAL の「Build and version」と「Use a release in CI」を見ます。`--tier=native` には C++20 のコンパイラが要ります。
- UVM 2020.3.2：Accellera の公式の配布元。SHA-256 は kirimasim-uvm-tests の `third_party/uvm.lock` に記録されています。アーカイブをその値と比べ、値の出どころを記録します。
- kirimasim-regress、kirimasim-unr、kirimasim-formal、kirimasim-formal-native：このリポジトリの外に、`tools.lock.json` のコミットで clone し、各 README に従います。kirimasim-unr は M0（小さな試しのブロックでの `scan`）、kirimasim-regress は M1b（`plan validate` と `plan export`）、2 つの検査器は M2 の実験から使います。kirimasim-formal に要るものは、[記録](docs/notes/m2-formal.ja.md#kirimasim-formal-に要るもの)にあります。
- M1 では、仕様書を手で編集するための Word か LibreOffice と、M1b と M1c の試行（計画の 6.5 節と 5.2 節）のための AI アシスタントを使います。どちらも、その材料、空のブック、プロンプトだけを見せた新しいセッションで行います。後のマイルストーンでも、2.1 節のほかの作業を同じように試し、`docs/ai/TRIALS.md` に記録します。リポジトリのどこからも AI のサービスは呼びません。
- 固定したタグの kirimasim のソース（このリポジトリの外に clone）：`tools/merge_coverage.py` はリリースのアーカイブに入っていません。

## 保守者への質問

- M9 の終わりまでに、取り出しの試験のため、Word 自身で保存した小さなファイル。相互参照と、表の中の表。
- 版 0.1.0 の了承。
- APB と AXI4 のエージェントのアサーションを、人が Arm の規格の本文と比べること（計画の 18 節）。保守者は 2026-12-23 に、版 0.1.0 の後にすると決めた。
- 評価の部分を、独立したリポジトリにするか（計画の 5.1 節）。別の設計でも、コードを変えずに使えた。
- どの新しい依存を認めるか（使う直前に 1 つずつ）。

## 未確認のこと

計画の 18 節に、未確認のことと、確かめ方と時期があります。確かめたら、このファイルも更新します。
