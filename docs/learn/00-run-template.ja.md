# チュートリアル 0　git clone から始める UVM シミュレーション、フォーマル検証、UNR

[English](00-run-template.md) · [講座の目次](README.ja.md) · [マニュアル](../manual/USER_MANUAL.ja.md)

確認した版：kirimasim 0.7.1、UVM 2020.3.2、kirimasim-regress ee3f6af、kirimasim-formal-native 1cecfc1、kirimasim-formal 5cca453、kirimasim-unr c29566a、kirimasim-formal-tests 73d3581、Surfer 0.7.0。

テンプレートに付属する [DMA エンジン cmd_dma](../dut/overview.ja.md) に、64 バイトの COPY コマンドを 1 つ送ります。手順 1〜4 で、UVM のスコアボードが期待した完了と実際の完了が一致するところまで確認できます。手順 5 と 6 ではカバレッジの集計とスモーク回帰を試せます。割り込み回路を調べる場合は手順 4 から[手順 7 のフォーマル検証](#7-フォーマル検証)に進めます。[手順 8](#8-unr-で未達の原因を調べて検証パターンを追加する) では、未達のカバーを UNR で調べて UVM に検証パターンを追加します。[手順 9 の制約付きランダム検証](#9-制約付きランダム検証)は手順 4 の直後から試せます。[手順 10](#10-未達の場合がどのプロパティを破るかを調べる) では、到達できる未達の場合について、プロパティが破れる入力とサンプルを調べ、波形を Surfer で表示します。

「Use this template」や `dv.py create` は使いません。`dv.py init --apply` を実行すると、演習で使う RTL とテストベンチが削除されます。クローンはテンプレートのまま残してください。

![初回に使うファイルと出力先、レポートと回帰に必要な追加ツール](../diagrams/template_run.ja.svg)

## 1. リポジトリを取得する

Linux x86-64（glibc 2.38 以降）または Apple シリコンの macOS 14 以降を使います。Git、curl、tar、Python 3.12 以降（venv と pip を含む）、C++17 に対応した `c++` が必要です。C++ はシミュレーションから呼ぶ参照モデルのビルドに使います。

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
| `not found` | そのツールのクローンが、まだ `KIRIMA_TOOLS` にありません。初回は kirimasim-regress、kirimasim-unr、フォーマル検査器、VS Code 拡張がなくても動きます。 |
| `MISSING`、`DIFFERS` | 該当する行のツールを見直し、最後に `0 problem(s)` となることを確かめます。 |

## 4. 最初のテストを実行する

```sh
python3 scripts/dv.py sim --test t_smoke --seed 1 --cov --out work/first
```

GNU Make を使う場合は、上のコマンドを `make run TEST=t_smoke SEED=1 COV=1 OUT=work/first` に置き換えられます。出力先もファイルも同じなので、どちらか一方を実行してください。詳しくは [Makefile の使い方](../manual/USER_MANUAL.ja.md#makefile-の使い方)をご覧ください。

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
| `work/first/result.json`、`work/first/measurements.json` | スクリプトと kirimasim-regress が読みます。ここでは使いません。 |

ここで終了しても構いません。次は、同じテストに `--seed 2 --waves` を指定し、出力先も変えてみます。波形は `work/second/waves.fst` です。ビューアは [FAQ](../FAQ.ja.md#wavesfst-は何で開きますか) にあります。すでにあるディレクトリを指定すると、`dv.py sim` は前の実行のファイルを断りなく置き換えます。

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

タグを指定したので `detached HEAD` と表示されます。タグが `is not a commit!` という警告も出ることがありますが、問題はありません。コミットが `e7a1e0c8ec14` であることを確認してください。`work/first-report/coverage.md` を開きます。集計したのはシード 1 の 1 回分です。64 バイトの COPY だけでは未到達のビンが残ります。手順 6 の表の数字は、コマンドが最後に表示する `cmd_dma: 1 runs; ...` の行にあります。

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

`kirimasim-regress` の行が `ok` になり、両ブックに `0 error(s), 0 warning(s)` の行が出れば合格です。`differs from the assessment` の行は注記で、規則が提案する方法と違うものを人が選んだことを示します。続いて、最大 2 並列で実行します。

```sh
python3 scripts/dv.py regress --tag smoke --jobs 2 --out work/smoke-01
head -n 12 work/smoke-01/coverage/coverage.md
git status --short
```

GNU Make なら、上のブロックの 1 行目を `make regress TAG=smoke JOBS=2 OUT=work/smoke-01` に置き換えられます。回帰は新しい出力先を必要とするので、どちらか一方で実行します。

警告 `the item has no test` に出る 3 項目は、人がレビューで判定するものです。最後の行の `3 items not run` も、この 3 項目です。結果に `This regression is partial` とあるのは、タグで一部のテストを選んだためです。実行したテストの成否は `work/smoke-01/summary.md`、カバレッジは `work/smoke-01/coverage/coverage.md` で確認します。同じ回帰をもう一度実行するときは、新しい出力先を指定します。

| 実行した範囲 | 合格 | カバーグループ | cover 文 | 行 | 分岐 | トグル |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `t_smoke`、シード 1 | 1/1 | 125/721 | 25/231 | 87.8% | 83.4% | 35.1% |
| `smoke` タグ、7 本 | 11/11 | 411/721 | 85/231 | 93.0% | 91.2% | 87.0% |

`t_smoke` は 1 本のテスト名で、`smoke` はテストを選ぶタグです。フォーマル検査も含む回帰の全体は、[第 12 章](12-regression.ja.md)と [M8 の記録](../notes/m8-regression.ja.md)を参照してください。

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

kirimasim-formal をビルドすると、`informal` と `kirimasim-formal` の 2 つのプログラムができます。ここのスクリプトは前者を、手順 10 は後者を使います。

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
| `cp_count_before_time` が `reached` | タイマーの残りが 2 のとき、時間切れより先に件数の条件を満たす例が少なくとも 1 つあります。`depth` が 3 なのは、このブロックのカバーを、アサーションより 1 サンプル多く調べるためです。 |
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

今回の `stimulus.sv` の初期値を 10 進数に直すと、設定値 `timeout_q` は 256、経過 `age_q` は 255、残り `timer_q` は 2 でした。待ち始めを 1 と数えるため、255 + 2 = 256 + 1 です。件数の条件は未成立ですが、変更後の回路では残り 2 で `set` が 1 になり、この状態からは 1 サイクル早く割り込みが出ます。リセットから始めた場合は、残り 3 で出るので 2 サイクル早くなります。反例の値は変わることがあります。Mac での実行では 128、127、2 でした。

図では時間切れの条件に注目するため、件数を簡略化しました。実際の反例も図の各行も `cpl = 0` で、`by_count = 0` です。

![独立した 4 つの初期状態を比較すると、残りが 3 と 2 のときに変更後の回路だけが早く割り込みを出す](../diagrams/formal_tutorial.ja.svg)

再生のディレクトリには、これらの値を 16 進数で並べた表 `counterexample.txt` と、波形ビューア Surfer の表示を整える `view.sucl` もあります。開き方は[手順 10.4](#104-kirimasim-で再生しsurfer-で波形を見る)で説明します。`replay.vcd` で、最初の立ち上がり直前の `age_q`、`timer_q`、`by_count`、`by_time`、`set` を見比べてください。`git status --short` は空のままです。

### 7.4 スモーク回帰にフォーマル検証を加える（任意）

手順 5 と 6 のツールがあれば、`--formal` を追加して、スモークテストの後に検証項目表のフォーマル検査を 1 件ずつ実行できます。

```sh
python3 scripts/dv.py regress --tag smoke --formal --jobs 2 --out work/smoke-formal
head -n 11 work/smoke-formal/sim/summary.md work/smoke-formal/formal/summary.md
git status --short
```

macOS arm64 では 3 分から 4 分かかりました。1 つの項目が、何も表示しないまま 2 分ほど続くことがあります。

| 結果のファイル（`work/smoke-formal/` 以下） | 今回の結果 |
| --- | --- |
| `sim/summary.md` | シミュレーション 11/11 回合格 |
| `coverage/coverage.md` | シミュレーションのカバーグループは手順 6 と同じ 411/721 ビン |
| `formal/summary.md` | フォーマル検証 8/8 項目合格。7.2 の 1 ブロック内の 8 件のアサーションとは集計単位が異なります。 |

各項目の `formal/runs/*/unseeded/attempt-1/output.log` にある `note:` も確認してください。今回は `cmd_dma_regs` では kirimasim-formal だけが、`crc32c_x16` の等価性では制限時間内に kirimasim-formal-native だけが答えを出しました。判定の詳細は [0.7.1 の確認結果](../notes/kirimasim-0.7.1.ja.md)にあります。

## 8. UNR で未達の原因を調べて検証パターンを追加する

[0.7.1 の機能回帰](../notes/kirimasim-0.7.1.ja.md)で 1 回も成立しなかった [cmd_dma_check.sv](../../rtl/cmd_dma_check.sv) の `cp_unused` を、UVM テストでカバーします。まず [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr) で到達例を探し、その入力をヒントにテストを 1 ケース増やします。RTL とカバー条件は変えません。いまは `t_unused_fields` がこのカバーに届きますが、そのテストがまだない時点のつもりで進めてください。

```systemverilog
cp_unused: cover property (@(posedge clk) valid && opcode == NOP && status == OK && len > 13'd4096 && src[2:0] != 3'd0);
```

データを転送する命令では長さの上限は 4096 バイトです。何も転送しない NOP では、長さもアドレスも使いません。長さが上限を超え、転送元アドレスが 8 バイト境界からずれていても、正常終了する場面がこのカバーの狙いです。

![未達の NOP を UNR で調べ、ブロック単独で HIT、UVM で 5 サンプルの成立を確認する流れ](../diagrams/unr_tutorial.ja.svg)

### 8.1 追加前の UVM カバレッジを測る

手順 4 の環境、手順 5 の集計用ソース、手順 7.1 の kirimasim-formal-native を使います。Python 3.12 以降で、テンプレートのルートから始めます。kirimasim-unr をまだ取得していない場合は次を実行します。

```sh
git clone https://github.com/kurochan001/kirimasim-unr.git \
  "$KIRIMA_TOOLS/kirimasim-unr"
git -C "$KIRIMA_TOOLS/kirimasim-unr" checkout --detach c29566a78510920cc439b3a1803522062d56a07e
python3 scripts/dv.py doctor
```

`doctor` で kirimasim-unr が `c29566a78510` であることを確認します。以下は同じシェルで進めてください。再実行時は `unr-01` を `unr-02` など未使用の名前に変えます。

```sh
lab="$PWD/work/unr-01"
mkdir "$lab"
python3 scripts/dv.py sim --test t_bad_cmd --seed 1 --cov --out "$lab/before"
python3 scripts/dv.py cov-report "$lab/before" --out "$lab/before-report"
grep -F 'tb_top.u_dut.u_check.cp_unused":' "$lab/before-report/summary.json"
```

`t_bad_cmd` は合格しますが、`"tb_top.u_dut.u_check.cp_unused": 0` と表示されます。[既存の NOP](../../tb/seq/cmd_dma_command_vseqs.svh) は SRC が非整列でも LEN が 0 で、`len > 4096` を満たしません。

### 8.2 ブロック単独で MISS を確認し、到達例を探す

kirimasim-unr は 1 回のシミュレーションの結果と、その実行で採取したカバレッジを照合します。UVM の実行に使うオプションには未対応のものがあるため、同じ RTL を[小さなテストベンチ](unr/tb.sv)から駆動します。[解析計画](unr/plan.json)では、ブロック内の 6 件の cover のうち `tb.dut.cp_unused` だけを選びます。ここでは kirimasim-unr の CLI を直接使います。検査器は `native`、探索の深さは 2 サンプルです。`--rerun-baseline` で最初の実行をやり直し、設計とカバレッジが一致することも確認します。

```sh
(
  set -e
  mkdir "$lab/short"
  cp rtl/cmd_dma_check.sv docs/learn/unr/tb.sv docs/learn/unr/plan.json "$lab/short/"
  cd "$lab/short"
  "$KIRIMASIM" --top=tb cmd_dma_check.sv tb.sv --coverage=coverage.json --result=result.json
  export PYTHONPATH="$KIRIMA_TOOLS/kirimasim-unr"
  python3 -m kirimasim_unr scan plan.json --out scan
  python3 -m kirimasim_unr analyze plan.json --out analysis --rerun-baseline \
    --native "$KIRIMA_TOOLS/kirimasim-formal-native/build/kirimasim-formal-native"
  grep -E '"(scan|verdict|reason)"' analysis/report.json
  grep -E '(valid|opcode|len|src) = ' analysis/evidence/*/native/replay/replay-1/tb.sv
)
```

| 出力 | 読み方 |
| --- | --- |
| `scan` の `MISS 1` | LEN が 0 の NOP で 1 回測定し、成立は 0 回でした。 |
| `analyze` の `REACHABLE` と `WITNESS_REPLAYED` | 元の実行の再現性を確認し、検査器が見つけた到達例を kirimasim で再生できました。この段階では UVM での対象の成立回数は 0 のままです。 |
| `INCONCLUSIVE` | 時間や探索の深さなどの制限で判定できません。未達のまま残します。 |

今回の再生用 `tb.sv` では、最初のサンプルで `valid = 1`、`opcode = 0`（NOP）、`len = 13'b1000000000001`（4097）、`src = 1` でした。検査器が別の値を選んでも、条件を満たす最小の長さは 4097 です。

この計画は到達例を探す設定で、到達不能の証明は行いません。`MISS` や `INCONCLUSIVE` を理由にカバーを除外できません。別の計画で `UNREACHABLE` と証明された場合は、仮定が実機の動作を制限しすぎていないか、対象が一致するかをレビューします。

### 8.3 検証パターンを追加し、HIT を確認する

まずブロック単独で `+long_nop` を指定します。変わるのは NOP の LEN だけです。テストベンチは `status == OK` と、データの読み書きが両方とも無効であることを検査します。

```sh
(
  set -e
  mkdir "$lab/long"
  cp rtl/cmd_dma_check.sv docs/learn/unr/tb.sv docs/learn/unr/plan.json "$lab/long/"
  cd "$lab/long"
  "$KIRIMASIM" --top=tb cmd_dma_check.sv tb.sv +long_nop --coverage=coverage.json --result=result.json
  export PYTHONPATH="$KIRIMA_TOOLS/kirimasim-unr"
  python3 -m kirimasim_unr scan plan.json --out scan
)
```

`HIT 1` になったら、同じ条件を UVM に持ち込みます。[演習用パッチ](unr/add-nop.patch)は `t_bad_cmd` が使う `cmd_dma_limits_vseq` に次の 1 行を追加します。既存の LEN が 0 のケースも残します。

```systemverilog
expect_status(OK, "NOP ignores large LEN and unaligned SRC", NOP, 4097, src + 1, 32'hffff_ffff);
```

次のコマンドは、手元のコミットから `$lab/uvm` に作ったコピーだけを変更します。`src` は整列済みなので `src + 1` で下位 3 ビットが 0 以外になります。期待値 `OK` と異なる完了ステータスが返ると、テストは不合格です。

```sh
(
  set -e
  git clone --local . "$lab/uvm"
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  git -C "$lab/uvm" apply --check "$PWD/docs/learn/unr/add-nop.patch"
  git -C "$lab/uvm" apply "$PWD/docs/learn/unr/add-nop.patch"
  cd "$lab/uvm"
  git diff -- tb/seq/cmd_dma_command_vseqs.svh
  python3 scripts/dv.py sim --test t_bad_cmd --seed 1 --cov --out "$lab/after"
  python3 scripts/dv.py cov-report "$lab/after" --out "$lab/after-report"
)
```

### 8.4 UVM でもカバーできたことを確認する

変更前後でテストベンチが異なるため、別々に作成したレポートを比較します。元のクローンで `git status --short` が空のままかも確認します。

```sh
grep -F 'tb_top.u_dut.u_check.cp_unused":' "$lab/before-report/summary.json" "$lab/after-report/summary.json"
grep -E 'SCOREBOARD:|^UVM_(ERROR|FATAL) *:' "$lab/before/run.log" "$lab/after/run.log"
git status --short
```

| 実測値（UVM はシード 1） | 追加前 | 追加後 |
| --- | ---: | ---: |
| ブロック単独の `tb.dut.cp_unused` | MISS（0/1） | HIT（1/1） |
| UVM の `tb_top.u_dut.u_check.cp_unused` の成立回数 | 0 | 5（Covered） |
| UVM で到達した cover 文 | 55/219 | 56/219 |
| スコアボードの完了数 / 期待数 | 60/60 | 61/61 |
| `UVM_ERROR` / `UVM_FATAL` | 0 / 0 | 0 / 0 |

追加したコマンドは 1 件です。[トップの接続](../../rtl/cmd_dma_top.sv)では、コマンドがキューの先頭にある間、`u_check.valid` が有効です。この例では 5 回の立ち上がりでカバー条件が成立しました。判定の目安は、テストが合格し、対象の成立回数が 0 から 1 以上に変わることです。

## 9. 制約付きランダム検証

手順 4 の環境だけで実行できます。COPY の転送元を 4 KiB 境界の 8 バイト手前に置き、長さを 7、8、9 バイトからランダムに選びます。境界をまたぐのはどの長さでしょうか。予想してから、生成したコマンドと完了時のカバレッジを照合します。

![転送元のページ内位置は 4088。7 バイトなら 1 バイト残り、8 バイトならページ末尾、9 バイトなら次ページの先頭まで使う](../diagrams/random_tutorial.ja.svg)

### 9.1 通常のランダムテストを実行する

テンプレートのルートで、AXI に待ち時間を入れながら 40 件のコマンドを処理する `t_backpressure` を実行します。以降は同じシェルで進めてください。やり直すときは `random-01` を未使用の名前に変えます。

```sh
lab="$PWD/work/random-01"
mkdir "$lab"
python3 scripts/dv.py sim --test t_backpressure --seed 1 --cov --out "$lab/base"
grep -F 'SCOREBOARD:' "$lab/base/run.log"
```

`expected 40 completed 40` と表示されます。[コマンドのクラス](../../tb/env/cmd_dma_item.svh)には、乱数で決める `rand` 変数と、その値の候補や重みを指定する `constraint` があります。通常のテストは NOP、COPY、FILL、CRC の 4 種類を生成できます。

### 9.2 このテストだけに制約を加える

[演習用パッチ](random/boundary-copy.patch)をローカルクローンに適用します。変更するのは [cmd_dma_backpressure_vseq](../../tb/seq/cmd_dma_command_vseqs.svh) のコマンド生成部分です。AXI の待ち時間の設定や転送結果の照合はそのまま使います。

```sh
git clone --local . "$lab/uvm"
git -C "$lab/uvm" apply --check "$PWD/docs/learn/random/boundary-copy.patch"
git -C "$lab/uvm" apply "$PWD/docs/learn/random/boundary-copy.patch"
git --no-pager -C "$lab/uvm" diff -- tb/seq/cmd_dma_command_vseqs.svh
```

パッチの中心は次の部分です。`randomize() with` は、その呼び出しにだけ制約を加えます。

```systemverilog
cmd_dma_item t = cmd_dma_item::type_id::create("command");
int queue_index = n % cfg.num_sq;
must(t.randomize() with {
  sq == local::queue_index;
  opcode == COPY;
  len inside {7, 8, 9};
  src_line == 511;
  dst_line inside {[0:510]};
});
t.src = host.place(8 * t.src_line);
t.dst = host.place(8 * t.dst_line);
`uvm_info("BOUNDARY", t.convert2string(), UVM_LOW)
```

| 制約 | 固定すること、乱数で選ぶこと |
| --- | --- |
| `sq == local::queue_index` | ループ側で選んだ投入キューを使います。標準構成では 0 と 1 を交互に指定します。 |
| `opcode == COPY` | 40 件すべてを COPY にします。 |
| `len inside {7, 8, 9}` | 長さの候補を 3 つに絞ります。同じ値も繰り返し選べます。各値が同じ回数出る保証はありません。 |
| `src_line == 511` | 1 単位は 8 バイトなので、転送元のページ内位置は 4088 です。 |
| `dst_line inside {[0:510]}` | 転送先の位置は 8 バイト単位でランダムに選びます。最大でも 4080 なので 9 バイト転送してもページ内に収まります。 |

[host.place](../../tb/env/cmd_dma_host.svh) がコマンドごとに別の領域を割り当てます。固定したのは転送元アドレスの下位 12 ビットです。[must](../../tb/seq/cmd_dma_base_vseq.svh) は乱数生成に失敗したときにテストを止めます。

### 9.3 シードを変えて実行し、最初のシードで再現する

```sh
(
  set -e
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  cd "$lab/uvm"
  python3 scripts/dv.py sim --test t_backpressure --seed 1 --cov --out "$lab/seed1"
  python3 scripts/dv.py sim --test t_backpressure --seed 2 --cov --out "$lab/seed2"
  python3 scripts/dv.py sim --test t_backpressure --seed 1 --cov --out "$lab/repeat"
)
```

`[BOUNDARY]` の行で、生成時の長さとアドレスを確認します。[集計スクリプト](random/check.py)は `perf.json` の完了記録と `coverage.json` の[カバーポイント](../../tb/env/cmd_dma_coverage.svh)を照合します。

```sh
grep -F '[BOUNDARY] SQ' "$lab/seed1/run.log" | head -n 3
grep -E 'SCOREBOARD:|^UVM_(ERROR|FATAL) *:' "$lab/seed1/run.log"
python3 docs/learn/random/check.py "$lab"
git status --short
```

シード 1 で生成した最初の 3 件の抜粋です。アドレスは 16 進数です。

```text
LEN 8 SRC 55800ff8 DST b4002588
LEN 7 SRC 69804ff8 DST e7206838
LEN 9 SRC d7808ff8 DST 18c0ae98
```

### 9.4 狙った条件が増えたかを読む

長さの列は COPY の件数です。SRC と DST はそれぞれ転送元と転送先が 4 KiB 境界をまたいだ件数です。

| 実行 | COPY | 7 バイト | 8 バイト | 9 バイト | SRC | DST | `cg_cmd` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 通常・シード 1 | 6 | 0 | 2 | 0 | 0 | 0 | 72/127 |
| 制約追加・シード 1 | 40 | 20 | 7 | 13 | 13 | 0 | 23/127 |
| 制約追加・シード 2 | 40 | 12 | 12 | 16 | 16 | 0 | 23/127 |
| シード 1 再実行 | 40 | 20 | 7 | 13 | 13 | 0 | 23/127 |

転送元のページ内位置と長さの合計が 4096 を超えると、`cp_src_crosses[1]` に数えられます。8 バイトなら合計はちょうど 4096 で、最終バイトは位置 4095 です。9 バイトの場合だけ次のページに届くため、制約追加後の 9 バイトの件数と SRC の件数が一致します。

4 回とも 40 件が完了し、`UVM_ERROR` と `UVM_FATAL` は 0 件でした。`Seed 1 repeated` は、シード 1 の 2 回でビルドのダイジェスト、生成した 40 件のコマンドの表示内容、完了記録が一致したことを示します。再現するときはテスト名、シード、ソース、ツールの版とオプションをそろえます。

今回は転送元の境界越えを増やせました。一方、命令の種類と長さを絞ったため、`cg_cmd` 全体の到達ビン数は減りました。広い範囲を試す通常のテストと、境界を集中的に試すテストを併用します。[第 7 章](07-random.ja.md)では長さの重み付けを変えて比較できます。

### 9.5 制約が矛盾した場合を試す（任意）

演習用コピーの `$lab/uvm/tb/seq/cmd_dma_command_vseqs.svh` で、`len inside {7, 8, 9};` の直後に `len == 64;` を 1 行追加して実行します。

```sh
(
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  cd "$lab/uvm" || exit 1
  python3 scripts/dv.py sim --test t_backpressure --seed 1 --cov --out "$lab/conflict"
)
```

ここだけは終了コード 1 の `FAIL` が期待結果です。両方を満たす長さがないので、`randomize()` が 0 を返し、`UVM_FATAL` に `[RANDOMIZE]` が出ます。`$lab/conflict/run.log` を確認してください。追加した 1 行を消すと手順 9.3 の制約に戻ります。

## 10. 未達の場合がどのプロパティを破るかを調べる

手順 8 では、UNR が未達のカバーに到達し、設計は正しく動きました。しかしバグは、まさにそのような場合に隠れていることがあります。どのテストも試していないので、どのテストも不合格になりません。この手順では、到達できる未達の場合について 3 つのことを調べます。どの入力でそこに届くのか、どのサンプルでおかしくなるのか、どのプロパティが破れるのかです。

[kirimasim-formal-tests](https://github.com/kurochan001/kirimasim-formal-tests) は、付属の小さな回路について同じことを調べ、2 つの検査器の答えを Python の参照モデルと比べる試験集です。自分の設計は読み込めません。手順 10.2 では、これを使って反例の読み方を覚えます。その後、同じことを cmd_dma のレジスタブロックで調べ、反例を kirimasim で再生し、Surfer で波形を見て、UVM のテストにします。

題材は競合です。ソフトウェアが `INT_STATUS.CMD_ERR` に 1 を書いてクリアするのと同じサイクルに、次のエラーが届きます。[仕様書](../dut/cmd_dma_spec.ja.docx)の 4.1 節では、このときビットは 1 になります。0 になると、2 つ目のエラーがこのビットに残りません。

![サンプル 1 で未達だった場合に届き、サンプル 2 でプロパティが破れる。正しい設計とバグのある設計のビットを並べた波形](../diagrams/missed_tutorial.ja.svg)

### 10.1 到達できる未達のカバーを見つける

手順 4 の環境、手順 5 の集計用ソース、手順 7.1 の検査器、手順 8.1 の kirimasim-unr を使います。テンプレートのルートから始め、手順 10 の終わりまで同じシェルで進めてください。再実行時は `miss-01` を未使用の名前に変えます。

```sh
lab="$PWD/work/miss-01"
mkdir "$lab"
python3 scripts/dv.py sim --test t_bad_cmd --seed 1 --cov --out "$lab/before"
python3 scripts/dv.py cov-report "$lab/before" --out "$lab/before-report"
python3 scripts/dv.py unr --block cmd_dma_regs --coverage "$lab/before-report" --out "$lab/unr"
grep -F 'cp_int_status_cmd_err_both":' "$lab/before-report/summary.json"
grep -F 'cp_int_status_cmd_err_both:' "$lab/unr/unr.md"
```

`t_bad_cmd` は合格しますが、カバー `cp_int_status_cmd_err_both` の成立回数は 0 です。`dv.py unr` は、このブロックにある同じ種類の 6 件のカバーに `6 REACHABLE` と答えます。`unr.md` の行には入力が書かれています。サンプル 1 で `paddr` が 0x10（`INT_STATUS`）、`pwdata` が 0x2（ビット `CMD_ERR`）、`int_status_cmd_err_set_i` が 1 です。

つまり、このカバーは未達ですが、到達不能ではありません。除外してはいけません。`REACHABLE` は、その場合が起こり得ることを示します。起きたときに設計が正しく動くことは示しません。

この場合を確かめるテスト `t_w1c_race` は、すでに回帰に入っています。手順 10.5 までは、まだ誰も書いていないものとして読んでください。

### 10.2 小さな回路で反例の読み方を覚える

試験集を 1 回だけ取得します。

```sh
git clone https://github.com/kurochan001/kirimasim-formal-tests.git \
  "$KIRIMA_TOOLS/kirimasim-formal-tests"
git -C "$KIRIMA_TOOLS/kirimasim-formal-tests" checkout --detach 73d35811f56f106fc073ca4b3f0bcadf8b6dc090
```

付属の回路 [irq.sv](https://github.com/kurochan001/kirimasim-formal-tests/blob/73d35811f56f106fc073ca4b3f0bcadf8b6dc090/rtl/irq.sv) には、同じ競合が入力 3 本と 1 ビットの大きさで入っています。`irq_ok` は正しい回路です。`irq_bug` では、クリアがイベントに勝ちます。次の最初のコマンドは、検査器を使わずに参照モデルの期待値を表示します。2 つ目は両方の検査器を動かし、反例を 1 つずつ kirimasim で再生します。3 つ目は保存した結果を検査し直します。

```sh
(
  set -e
  export INFORMAL="$KIRIMA_TOOLS/kirimasim-formal/target/release/kirimasim-formal"
  export NATIVE="$KIRIMA_TOOLS/kirimasim-formal-native/build/kirimasim-formal-native"
  cd "$KIRIMA_TOOLS/kirimasim-formal-tests"
  python3 run.py --depths 2..3 --plan | grep -E '^(case|irq_ok|irq_bug) '
  ./check.sh "$lab/suite"
  python3 audit_results.py initial "$lab/suite"
)
```

```text
case            depth  status          first sample per property
irq_ok            2    BOUNDED_SAFE    cp_both=1
irq_ok            3    BOUNDED_SAFE    cp_both=1
irq_bug           2    BOUNDED_SAFE    cp_both=1
irq_bug           3    FAILED          ap_set=2 cp_both=1
```

最後に `42/42 expectations met` と `"replay_pairs": 6` が出れば成功です。参照モデルが期待した `FAILED` は、期待どおりの結果として数えます。

| 表の値 | この例で分かること |
| --- | --- |
| `cp_both=1` | カバーは、正しい回路でもバグのある回路でもサンプル 1 で成立します。到達しただけでは、バグは見えません。 |
| `ap_set=2` | プロパティ `ap_set` は、1 つ後のサンプル 2 で破れます。 |
| `irq_bug` の深さ 2 が `BOUNDED_SAFE` | サンプル 0 と 1 だけでは、バグは現れません。結果が成り立つのは、調べた深さまでです。 |

サンプルは 0 から数えるので、サンプル 2 はクロックの 3 回目の立ち上がりです。次に、反例の入力を表示します。[trace.py](missed/trace.py) は再生の波形とログを読み、各立ち上がりの直前の値を並べます。

```sh
python3 docs/learn/missed/trace.py "$lab/suite/irq_bug-d3/native/mutant" rst_n event_i w1c pending
python3 docs/learn/missed/trace.py "$lab/suite/irq_bug-d3/native/control" rst_n event_i w1c pending
```

```text
sample     ns  rst_n  event_i  w1c  pending  breaks
     0      5      0        0    0        x  -
     1     15      1        1    1        0  -
     2     25      0        0    0        0  ap_set
```

`mutant` はバグのある回路、`control` は同じ入力を与えた正しい回路です。`control` ではサンプル 2 の `pending` が 1 になり、何も破れません。最初の立ち上がりより前はまだリセットが効いていないので、`pending` は `x` です。

### 10.3 同じことをレジスタブロックで調べる

レジスタブロックには、同じ役割のものが別の名前で入っています。

| `irq.sv` | [cmd_dma_regs.sv](../../rtl/regs/cmd_dma_regs.sv) |
| --- | --- |
| `event_i` | `int_status_cmd_err_set_i` |
| `w1c` | `paddr` が 0x10、`pwdata[1]` が 1 の書き込み |
| `pending` | `int_status_cmd_err_o` |
| `cp_both` | `cp_int_status_cmd_err_both` |
| `ap_set` | `ap_int_status_cmd_err_set` |
| `irq_bug` | [regs_write_wins.patch](../../mutants/regs_write_wins.patch) |

まず、このバグを入れたコピーで手順 10.1 のテストを実行します。

```sh
(
  set -e
  git clone --local . "$lab/bug"
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  cd "$lab/bug"
  git apply mutants/regs_write_wins.patch
  python3 scripts/dv.py sim --test t_bad_cmd --seed 1 --out "$lab/bug-bad-cmd"
)
```

テストは合格します。この場合に届かないので、バグが見えません。次に、検査器にバグを探させます。

```sh
python3 scripts/mutate.py --formal --only regs_write_wins --out "$lab/formal"
replay="$lab/formal/regs_write_wins/out/cmd_dma_regs/replay_ap_int_status_cmd_err_set"
head -n 17 "$replay/counterexample.txt"
```

```text
detected  regs_write_wins          ap_int_status_cmd_err_set at sample 2 with kirimasim-formal, and in the replay
1 of 1 mutants give a counterexample that the simulation confirms
ap_int_status_cmd_err_set breaks at sample 2: rising edge 3 of the clock, at 25 ns.
Values are hexadecimal, read just before the edge.
design.sv:356: ap_int_status_cmd_err_set: assert property (@(posedge clk) rst_n && int_status_cmd_err_set_i |=> !rst_n || int_status_cmd_err_o);

sample                               0    1         2
ns                                   5   15        25
property
  rst_n                              0    1         1
  int_status_cmd_err_set_i           0    1         0
  int_status_cmd_err_o               0    0         0
inputs
  paddr                              0   10         0
  psel                               0    1         0
  penable                            0    1         0
  pwrite                             0    1         0
  pwdata                             0    2         0
  pstrb                              0    f         0
```

この表は、再生のときに波形の隣に書かれたものです。ファイルの続きには、ブロックのほかの信号が並びます。この表が 3 つの問いの答えです。

| 問い | 答え |
| --- | --- |
| どの入力で | サンプル 1 で、ソフトウェアがアドレス 0x10 に 0x2 を書くのと同時に、エラーが届く |
| 何サイクル目に | サンプル 2。3 回目の立ち上がりで、時刻は 25 ns |
| どのプロパティが | `ap_int_status_cmd_err_set`（エラーが届いた後、ビットは 1 になる） |

kirimasim-formal-native はこのブロックを受け付けないので、検査器の名前は kirimasim-formal だけです。2 つ目の確認は、kirimasim での再生が受け持ちます。結果に関係しない入力の値は、検査器によって変わることがあります。

### 10.4 kirimasim で再生し、Surfer で波形を見る

`mutate.py` は反例をすでに再生しています。ここでは、バグのあるブロックと正しいブロックの両方を自分で再生します。`stimulus.sv` が反例の入力を与え、`design.sv` がブロックです。

```sh
(
  set -e
  mkdir "$lab/wave" "$lab/wave/bug" "$lab/wave/right"
  cp "$replay/design.sv" "$replay/stimulus.sv" "$lab/wave/bug/"
  cp "$replay/stimulus.sv" "$lab/wave/right/"
  cp rtl/regs/cmd_dma_regs.sv "$lab/wave/right/design.sv"
  for design in bug right; do
    cd "$lab/wave/$design"
    code=0
    "$KIRIMASIM" --timescale=1ns/1ps --state=4 --top=kf_tb --fail-on-error \
      -Wno-unconnected-output-port --wave=replay.vcd design.sv stimulus.sv > sim.log 2>&1 || code=$?
    echo "$design: exit code $code"
    grep 'Assertion failed' sim.log || true
  done
)
```

```text
bug: exit code 1
design.sv:356: error: Assertion failed [kf_tb.dut @ 25000ps]
right: exit code 0
```

`bug` は終了コード 1 が期待結果です。`design.sv` の 356 行目が `ap_int_status_cmd_err_set` です。

[Surfer](https://surfer-project.org/) はオープンソースの波形ビューアです（EUPL-1.2）。macOS では `brew install surfer` で導入します。Linux では[配布ページ](https://gitlab.com/surfer-project/surfer/-/releases)から実行ファイルを取得します。ここでは 0.7.0 を使いました。VCD を読めるビューアならほかのものでも構いませんが、コマンドファイル `view.sucl` は Surfer 用です。手順 10.3 の再生で作られています。

```sh
surfer --version
surfer -c "$replay/view.sucl" "$lab/wave/bug/replay.vcd"
surfer -c "$replay/view.sucl" "$lab/wave/right/replay.vcd"
```

コマンドごとにウィンドウが開き、閉じると次に進みます。コマンドファイルは `counterexample.txt` の信号を同じグループ分けで並べ、全体を表示し、3 回目の立ち上がりの直前の 24 ns にカーソルを置きます。信号の名前が同じなので、両方の波形に使えます。2 つのウィンドウを、手順 10 の最初の図と見比べてください。

| 時刻 | 見るところ | `bug` | `right` |
| --- | --- | --- | --- |
| 10〜20 ns | `int_status_cmd_err_set_i`、`psel`、`penable`、`pwrite` が 1、`paddr` が 0x10、`pwdata` が 0x2 | 同じ | 同じ |
| 15 ns | 2 回目の立ち上がりでの `int_status_cmd_err_o` | 0 のまま | 1 になる |
| 24 ns（カーソル） | `int_status_cmd_err_o` | 0 | 1 |

アサーションの成否は、波形の信号には出ません。時刻は `sim.log` で確認します。25000 ps は 3 回目の立ち上がりで、カーソルの位置の値を読み取ります。SSH など画面のない環境では、代わりに `counterexample.txt` を読んでください。

### 10.5 反例を UVM のテストにする

反例が動かしたのは、ブロック 1 つだけです。未達を解消するには、設計全体でこの場合に届き、テストがビットを確かめる必要があります。`t_w1c_race` は両方を行います。この[シーケンス](../../tb/seq/cmd_dma_race_vseqs.svh)は、バスの応答を待たせて、エラーが届くサイクルと `INT_STATUS` への書き込みを重ねます。バグのあるコピーと元の設計の両方で実行します。

```sh
(
  export UVM_HOME="$PWD/third_party/uvm/2020.3.2"
  cd "$lab/bug" || exit 1
  python3 scripts/dv.py sim --test t_w1c_race --seed 1 --out "$lab/bug-race"
)
python3 scripts/dv.py sim --test t_w1c_race --seed 1 --cov --out "$lab/after"
python3 scripts/dv.py cov-report "$lab/after" --out "$lab/after-report"
grep -m 1 'Assertion failed' "$lab/bug-race/run.log"
grep -m 1 'REG_VALUE' "$lab/bug-race/run.log"
grep -F 'cp_int_status_cmd_err_both":' "$lab/before-report/summary.json" "$lab/after-report/summary.json"
git status --short
```

最初の実行は `FAIL`、次の実行は `pass` が期待結果です。不合格のログで最初に出るのは `cmd_dma_regs.sv` の 356 行目です。手順 10.3 と同じプロパティが、今度は設計全体の中で破れました。続いてレジスタの検査が、`INT_STATUS` に 0x2 のビットがないことを知らせます。バグはコピーにしか入れていないので、`git status --short` は空のままです。

| シード 1 | `t_bad_cmd` | `t_w1c_race` |
| --- | --- | --- |
| 元の設計での `cp_int_status_cmd_err_both` の成立回数 | 0 | 2 |
| 元の設計での結果 | 合格 | 合格 |
| バグを入れた設計での結果 | 合格 | 不合格 |

成立回数が 0 から 2 になったので、この場合に届いたことが分かります。バグを入れると不合格になるので、届いた先を確かめていることも分かります。必要なのは両方です。

自分の設計で行うときは、先にプロパティを書きます。未達の場合に何が正しいかを決めるのがプロパティです。それを破る入力は `dv.py formal` が探し、同じ形の表と Surfer のコマンドを表示します。[UNR の手引き](../guide/unr.ja.md)と[第 10 章](10-formal.ja.md)も参照してください。

## 別のターミナルで再開する

`kirima-lab/kirimasim-uvm-template` に移動して次を実行し、手順 4、7、8、9、10 のいずれかに戻ります。クローンやダウンロードを繰り返す必要はありません。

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
| UNR が測定点を照合できない | 8.2 と 8.3 のファイル順とオプションを確認します。`plan.json` の `source` は `coverage.json` の `sources` の添字、行、列です。UVM の統合結果は使いません。 |
| 手順 10.2 の `informal.log` に `unrecognized subcommand` と出る | `INFORMAL` には `informal` ではなく `kirimasim-formal` を指定します。手順 7.1 のビルドで、両方が `target/release` にできます。 |
| Surfer に信号が並ばない | `view.sucl` と `replay.vcd` が同じブロックのものかを確認します。コマンドファイル内の信号名は `kf_tb.dut` で始まります。 |
| 回帰やフォーマル検証で `exists already` | `--out` に未使用の名前を指定します。前の結果を置き換えるのは `sim` と `cov-report` だけです。続く `grep` や `replay` のパスも同じ名前に変えてください。 |

2026-12-22 に Linux x86-64 で新しいクローンから実行しました。手順 7 と 8 では、固定したコミットからビルド済みの検査器を再利用しました。2026-12-23 には、2 人の[読者](../notes/m9-reader-test.ja.md)が macOS arm64 で、新しいクローンからすべての手順を実行しました。検査器はビルド済みのものを使い、Surfer は開いていません。手順 10 は Linux では未実行です。
