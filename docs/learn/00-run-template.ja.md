# チュートリアル 0　git clone から始める UVM シミュレーションとフォーマル検証

[English](00-run-template.md) · [講座の目次](README.ja.md) · [マニュアル](../manual/USER_MANUAL.ja.md)

確認した版：kirimasim 0.7.1、UVM 2020.3.2、kirimasim-regress ee3f6af、kirimasim-formal-native 1cecfc1、kirimasim-formal 5cca453。

テンプレートに付属する [DMA エンジン cmd_dma](../dut/overview.ja.md) に、64 バイトの COPY コマンドを 1 つ送ります。手順 1〜4 で、UVM のスコアボードが期待した完了と実際の完了が一致するところまで確認できます。手順 5 と 6 ではカバレッジの集計とスモーク回帰を試せます。割り込み回路を調べる場合は手順 4 から[手順 7 のフォーマル検証](#7-フォーマル検証)に進めます。

「Use this template」や `dv.py create` は使いません。`dv.py init --apply` を実行すると、演習で使う RTL とテストベンチが削除されます。クローンはテンプレートのまま残してください。

![初回に使うファイルと出力先、レポートと回帰に必要な追加ツール](../diagrams/template_run.ja.svg)

## 1. リポジトリを取得する

Linux x86-64（glibc 2.38 以降）または Apple シリコンの macOS 14 以降を使います。Git、curl、tar、Python 3.12（venv と pip を含む）、C++17 に対応した `c++` が必要です。C++ はシミュレーションから呼ぶ参照モデルのビルドに使います。

新しいターミナルで、書き込みのできるディレクトリから始めます。以下のコマンドは同じシェルで順番に実行してください。途中でエラーが出たら、その段階で止めて原因を確認します。

```sh
mkdir kirima-lab
cd kirima-lab
git clone https://github.com/kurochan001/kirimasim-uvm-template.git
cd kirimasim-uvm-template
git rev-parse --short HEAD
python3 --version
c++ --version
```

以降の作業場所は `kirima-lab/kirimasim-uvm-template` です。Python のパッケージは専用の仮想環境に入れます。

```sh
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install --require-hashes --only-binary :all: -r requirements.txt
```

## 2. kirimasim を用意する

クローンの隣に `tools` を作り、配布ファイルを選びます。

```sh
export KIRIMA_TOOLS="$(cd .. && pwd)/tools"
mkdir -p "$KIRIMA_TOOLS"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64 ;;
  Darwin-arm64) platform=macos-arm64 ;;
  *) platform=unsupported ;;
esac
printf '%s\n' "$platform"
```

`linux-x86_64` か `macos-arm64` と表示されたら次へ進みます。`unsupported` の場合は手順 1 の OS と CPU を確認します。配布ファイルの SHA-256 を、クローンした [tools.lock.json](../../tools.lock.json) と照合します。

```sh
archive="kirimasim-0.7.1-$platform.tar.gz"
curl -fL --retry 3 -o "$KIRIMA_TOOLS/$archive" \
  "https://github.com/kurochan001/kirimasim/releases/download/v0.7.1/$archive"
python3 - "$platform" "$KIRIMA_TOOLS/$archive" <<'PY'
import hashlib, json, pathlib, sys
pin = json.loads(pathlib.Path("tools.lock.json").read_text())["tools"]["kirimasim"]
with open(sys.argv[2], "rb") as f:
    digest = hashlib.file_digest(f, "sha256").hexdigest()
if digest != pin["archives"][sys.argv[1]]["sha256"]:
    raise SystemExit("SHA-256 mismatch")
print("SHA-256 OK")
PY
```

`SHA-256 OK` と表示された場合だけ展開します。続けて、このクローン専用の UVM を Accellera から取得します。`unset UVM_HOME` は現在のシェルで別の UVM が選ばれるのを防ぎます。

```sh
tar -xzf "$KIRIMA_TOOLS/$archive" -C "$KIRIMA_TOOLS"
export KIRIMASIM="$KIRIMA_TOOLS/kirimasim-0.7.1-$platform/bin/kirimasim"
"$KIRIMASIM" --version
unset UVM_HOME
python3 scripts/dv.py fetch-uvm
```

## 3. 実行前に版を確認する

```sh
python3 scripts/dv.py doctor
```

| 表示 | 確認すること |
| --- | --- |
| `ok` | kirimasim が `0.7.1 (e7a1e0c8ec14)`、UVM が `2020.3.2`。Python、openpyxl、et-xmlfile も確認します。 |
| `not found` | 初回は kirimasim-regress、kirimasim-unr、フォーマル検査器、VS Code 拡張がなくても動きます。 |
| `MISSING`、`DIFFERS` | 該当する行のツールを見直し、最後に `0 problem(s)` となることを確かめます。 |

## 4. 最初のテストを実行する

```sh
python3 scripts/dv.py sim --test t_smoke --seed 1 --cov --out work/first
```

初回は RTL、UVM テストベンチ、C++ 参照モデルのビルドも行います。`--seed 1` で乱数の初期値を指定し、`--cov` でカバレッジも記録します。端末に次の行が出れば合格です。

```text
pass  t_smoke  seed 1  work/first
```

ログから照合結果を抜き出し、性能モニタの測定値を表示します。

```sh
grep -E 'SCOREBOARD:|REGISTERS:|^UVM_(ERROR|FATAL) *:' work/first/run.log
python3 scripts/dv.py perf work/first
git status --short
```

ログの時刻やファイル名を省くと、次のようになります。

```text
SCOREBOARD: expected 1 completed 1 extra 0 missing 0 duplicate 0
REGISTERS: operations 31 failed 0
UVM_ERROR :    0
UVM_FATAL :    0
```

期待した 1 件が完了し、余分な完了、欠落、重複はすべて 0 件です。31 回のレジスタアクセスも成功しました。[第 2 章](02-first-test.ja.md)でその内訳を説明します。`perf` の `bytes` は 64、`busy` は 25 サイクルでした。出力を作成しても `git status --short` は空のままです。

| ファイル | 見るところ |
| --- | --- |
| `work/first/run.log` | テスト名、スコアボード、UVM のエラー数。失敗時は最初のエラーから読みます。 |
| `work/first/run.json` | テスト名、シード、合否を示す `passed`、不合格の理由 `reasons` |
| `work/first/perf.json` | コマンドごとの測定値。`dv.py perf` が読みます。 |
| `work/first/coverage.json` | 手順 5 で集計するカバレッジの生データ |

ここで終了しても構いません。次は、同じテストに `--seed 2 --waves` を指定し、出力先も変えてみます。波形は `work/second/waves.fst` です。

```sh
python3 scripts/dv.py sim --test t_smoke --seed 2 --waves --out work/second
```

## 5. カバレッジを表にする（任意）

レポートの作成には、配布バイナリに含まれない `tools/merge_coverage.py` が必要です。kirimasim のソースを同じリリースのタグで取得します。シミュレータのビルドは不要です。

```sh
git clone --depth 1 --branch v0.7.1 \
  https://github.com/kurochan001/kirimasim.git "$KIRIMA_TOOLS/kirimasim"
git -C "$KIRIMA_TOOLS/kirimasim" rev-parse --short=12 HEAD
python3 scripts/dv.py cov-report work/first --out work/first-report
head -n 12 work/first-report/coverage.md
```

タグを指定したので `detached HEAD` と表示されます。コミットが `e7a1e0c8ec14` であることを確認してください。`work/first-report/coverage.md` を開きます。集計したのはシード 1 の 1 回分です。64 バイトの COPY だけでは未到達のビンが残ります。

## 6. スモーク回帰を実行する（任意）

手順 5 のソースに加えて、検証項目表からテストを選ぶ kirimasim-regress を取得します。項目表と TOML の写しが一致していることも確認します。

```sh
git clone https://github.com/kurochan001/kirimasim-regress.git \
  "$KIRIMA_TOOLS/kirimasim-regress"
git -C "$KIRIMA_TOOLS/kirimasim-regress" checkout --detach ee3f6afd4d00bf41ddd6d32b182d6ed1f7880e13
python3 scripts/dv.py doctor
python3 scripts/dv.py vplan check
python3 scripts/dv.py vplan export --check
```

`kirimasim-regress` の行が `ok` になり、両ブックの検査と写しの照合が通ったら、最大 2 並列で実行します。

```sh
python3 scripts/dv.py regress --tag smoke --jobs 2 --out work/smoke-01
head -n 12 work/smoke-01/coverage/coverage.md
git status --short
```

`the item has no test` は、計画にある項目のうち、まだテストを割り当てていないものを示します。結果の `partial regression` は、タグで一部のテストを選んだためです。実行したテストの成否は `work/smoke-01/sim/summary.md`、カバレッジは `work/smoke-01/coverage/coverage.md` で確認します。同じ回帰をもう一度実行するときは、新しい出力先を指定します。

| 実行した範囲 | 合格 | カバーグループ | cover 文 | 行 | 分岐 | トグル |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `t_smoke`、シード 1 | 1/1 | 80/433 | 14/165 | 88.1% | 82.9% | 30.8% |
| `smoke` タグ、7 本 | 11/11 | 256/433 | 53/165 | 93.1% | 90.7% | 82.6% |

`t_smoke` は 1 本のテスト名で、`smoke` はテストを選ぶタグです。全 94 回の機能回帰とフォーマル検査の範囲は [0.7.1 の確認結果](../notes/kirimasim-0.7.1.ja.md)を参照してください。

## 7. フォーマル検証

手順 4 の環境で、割り込み回路 [cmd_dma_irq.sv](../../rtl/cmd_dma_irq.sv) を調べます。完了通知が所定の件数に届かないとき、タイムアウトより早く割り込みが出る入力や初期状態はあるでしょうか。まず通常の RTL を調べ、次に不具合を入れたコピーで反例を探します。手順 5 と 6 の追加ツールは 7.4 で使います。

### 7.1 検査器を準備する

初回は [必要なもの](../guide/formal-tools.ja.md#必要なもの)を確認し、同じターミナルで手順 2 のツール置き場に移動します。

```sh
template_dir="$PWD"
cd "$KIRIMA_TOOLS"
```

ここで [検査器をビルドする手順](../guide/formal-tools.ja.md#ビルドする)だけを順に実行します。kirimasim-formal-native は Z3 を、kirimasim-formal は CaDiCaL を使います。両方をビルドしたらテンプレートに戻ります。

```sh
cd "$template_dir"
```

ビルド済みの場合はここから始めます。検査器 2 つのコミットが `doctor` で `ok` になり、実行ファイルが起動し、7.3 に使う `patch` のパスが表示されることを確認します。

```sh
python3 scripts/dv.py doctor
"$KIRIMA_TOOLS/kirimasim-formal-native/build/kirimasim-formal-native" --version
"$KIRIMA_TOOLS/kirimasim-formal/target/release/informal" --version
command -v patch
```

### 7.2 通常の回路で割り込みのタイミングを調べる

ほかの回帰やビルドが終わってから実行します。検査には時間制限があります。

```sh
python3 scripts/dv.py formal --block cmd_dma_irq --out work/irq-good
grep -A 5 -E '/(ap_not_early|cp_count_before_time)"' work/irq-good/formal.json
```

実行時間を省くと、次の結果になります。

```text
pass  cmd_dma_irq        2 samples  8 of 8 assertions hold, 5 of 5 covers are reached
1 of 1 targets pass
```

| `formal.json` で見るもの | この例で分かること |
| --- | --- |
| `ap_not_early` が `bounded` | 仮定の下で調べた 2 サンプルの範囲では、件数によらない割り込みが早く出る反例はありません。 |
| `cp_count_before_time` が `reached` | タイマーの残りが 2 のとき、時間切れより先に件数の条件を満たす例が少なくとも 1 つあります。 |
| `engine` | この 2 件には両方の検査器の名前が並びます。 |

2 サンプルで長いタイマーを調べられるのは、リセット中か、条件 `sound` を満たす任意の状態から始められるためです。`ap_sound` で次の状態もこの条件を保つことを確かめます。[第 10 章](10-formal.ja.md)で、この不変条件の役割を説明します。

### 7.3 早すぎる割り込みを検出し、反例を再現する

[irq_early.patch](../../mutants/irq_early.patch) は、時間切れの判定を `timer_q <= 1` から `timer_q <= 3` に変えます。次のコマンドが作業用のコピーにだけ変更を加え、検査器が見つけた反例を kirimasim で自動的に再現します。

```sh
python3 scripts/mutate.py --formal --only irq_early --out work/irq-bug
```

```text
detected  irq_early                ap_not_early at sample 0 with kirimasim-formal-native and kirimasim-formal, and in the replay
1 of 1 mutants give a counterexample that the simulation confirms
```

この実験では `detected` が成功です。検査器が見つけたアサーション違反を、同じサンプルで再現できたことを示します。今回は `with` の後に両方の検査器名が並び、両者が違反を検出したことも分かります。`sample 0` は最初に観測したクロックの立ち上がりです。次の `sim.log` に出る `Assertion failed` が再現の証拠です。

```sh
replay=work/irq-bug/irq_early/out/cmd_dma_irq/replay_ap_not_early
grep -E 'force dut\.(age_q|timer_q|timeout_q)' "$replay/stimulus.sv"
grep 'Assertion failed' "$replay/sim.log"
ls "$replay/replay.vcd"
git status --short
```

今回の `stimulus.sv` の初期値を 10 進数に直すと、設定値 `timeout_q` は 256、経過 `age_q` は 255、残り `timer_q` は 2 でした。待ち始めを 1 と数えるため、255 + 2 = 256 + 1 です。件数の条件は未成立ですが、変更後の回路では残り 2 で `set` が 1 になり、1 サイクル早く割り込みが出ます。反例の値は検査器によって変わることがあります。

図では時間切れの条件に注目するため、件数を簡略化しました。実際の反例も図の各行も `cpl = 0` で、`by_count = 0` です。

![独立した 4 つの初期状態を比較すると、残りが 3 と 2 のときに変更後の回路だけが早く割り込みを出す](../diagrams/formal_tutorial.ja.svg)

波形ビューアで `replay.vcd` を開き、最初の立ち上がり直前の `age_q`、`timer_q`、`by_count`、`by_time`、`set` を見比べてください。`git status --short` は空のままです。

### 7.4 スモーク回帰にフォーマル検証を加える（任意）

手順 5 と 6 のツールがあれば、`--formal` を追加して、スモークテストの後に検証項目表のフォーマル検査を 1 件ずつ実行できます。

```sh
python3 scripts/dv.py regress --tag smoke --formal --jobs 2 --out work/smoke-formal
head -n 11 work/smoke-formal/sim/summary.md work/smoke-formal/formal/summary.md
git status --short
```

| 結果のファイル（`work/smoke-formal/` 以下） | 今回の結果 |
| --- | --- |
| `sim/summary.md` | シミュレーション 11/11 回合格 |
| `coverage/coverage.md` | シミュレーションのカバーグループは手順 6 と同じ 256/433 ビン |
| `formal/summary.md` | フォーマル検証 8/8 項目合格。7.2 の 1 ブロック内の 8 件のアサーションとは集計単位が異なります。 |

各項目の `formal/runs/*/unseeded/attempt-1/output.log` にある `note:` も確認してください。今回は `cmd_dma_regs` では kirimasim-formal だけが、`crc32c_x16` の等価性では制限時間内に kirimasim-formal-native だけが答えを出しました。判定の詳細は [0.7.1 の確認結果](../notes/kirimasim-0.7.1.ja.md)にあります。

## 別のターミナルで再開する

`kirima-lab/kirimasim-uvm-template` に移動して次を実行し、手順 4 または 7 に戻ります。クローンやダウンロードを繰り返す必要はありません。

```sh
. .venv/bin/activate
export KIRIMA_TOOLS="$(cd .. && pwd)/tools"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) platform=linux-x86_64 ;;
  Darwin-arm64) platform=macos-arm64 ;;
  *) platform=unsupported ;;
esac
export KIRIMASIM="$KIRIMA_TOOLS/kirimasim-0.7.1-$platform/bin/kirimasim"
unset UVM_HOME
python3 scripts/dv.py doctor
```

## うまく動かないとき

| 症状 | 対処 |
| --- | --- |
| `scripts/dv.py` が見つからない | `pwd` でクローンのルートにいることを確認します。 |
| UVM の取得に失敗した | [手元のアーカイブを使う方法](../manual/USER_MANUAL.ja.md#uvm-を取得する)を試します。 |
| `no C++ compiler` | `c++ --version` を確認します。別名のコンパイラを使うときは `CXX` にその実行ファイルを指定します。 |
| `the sources of kirimasim are not found` | 手順 5 のクローン先と `KIRIMA_TOOLS` を確認します。配布アーカイブとソースは別のディレクトリです。 |
| 回帰やフォーマル検証で `exists already` | `--out` に未使用の名前を指定します。続く `grep` や `replay` のパスも同じ名前に変えてください。 |

2026-12-22 に Linux x86-64 で新しいクローンから実行しました。手順 7 では、固定したコミットからビルド済みの両検査器を再利用しました。macOS の手順は、この確認では未実行です。
