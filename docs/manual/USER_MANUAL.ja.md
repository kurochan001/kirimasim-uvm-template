# ユーザーマニュアル

[English](USER_MANUAL.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

確認した版：kirimasim 0.7.1、UVM 2020.3.2。

このマニュアルは、新しい案件の作成からサインオフの記録まで、すべてのコマンドを扱います。数字と、`t_smoke` のようなテストの名前は、題材 `cmd_dma` のものです。テンプレートから作った案件では、自分のものに読み替えてください。オプションの一覧は、コマンドに `--help` を付けると出ます。ここでは、よく使うものを説明します。

クローン直後に題材を動かす場合は、[git clone から始めるチュートリアル](../learn/00-run-template.ja.md)で必要なツールを順に用意できます。

## コマンドの一覧

どのコマンドも、リポジトリの先頭で実行します。「要るもの」は、Python のほかに要るものです。

| 作業 | コマンド | 要るもの | 書くもの |
| --- | --- | --- | --- |
| [複製から案件を作る](#複製から案件を作る) | `dv.py init --name <名前>` | Git | `--apply` を付けると、案件のファイル |
| [新しいディレクトリに案件を作る](#新しいディレクトリに案件を作る) | `dv.py create --name <名前> --output <ディレクトリ>` | Git | `--apply` を付けると、新しいディレクトリ |
| [ツールを固定した版と比べる](#版を確かめる) | `dv.py doctor` | - | なし |
| [UVM を取得する](#uvm-を取得する) | `dv.py fetch-uvm` | ネットワーク、または `--archive` | `third_party/uvm/` |
| [仕様書の文章を取り出す](#仕様書の文章を取り出す) | `dv.py vplan extract <docx>` | - | `vplan/spec.txt`、`vplan/spec.json` |
| [レジスタのファイルを生成する](#レジスタのファイルを生成する) | `gen_regs.py <toml>` | - | RTL、モデル、ヘッダー、表 |
| 題材の [CRC のモジュールを生成する](#crc-のモジュールを生成する) | `gen_crc.py` | - | `rtl/crc/` |
| [ブロックを評価する](#ブロックを評価する) | `dv.py assess` | kirimasim | `work/assess/` |
| [ブックを始める](#表を始める) | `dv.py vplan template` | openpyxl | ブック |
| [レジスタの行を書く](#表を始める) | `dv.py vplan registers` | openpyxl | 検証項目表の行 |
| [計画のもとになる版を書く](#計画を始める) | `dv.py vplan sources` | openpyxl | シート `overview` |
| [評価を計画に写す](#計画を始める) | `dv.py vplan assess` | openpyxl | シート `strategy` |
| [ブックを検査する](#表を検査する) | `dv.py vplan check` | openpyxl、kirimasim-regress | なし |
| [新しい仕様書で変わることを見る](#仕様書の新しい版を取り入れる) | `dv.py vplan diff <docx>` | openpyxl | `--mark` を付けると、行の状態 |
| [ブックの写しを書く](#toml-の写しを書く) | `dv.py vplan export` | openpyxl、kirimasim-regress | `vplan/` の TOML ファイル |
| [ブックを写しから戻す](#ブックを取り戻す) | `dv.py vplan restore <写し> --out <ブック>` | openpyxl | ブック |
| [テストベンチだけをビルドする](#テストを実行する) | `dv.py build` | kirimasim、UVM、C++ コンパイラ | `work/build/` |
| [テストを実行する](#テストを実行する) | `dv.py sim --test <名前>` | kirimasim、UVM、C++ コンパイラ | `work/sim/<テスト>-<シード>/` |
| [回帰を実行する](#回帰を実行する) | `dv.py regress --tag <タグ> --out <ディレクトリ>` | 上と同じものと、openpyxl、kirimasim-regress、kirimasim のソース | `--out` のディレクトリ |
| [不合格の波形を残す](#不合格の波形を残す) | `dv.py regress --wave-rerun ...` | 上と同じもの | 不合格のジョブごとの `waves.fst` |
| [すべての行を新しいシードで実行する](#夜間回帰を実行する) | `dv.py regress --tag nightly --out <ディレクトリ>` | 上と同じものと、フォーマルの検査器 2 つ | `--out` のディレクトリ |
| [実行のカバレッジを足し合わせる](#回帰を実行する) | `dv.py cov-report <ディレクトリ>` | kirimasim、UVM、kirimasim のソース | `work/coverage/` |
| [実行が測った値を見る](#性能を測る) | `dv.py perf <ディレクトリ>` | - | 何も書かない |
| [自分で起動した実行を判定する](#実行を判定する) | `verdict.py` | - | なし |
| [回帰を計画に足す](#回帰の結果を足す) | `dv.py vplan progress <ディレクトリ>` | openpyxl、kirimasim-regress | シート `progress` の 1 行 |
| [サインオフ記録を書く](#サインオフ記録を書く) | `dv.py signoff --regression <ディレクトリ> --out <記録>` | openpyxl、kirimasim-regress | 日英の記録 |
| [報告書の数字を照合する](#報告書の数字を照合する) | `dv.py figures <報告書>` | - | 何も書かない |
| [新しいバスのエージェントを始める](#新しいバスのエージェントを始める) | `new_agent.py <name>` | - | エージェントと 2 つのテスト |
| [部品をシミュレーションする](#部品をシミュレーションする) | `tests/sims/run.py` | kirimasim。DPI-C には C++、一部のテストには UVM も | `--out` のディレクトリ |
| [入れたバグで確かめる](#入れたバグで確かめる) | `mutate.py` | kirimasim、コマンド `patch`。一部は UVM と kirimasim-regress も | `--out` のディレクトリ |
| [フォーマルの対象を検査する](#フォーマルの対象を検査する) | `dv.py formal` | kirimasim と 2 つのフォーマル検査器 | `--out` のディレクトリ |
| [取りこぼした点について尋ねる](#取りこぼした点について尋ねる) | `dv.py unr` | kirimasim、kirimasim-unr、2 つのフォーマル検査器。証明には証明書の検査器も | `--out` のディレクトリ |
| [すべてのチェックを実行する](#すべてのチェックを実行する) | `tools/local_ci.py` | 上のすべて | `work/` |

ディレクトリのないスクリプトは `scripts/` にあります。`dv.py` と `local_ci.py` の終了値は次のとおりです。

| 終了値 | `dv.py` | `tools/local_ci.py` |
| --- | --- | --- |
| 0 | 終わった。問題はない | 不合格のチェックはない。実行しなかったものを読む |
| 1 | 問題を見つけた。不合格のテスト、ブックのエラー、食い違いなど | 不合格のチェックがある |
| 2 | オプションが間違っているか、足りない。テストなどの名前がないときは 1 | コマンドの書き方が間違っている |
| 3 | ツールがなく、一部を実行しなかった。合格ではない | - |
| 4 | `dv.py formal` だけ。キー `formal` を持つブロックがなく、調べるものがない | - |

時間のかかるコマンドの実測値です。2026-12-23 に測りました。Mac は Apple シリコンです。PC は 16 コアで、WSL 2 の Ubuntu 24.04 を使い、同時にほかのプログラムも動いていました。「-」は、測っていないという意味です。

| コマンド | Mac | WSL 2 の PC |
| --- | --- | --- |
| テストベンチの最初のビルドと、テスト 1 本 | 1 分未満 | 10 秒 |
| `dv.py regress --tag smoke` | 16 秒 | 26 秒 |
| `tests/sims/run.py` | 12 秒 | 24 秒 |
| `dv.py formal`、15 の対象すべて | 3〜5 分 | 3 分 5 秒（14 の対象） |
| `dv.py regress --tag functional --evidence --formal` | 14〜20 分（18 並列） | 32 分（10 並列） |
| `dv.py regress --tag nightly`、10 か 12 並列 | 12〜26 分 | - |

各コマンドの中で何が起きるか、つまり呼ぶスクリプト、起動するツール、読み書きするファイル、各終了値の出どころは、[dv.py の手引き](../guide/dv-py.ja.md)にあります。

## Makefile の使い方

リポジトリのルートで `make help` を実行すると、GNU Make から呼べるコマンドの一覧が出ます。Makefile は `scripts/dv.py` を呼ぶので、途中で実行方法を切り替えても、ビルド結果、ログ、合否判定は共通です。Python から直接実行する場合は Make がなくても動きます。`init` や `create` で作った案件にも Makefile が残ります。ビルド名とテスト名には、その案件の `tb/sim.toml` にある名前を使います。

| GNU Make | 同じ処理をする Python コマンド |
| --- | --- |
| `make fetch-uvm` | `python3 scripts/dv.py fetch-uvm` |
| `make fetch-uvm UVM=kirima` | `python3 scripts/dv.py fetch-uvm --uvm kirima` |
| `make doctor` | `python3 scripts/dv.py doctor` |
| `make build` | `python3 scripts/dv.py build` |
| `make build BUILD=cmd_dma COV=1` | `python3 scripts/dv.py build --name cmd_dma --cov` |
| `make run TEST=t_smoke` | `python3 scripts/dv.py sim --test t_smoke` |
| `make sim TEST=t_smoke SEED=2 WAVES=1 COV=1 OUT=work/second` | `python3 scripts/dv.py sim --test t_smoke --seed 2 --waves --cov --out work/second` |
| `make perf DIR=work/second` | `python3 scripts/dv.py perf work/second` |
| `make cov-report DIR=work/second` | `python3 scripts/dv.py cov-report work/second` |
| `make regress TAG=smoke JOBS=2 OUT=work/smoke-01` | `python3 scripts/dv.py regress --tag smoke --jobs 2 --out work/smoke-01` |
| `make regress TAG=smoke WAVE_RERUN=1 OUT=work/smoke-02` | `python3 scripts/dv.py regress --tag smoke --out work/smoke-02 --wave-rerun` |

- `run` と `sim` は同じ動作です。`TEST` は必須で、必要なビルドは自動で行います。シードの既定値は通常 1 で、`SYNC_RANDOM=1` なら自動で選びます。前の実行結果を残すには、別の `OUT` を指定します。
- `WAVES` や `COV` などのフラグは 1 で有効、0 または省略で無効です。
- `regress` にはタグを 1 つ指定します。既定は `smoke` です。`TAG` の代わりに `LIST` も使えます。既定の出力先は `work/regress/<タグ>` です。同じ回帰を繰り返すときは、新しい `OUT` を指定します。並列数は `JOBS` で指定します。
- `make -n run TEST=t_smoke` で実行前にコマンドを確認できます。`PYTHON=.venv/bin/python` で使用する Python を選べます。`dv.py` が失敗すると Make も失敗します。Python の終了値をそのまま使うときや、ほかのオプションを指定するときは、直接 `dv.py` を呼びます。

## 導入

### 必要なもの

- Linux x86-64（glibc 2.38 以降）、または Apple シリコンの macOS 14 以降。
- Python 3.12 以降。
- Git と、ダウンロードに使う `gh` コマンドまたはブラウザ。
- `c++` という名前の C++ コンパイラ、または環境変数 `CXX` で指定したもの。[DPI-C](../GLOSSARY.ja.md#dpi-c) のライブラリのビルドに使います。

すべてのツールの版は [tools.lock.json](../../tools.lock.json) にあります。

始めからすべてが要るわけではありません。次の表は、Python のほかに何が要るかを作業ごとに示します。上の行の作業から始められます。

| 作業 | openpyxl | kirimasim | UVM と C++ | kirimasim-regress | kirimasim のソース | フォーマル検査器 | kirimasim-unr |
| --- | --- | --- | --- | --- | --- | --- | --- |
| レジスタのファイルを作る、仕様書の文章を取り出す | - | - | - | - | - | - | - |
| ブックを書く | 要る | - | - | - | - | - | - |
| ブックを調べて写しを書く、サインオフ記録を書く | 要る | - | - | 要る | - | - | - |
| ブロックを評価する | - | 要る | - | - | - | - | - |
| テストを実行する | - | 要る | 要る | - | - | - | - |
| 回帰を実行する | 要る | 要る | 要る | 要る | 要る | - | - |
| 夜間回帰を実行する | 要る | 要る | 要る | 要る | 要る | 要る | - |
| フォーマルの対象を検査する | - | 要る | - | - | - | 要る | - |
| 取りこぼした点を尋ねる | - | 要る | - | - | - | 要る | 要る |
| プッシュの前にすべての検査を実行する | 要る | 要る | 要る | 要る | 要る | 要る | 要る |

足りないツールがあっても、ほかの作業は止まりません。`tools/local_ci.py` は、実行しなかったものの名前を挙げます。

この後で設定する環境変数と Python の環境は、新しいターミナルでは消えています。チュートリアルに、[設定し直すコマンド](../learn/00-run-template.ja.md#別のターミナルで再開する)があります。ツールをチュートリアルと同じ場所に置いた場合のものです。

### kirimasim を入れる

リポジトリの外に新しいディレクトリを作り、使う OS の手順を実行します。展開する前にアーカイブを[リリースのチェックサム](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4)と照合します。

Linux x86-64

```sh
gh release download v0.7.4 --repo kurochan001/kirimasim \
  --pattern '*linux-x86_64.tar.gz' --pattern '*SHA256SUMS'
sha256sum -c --ignore-missing kirimasim-0.7.4-SHA256SUMS
tar -xzf kirimasim-0.7.4-linux-x86_64.tar.gz
export KIRIMASIM="$PWD/kirimasim-0.7.4-linux-x86_64/bin/kirimasim"
```

macOS arm64

```sh
gh release download v0.7.4 --repo kurochan001/kirimasim \
  --pattern '*macos-arm64.tar.gz' --pattern '*SHA256SUMS'
shasum -a 256 -c --ignore-missing kirimasim-0.7.4-SHA256SUMS
tar -xzf kirimasim-0.7.4-macos-arm64.tar.gz
export KIRIMASIM="$PWD/kirimasim-0.7.4-macos-arm64/bin/kirimasim"
```

`"$KIRIMASIM" --version` で `0.7.4` と `52b90da9e71d` を確認します。カバレッジの統合には[ソースの更新](#シリーズのほかのツール)も必要です。シミュレータの版が変わると次の実行時に保存済み SIR が再生成されます。旧版の結果と混ざらないよう、出力先には新しいディレクトリを指定します。

### Python のパッケージを入れる

ブックを読み書きするコマンドは openpyxl を使います。固定した版を、このリポジトリ用の環境に入れて有効にします。環境のディレクトリは Git の対象外です。以後は `python3` がパッケージを見つけます。

```sh
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install --require-hashes -r requirements.txt
```

ほかのコマンドは、これがなくても動きます。

### UVM を取得する

```sh
python3 scripts/dv.py fetch-uvm
```

[UVM](../GLOSSARY.ja.md#uvm) 2020.3.2 を Accellera から取得し、SHA-256 を照合して `third_party/uvm/2020.3.2/` に展開します。このディレクトリは Git の対象外です。もう一度実行しても、ライブラリがあることを確かめるだけで、何も変えません。

accellera.org に接続できない場合は、別の場所で [UVM のページ](https://www.accellera.org/downloads/standards/uvm)からアーカイブをダウンロードして渡します。同じ SHA-256 を照合します。

```sh
python3 scripts/dv.py fetch-uvm --archive <ファイル>
```

すでに持っている UVM を使うには、`src/` を含むディレクトリを `UVM_HOME` に設定します。リリースとファイルが異なる場合は、`dv.py doctor` が報告します。

### Kirima UVM を使う

`fetch-uvm`、`doctor`、`build`、`sim`、`regress` の各コマンドで、使うライブラリを指定します。指定は次のコマンドには引き継ぎません。

| dv.py | Make | ライブラリ |
| --- | --- | --- |
| `--uvm accellera` | `UVM=accellera` | 既定の Accellera UVM 2020.3.2 |
| `--uvm kirima` | `UVM=kirima` | [Kirima UVM 2020.3.2-1](https://github.com/kurochan001/kirima-uvm/releases/tag/v2020.3.2-1) の互換モード |
| `--uvm kirima-fix` | `UVM=kirima-fix` | 同じ配布物の修正モード。ライブラリとテストベンチの両方で `KIRIMA_UVM_FIX_ALL` を定義 |

```sh
python3 scripts/dv.py fetch-uvm --uvm kirima
python3 scripts/dv.py doctor --uvm kirima
python3 scripts/dv.py sim --test t_smoke --uvm kirima --seed 1
python3 scripts/dv.py sim --test t_smoke --uvm kirima-fix --seed 1
python3 scripts/dv.py regress --tag smoke --uvm kirima --out work/kirima-smoke
```

`--archive` で手元の配布物も使えます。`tools.lock.json` にある SHA-256 で配布物と展開したファイルを照合します。Kirima UVM の指定時は `KIRIMA_UVM_HOME` を使い、`UVM_HOME` は参照しません。ビルドと単体実行の既定の出力先はモードごとに分かれます。例は `work/sim/t_smoke-kirima-1` です。回帰の各ジョブと波形の再実行にも同じ指定が渡ります。`cov-report` は `run.json` の `uvm` を読み、同じビルド名でモードの違う結果を混ぜるとエラーにします。

### シリーズのほかのツール

このリポジトリの外に並べてクローンし、`tools.lock.json` のコミットに合わせます。クローンを置いたディレクトリを `KIRIMA_TOOLS` に設定します。いまのチェックが使うのは kirimasim-unr と kirimasim-regress です。kirimasim のソースも必要です。いくつもの実行のカバレッジを足し合わせる `tools/merge_coverage.py` が、リリースのアーカイブに入っていないためです。

```sh
git clone https://github.com/kurochan001/kirimasim-unr.git
git -C kirimasim-unr checkout c29566a78510920cc439b3a1803522062d56a07e
git clone https://github.com/kurochan001/kirimasim-regress.git
git -C kirimasim-regress checkout 49e2c8a9f9240469e4cc35ad7c7dc824bb2466ca
git clone https://github.com/kurochan001/kirimasim.git
git -C kirimasim checkout 52b90da9e71db162c4394e8cb304a5aff1f72f81
export KIRIMA_TOOLS="$PWD"
```

固定した版と違う kirimasim を使うときは、そのソースを、`"$KIRIMASIM" --version` が示すコミットに合わせます。

2 つのフォーマル検査器は、ビルドが必要です。手順は[フォーマル検査器の手引き](../guide/formal-tools.ja.md#ビルドする)にあります。要るのは、チェック `formal`、タグ `formal` の項目、`dv.py unr` だけです。`dv.py unr` は、[証明書の検査器](../guide/unr.ja.md#必要なもの)があればそれも使います。

### 環境変数

| 変数 | 指定するもの | 設定しないとき |
| --- | --- | --- |
| `KIRIMASIM` | kirimasim の実行ファイル | `PATH` の `kirimasim` |
| `UVM_HOME` | UVM の `src/` を含むディレクトリ | `third_party/uvm/2020.3.2/` |
| `KIRIMA_UVM_HOME` | Kirima UVM の配布物を展開したディレクトリ | `third_party/uvm/kirima-uvm-2020.3.2-1/` |
| `KIRIMA_TOOLS` | ほかのツールのクローンを置いたディレクトリ | それが要る部分は実行しない |
| `PROOF_TOOLS` | 証明書の検査器を置いたディレクトリ | `KIRIMA_TOOLS` の下の `proof-tools` |
| `CXX` | C++ コンパイラ | `c++` |

### 版を確かめる

<!-- run: kirimasim uvm openpyxl -->
```sh
python3 scripts/dv.py doctor
```

Linux x86-64 での出力例です。フォーマル検査器の 2 行で照合するのはソースのコミットです。検査を実行するには、実行ファイルのビルドも必要です。

```text
Linux x86_64; pinned versions from tools.lock.json
ok         python                   pinned 3.12 (3.12 or later); found 3.12
ok         kirimasim                pinned 0.7.4 (52b90da9e71d); found 0.7.4 (52b90da9e71d)
ok         uvm                      pinned 2020.3.2; found 2020.3.2
ok         openpyxl                 pinned 3.1.5; found 3.1.5
ok         et-xmlfile               pinned 2.0.0; found 2.0.0
ok         kirimasim-unr            pinned c29566a78510; found c29566a78510
ok         kirimasim-formal         pinned 5cca4536bf33; found 5cca4536bf33
ok         kirimasim-formal-native  pinned 1cecfc1441c5; found 1cecfc1441c5
ok         kirimasim-regress        pinned 49e2c8a9f924; found 49e2c8a9f924
not found  kirimasim-vscode         pinned 19292db81765; not in KIRIMA_TOOLS
0 problem(s)
```

| 状態 | 意味 |
| --- | --- |
| `ok` | 固定した版と同じ。Python は受け入れる版 |
| `DIFFERS` | 版やコミットが異なる、またはファイルが変更されている |
| `MISSING` | 見つからず、いま必要 |
| `not found` | 見つからないが、必要なのは一部の作業だけ |

`DIFFERS` か `MISSING` の行があると、終了値は1です。

## 複製から案件を作る

複製したばかりのテンプレートには、題材の設計とそのテスト、このリポジトリの決まりが入っています。1 つのコマンドで、これを自分の案件に変えます。ほかの作業の前に 1 回だけ実行します。

```sh
python3 scripts/dv.py init --name my_block
python3 scripts/dv.py init --name my_block --copyright "Copyright 2026 Example Corp." --apply
```

1 行目は予定を表示するだけで、何も書きません。`--list` を付けると、ファイルの名前もすべて表示します。2 行目が実行です。`--copyright` には、自分で書くソースファイルの先頭の行を渡します。付けなければ、その決まりは無効になります。

| 対象 | どうなるか |
| --- | --- |
| 題材の設計と、そのテスト、文書、ブック。それを使う講座 | 消える |
| テンプレートの開発のためのファイル。貢献の決まりなど | 消える |
| 日英の README、AGENTS、CLAUDE、HANDOFF と、ブロックの一覧、`project.toml` | 案件のものに書き直す |
| `docs/dut/<名前>_spec.docx` | 加わる。仕様書の雛形 |
| 消えたファイルへのリンク | テンプレートのリポジトリを指す |
| スクリプト、エージェント、FIFO、手引き、ツールの試行 | そのまま残る |

消すのは、テンプレートに入っていたファイルだけです。自分で足したファイルには触れません。ステージもコミットもしないので、`git status` と `git diff` ですべての変更が見えます。次のときは、何も書かずに止まります。

- すでに案件になっている。
- コミットしていない変更がある。
- `origin` が、テンプレートのリポジトリそのものである。
- 加えるはずの仕様書が、もうある。

文書の日本語版をそろえるといった、リポジトリの形についての決まりは、案件では無効です。使いたいものは `project.toml` で有効にします（[リファレンス](REFERENCE.ja.md#リポジトリの設定)）。検証そのものの検査は無効にできません。

## 新しいディレクトリに案件を作る

テンプレートそのものの clone があり、それを次の案件のためや、題材を読むために残しておきたいときの方法です。中身は `dv.py init` と同じです。

```sh
python3 scripts/dv.py create --name my_block --output ../my_block --git-init
python3 scripts/dv.py create --name my_block --output ../my_block --git-init --apply
```

1 行目は予定を表示するだけで、何も書きません。2 行目がディレクトリを作ります。`--copyright` と `--list` の意味は `init` と同じです。

| 決まり | 理由 |
| --- | --- |
| そのディレクトリはまだなく、親はあること | 何も置き換えないため |
| ディレクトリはテンプレートの外にあること | テンプレートを変えないため |
| 使うのは、テンプレートの最後のコミットにあるファイルだけ | 自分のメモや手元の設定を入れないため。そうしたものがあれば、警告が出る |
| `--git-init` は Git リポジトリを作るが、ステージもコミットもしない | 案件の検査はファイルの一覧を Git から得るので、リポジトリが必要 |

失敗したときは、案件の一部も残りません。プレビューで見たとおりのものを 2 回目で確実に作るには、プレビューの `planId` を `--expect-plan-id` で渡します。ほかのオプションは、2 回とも同じにします。`--json` を付けると、プログラム向けに 1 つの JSON 文書で答えます（[取り決め](../integration/create-json.ja.md)）。オプションの一覧は[リファレンス](REFERENCE.ja.md#新しいディレクトリに作る案件)にあります。

このコマンドには Git の clone が必要です。`.git` のないアーカイブでは、まだ動きません。macOS と Linux で動き、Windows で直接には動きません。

| 手元にあるもの | 使うもの |
| --- | --- |
| 「Use this template」で作ったリポジトリ | `dv.py init` |
| テンプレートの clone | `dv.py create` |

## 実行を判定する

`scripts/verdict.py` は、ログ、結果ファイル、終了値から、シミュレーションの合否を決めます。UVM のテストはエラーを報告しても終了値0で終わるので、終了値だけでは合否が分かりません。

`dv.py sim` と回帰は、これを自動で呼びます。直接使うのは、kirimasim を自分で起動したときだけです。そのときは `--fail-on-error`、`--result=<ファイル>`、`--max-time=<時間>` を付け、標準出力と標準エラーをファイルに残します。試すには、`dv.py sim` の実行のファイルを渡します。

```sh
python3 scripts/dv.py sim --test t_smoke
python3 scripts/verdict.py --test t_smoke --kind scoreboard --log work/sim/t_smoke-1/run.log --result work/sim/t_smoke-1/result.json --exit-code 0
```

`dv.py sim` が kirimasim に付けるオプションは、`run.log` の最初の行にあります。

| オプション | 値 |
| --- | --- |
| `--test` | 指定したテスト。ログにこの名前が必要 |
| `--kind` | `uvm` は共通の条件だけ。`register` と `scoreboard` は、共通の条件に加えて、レジスタテストの行または[スコアボード](../GLOSSARY.ja.md#scoreboard)の行も見る |
| `--log`、`--result` | 出力と結果ファイル |
| `--exit-code` | kirimasim の終了値 |

`PASS` か `FAIL` と、すべての理由を表示します。終了値は、合格なら0、不合格なら1です。サマリー、結果ファイル、件数のどれかがなければ不合格です。条件は[計画](../PLAN.ja.md)の 10 節にあります。

## テストを実行する

<!-- run: kirimasim uvm example -->
```sh
python3 scripts/dv.py sim --test t_smoke
```

ソースに合うビルドがなければテストベンチをビルドし、テストを実行し、上と同じ条件で判定します。合格なら 1 行だけ表示します。

```text
pass  t_smoke  seed 1  work/sim/t_smoke-1
```

| オプション | 意味 |
| --- | --- |
| `--seed <n>` | 別の[シード](../GLOSSARY.ja.md#seed)。既定は 1 |
| `--sync-random` | [シンクロナイザーごとに 1〜3 段を選ぶ](#シンクロナイザーの段数を変える)。シードを省くと毎回新しい値を選ぶ |
| `--waves` | `waves.fst` も書く |
| `--expect-inputs <sha256>` | 再実行の前に[実行時の入力ファイル](REFERENCE.ja.md#テストベンチとテスト)を元の `run.json` の `inputs_sha256` と照合する |
| `--cov` | 機能カバレッジとコードカバレッジを測る。このためのビルドは別にできる |
| `--build <名前>` | テストに書いてあるものとは別の、`tb/sim.toml` のビルド。`cmd_dma_1sq` など |
| `--out <ディレクトリ>` | `work/sim/<テスト>-<シード>` とは別の場所。そこにある前の実行のファイルは置き換える |
| `--timeout <秒>` | この時間で実行を止める。既定は 600 |
| `--file <一覧>` | `tb/sim.toml` とは別の一覧 |

不合格のときは、理由と、波形付きで再実行するコマンドを表示します。シードとビルドの設定を引き継ぎ、最初に `--cov` を指定した場合は再実行でもカバレッジを測ります。初回のファイルを残すため、`--out` には `work/waves/` 配下の未使用のディレクトリを提案します。同じコマンドを再度使うと、再実行先のファイルは置き換わります。メッセージの意味は[検証環境の説明](../guide/environment.ja.md#エラーの現れ方)に、ファイルの一覧は[リファレンス](REFERENCE.ja.md#実行のファイル)にあります。

`dv.py build` は、ビルドだけをします。たくさん実行する前に、分けて行う価値があります。`--name <ビルド>` で、一部のビルドだけを作れます。

### シンクロナイザーの段数を変える

`tb/common/dv_sync_bit.sv` は、1 ビットの非同期レベル信号を受信側クロックの立ち上がりで取り込むモデルです。通常は 2 段です。`--sync-random`（Make では `SYNC_RANDOM=1`）を付けると、シミュレーション開始時に各インスタンスが個別に 1、2、3 段のいずれかを選びます。リセットをかけても段数は変わりません。別々に抽選するため、偶然同じ段数になることもあります。

次のどちらかで UVM の例を実行できます。取得済みの Kirima UVM を使う場合は、Make には `UVM=kirima`、Python には `--uvm kirima` を追加します。

```sh
make run FILE=tests/sims/sync.toml TEST=t_sync SYNC_RANDOM=1 SEED=42
python3 scripts/dv.py sim --file tests/sims/sync.toml --test t_sync --sync-random --seed 42 --waves
```

この例では、12 個のインスタンスに 2 回リセットをかけ、入力の立ち上がりと立ち下がりが実際に何クロック後に出力に現れるかを調べます。`work/sim/t_sync-sync-42/run.log` の先頭 3 個の選択結果は次のとおりです。

```text
DV_SYNC id=request seed=42 stages=2
DV_SYNC id=tb_sync_top.u_tb.g_sync[1].u_sync seed=42 stages=3
DV_SYNC id=tb_sync_top.u_tb.g_sync[2].u_sync seed=42 stages=1
```

シードを省くと毎回新しいシードを選びます。表示された値を指定すれば、刺激と段数を再現できます。段数は、符号なし 64 ビットのシミュレーションシードと各インスタンスの階層名（`%m`）から決めます。テストベンチの乱数を消費しません。インスタンスを追加しても、階層名が変わらない箇所の段数は変わりません。階層名の変更後も段数を保ちたいときは、初めから `#(.SYNC_ID("rx_ready"))` のように一意の固定名を付けます。ランダム化時に識別子が重複すると実行は不合格になります。全インスタンスの段数は `run.json` の `sync_stages` で確認できます。

自分の設計では、`tb/sim.toml` のビルドの `files` に `tb/common/dv_sync_bit.sv` を加えます。たとえば要求と応答の同期化箇所で、シミュレーション時に次のようにつなぎます。

```systemverilog
dv_sync_bit u_req (.clk(dst_clk), .rst_n(dst_rst_n), .async_i(req_async), .sync_o(req_sync));
dv_sync_bit u_ack (.clk(src_clk), .rst_n(src_rst_n), .async_i(ack_async), .sync_o(ack_sync));
```

遅延が二重にかからないように、既存のシンクロナイザーと置き換えて使います。リセットは受信側クロックに同期した負論理で、全段を 0 にします。合成には製品用の回路を使ってください。このモデルで検証できるのはデジタル信号の到着時刻のずれです。メタステーブル状態の発生や CDC の安全性は判定できません。複数ビットのデータを 1 ビットずつ独立に同期化する用途には使えません。単一クロックの例題 `cmd_dma` には該当箇所がありません。モデルがない実行でランダム化を指定すると警告を出し、段数の一覧は空になります。

`dv.py regress --sync-random` では、`--master-seed`（Make では `MASTER_SEED`）を省くとマスターシードを自動で選びます。各ジョブにはそのジョブのシードを使います。検証項目表でシードを列挙した行は、その値を保ちます。Seeds 欄が空の場合は、マスターシード、テスト名、ビルド名からシードを決めます。単体で再現するときは、ジョブのシードと `--sync-random`、同じ UVM モードを指定します。波形付きの再実行でも指定を引き継ぎます。部品テスト `python3 tests/sims/run.py --only sync_bit --out work/sync-test` は kirimasim だけで動きます。

### 実行が不合格のとき

コマンドが表示する最初の理由から始めます。そこから見るところへ、図が案内します。

![実行が不合格のとき、最初に見るところ](../diagrams/failure_triage.ja.svg)

| 理由 | 意味 |
| --- | --- |
| `the build ... failed with exit code ...` | ソースをコンパイルできなかった。メッセージに `build.log` の場所がある |
| `there is no result file` | kirimasim が最後まで動かなかった。`run.log` の最後の行を読む |
| `the run ended in stage ..., before the end of simulation` | 時刻 0 の前に断られた。kirimasim が受け付けない書き方があるときなど |
| `the exit code is 1`、`the result file counts ... of assertion_failures` | アサーションが破れたか、`$error` か `$fatal` が呼ばれた。`run.log` で `error:` を探す |
| `the UVM summary counts ...` | 数だけを示す。最初のメッセージは、前後の理由にある |
| `the exit code is 4`、`the simulation ended with time_limit` | シミュレーションの時間の上限。`tb/sim.toml` の `max_time` |
| `the run was stopped after ... s`、`the exit code is -1` | 実際の時間の上限。`--timeout` |
| `the log names the test (none), not ...` | テストが始まらなかった。その名前のクラスがないときなど |
| `... UVM_ERROR or UVM_FATAL message(s), the first: ...` | テストベンチがエラーを見つけた。角括弧の中の ID の意味は[メッセージの表](../guide/environment.ja.md#エラーの現れ方)にある |
| `the log has 0 UVM summaries instead of 1` | report フェーズの前にシミュレーションが終わった |
| `the scoreboard expected nothing`、`no register operation ran` | 何も確かめていないので、合格ではない |
| `the scoreboard expected ..., and ... completed` | スコアボードが期待したもののうち、終わりまでに届かなかったものがある |

いくつもの理由に、原因は 1 つということがよくあります。直したら、同じテストを同じシードで動かし、次に同じタグのテストを動かします。

kirimasim 自身の終了値は次のとおりです。`dv.py sim` が受け入れるのは 0 だけで、ログも読みます。

| 終了値 | 意味 |
| --- | --- |
| 0 | シミュレーションが普通に終わった。UVM のエラーがあっても変わらない |
| 1 | `$fatal`。または `--fail-on-error` を付けたときの `$error` と、破れたアサーション |
| 2 | コマンドの書き方の間違い、受け付けない入力、動作中の設計のエラー |
| 3 | kirimasim の内部エラー |
| 4 | 時間の上限 |
| 5、6 | 時間が進まないまま続いたときの上限、または資源の上限 |

## 回帰を実行する

```sh
python3 scripts/dv.py regress --tag functional --evidence --out work/regress/<名前>
```

![回帰が読むもの、動かすもの、書くもの](../diagrams/regression_flow.ja.svg)

項目ごとのテストと、そのシードとタグは、[検証項目表](../guide/vplan.ja.md)にあります。コマンドは最大 4 段階で進みます。

1. kirimasim-regress が、そのタグのテストを、それぞれのシードで、`regress/runners/sim.py` を通して実行します。結果は `sim` に入ります。
2. 合格した実行のカバレッジを足し合わせ、`coverage` に入れます。まずそこの `coverage.md` を読みます。
3. `--evidence` を付けると、アサーションと cover で示す項目を、このカバレッジから判定し、`evidence` に入れます。すべての機能テストの実行が必要です。
4. `--formal` を付けると、フォーマルの性質や等価性で示す項目を、2 つの検査器が 1 つずつ判定し、`formal` に入れます。[検査器](../guide/formal-tools.ja.md)が要ります。同時にほかのものを走らせないでください。

| タグ | テスト |
| --- | --- |
| `smoke` | 短いテスト 7 本をシード別に計 11 回実行。チェック `smoke` と CI が実行する |
| `functional` | すべての機能テスト |
| `nightly` | 表のすべての行。新しいシードの `functional`、続けて `evidence` と `formal`。このタグを持つ行はない（[次の節](#夜間回帰を実行する)） |
| `perf` | 仕様書の 7.2 節に上限があるテスト |
| `evidence` | 段階 3 の項目 |
| `formal` | 段階 4 の項目 |

現在の `functional` は 112 行で、シードの分を合わせると 217 ジョブです。1 つのジョブは、ふつうテストを 1 本動かします。項目 PAR-01 のジョブは、多くのテストを、ほかの[ビルド](../guide/environment.ja.md#ビルド)で繰り返します。並列数は `--jobs` で指定します。`--evidence` は 27 件を判定します。両方の検査器を用意して `--formal` を付けると、さらに 8 項目を判定します。ジョブの数と検証項目の数は別々に数えます。

実時間の上限は、回帰では項目表の `timeout` で指定します。題材の既定は 1 ジョブ 25 分です。新しい表では、この値がシート `defaults` に入っています。既定値も個別の値もない表では、回帰に実時間の上限がありません。`dv.py sim` と `regress/runners/sim.py` を単独で動かすときは既定で 600 秒です。ランナーに `--timeout` を明示すると、回帰でもその秒数がシミュレータに適用され、ジョブ全体の上限も引き続き有効です。シミュレーション内の時刻の上限は既定で 50 ms です。`tb/sim.toml` の `max_time` でテストごとに変更できます。

まず `--out` のディレクトリの `summary.md` を読みます。すべての段階の合否、ビルドごとのカバレッジ、不合格、ツールの版が 1 つにまとまっています。不合格のシミュレーションには再現するコマンドが、段階 3 と 4 の項目には理由とログの場所が付きます。隣の `junit.xml` は CI のためのものです。段階ごとに、テストの一覧のシートがある Excel ファイル `report.xlsx` もできます。

テストか項目が不合格なら、終了値は 1 です。回帰は TOML の写しを読むので、ブックを変えたら、先に `dv.py vplan export` を実行します。

項目ごとにカバレッジを判定するには、`sim.py` を使う行の「機能カバレッジ」に `coverage-cases.json` を指定し、項目の先頭行の「カバレッジの目標」に JSON を書きます。例えば `[{"group":"apb_agent_pkg::apb_coverage::transfers","percent":100}]` は、集計対象の全ビンを要求します。目標があると `dv.py regress` がシミュレーションに `--coverage` を付けて kirimasim-regress を起動します。試行では 45 ビンのうち 18 ビンに達し、シミュレーション 3 件がすべて合格しても、目標が 10 % の項目は合格、100 % の項目は不合格になりました。未達のビンは出力先の `sim/summary.md` と `sim/report.xlsx` で確認できます。

1 回ずつの実行のカバレッジを足し合わせるには、`--cov` を付けて実行し、それらが入ったディレクトリを指定します。

```sh
python3 scripts/dv.py sim --test t_smoke --cov
python3 scripts/dv.py cov-report work/sim --out work/coverage
```

別の一覧で実行したときは集計にも同じ `--file` を指定します。同期化の例なら `--file tests/sims/sync.toml`（Make では `FILE=tests/sims/sync.toml`）です。合格したビルドが一覧にないときはエラーになります。

いまと違うソースの実行は断ります。カバレッジの点が違うかもしれないためです。

### 不合格の波形を残す

```sh
python3 scripts/dv.py regress --tag smoke --wave-rerun --out work/regress/<名前>
```

不合格のジョブだけを、同じシードでもう一度実行し、[`waves.fst`](../FAQ.ja.md#wavesfst-は何で開きますか) を書きます。ファイルの場所は、`summary.md` の不合格の下に出ます。合格したジョブは、もう一度は実行しません。前の回帰の不合格 1 件だけなら、その `summary.md` にあるコマンドを使います。

- 1 回目の結果が残ります。2 回目が合格しても、ジョブは不合格のままです。そのとき `summary.md` には、その不合格が毎回起きるわけではないことが出ます。
- 2 回目は、ジョブにもシミュレーションにも数えず、カバレッジにも足しません。そのため、オプションがあってもなくても、数字は同じです。
- 不合格のジョブには 2 倍の時間がかかります。時間の上限に達したジョブも同じです。そのジョブの波形には、止められたときまでが入ります。
- どのタグでも使えます。`--evidence` と `--formal` の段階は、1 回だけ実行します。

題材では、`smoke` のテストの波形は 17 KB から 0.6 MB、5 分近くかかるテストの波形は 3.8 MB です。カバレッジのファイルは、1 回の実行で 2.7 MB です。

このオプションには、検証項目表のシート `defaults` に、項目 `wave_arg`、値 `--waves` の行が要ります。新しい表には入っています。なければ、コマンドは始めに止まります。前からある表には、この行を足して `dv.py vplan export` を実行します。Excel では、値を `'--waves` のようにアポストロフィから打ちます。数式にならないようにするためです。

最初の試行には UVM 2020.3.1 を使いました。2026-12-31 に macOS と UVM 2020.3.2 で [計画の 17 節](../PLAN.ja.md#17-確認済みのこと2026-12-19-の試行)の `smoke` の試行を繰り返し、不合格の 9 件だけに波形が残ることを確認しました。

### 夜間回帰を実行する

```sh
python3 scripts/dv.py regress --tag nightly --out work/nightly
```

検証項目表のシードは、どの回帰でも同じです。そのため、2 つの回帰を比べられます。夜間回帰は新しいシードを引くので、まだどの実行も試していない場合を毎晩試せます。続けて、証跡とフォーマルの対象も判定します。検査器が 2 つとも要り、どちらかがなければ、始めに止まります。

新しいシードは、マスターシードという 1 つの数から決まります。`summary.md` に書いてあります。同じシードでもう一度実行するには、次のようにします。

```sh
python3 scripts/dv.py regress --tag nightly --master-seed <数> --out work/nightly-again
```

`--master-seed` は、どのタグでも使えます。

新しいシードでテストが不合格になると、その 1 回を再現するコマンドが `summary.md` に出ます。何よりも先に原因を探します。原因は設計にあることも、テストにあることもあります。直したら、そのシードを検証項目表に加え、毎回の回帰で動くようにします。同じ項目の下に行を足し、ID は空、「テスト」は別の名前、「引数」は同じものにして、「種」に `[2476748179]` のように角かっこでシードを書きます。元の行の個数はそのままにします。一覧で書いたシードは、夜間回帰でも変わらないためです。

ワークフロー `nightly.yml` は、GitHub Actions でこのコマンドを毎晩実行します。レポートは、リポジトリの設定で決まる期間、成果物として残ります。ワークフロー `kirimasim-main.yml` は、週に 1 回、kirimasim の最新の状態でシミュレーションを実行し、シミュレータの変化をリリースの前に見つけます。新しい案件にはまだテストがないので、どちらも動きません。使うときは、リポジトリの変数 `NIGHTLY` と `KIRIMASIM_MAIN` を `on` にします（Settings、Secrets and variables、Actions、Variables）。手動での開始に、変数は要りません。

## 回帰の失敗を追う

失敗を再現するには、[第 12 章の演習](../learn/12-regression.ja.md#crc-を壊したコミットを探す)から始めます。ここでは演習で作ったテンプレートの写しと、回帰 `work/bad`、2 つの版 `good` と `bad` を使います。写しのルートで実行します。試行には macOS arm64 で kirimasim 0.7.4、Accellera UVM 2020.3.2、kirimasim-regress 0.1.0（`49e2c8a`）を使いました。

`work/bad/summary.md` の失敗一覧の冒頭には、症状ごとの組が並びます。まず 1 組を選び、代表例のテストとシードを調べます。原因が違っても症状が同じことがあります。逆に、テストが表示するデータの違いで、同じ原因の失敗が複数の組に分かれることもあります。組の全件を見るには、段階別の結果を読みます。次のループは実行しなかった段階を飛ばします。

```sh
export PYTHONPATH="$KIRIMA_TOOLS/kirimasim-regress/src"
for step in sim evidence formal; do
  part="work/bad/$step"
  if test -f "$part/results.jsonl"; then
    python3 -m kirimasim_regress triage "$part" --json > "$part/triage.json"
  fi
done
python3 -m kirimasim_regress triage work/bad/sim
```

`t_smoke` のシード 1 で最初の診断を読みます。ツール不足やビルド失敗なら、ジョブの `out/junit.xml` に準備エラーが残ります。設計を調べる前にこちらを直します。テストが動いた場合は [summary.json](REFERENCE.ja.md#回帰のまとめ) の `failures` からログと結果をたどります。この演習ではスコアボードの比較が失敗します。`--wave-rerun` を付けると、2 回目の試行に波形も残ります。

Surfer の [`wcp_server_start`](https://docs.surfer-project.org/book/commands/) でローカルの WCP サーバーを起動します。次のコマンドで Surfer 0.7.0 が波形を開き、最初の UVM エラーが出た 595 ns にカーソルが移りました。

```sh
python3 -m kirimasim_regress view work/bad/sim t_smoke/1/attempt-2
```

初めて失敗したコミットを探すには、合格した版、不合格の版、再現する失敗を `bisect` に渡します。試行のたびに別の Git 作業ツリーでビルドします。`third_party/` の UVM ライブラリはそこに入らないので、クローンする前に `UVM_HOME` を絶対パスで設定します。シミュレータが `PATH` にないときは `KIRIMASIM` も絶対パスにします。

```sh
python3 -m kirimasim_regress bisect vplan/cmd_dma_items.toml --repo . \
  --good "$good" --bad "$bad" --failed work/bad/sim --test t_smoke --seed 1 --out work/search
```

`work/search/bisect.json` が示したコミットの差分を読みます。演習の写しに限り、パッチを逆向きに当てて修正します。不合格のジョブを元のシードで再実行します。計画が `vplan/` の下にあるため、ランナーのパスをリポジトリのルートから解決するよう `--root .` を渡します。

```sh
git apply -R mutants/crc_lost_term.patch
python3 -m kirimasim_regress run --rerun work/bad/sim --root . --out work/recheck
python3 -m kirimasim_regress diff work/bad/sim work/recheck
```

試行では 4 回のビルドで不具合を入れたコミットが分かり、修正後は不合格だった 9 件がすべて合格しました。再実行にないジョブは、初回に合格した可能性があります。夜間回帰どうしを比較するときは、両方の全件分の `sim` ディレクトリを `diff` に渡します。同じシードでの違いを調べる前に、設計の識別値とシミュレータの版を確認します。`unverified` は比較に必要な証跡が不足していることを示します。

修正前後の同じテストとシードの波形を比較します。次の FST の例には `PATH` 上に `fst2vcd` が必要です。試行では、シミュレータが直接書いた VCD 2 本を `wave-diff` で比較しました。最初の違いはスコアボードのエラーより前の 415 ns に CRC 回路で現れました。FST のデコードは未確認です。

```sh
python3 scripts/dv.py sim --test t_smoke --seed 1 --waves --cov --out work/fixed
python3 -m kirimasim_regress wave-diff \
  work/bad/sim/runs/t_smoke/1/attempt-2/out/waves.fst work/fixed/waves.fst
```

修正前後の波形がすでに VCD で手元にあれば、直接比較できます。次のパスは手元のファイルに合わせます。

```sh
python3 -m kirimasim_regress wave-diff work/fault/waves.vcd work/good/waves.vcd
```

## 性能を測る

```sh
python3 scripts/dv.py sim --test t_perf_copy
python3 scripts/dv.py perf work/sim/t_perf_copy-1
```

2 つ目のコマンドは、[性能モニタ](../guide/environment.ja.md#性能モニタ)が測った値と、最初のほうのコマンドの各段階をサイクルで表示します。`--commands <n>` で、もっと多く表示できます。エンジンを使うテストは、どれもこの値を書きます。

`dv.py sim` は上限と比べません。上限は検証項目表にあり、回帰が判定します。

```sh
python3 scripts/dv.py regress --tag perf --out work/regress/<名前>
```

上限を外れると、その項目が不合格になり、`copy_4096: 1026 cycles is outside its limits` のような行が出ます。理由の探し方は、[講座の第 9 章](../learn/09-performance.ja.md)にあります。

## 仕様書の文章を取り出す

```sh
python3 scripts/dv.py vplan extract docs/dut/cmd_dma_spec.docx
```

Word の仕様書を読み、文章を `vplan/spec.txt` と `vplan/spec.json` に書きます。段落と表の行のそれぞれに ID を付けます。たとえば、5.3 節の 2 番目は `5.3#2` です。JSON ファイルには、各文章のハッシュも入ります。

| オプション | 意味 |
| --- | --- |
| `--out <ディレクトリ>` | `vplan` 以外のディレクトリ |
| `--check` | Word のファイルと比べるだけで、何も書かない。異なれば終了値は 1 |

- 見出しには、Word の見出しスタイルかアウトラインレベルが必要です。Word が付ける番号は計算し、手で打った番号は読み取ります。番号のない見出しには、`3~1` のように `~` の付いた番号を付けます。
- スタイルが `Guidance` の段落と目次は読み飛ばします。
- 文章に入らないものは数を示します。図、テキストボックス、数式、隠し文字です。コメントは表示します。
- 変更履歴の残ったファイルは受け付けません。先に承諾するか元に戻します。

## レジスタのファイルを生成する

```sh
python3 scripts/gen_regs.py rtl/regs/cmd_dma_regs.toml
```

RTL のレジスタブロック、UVM のレジスタモデル、C のヘッダー、日英の[レジスタの表](../dut/registers.ja.md)を書きます。`--check` を付けると、比べるだけで何も書きません。自分の設計では、自分のレジスタ記述を指定します。書き方は[手引き](../guide/building.ja.md#段階-2レジスタ記述)にあります。

`rise = true` を付けたフィールドには、0 から 1 に変わるサイクルだけ 1 になる出力も付きます。すべてのキーの説明は[リファレンス](REFERENCE.ja.md#レジスタ記述)にあります。

## CRC のモジュールを生成する

```sh
python3 scripts/gen_crc.py
```

題材の設計のためのスクリプトです。64 ビットのデータを 1 回で処理する `rtl/crc/crc32c_x64.v` と、1 ビットずつの処理を並べた `rtl/crc/crc32c_ref.v` を書きます。`--check` を付けると、比べるだけで何も書きません。`--width 8 --out <ディレクトリ>` は、別の幅の 2 つを書きます。等価性の検査の試行に使います。

## 新しいバスのエージェントを始める

APB、AXI4 メモリ、割り込みのエージェントは `tb/agents/` にあります。ほかのバスには、次のコマンドが、最初から動くスケルトンを書きます。

```sh
python3 scripts/new_agent.py stream --payload data:8 last:1
python3 tests/sims/run.py --out work/sims --only stream stream_rules
```

名前は、すべてのファイルとクラスの先頭に付きます。`--payload` には、1 回の転送が運ぶ信号を、幅とともに並べます。幅は 64 ビットまでです。`count` のように使えない名前は、`new_agent.py --help` に一覧があります。スケルトンは `valid` と `ready` のハンドシェイクを話し、送り側にも受け側にもなります。次の 3 つからできています。

| ファイル | 内容 |
| --- | --- |
| `tb/agents/<name>/` | アサーションを持つインターフェースと、エージェントのクラス |
| `tests/sims/agents/tb_<name>.sv`、`tb_<name>_rules.sv` | 自己テストと、規則を 1 つずつ破るテスト |
| `tests/sims/sims_<name>.py` | 両方のテストを `tests/sims/run.py` のシミュレーションにするもの。`tools/local_ci.py` でも動く |

使うバスがこのハンドシェイクなら、エージェントはこれで完成です。違うときは、`CHANGE` のある行が、プロトコルに合わせて書き換える場所です。1 つ変えるたびに、両方のテストを動かします。このコマンドは、すでにあるファイルを上書きしません。運ぶ信号が違うポートが 2 つある環境では、エージェントも 2 つ要るので、別々の名前を付けます。

## 部品をシミュレーションする

```sh
python3 tests/sims/run.py --out work/sims
```

テンプレートの部品を、それぞれ単独でシミュレーションします。`--only <名前>` で一部だけを実行します。ログは `--out` のディレクトリに入ります。

| シミュレーション | 内容 |
| --- | --- |
| `sync_fifo` | FIFO に乱数の入力を与え、キューと比べる |
| `sync_bit` | 12 個の同期化回路で、既定の 2 段、ランダム時の 1〜3 段とシードによる再現を確認する |
| `regs_access`、`regs_model` | 生成したレジスタブロック。後者は UVM のレジスタモデルとともに動かす |
| `blocks` | 制御の小さなブロックに乱数の入力を与え、規則をそのプロパティで確かめる |
| `dma_1`、`dma_2`、`dma_4` | サブミッションキューが 1、2、4 本の設計全体を、参照モデルと比べる |
| `apb`、`axi4_mem`、`irq` | 各[エージェント](../guide/environment.ja.md#エージェントのテスト)の自己テスト。設計は使わない |
| `apb_rules`、`axi4_rules` | バスの規則を 1 つずつ破る。その規則のアサーションだけが報告しなければならない |
| `learn_apb` | [講座の第 3 章](../learn/03-uvm-blocks.ja.md)の演習 |
| `learn_mirror` | [講座の第 4 章](../learn/04-register-model.ja.md)の演習 |
| `scoreboard` | エンジンの役が誤りを 1 つずつ入れ、[スコアボード](../guide/environment.ja.md#スコアボードのテスト)がそれを報告しなければならない |
| `new_agent` | `scripts/new_agent.py` のスケルトン 2 つ。それぞれの自己テストと規則テスト |
| `reuse` | 2 つ目の設計 `tests/reuse/` のレジスタテスト。共有の部品だけを使う |
| `gaps` | [未対応の例](../notes/tool-gaps.ja.md)の診断と、修正済み 9 例の実行結果を照合する。DPI-C の例は C++ でライブラリをビルドする |

`regs_access`、`regs_model`、`blocks`、3 つの `dma`、`scoreboard`、`learn_apb`、`learn_mirror` は題材の設計のもので、案件にはありません。

自分の設計のシミュレーションを足すには、`tests/sims/sims_<名前>.py` を書きます。スクリプトが名前で見つけます。

```python
from harness import counted


def my_block(work):
    return counted(work, "my_block", ["rtl/my_block.sv", "tests/sims/my_block/tb_my_block.sv", "--seed=1"])


SIMS = {"my_block": my_block}
```

`counted` は、最上位のモジュールが `tb` のテストベンチを動かします。テストベンチは、誤りごとに `$error` を呼び、最後に `CHECKS <数>` の行を書きます。ログのほかの判定のしかたは `harness.py` にあります。

## 入れたバグで確かめる

```sh
python3 scripts/mutate.py --out work/mutants
python3 scripts/mutate.py --list
```

`mutants/` の各ファイルは、バグを 1 つ入れるパッチです（[ミュータント](../GLOSSARY.ja.md#mutant)）。スクリプトは、設計の写しにそれを入れ、パッチが指定するシミュレーションを動かします。パッチは、検証項目表の項目を指定することもできます。その場合は、kirimasim-regress がその項目のテストを動かし、上限も含めて判定します。設計を遅くするだけのバグは、これで見つかります。検出と数えるのは、元の設計が同じシミュレーションに通り、パッチが指定したプロパティかメッセージがバグを報告したときだけです。形式は[リファレンス](REFERENCE.ja.md#ミュータントの先頭)にあります。

| 結果 | 意味 |
| --- | --- |
| `detected` | 狙った検査がバグを見つけた |
| `MISSED` | シミュレーションが通った、コンパイルできなかった、または別の理由で失敗した。終了値は 1 |
| `NOT RUN` | `--tests` を付けたときだけ。テストの名前が違うなどの理由で、シミュレーションを始められなかった |

`--only irq_early wr_half_rate` のように指定すると、そのミュータントだけを実行します。

フォーマルの性質は、そのブロックのバグを見つけるでしょうか。

```sh
python3 scripts/mutate.py --formal --out work/formal_mutants
```

行 `Formal` のあるパッチを使います。検出と数えるのは、次のすべてを満たしたときです。その行が指定するアサーションに検査器が反例を出す。反例のシミュレーションで、同じアサーションが同じサンプルで破れる。元の設計ではそのアサーションが成り立つ。

機能テストだけで、バグをいくつ見つけられるでしょうか。

```sh
python3 scripts/mutate.py --out work/mutants_by_tests --jobs 8 --tests t_commands t_strobe t_cq_full
```

バグごとに、指定したテストを 1 つずつ、どれかが失敗するまで実行します。最後の行が割合です。見逃したバグは、ここではエラーではありません。テストがまだ届いていない場合を教えてくれます。`--seeds <n>` は、シード 1 から n までを試します。

## フォーマルの対象を検査する

```sh
python3 scripts/dv.py formal --out work/formal
```

[blocks.toml](../strategy/blocks.toml) でキー `formal` を持つ各ブロックと、`[[equivalence]]` の各組を、2 つの検査器に渡します。答えを比べ、反例はすべて kirimasim で再現します。破れたプロパティには、サンプルごとの入力の[表](../guide/formal-tools.ja.md#反例を読む)と、波形を Surfer で開くコマンドが付きます。検査器のビルド、結果の読み方、対象の増やし方は[フォーマル検査器の手引き](../guide/formal-tools.ja.md)にあります。`crc32c_x64` のように `same_as` を持つブロックは、`--block` で名前を指定したときだけ、相手のモジュールと比べます。2 つが等しいことを時間内に示せる検査器がないためです。答えは検査器が使えた時間で変わるので、同時にほかのものを走らせないでください。

## 取りこぼした点について尋ねる

```sh
python3 scripts/dv.py unr --coverage work/regress/<名前> --out work/unr
```

`work/regress/<名前>` の回帰のどの実行も届かなかった cover を取り出し、フォーマルの対象ごとに、刺激で届くことができるかを kirimasim-unr に尋ねます。答えは `--out` のディレクトリの `unr.md` にあります。届くことができる点には、そこに届く入力が付きます。どの入力でも届かないと証明された点は、人がレビューする候補です。証明書の検査器のビルド、答えの読み方、レジスタのトグルの尋ね方は[どのテストも届かなかった点の手引き](../guide/unr.ja.md)にあります。

## ブロックを評価する

```sh
python3 scripts/dv.py assess
```

[blocks.toml](../strategy/blocks.toml) の各ブロックを `kirimasim inspect` で読み、`work/assess/assess.json` と `assess.md` に、事実と手段の候補を書きます。何も決めません。状態と規則の意味は[評価の規則](../strategy/assessment-rules.ja.md)にあります。`--block <名前>` で一部のブロックだけを、`--out <ディレクトリ>` で別の場所を指定します。`KIRIMA_TOOLS` に 2 つのフォーマル検査器があれば、各ブロックを受け付けるかどうかと、状態のビット数も調べます。`--max-depth <n>` は、それぞれが終えられる深さを測ります。`--unr <ディレクトリ>` は、`dv.py unr --coverage` の、取りこぼした cover と答えを加えます。

## 検証項目表を管理する

検証項目表は Excel のブックです。仕様書の要求を文そのままの引用とともに並べ、それを確かめる検証項目を並べます。シートと列は[リファレンス](REFERENCE.ja.md#検証項目表)に、作業の流れは[手引き](../guide/vplan.ja.md)にあります。

コマンドは、ただ 1 つの `vplan/*_items.xlsx` と `vplan/spec.json` を使います。別のファイルは `--workbook` と `--spec` で指定します。コマンドがブックに書き込む前に、Excel で保存して閉じておきます。

### 表を始める

テンプレートの複製では、先に[案件に変えます](#複製から案件を作る)。そうしないと、自分の表と題材の表の 2 つが見つかります。2 つ目のコマンドには、取り出した[仕様書の文章](#仕様書の文章を取り出す)と[レジスタ記述](#レジスタのファイルを生成する)が要ります。レジスタのない設計では実行しません。

```sh
python3 scripts/dv.py vplan template --kind items --name my_block --out vplan/my_block_items.xlsx
python3 scripts/dv.py vplan registers --registers rtl/regs/my_block_regs.toml
```

1 つ目のコマンドは空のブックを書きます。`--headings ja` を付けると、見出しが日本語になります。値が入っているのはシート `defaults` だけで、回帰のランナーに要るものです（[リファレンス](REFERENCE.ja.md#シート)）。この版より前の表には、手で入れます。2 つ目は、[レジスタ記述](#レジスタのファイルを生成する)から、レジスタごとの要求と、それらをまとめて確かめる検証項目を書きます。レジスタを変えたら、もう一度実行します。自分が書いた行だけを直し、足した参照は残します。

ほかの行は、人が書くか、AI アシスタントに[プロンプト](../ai/PROMPT_ITEMS.ja.md)で下書きさせます。

### 表を検査する

```sh
python3 scripts/dv.py vplan check
```

すべての引用を仕様書と比べ、だれも引用していない文章を見つけ、参照をたどります。kirimasim-regress の `plan validate` も実行します。

| オプション | 意味 |
| --- | --- |
| `--signoff` | 残っていることもエラーにする。レビューのない行、テストのない検証項目、回答のない質問 |

| 終了値 | 意味 |
| --- | --- |
| 0 | エラーなし。警告はあり得る |
| 1 | エラーあり |
| 3 | エラーはないが、一部を実行しなかった。たとえば kirimasim-regress がなく `plan validate` を実行できない。合格ではない |

### 仕様書の新しい版を取り入れる

比べるには古い文章が要るので、この順に実行します。

```sh
python3 scripts/dv.py vplan diff docs/dut/my_block_spec.docx
python3 scripts/dv.py vplan diff docs/dut/my_block_spec.docx --mark
python3 scripts/dv.py vplan extract docs/dut/my_block_spec.docx
python3 scripts/dv.py vplan sources
python3 scripts/dv.py vplan check
```

`diff` は、変わった文章、移った文章、消えた文章、足された文章を、それを引用する要求と、その要求を参照する検証項目とともに挙げます。`--mark` を付けると、それらの行の状態を `changed` にし、新しい版を `about` に書きます。`sources` は、新しい版を計画に書きます。その後の `check` が、直すべき引用と、要求のない新しい文章を示します。直したら、[TOML の写しを書きます](#toml-の写しを書く)。

### TOML の写しを書く

```sh
python3 scripts/dv.py vplan export
```

正本はブックです。このコマンドは、ブックの横に写しを書きます。git で変更が見え、スクリプトは Excel なしで行を読めます。写しは手で編集せず、ブックと一緒にコミットします。`--check` を付けると、比べるだけで何も書きません。写しの形は[リファレンス](REFERENCE.ja.md#ブックの-toml-の写し)にあります。

### ブックを取り戻す

ブックをなくしたり壊したりしたときは、まず git から戻します。書式も一緒に戻ります。git にないときは、写しから新しいブックを書きます。

```sh
python3 scripts/dv.py vplan restore vplan/my_block_items.sheets.toml --out work/my_block_items.xlsx
```

計画の写しは `vplan/my_block_plan.toml` です。新しいブックには、テンプレートの列にあるすべてのセルの内容が入り、見た目はテンプレートと同じになります。手で付けた色や幅、コメント、自分で足したシートや列は、写しに入っていません。そのようなシートや列があると、`export` が警告で名前を挙げます。このコマンドは、既存のファイルを上書きしません。新しい検証項目表を元の場所に置いたら、`dv.py vplan sources` を実行します。計画が検証項目表の SHA-256 を記録しているためです。

## 検証計画を管理する

検証計画は、もう 1 つの Excel のブックです。ブロックごとの手段、完了の基準、リスク、スケジュールとその進捗を入れます。シートと列は[リファレンス](REFERENCE.ja.md#検証計画のブック)にあります。

コマンドは、ただ 1 つの `vplan/*_plan.xlsx` を使います。別のファイルは `--plan` で指定します。`--workbook` で `vplan/` の外の検証項目表を指定すると、この計画は使いません。`vplan/` の検証項目表のための計画だからです。このファイルがなければ、`check` と `export` は検証項目表だけを扱います。

### 計画を始める

計画は検証項目表と[ブロックの一覧](../strategy/blocks.toml)から作るので、その 2 つを先に用意します。

```sh
python3 scripts/dv.py vplan template --kind plan --name my_block --out vplan/my_block_plan.xlsx
python3 scripts/dv.py assess
python3 scripts/dv.py vplan sources
python3 scripts/dv.py vplan assess
```

`sources` は、計画のもとになる仕様書と検証項目表、`tools.lock.json` の版を書きます。`vplan assess` は、`work/assess/assess.json` の候補と足りない事実を戦略のシートに写し、ブロックごとの行を作ります。どちらも、変更の後にもう一度実行します。自分が書いたところだけを直し、ほかの列には触れません。

ほかの行は、人が書くか、AI アシスタントに[プロンプト](../ai/PROMPT_PLAN.ja.md)で下書きさせます。

### 計画を検査する

`dv.py vplan check` は、検証項目表に続けて計画を読みます。依存をたどり、どの作業の対象でもないブロックや検証項目を探し、担当ごとの作業をシート `team` と比べます。`--signoff` を付けると、レビューのない行もエラーにします。見積もりが正しいかどうかは分かりません。

### 回帰の結果を足す

```sh
python3 scripts/dv.py vplan progress work/regress/<名前>/sim work/regress/<名前>/evidence --coverage work/regress/<名前>/coverage/summary.json
```

`evidence` は `--evidence` を付けた回帰に、`formal` は `--formal` を付けた回帰にあります。どのディレクトリも `kirimasim-regress run` の出力です。項目の合否は kirimasim-regress が決めます。いくつか渡すと、1 行にまとまります。どれかで合格し、どれでも不合格でない項目が合格です。行の名前は、1 つ上のディレクトリの名前です。`--coverage` には、`dv.py cov-report` のまとめか、kirimasim のカバレッジファイルを渡します。`--coverage` がなければ、2 つのセルは空のままです。最後まで終わらなかった回帰と、もうシートにある回帰は断ります。

### サインオフ記録を書く

```sh
python3 scripts/mutate.py --out work/mutants
python3 scripts/dv.py signoff --regression work/final --nightly work/night1 work/night2 work/night3 \
  --mutants work/mutants/mutants.json --out docs/signoff/<名前>.md
```

記録は、サインオフを決める人に必要なものを 1 か所にまとめます。開いたままの点、版、結果、完了基準とその測定値、要求とその項目の合否です。コマンドは、数字をすべてツールのファイルから取り、`dv.py vplan check --signoff` も実行します。判断の欄は空のままです。すでにある記録には上書きしません。判断が書かれているかもしれないからです。

先にソースをコミットし、そのコミットで回帰を実行します。別のソースや、コミットしていないファイルで実行したときは、記録にそう書かれます。記録の読み方と例は [docs/signoff/](../signoff/README.ja.md) にあります。

### 報告書の数字を照合する

```sh
python3 scripts/dv.py figures report.docx --figures figures.toml --source regression=work/night1/summary.json plan=vplan/<名前>_plan.toml
```

アシスタントか人が週報を書き、数字ごとに出典を書いた一覧を添えます（[形式](../manual/REFERENCE.ja.md#報告書の数字)）。コマンドは、それぞれの数字を出典のファイルと比べます。報告書の中の、一覧にない数字も見つけます。[プロンプト](../ai/PROMPT_REPORT.ja.md)は、アシスタントに 2 つのファイルを頼みます。

## 変更した後にすること

リポジトリの多くのファイルは、コマンドがほかのファイルから作っています。だから、1 か所を変えたら、ほかの場所にも伝えます。

![何から何が決まるか。変更を先へ伝えるコマンド](../diagrams/after_a_change.ja.svg)

| 変えたもの | 実行するもの。この順に | 忘れると気づく検査 |
| --- | --- | --- |
| Word の仕様書 | `vplan diff --mark`、`vplan extract`、`vplan sources`、`vplan check`。行を直してから `vplan export`（[手順](#仕様書の新しい版を取り入れる)） | `generated`、`items` |
| レジスタ | `gen_regs.py`。次に、Word の表を直して上と同じ手順。その後 `vplan registers`、`vplan sources`、`vplan check`、`vplan export` | `generated`、`items` |
| 検証項目表 | `vplan sources`、`vplan check`、`vplan export` | `items` |
| 計画ブック | `vplan check`、`vplan export` | `items` |
| ブロックの一覧 | `dv.py assess`、`vplan assess`、`vplan export` | `assess`、`items` |
| RTL | フォーマルの対象なら `dv.py formal --block <ブロック>`。次に `mutate.py`、回帰の全体、`vplan progress` | パッチが当たらなくなると `mutants`。ほかに `formal`、`smoke` |
| `tb/formal/` にある、外側のモデル | `dv.py formal --block <ブロック>`、`mutate.py --formal` | `formal` |
| テスト、検証環境 | `dv.py sim --test <名前>`、回帰の全体、`vplan progress` | `smoke`。短いテストだけ |
| エージェント | `tests/sims/run.py`、回帰の全体 | `sims`、`smoke` |
| 文書 | `tools/check_docs.py` | `docs` |
| `tools.lock.json` のツールの版 | `dv.py doctor`、`vplan sources`、`vplan check`、`vplan export`、すべての検査、回帰の全体 | `items` |

- `vplan` で始まるものは、`dv.py` のコマンドです。回帰の全体とは、`dv.py regress --tag functional --evidence --formal` のことです。
- ブックの行を承認の後に変えたら、新しい承認が要ります。
- 回帰の全体を実行する検査はありません。それが要る行は、変えた人と[夜間回帰](#夜間回帰を実行する)が頼りです。
- プッシュの前に、すべての検査を実行します。

## すべてのチェックを実行する

```sh
python3 tools/local_ci.py
```
![OS ごとの検査範囲](../diagrams/ci_checks.ja.svg)

ワークフロー `ci.yml` と `formal.yml` は、このコマンドの検査を分担し、`--strict` を付けて実行します。CI で動く回帰は `smoke` です。ほかのテストは[夜間回帰](#夜間回帰を実行する)で動きます。手元での `commits` の検査には追跡先ブランチが必要です。

| ワークフロー | 始まるとき | OS と制限時間 | 実行するもの |
| --- | --- | --- | --- |
| `ci.yml` | `main` へのプッシュと、プルリクエストのたび | `ubuntu-24.04` と `macos-26`、40 分 | `commits`、`formal`、`unr` を除くすべての検査 |
| `formal.yml` | RTL、`tb/formal/` のモデル、ブロックの一覧、入れるバグ、ツールの版、この検査のスクリプトのどれかを変えた、`main` へのプッシュ。手動でも始められる | `ubuntu-24.04`、120 分 | 検査 `formal` と `unr` |
| `nightly.yml` | 毎日 17:23（UTC）。手動でも始められ、マスターシードも渡せる | `ubuntu-24.04`、300 分 | `dv.py regress --tag nightly` と、そのカバレッジを使う `dv.py unr` |
| `kirimasim-main.yml` | 毎週土曜 15:47（UTC）。手動でも始められる | `ubuntu-24.04`、350 分 | kirimasim の最新の状態での `dv.py regress --tag functional --evidence` |

テンプレートから作った案件では、後の 2 つは、[リポジトリの変数](#夜間回帰を実行する)を設定するまで自動では始まりません。

| チェック | 内容 |
| --- | --- |
| `licence` | ソースファイルのライセンスの2行 |
| `content` | 特定のマシンのパスがないこと。Word と Excel のファイルのプロパティ、コメント、変更履歴に、人や会社の名前がないこと |
| `generated` | それぞれのレジスタ記述から作ったファイルが記述と合い、CRC のモジュールが生成器の書くものと合い、`vplan/` が Word のファイルと合い、ブックのテンプレートがコマンドの書くものと合うこと |
| `items` | 検証項目表と計画に対する `dv.py vplan check` と `export --check` |
| `commits` | まだプッシュしていないコミットのアドレス、1行目、トレーラー |
| `docs` | `tools/check_docs.py --run`: リンク、英日の対、用語集の項目、印を付けたコマンド |
| `tests` | 単体試験 |
| `sims` | `tests/sims/run.py`: テンプレートの部品を、それぞれ単独でシミュレーションする |
| `smoke` | `dv.py regress --tag smoke`: 検証項目表の短いテストと、そのカバレッジ |
| `assess` | `dv.py assess`: ブロックの一覧の各ブロックを kirimasim が読めること |
| `mutants` | `scripts/mutate.py`: 入れたバグを、それぞれを狙った検査が見つけること |
| `formal` | `dv.py formal` と `scripts/mutate.py --formal`、それに、複数ファイルの小さな設計にわざと誤りを入れて試す `tests/formal/run.py`。ほかのチェックが終わってから始まる。CI では、調べるファイルが変わったときにワークフロー `formal.yml` が実行する |
| `unr` | 表 `unr/<ブロック>/toggles.toml` のあるブロックで `dv.py unr` を実行する。RTL の変更で、表の条件が正しくなくなることがあるため。`formal` の後に始まり、`formal.yml` も実行する |
| `trials` | kirimasim での [M0 の試行](../notes/m0-probes.ja.md) |
| `init` | テンプレートだけの検査。複製が `dv.py init` で案件になり、その案件が自分の検査に通ること |

まとめには、チェックごとに 1 つの言葉が出ます。

| 言葉 | 意味 |
| --- | --- |
| `pass` | 見たものはすべて正しい。見なかったものがあれば、その下の行に書く |
| `FAIL` | 誤りがある |
| `PART` | ツールがなく、一部を実行しなかった。何を実行しなかったかを表示する。合格ではなく、CI と同じ `--strict` を付けると不合格になる |
| `none` | この種類の検査の対象がまだない。新しい案件では普通のことだが、合格ではない。テンプレートでは不合格になる |
| `off` | `project.toml` がその決まりを無効にしている |

`--only <チェック>` で一部だけを実行できます。不合格のときのログは `work/` に残ります。

## 困ったとき

| メッセージ | 対処 |
| --- | --- |
| `kirimasim is not found` | `KIRIMASIM` に実行ファイルを設定するか、`PATH` に置く |
| `the UVM release is not here` | `dv.py fetch-uvm` を実行する。メッセージに `UVM_HOME` とあれば、この変数を直すか、消す |
| `no row of the item table has the tag` | 使えるタグの一覧がメッセージにある |
| `the download failed` | `fetch-uvm --archive` を使う |
| `the file has ... tracked change(s)` | Word で変更履歴を承諾するか元に戻し、保存してから取り出し直す |
| `it names a person or a company` | Word か Excel がファイルに名前を書き込んでいる。Word で個人情報を削除して保存し直す |
| `differs from the Word file` | `--check` なしで `dv.py vplan extract` を実行し、2 つのファイルを Word のファイルと一緒にコミットする |
| `has 2 files *_items.xlsx` | テンプレートの複製なら、[`dv.py init` を実行して](#複製から案件を作る)題材を消す。そうでなければ `--workbook` でブックを指定する |
| `the first lines are not those of the licence` | ファイルを `project.toml` の `header` の行で始めるか、`header` を変える |
| `the workbooks need openpyxl` | [Python のパッケージを入れ](#python-のパッケージを入れる)、環境を有効にする |
| `the specification does not have this text` | Word のファイルから、その箇所を写し直す。1 行に 1 か所ずつ、すべてその行の節から取る |
| `is not the version that was extracted` | Word のファイルが変わった。[新しい版を取り入れる](#仕様書の新しい版を取り入れる) |
| `there is no test ...`、`there is no cover ...` | 検証項目表が、ソースにないものを指定している。Args を直すか、テストを `tb/sim.toml` に足す |
| `is not the copy of` | 最後の書き出しのあとでブックが変わった。`dv.py vplan export` を実行する |
| `have changed since its runs` | カバレッジが違うソースのもの。回帰をやり直す |
| `the sources of kirimasim are not found` | `tools.lock.json` のコミットで[クローンする](#シリーズのほかのツール) |
| `the sources of kirimasim are at` | ソースを、`tools.lock.json` のコミットか、使っているシミュレータのコミットに[合わせる](#シリーズのほかのツール) |
| `differs from the release` | UVM のファイルが変更されている。ディレクトリを移してから取得し直す |
| `gap G2: this kirimasim executable does not export the functions of svdpi.h` | 0.6.2 の macOS 用アーカイブにある不足。固定した版を使う。[ツールの不足](../notes/tool-gaps.ja.md)を参照 |
| `cannot open DPI library` | `-sv_lib` には拡張子なしの名前を渡す。ファイルの拡張子は Linux が `.so`、macOS が `.dylib` |
