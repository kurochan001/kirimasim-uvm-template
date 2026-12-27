# dv.py の仕組み

[English](dv-py.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

確認した版：kirimasim 0.7.1、kirimasim-regress ee3f6afd4d00。

[`scripts/dv.py`](../../scripts/dv.py) は、このリポジトリのただ 1 つの[実行の入口](../GLOSSARY.ja.md#entry-point)です。どの作業も `python3 scripts/dv.py <コマンド>` で始めます。この手引きは、コマンドの裏で何が起きるかを示します。どのスクリプトが仕事をし、どのツールを起動し、どのファイルを読み書きし、[終了値](../GLOSSARY.ja.md#exit-code)が何を意味するかです。メッセージの意味を知りたいとき、コマンドを変えたり足したりする前に読んでください。作業をするだけなら[ユーザーマニュアル](../manual/USER_MANUAL.ja.md#コマンドの一覧)のほうが短く、ファイルの形式は[リファレンス](../manual/REFERENCE.ja.md)にあります。

## 要点

- `dv.py` は、コマンド行を読み、ファイルを見つけ、仕事をするスクリプトを呼び、結果を表示して終了値を返します。仕事そのものは `scripts/` のほかのスクリプトにあります。`dv.py` の中にすべてを書いてあるのは `doctor` と `fetch-uvm` だけです。
- Python 3.11 以降と、その標準ライブラリで動きます。ブックを読み書きするコマンドは openpyxl も使います。openpyxl は、そのようなコマンドを実行したときに初めて読み込みます。
- ツールはすべて `scripts/toolchain.py` が探します。そのため、どのスクリプトもツールの場所について同じ答えを使います。
- ツールがないことを合格とは扱いません。それが要る部分は[実行しない](../GLOSSARY.ja.md#not-run)ことになり、コマンドは終了値 3 で終わって、何がないかを示します。
- リポジトリの先頭で実行します。既定のパスの一部は、いまのディレクトリからのパスです。

## 部品

![dv.py：コマンド、仕事をするスクリプト、起動するツール](../diagrams/dv_py_parts.ja.svg)

コマンドは、どれも `dv.py` の 1 つの関数です。その関数が 2 列目のスクリプトを呼び、スクリプトが 3 列目のツールを起動します。どのコマンドにも `--help` があり、いまあるコマンドは `dv.py --help` が一覧にします。

| コマンド | `dv.py` の関数 | 主なスクリプト | ツール | 書くもの |
| --- | --- | --- | --- | --- |
| `init` | `run_init` | `init.py`、`project.py` | Git | `--apply` を付けると、この複製を案件のファイルにする |
| `create` | `run_create` | `create.py`、`init.py` | Git | `--apply` を付けると、新しいディレクトリ |
| `doctor` | `doctor` | `toolchain.py` | `tools.lock.json` の各ツール。版を問い合わせる | なし |
| `fetch-uvm` | `fetch_uvm` | `toolchain.py` | ネットワーク、または `--archive` のファイル | `third_party/uvm/2020.3.2/` |
| `vplan extract` | `vplan_extract` | `vplan.py` | - | `vplan/spec.txt`、`vplan/spec.json` |
| `vplan template` | `vplan_template` | `items.py`、`plan.py` | openpyxl。検証項目表の `--check` には kirimasim-regress も | 新しいブック |
| `vplan registers` | `vplan_registers` | `items.py`、`gen_regs.py` | openpyxl | 検証項目表のレジスタの行 |
| `vplan check` | `vplan_check`、`plan_checked` | `items_check.py`、`plan_check.py`、`sim.py`、`formal.py` | openpyxl、kirimasim-regress | なし |
| `vplan diff` | `vplan_diff` | `vplan.py`、`items_check.py` | openpyxl | `--mark` を付けると、行の Status とシート `about` |
| `vplan export` | `vplan_export`、`plan_export` | `copies.py` | openpyxl、kirimasim-regress | `vplan/` の TOML の写し |
| `vplan restore` | `vplan_restore` | `copies.py` | openpyxl | 新しいブック |
| `vplan sources` | `plan_sources` | `plan.py` | openpyxl | 計画のシート `overview` と `environment` |
| `vplan assess` | `plan_assess` | `plan.py` | openpyxl | 計画のシート `strategy` の候補 |
| `vplan progress` | `plan_progress` | `progress.py` | openpyxl、kirimasim-regress | シート `progress` の 1 行 |
| `assess` | `run_assess` | `assess.py`、`formal.py`、`unr.py` | kirimasim。2 つのフォーマル検査器があればそれも | `work/assess/assess.json`、`assess.md` |
| `formal` | `run_formal` | `formal.py`、`joined.py`、`replay.py` | kirimasim、kirimasim-formal-native、kirimasim-formal | 新しいディレクトリに `formal.json` と検査器のファイル |
| `unr` | `run_unr` | `unr.py`、`cov_report.py`、`formal.py` | kirimasim、kirimasim-unr、2 つのフォーマル検査器。証明書の検査器があればそれも | 新しいディレクトリに `unr.json`、`unr.md` と kirimasim-unr のファイル |
| `build` | `run_build` | `sim.py` | kirimasim、UVM、C++ コンパイラ | `work/build/` |
| `sim` | `run_sim` | `sim.py`、`verdict.py`、`perf.py` | kirimasim、UVM、C++ コンパイラ | `work/sim/<テスト>-<シード>/` |
| `cov-report` | `run_cov_report` | `cov_report.py` | kirimasim のソース | `work/coverage/` |
| `perf` | `run_perf` | `perf.py` | - | なし |
| `figures` | `run_figures` | `figures.py`。Word の報告書では `vplan.py` も | - | なし |
| `signoff` | `run_signoff` | `signoff.py`、`regression.py`、`items_check.py`、`plan_check.py` | openpyxl、kirimasim-regress | 記録。日英をそろえる案件では日本語版も |
| `regress` | `run_regress` | `sim.py`、`cov_report.py`、`regression.py` | openpyxl、kirimasim-regress と、`sim` と `cov-report` のツール。`--formal` ではフォーマル検査器も | 新しいディレクトリ |

<!-- run -->
```sh
python3 scripts/dv.py --help
```

## コマンドが通る道

![1 つのコマンドが dv.py を通る道と、終わるときの終了値](../diagrams/dv_py_life.ja.svg)

1. `dv.py` は、ほかのスクリプトを読み込む前に Python の版を調べます。古い Python では終了値 1 で止まります。`create` は終了値 3 で止まり、コード `TOOL_MISSING` を返します。`--json` があれば JSON で返します。
2. `scripts/` のスクリプトを読み込みます。スクリプトは `dv.py` と同じディレクトリにあるので、Python はそれを見つけられます。`create` のときは、テンプレートを元のまま保つため、Python はキャッシュのファイルを書きません。
3. `create` は `create.py` に独自の解析を持ちます。これを呼ぶプログラムが、コマンド行の誤りも含めて、すべての答えを JSON で受け取れるようにするためです（[その約束](../integration/create-json.ja.md)）。ほかのコマンドは次へ進みます。
4. `argparse` がコマンド行を読みます。誤りがあれば、終了値 2 で終わり、コマンドの使い方を表示します。
5. `main()` がコマンドの関数を呼びます。関数が終了値を返します。
6. 先へ進めないスクリプトは例外を出し、`main()` がそれをメッセージと終了値に変えます。

### 終了値

| 値 | 意味 | どこから来るか |
| --- | --- | --- |
| 0 | 終わった。問題はない | 関数の戻り値 |
| 1 | 問題がある。不合格のテスト、ブックのエラー、食い違うファイル、ないファイルなど | 戻り値、または例外 `ToolError` か `SpecError`。古すぎる Python も |
| 2 | コマンド行が間違っている | `argparse`。`create` では、オプション、名前、著作権の行、パスの誤り |
| 3 | ツールがないため、一部を実行しなかった。合格ではない | 例外 `NotRun`。`vplan check` は、kirimasim-regress がないときやレジスタを比べなかったときにも返す |
| 4 | 調べるものがない。キー `formal` を持つブロックがない | `dv.py formal` だけ。`tools/local_ci.py` は `none` と表示する |

`vplan check` と `vplan export` は、検証項目表と計画を 1 度に扱います。その終了値は 2 つのうち悪いほうです。どちらかに問題があれば 1、そうでなければ大きいほうの値です。kirimasim-regress が検証項目表を受け付けないとき、`export` は写しを 1 つも書きません。

### メッセージ

| メッセージの始まり | 意味 |
| --- | --- |
| `dv.py: not run:` | ツールがない。行の残りが、どれがないか、どう入れるかを示す。終了値 3 |
| `dv.py:` | スクリプトが知っている問題。ファイルがない、食い違うなど。終了値 1 |
| `usage: dv.py` | コマンド行が間違っている。終了値 2 |
| `dv.py create:` | `create` の答え。`OUTPUT_ALREADY_EXISTS` のようなコードが付く |
| `Traceback` | どのスクリプトも予期しなかったエラー。スクリプトのバグなので、コマンドとその出力を添えて報告する |

たとえば UVM がないと、`dv.py sim --test t_smoke` は終了値 3 で終わります。

```text
dv.py: not run: the UVM release is not here: run dv.py fetch-uvm
```

## ツールの見つけ方

ツールは、どのスクリプトのためにも `scripts/toolchain.py` が探します。`doctor` は、見つけたものを [tools.lock.json](../../tools.lock.json) の[固定した版](../GLOSSARY.ja.md#pinned-version)と比べます。

| ツール | 探し方 | ないとき |
| --- | --- | --- |
| kirimasim | `KIRIMASIM`。なければ `PATH` の `kirimasim` | それが要る各コマンドで `NotRun` |
| UVM | `UVM_HOME`。なければ `third_party/uvm/2020.3.2/`。どちらも `src/uvm_pkg.sv` があるとき | `NotRun`。`dv.py fetch-uvm` を実行する |
| kirimasim-regress、kirimasim-unr、フォーマル検査器、kirimasim のソース | `KIRIMA_TOOLS` の下にある、同じ名前のディレクトリ | `NotRun`。`KIRIMA_TOOLS` を設定する |
| 証明書の検査器 | `PROOF_TOOLS`。なければ `KIRIMA_TOOLS` の下の `proof-tools`。5 つのプログラムがすべてあるとき | `unr` は証明を試さず、その旨を表示する |
| C++ コンパイラ | `CXX`。なければ `c++` | `NotRun`。DPI-C のライブラリをビルドできない |
| openpyxl | 初めてブックを開くときの import。`regress` は、ビルドの前に試す | `NotRun`。入れるためのコマンドを示す |

kirimasim-regress はパッケージとしては入れません。`toolchain.run_regress` が、そのクローンから `python -m kirimasim_regress` として、`dv.py` と同じ Python で起動します。そのとき、クローンの `src/` を `PYTHONPATH` に置きます。`cov-report` は、kirimasim のソースにある `tools/merge_coverage.py` を実行します。受け付けるソースは、`tools.lock.json` のコミットか、使っているシミュレータのコミットのものだけです。

## パス

既定のパスのうち、いくつかはどこから実行してもリポジトリの先頭の下に決まっています。残りはいまのディレクトリの下のパスです。そのため `dv.py` はリポジトリの先頭で実行します。

| リポジトリの先頭の下に決まっているもの | いまのディレクトリの下のもの |
| --- | --- |
| `tools.lock.json`、`third_party/uvm/` | `vplan/`。検証項目表と計画をここで探す |
| `tb/sim.toml`（`--file`）、`work/build/` | `vplan/spec.json`（`--spec`）、`vplan extract --out` の `vplan/` |
| `docs/strategy/blocks.toml`（`--blocks`） | `work/assess/`（`assess --out`）と、`vplan assess` が読む `work/assess/assess.json` |
| `work/sim/<テスト>-<シード>/`（`sim --out`） | `work/coverage/`（`cov-report --out`） |

ほかのディレクトリから実行すると、ブックが見つかりません。

```text
dv.py: vplan/ has 0 files *_items.xlsx. Name the item table with --workbook
```

ほかの人のために書くファイルには、元のファイルを、リポジトリの先頭からのパスで書きます。リポジトリの外にあるときは名前だけを書きます。こうして、1 台の機械だけのパスがコミットするファイルに入らないようにしています。

## グループごとのコマンド

### リポジトリを始める

- `doctor` は、各ツールにその版、またはクローンのコミットを問い合わせ、`tools.lock.json` と比べます。UVM は、全ファイルにわたる 1 つの SHA-256 で比べます。一部の作業だけに要るツールは、なくても構いません。それは `not found` か `not in KIRIMA_TOOLS` と表示し、終了値を 1 にするのは `DIFFERS` と `MISSING` だけです。出力は[ユーザーマニュアル](../manual/USER_MANUAL.ja.md#版を確かめる)にあります。
- `fetch-uvm` は、`tools.lock.json` のアーカイブをダウンロードするか、`--archive` のファイルを使い、その SHA-256 を確かめます。アーカイブを置き場所の隣の一時ディレクトリに展開し、展開したファイル全体の SHA-256 を確かめてから、初めてディレクトリに名前を付けます。途中で失敗しても、ライブラリが半分だけ残ることはありません。置き場所に正しいファイルがすでにあれば、何もしません。違うファイルがあれば、何も変えずに断ります。
- `init` と `create` は案件を作ります。`init` はこのテンプレートの複製を変え、`create` はテンプレートの最後のコミットから新しいディレクトリを書きます。どちらも、することを表示するだけで、書くのは `--apply` を付けたときだけです。手順は[ユーザーマニュアル](../manual/USER_MANUAL.ja.md#複製から案件を作る)にあります。案件には `scripts/init.py` も `scripts/create.py` もないので、どちらのコマンドも断ります。

### ブック

`dv.py vplan` のコマンドは、[検証項目](../GLOSSARY.ja.md#verification-item)の表と計画を管理します。`--workbook` と `--plan` がなければ、`vplan/*_items.xlsx` のただ 1 つのファイルと、`vplan/*_plan.xlsx` のただ 1 つのファイルを使います。どちらかが 2 つあれば、コマンドは止まって名前を求めます。計画がなければ、`check` と `export` は検証項目表だけを調べ、`sources`、`assess`、`progress` は断ります。

| 段階 | 読むもの | 書くもの | kirimasim-regress への問い合わせ |
| --- | --- | --- | --- |
| `extract <docx>` | Word の仕様書 | `spec.txt` と `spec.json`。`--check` では何も書かない | - |
| `template` | - | 空のブック。すでにあるファイルは断る | 検証項目表の `--check` で `plan validate` |
| `registers` | `spec.json`、レジスタの記述 | レジスタの行と、シート `about` の元のファイル | - |
| `check` | ブック、`spec.json`、Word のファイル、`tb/sim.toml`、`blocks.toml`、`tools.lock.json` | なし | `plan validate` |
| `diff <docx>` | `spec.json`、新しい Word のファイル、検証項目表 | `--mark` を付けると、Status `changed` | - |
| `export` | ブック | `<名前>_items.sheets.toml`、`<名前>_items.toml`、`<名前>_plan.toml` | `plan export`。`--check` では `plan check` |
| `restore <写し>` | TOML の写し | 新しいブック | - |
| `sources` | `spec.json`、検証項目表、`tools.lock.json` | シート `overview` と `environment` | - |
| `assess` | `work/assess/assess.json` | シート `strategy` の候補と未確定の事実 | - |
| `progress <ディレクトリ>` | 回帰の出力と、カバレッジのまとめ | シート `progress` の 1 行 | `report` |

`check` は、ブックを、仕様書の文章、`tb/sim.toml` のテストとビルドの名前、`blocks.toml` のフォーマルの対象と、そのプロパティのラベルと比べます。シート `about` が、取り出した文章と違う版の仕様書を指していれば、それも誤りとします。`export` は、検証項目表の写しを 2 つ書きます。`<名前>_items.toml` は kirimasim-regress が実行のために書くもの、`<名前>_items.sheets.toml` は git と `restore` のための全シートの写しです。各段階をいつ実行するかは、[検証項目表の手引き](vplan.ja.md)と[ユーザーマニュアル](../manual/USER_MANUAL.ja.md#検証項目表を管理する)にあります。

### ブロックの事実

- `assess` は、`blocks.toml` の各ブロックを `kirimasim inspect` で読み、事実と手段の候補を書きます。2 つのフォーマル検査器があれば、各ブロックを受け付けるかどうかも尋ねます。なければ、その事実は `not_run` のままで、コマンドは 0 で終わります。ただし `--max-depth` で検査器を求めたときは別です。終了値 1 は、kirimasim がブロックのポートを返さなかったことを意味します。`--unr` を付けると、`dv.py unr --coverage` のディレクトリから、取りこぼした cover と kirimasim-unr の答えを取り込みます。
- `formal` は、各フォーマルの対象を 2 つの検査器に渡し、答えを比べ、反例をそれぞれ kirimasim で再生します（`replay.py`）。検査器が受け取るのは 1 つのファイルです。そこで、中に別のブロックを持つブロックのソースは、`kirimasim inspect` でインスタンスの名前を調べてから、`joined.py` が `<out>/<対象>/made/design.sv` につなぎます。再生で確かめた反例ごとに、サンプルの表（`counterexample.txt`）と、波形ビューア Surfer 用のコマンドファイル（`view.sucl`）を波形の隣に書き、いちばん短い表を表示します。Surfer は起動しません。kirimasim-regress が読む `formal.json` を書きます。`--out` には新しいディレクトリを指定します。結果の読み方は[フォーマル検査器の手引き](formal-tools.ja.md)にあります。
- `unr` は、どの実行も届かなかった各フォーマルの対象の cover と、`unr/<ブロック>/toggles.toml` のトグルについて、kirimasim-unr に尋ねます。ブロックごとに `kirimasim inspect` でポートを読み、何もしないテストベンチを書き（`unr/<ブロック>/tb.sv` があればそれを使い）、ブロックをシミュレーションし、計画 `plan.json` を書いて、クローンから `python -m kirimasim_unr analyze` を起動します。決まらなかった答えはエラーにしません。終了値 1 は、計画が断られたか、カバレッジにそのブロックがないか、使えない答えがあることを意味します。答えの読み方は[どのテストも届かなかった点の手引き](unr.ja.md)にあります。

### 実行

- `build` は、`tb/sim.toml` の各テストベンチを、DPI-C のライブラリとともに[保存 SIR](../GLOSSARY.ja.md#saved-sir) として一度ビルドします。ソース、オプション、ツールのダイジェストを隣に置くので、入力が変わったビルドは作り直します。
- `sim` は、1 つのテストを 1 つのシードでそのビルドの上で実行し、判定します。ビルドがないか古ければ、先に作ります。実行のディレクトリには、ログと結果のファイルと、`--cov` と `--waves` を付けたときはカバレッジと波形が入ります（[実行のファイル](../manual/REFERENCE.ja.md#実行のファイル)）。
- `cov-report` は、渡したディレクトリの下にある、合格した実行のカバレッジを足し合わせ、どのビルドのどの実行も届かなかった点を並べます。
- `perf` は、実行の性能モニタが測った値を表示します。
- `regress` は[回帰](../GLOSSARY.ja.md#regression)を実行します。その図は[ユーザーマニュアル](../manual/USER_MANUAL.ja.md#回帰を実行する)にあります。
  1. すでにある `--out`、検証項目表と違う TOML の写し（`plan check`）、どの行にもないタグ、`wave_arg` のない表での `--wave-rerun` を断ります。
  2. `--tag nightly` のときは、先に 2 つの検査器を探し、マスターシードを引きます。`--master-seed` を使うと、どのタグでも指定できます。
  3. 選んだ行に要るテストベンチを、カバレッジ付きでビルドします。
  4. kirimasim-regress が、`--tag` のタグを持つテストを `<out>/sim` に実行します。実行ごとに `regress/runners/` の[ランナー](../GLOSSARY.ja.md#runner)を起動し、ランナーが `sim.py` を呼びます。回帰ツールが環境変数 `KIRIMASIM_REGRESS_JOB` を付けたジョブでは、項目表の `timeout` が実時間の上限です。ランナーに `--timeout` を明示した場合だけ、シミュレータにも別の上限を設けます。`--wave-rerun` を付けると、kirimasim-regress は、不合格のジョブを、検証項目表の `wave_arg` の語（`--waves`）をコマンドの後ろに足して、もう一度起動します。結果のファイルには 2 回分の行が並び、2 回目の行にはキー `wave` の印が付きます。
  5. `cov-report` が、それらのカバレッジを `<out>/coverage` に足し合わせます。`results.jsonl` に `wave` の印がある実行は除きます。
  6. `--evidence` を付けると、kirimasim-regress が、アサーションとカバーに基づく項目を `<out>/evidence` に判定します。ランナーは足し合わせたカバレッジを読みます。
  7. `--formal` を付けると、フォーマルの対象に基づく項目を `<out>/formal` に判定します。検査器の答えは与えられた時間で変わるので、これは最後に、1 つずつ実行します。
  8. kirimasim-regress が段階ごとに `report.xlsx` を書き、`regression.py` がすべての段階を `summary.json`、`summary.md`、`junit.xml` にまとめます（[形式](../manual/REFERENCE.ja.md#回帰のまとめ)）。ジョブごとに 1 回目だけを数え、2 回目は不合格の下に載せます。
  9. どれかの段階が失敗すれば、終了値は 1 です。
- `signoff` は、回帰のまとめ、夜間回帰のまとめ、`mutants.json`、2 つのブック、`docs/reviews/` の表を読み、[サインオフ記録](../signoff/README.ja.md)を書きます。何も実行し直さず、判断は人に任せます。
- `figures` は、報告書の数字を出典のファイルと比べます（[形式](../manual/REFERENCE.ja.md#報告書の数字)）。

## コマンドからコマンドへ渡るファイル

| ファイル | 書くもの | 読むもの |
| --- | --- | --- |
| `vplan/spec.json` | `vplan extract` | `vplan registers`、`check`、`diff`、`sources` |
| `vplan/<名前>_items.xlsx` | 人、アシスタント、`vplan template`、`registers`、`diff --mark`、`restore` | `vplan` のすべての段階、`regress` |
| `vplan/<名前>_items.toml` | `vplan export` | kirimasim-regress を通して `regress` |
| `vplan/<名前>_plan.xlsx` | 人、アシスタント、`vplan template`、`sources`、`assess`、`progress` | `vplan check`、`export` |
| `work/assess/assess.json` | `assess` | `vplan assess` |
| `work/sim/<テスト>-<シード>/run.json` | `sim` | `cov-report`。`perf` は隣の `perf.json` を読む |
| `<out>/sim`、`<out>/evidence`、`<out>/formal` | `regress` | `vplan progress` |
| カバレッジのディレクトリの `summary.json` | `cov-report`、`regress` | `vplan progress --coverage`、`--evidence` のランナー、`unr --coverage` |
| 回帰の `<out>/summary.json` | `regress` | `signoff`、`figures` |
| `<out>/mutants.json` | `mutate.py` | `signoff` |
| `<out>/unr.json` | `unr` | `assess --unr` |

そのため、検証項目表を変えたら、次の回帰の前に `vplan export` を実行します。`regress` は古い写しを断ります。作業全体の順序は、[環境構築の手引き](building.ja.md#段階の一覧)にあります。

## コマンドを変える、足す

1. 仕事は `dv.py` ではなく `scripts/` のスクリプトに書き、先頭にライセンスの 2 行を置きます。そうすれば、`tests/` の単体テストがコマンド行なしで呼べます。
2. 終了値を返す関数 `run_<名前>` を `dv.py` に足します。0、1、または一部を実行しなかったときの 3 です。
3. ツールがなければ `NotRun`、そのほかの問題には `ToolError` を出します。予期した問題で traceback を表示しないようにします。
4. ツールは `toolchain.py` で探します。起動は引数のリストで行い、シェルを通しません。
5. `main()` にコマンドの解析を足し、各オプションに説明を付けます。関数の呼び出しは、`options.step` を読む行より前に置きます。`step` を持つのは `vplan` のコマンドだけだからです。
6. コマンドがいまのディレクトリを扱うのでなければ、既定のパスは `toolchain.ROOT` の下にします。
7. コマンドを、`dv.py` の docstring、[ユーザーマニュアル](../manual/USER_MANUAL.ja.md#コマンドの一覧)、この手引きに、両方の言語で足します。新しいファイルには `init/files.toml` の行が要ります。[計画](../PLAN.ja.md#12-実行の入口とディレクトリ構成)の 12 節にコマンドの一覧があります。そこを変えるには、保守者の承認が要ります。
8. push の前に `python3 tools/local_ci.py` を実行します。

## 確認したこと

2026-12-21 に、Linux x86-64、Python 3.13、kirimasim 0.7.0、固定したコミットの kirimasim-regress で、UVM とフォーマル検査器なしに次を実行しました。

- `dv.py --help` と各コマンドのヘルプ。ここのオプションはそこから取りました。
- `doctor`。UVM を `MISSING` と報告し、終了値は 1 でした。
- `vplan check`、`vplan export --check`、`vplan extract docs/dut/cmd_dma_spec.docx --check`。どれも終了値 0 でした。
- `assess --block cmd_dma_cq`。終了値 0 で、検査器の事実は除かれました。
- `sim`、`regress`、`formal`。どれも終了値 3 で、ないものを示すメッセージが出ました。
- 間違ったコマンド行は終了値 2、ほかのディレクトリからの `vplan check` は終了値 1 でした。

[0.7.4 の確認](../notes/kirimasim-0.7.4.ja.md)では UVM を使いました。CI は Ubuntu と macOS でシミュレーションを行います。別のワークフロー Formal が Ubuntu で 2 つの検査器を実行します。導入時の結果は [M4](../notes/m4-environment.ja.md)、[M5](../notes/m5-performance.ja.md)、[M6](../notes/m6-formal.ja.md) にあります。
