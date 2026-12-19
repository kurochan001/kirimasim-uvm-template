# 2026-12-19 の試行

[English](README.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

[計画](../../PLAN.ja.md)の環境を kirimasim で動かせるかを見るため、計画を書く前に 3 つの小さな試行をしました。記録であり、テンプレートの部品ではありません。M0 で UVM 2020.3.2 を使ってやり直します。

## 環境

- Ubuntu 24.04.5 LTS、x86-64、2 vCPU、glibc 2.39
- kirimasim 0.6.2 の Linux x86-64 のリリースアーカイブ（`kirimasim --version`：commit `e5be7a7c9d8d`、GNU 13.3.0 でビルド）。アーカイブの SHA-256 はリリースの SHA256SUMS と一致
- gcc 13.3.0、Python 3.13.18
- UVM：GitHub の `accellera-official/uvm-core` のタグ `2020.3.1`（`78c06547`）。2020.3.2 を配布する accellera.org には、作業環境から接続できなかった

コマンドの `KIRIMASIM` は kirimasim の実行ファイル、`UVM_HOME` は UVM のライブラリ、`WORK` は新しい空のディレクトリです。

## bind_dpi：bind、SVA、DPI-C、カバレッジ

```sh
cd bind_dpi
gcc -shared -fPIC -o "$WORK/libref.so" ref.c
"$KIRIMASIM" --top=tb -sv_lib "$WORK/libref" dut.sv chk.sv tb.sv \
  --coverage="$WORK/cov.json" --code-coverage=line,branch,toggle --result="$WORK/res.json"
```

- 標準出力に `crc32c=e3069283`（"123456789" の CRC-32C の検査値）と `cov=100.0`。終了値 0。
- カバレッジのファイルの `directives` に、`tb.dut.u_chk.c_all`（試行 51 回、成功 0 回）があった。`bind` で付けたチェッカが設計に入り、そのカバーが数えられた。
- カバレッジのファイルの `code` に、行、分岐、トグルの点があった。

## uvm_ral：レジスタモデルを持つ最小の UVM 環境

```sh
cd uvm_ral
"$KIRIMASIM" --timescale=1ns/1ps --top=tb +incdir+"$UVM_HOME/src" -DUVM_NO_DPI \
  "$UVM_HOME/src/uvm_pkg.sv" dut.sv tb.sv
```

- `uvm_reg_hw_reset_seq`、`write`、`mirror(UVM_CHECK)`、`read`、`uvm_reg_predictor` が動いた。
- `thr=1234 st=UVM_IS_OK`。UVM_ERROR 0 件、UVM_FATAL 0 件、UVM_WARNING 2 件（`NO_DPI_USED` と `NO_VISIT_CHECK`。どちらも `UVM_NO_DPI` による）。205 ns で終了。
- 実時間 0.8 秒。

## randomize：制約付きランダムとクラスの covergroup

```sh
cd randomize
"$KIRIMASIM" --top=tb t.sv --seed=7
```

- `ok=1`：200 回の結果がすべて制約を満たした。
- `cov=81.5`：レビューの後に訂正。bin ごとの件数（`--coverage` を付けて再実行）は、READ 48 回、WRITE 55 回、FLUSH 97 回。長さは 0（FLUSH）が 97 回、1〜64 が 2 回だけ、65〜4095 が 101 回。cross は 9 つの bin のうち 4 つに到達した。制約でありえない 4 つのほかに、ありえる READ で長さ 1〜64 が 1 度も出なかった。2 つの coverpoint が 100%、cross が 4/9 で、等しい重みで平均すると 81.5% になる。
- `len` は 12 ビットなので、制約が許しても、この試行では 4096 は出ない。cmd_dma の長さの欄は 13 ビット以上が要る。
- 実時間はシード 1 で 3.9 秒、シード 7 で 4.0 秒。`randomize()` 1 回あたり約 20 ミリ秒。

## 途中で出たエラー

試行の最初の版の誤りです。計画の書き方の決まり（7.8 節）の教訓として残します。

- `initial` ブロックの中の `int unsigned c = 32'hFFFFFFFF;` は、slang の `-Wexplicit-static` でエラーになる。`automatic` を付ける。
- `small` は予約語で、bin の名前に使えない。
- `%08h` は、`%h` の `0` フラグが IEEE 1800-2023 にないという警告になる。

## レビューの後の確認

計画 0.2 のレビューを受けて、同じ環境でさらに 3 つを動かしました（[レビューの記録](../review-2026-12-19.ja.md)）。

- DPI なしでのテストの選択：`uvm_ral/tb.sv` の写しに 2 つ目のテストのクラス `t_other` を足し、`run_test("t_regs")` を `run_test()` にした。`-DUVM_NO_DPI` で、`+UVM_TESTNAME=t_regs` と `+UVM_TESTNAME=t_other` が、それぞれ指定したテストの `Running test <名前>` を出して動いた。ソースからも、`--dump-sir=1` で保存し `--load-sir` で動かした SIR からも同じ。ソースからの実行では UVM が `NO_DPI_TSTNAME` を出した。DPI なしでは `$value$plusargs` でプラス引数を読むためである。
- 保存 SIR と DPI-C：`bind_dpi` を `--dump-sir=1` で保存し、`--load-sir=<ファイル> -sv_lib "$WORK/libref"` で動かすと、`crc32c=e3069283` と `cov=100.0` が出て、終了値 0。試したのはスカラーの関数だけ。
- bind したチェッカのコードカバレッジ：`bind_dpi` を `--code-coverage=line,branch,toggle --coverage-scope=tb.dut` で動かすと、DUT `tb.dut`（行 11、分岐の点 8、トグルの点 24）に加えて、チェッカ `tb.dut.u_chk`（行 3、トグルの点 20）も数えられた。

## 計画 0.4 のレビューのための確認

計画 0.4 のレビューを受けて、同じ環境でさらにいくつかを動かしました（[レビューの記録](../review-2026-12-19-plan-0.4.ja.md)）。そのうち 2 つは、ソースをここに置いています。`covergroup_merge/` と `crc_miter/` です。

### UVM の DPI、表示の量、時間の制限

```sh
cd uvm_ral
"$KIRIMASIM" --timescale=1ns/1ps --top=tb +incdir+"$UVM_HOME/src" --uvm-dpi \
  "$UVM_HOME/src/uvm_pkg.sv" dut.sv tb.sv
```

- `-DUVM_NO_DPI` を付けず、`--uvm-dpi` を付けた場合：`thr=1234 st=UVM_IS_OK`、UVM_WARNING 0、UVM_ERROR 0、UVM_FATAL 0、終了値 0。C コンパイラを使う手順は要らなかった。
- 2 つのテストを持つ写し（「レビューの後の確認」を参照）も、`--uvm-dpi` で、ソースからも保存 SIR からも動き、`+UVM_TESTNAME` でテストを選べた。
- 2 つの条件を 3 回ずつ動かすと、`--uvm-dpi` は 0.66〜0.88 秒、`-DUVM_NO_DPI` は 0.71〜0.77 秒だった。差は、この機械のばらつきの範囲に収まる。
- `-DUVM_NO_DPI` と `+UVM_VERBOSITY=UVM_NONE` では、集計の UVM_INFO が 7 件から 2 件になり、テスト自身の行は出なかった。
- `-DUVM_NO_DPI --max-time=100ns --result=<ファイル>` では、終了値 4。結果のファイルの `end.reason` は `time_limit`、時刻は 100 ns。
- `-DUVM_NO_DPI --fail-on-error --result=<ファイル>` では、終了値 0。`end.reason` は `finish`、時刻は 205 ns。結果のファイルの `reports` は、`info` も含めてすべて 0 だった。UVM のメッセージは、ここには数えられない。

### covergroup_merge：統合したカバレッジは、インスタンスをどう対応させるか

`t.sv` には 2 つのクラスがあり、それぞれ covergroup を持ちます。プラス引数で、オブジェクトを作る順番と数を変えます。`+swap` は 2 つを逆の順番で作り、`+extra` は `mon_a` を先に 1 つ余分に作り、`+hi` は別の値をサンプルします。

```sh
cd covergroup_merge
"$KIRIMASIM" --top=tb t.sv --coverage="$WORK/base.json"
"$KIRIMASIM" --top=tb t.sv --coverage="$WORK/same.json" +hi
"$KIRIMASIM" --top=tb t.sv --coverage="$WORK/swap.json" +swap +hi
"$KIRIMASIM" --top=tb t.sv --coverage="$WORK/extra.json" +extra +hi
python3 "$KIRIMASIM_SRC/tools/merge_coverage.py" -o "$WORK/m.json" "$WORK/base.json" "$WORK/extra.json"
```

`KIRIMASIM_SRC` は、`v0.6.2` の kirimasim のソースです。リリースのアーカイブにあるのは、`bin/kirimasim`、`include/svdpi.h`、例題、ライセンスのファイルで、`tools/` はありません。

- インスタンスには、5 つの整数の ID が付く。同じ型では最後の 1 つだけが違い、作られた順番に従う。`type`（`mon_a::cg`）もファイルにあるが、統合は ID を使う。
- base + same：`mon_a::cg` は 100%、`mon_b::cg` は 50%。正しい。
- base + swap：同じ結果。違う型どうしの順番は関係しない。
- base + extra：統合は終了値 0 で成功し、50% の `mon_a::cg` のインスタンスが 2 つになった。モニタ `a` は、一方の実行で 0、もう一方で 1 を見たが、ヒットは 2 つのインスタンスに分かれた。`a` が、一方の実行では 1 つ目の `mon_a`、もう一方では 2 つ目だったためである。

### crc_miter：ソルバーは CRC の等価性を証明できるか

`crc_miter.py` は、Z3 の Python パッケージで CRC-32C を 2 通りに組み立てます。1 ビットずつ進める形と、GF(2) のマスクから作った XOR の式です。データのビット数を増やしながら、2 つが違いうるかを、問い合わせごとの時間制限を付けて調べます。

```sh
python3 -m venv "$WORK/venv" && "$WORK/venv/bin/pip" install z3-solver
"$WORK/venv/bin/python" crc_miter/crc_miter.py 60
```

- z3-solver 5.5.0.0（パッケージのメタデータでは MIT）。このリポジトリの依存ではない。
- データ 8 ビット：0.03 秒で `unsat`（等しい）。16 ビット：2 回動かして、11.5 秒と 10.7 秒で `unsat`。24 ビット：60 秒の制限で `unknown`。スクリプトは、終わらなかった最初の幅で止まる。
- 8 ビットでわざと入れた誤り（出力の 1 ビットを反転）：0.01 秒で `sat`。
- これは kirimasim-formal-native や kirimasim-formal を動かした結果ではない。符号化も制限も違うので、M2 でそれらを使って miter を測る。
