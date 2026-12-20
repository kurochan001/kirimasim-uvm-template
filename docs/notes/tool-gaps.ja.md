# ツールの不足

[English](tool-gaps.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

テンプレートに必要で、kirimasim シリーズのツールがまだできないことの記録です（[計画](../PLAN.ja.md)の原則 6）。それぞれに、小さな再現例、影響、回避策を書きます。ほかのリポジトリへの Issue は、保守者が言ったときだけ出します。

| 不足 | ツール | 状態 | Issue |
| --- | --- | --- | --- |
| G1 DPI-C のオープン配列に渡す動的配列とキュー | kirimasim 0.6.2 と 0.7.0 | 未解決 | [kirimasim #242](https://github.com/kurochan001/kirimasim/issues/242)。M0 の前から open |
| G2 macOS 用アーカイブが `svdpi.h` の関数を公開していない | kirimasim 0.6.2 の macOS arm64 用アーカイブ | 0.7.0 のアーカイブで解消 | [kirimasim #289](https://github.com/kurochan001/kirimasim/issues/289)。2026-12-19 に提出し、同じ日にクローズ |
| G3 アンパック構造体のキューの配列 | kirimasim 0.7.0 | 未解決 | [kirimasim #299](https://github.com/kurochan001/kirimasim/issues/299)。2026-12-20 に提出 |
| G4 並行アサーションの中の、変数による添字 | kirimasim 0.7.0 | 未解決 | [kirimasim #228](https://github.com/kurochan001/kirimasim/issues/228)。M2 の前から open |
| G5 コマンドの制限時間を変えられない | kirimasim-formal `5cca453` | 未解決 | [kirimasim-formal #6](https://github.com/kurochan001/kirimasim-formal/issues/6)。2026-12-20 に提出 |
| G6 並行アサーションの中の関数呼び出し | kirimasim 0.7.0 | 未解決 | [kirimasim #308](https://github.com/kurochan001/kirimasim/issues/308)。2026-12-20 に提出 |
| G7 並行アサーションの中の、`$past`、`$rose`、`$stable` の否定 | kirimasim 0.7.0 | 未解決 | [kirimasim #309](https://github.com/kurochan001/kirimasim/issues/309)。2026-12-20 に提出 |
| G8 条件つきの `$past` | kirimasim 0.7.0 | 未解決 | [kirimasim #310](https://github.com/kurochan001/kirimasim/issues/310)。2026-12-20 に提出 |
| G9 アンパック構造体のキューの添字に使う `$` | kirimasim 0.7.0 | 未解決 | [kirimasim #311](https://github.com/kurochan001/kirimasim/issues/311)。2026-12-20 に提出 |

## G1 DPI-C のオープン配列に渡す動的配列とキュー

2026-12-19 に [M0 の試行](m0-probes.ja.md#dpi-c-のオープン配列)で見つけました。

- 起きること：動的配列やキューを[オープン配列](../GLOSSARY.ja.md#open-array)に渡すと、シミュレーションの前に終了値 2 で終わり、`unsupported: DPI-C open array actual without fixed unpacked storage (not implemented yet)` と表示します。固定長の配列の一部を切り出して渡したときも、同じメッセージになります。kirimasim のリファレンスマニュアルが対応しているとするのは、固定長の配列だけです。
- 再現例：[gap_dynamic.sv](m0-probes/dpi_arrays/gap_dynamic.sv) と [gap_queue.sv](m0-probes/dpi_arrays/gap_queue.sv)。試行 `dpi_arrays` は、どちらもまだ拒否されることを確かめます。受け付けるリリースが出ると試行が不合格になるので、そのときこの記録を直します。
- 影響：参照モデル（計画の 7.4 節）は、1 から 4096 バイトのデータを受け取ります。
- 回避策：最大の大きさの固定長の配列を渡し、長さを別の引数で渡します。固定長の配列は入力も出力も動きます。cmd_dma の参照モデルは、M2 からこの方法で、4096 バイトの配列を使ってデータを受け取ります。

## G2 macOS 用アーカイブが svdpi.h の関数を公開していない

2026-12-19 に [M0 の試行](m0-probes.ja.md#dpi-c-のオープン配列)で見つけました。

- 起きること：`svdpi.h` の関数を呼ぶ DPI-C のライブラリを読み込めません。メッセージは `cannot load DPI library` と `symbol not found in flat namespace '_svGetArrElemPtr1'` で、終了値は 2 です。引数がスカラーだけのライブラリは動きます。
- 再現例：macOS で `KIRIMASIM` にアーカイブの実行ファイルを設定し、`python3 docs/notes/m0-probes/run.py --out work/g2 --only dpi_arrays` を実行します。`nm -gU bin/kirimasim` には、`_sv` で始まる名前が 1 つも出ません。
- 原因：kirimasim のリリースのワークフロー（`v0.6.2` の `.github/workflows/release.yml`）にある `strip` コマンドです。ここで `v0.6.2` のソースからビルドした実行ファイルは、この名前を 55 個公開します。`strip` の後は 0 個、`strip -x` の後は 55 個のままでした。Linux 用アーカイブにこの問題はありません。CI では、試行 `dpi_arrays` がそれで通っています。
- Issue での提案：macOS では `strip -x` を使う。こう処理して署名し直した実行ファイルで、オープン配列の小さな例が動きました。
- 解消：0.7.0 のアーカイブは、macOS では `strip -x` を使って作られました。macOS 用アーカイブは関数を公開しており、試行 `dpi_arrays` が通ります（2026-12-19）。
- 0.6.2 での回避策：`v0.6.2` のソースから kirimasim をビルドします。スクリプトは、アーカイブと同じ配置で、実行ファイルのディレクトリの隣に `include/svdpi.h` を探します。実行ファイルを `<ディレクトリ>/bin/` に、`svdpi.h` を `<ディレクトリ>/include/` にコピーしてください。この形のビルドで、すべての試行が通りました。

## G3 アンパック構造体のキューの配列

2026-12-19、cmd_dma のテストベンチを書いているときに見つけました。

- 起きること：アンパック構造体のキューを要素に持つ固定長の配列があると、シミュレーションの前に、終了値 2 と `unsupported: type 'struct{...}' (not implemented yet)` で止まります。メッセージに出るのは構造体の名前だけです。次のものはどれも動きます。その構造体の変数、構造体のキュー 1 つ、`int` のキューの配列、パック構造体のキューの配列、クラスのハンドルのキューの配列です。2026-12-20 にもう一度試しました。固定長の配列の中では、この構造体の動的配列と連想配列も拒否されます。別の構造体のメンバーにした、この構造体のキューも同じです。キューを要素に持つ動的配列と連想配列は動きます。
- 再現例：[array_of_queues.sv](tool-gaps/array_of_queues.sv)。
- 影響：スコアボードでは、期待するトランザクションのキューをチャネルごとに持つことがよくあります。
- 回避策：メンバーがすべて整数型なら、パック構造体にします。`tests/sims/dma/tb_dma.sv` ではこうしています。

## G4 並行アサーションの中の、変数による添字

2026-12-19、調停のプロパティを書いているときに見つけました。

- 起きること：`index` が信号のとき、`value[index]` を含むプロパティは、シミュレーションの前に、終了値 2 と `unsupported: runtime selection in a sampled operand (not implemented yet)` で止まります。定数の添字は動きます。
- 再現例：[sampled_index.sv](tool-gaps/sampled_index.sv)。
- 影響：いくつかの要求から選んだ 1 つについて述べるプロパティ。
- 回避策：プロパティの外の `assign` でビットを選び、その信号を使います。入力とともに変わる信号なので、サンプルされる値は同じです。`rtl/cmd_dma_arb.sv` ではこうしています。

`tests/sims/run.py` の `gaps` が、G3、G4 と、G6 から G9 がまだ拒否されることを確かめます。受け付けるリリースが出るとこの確認が失敗するので、そのときにこの記録を直します。

## G5 kirimasim-formal の制限時間を変えられない

2026-12-20、[検査器の実験](m2-formal.ja.md#もう-1-つの検査器)で見つけました。

- 起きること：コマンド `kirimasim-formal TOP DEPTH SOURCE.sv NEW_DIR` の制限時間は、プロパティごとに 3 秒、全体で 25 秒です。変えるオプションはありません。もっと時間の要るプロパティは `INCONCLUSIVE` になり、終了値は 4 です。
- 再現例：`kirimasim-formal cmd_dma_burst 16 rtl/cmd_dma_burst.sv <新しいディレクトリ>`。`ap_total` が `INCONCLUSIVE` になります。実験に使ったマシンでは、約 6 秒かかるプロパティです。結果はマシンの速さで変わります。Issue には、もっと小さな設計があります。約 12 秒かかる、8 ビットの積の比較です。
- 影響：2 つの検査器で互いに確かめられる結果が減ります。速いマシンと遅いマシンで、結果が変わることもあります。
- 回避策：コマンドは、Tcl のスクリプト `run.tcl` を新しいディレクトリに残します。その写しの制限を変えて、`informal shell` で動かします。報告の形式は別のもので、すべてのプロパティの一覧との照合など、コマンドが行う検査は入りません。

## G6 並行アサーションの中の関数呼び出し

2026-12-20、AXI4 のインターフェースの規則を書いているときに見つけました。

- 起きること：信号を引数にして関数を呼ぶプロパティは、シミュレーションの前に、終了値 2 と `unsupported: sampled operand of this form (not implemented yet)` で止まります。引数が定数でも同じで、`$countones` も拒否されます。システム関数の `$stable`、`$past`、`$isunknown` は動きます。
- 再現例：[function_in_property.sv](tool-gaps/function_in_property.sv)。
- 影響：計算が要る規則。たとえば、バーストが 4 KiB の境界をまたがないこと。
- 回避策：プロパティの外の `assign` で関数を呼び、その信号を使います。入力とともに変わる信号なので、サンプルされる値は同じです。`tb/agents/axi4_mem/axi4_if.sv` ではこうしています。

## G7 並行アサーションの中の $past、$rose、$stable の否定

2026-12-20、[APB エージェントの試行](m3-trials.ja.md)で見つけました。

- 起きること：`!$past(b)`、`!$rose(b)`、`!$stable(b)` を使うプロパティは、シミュレーションの前に、終了値 2 と `unsupported: effectful sampled operand (not implemented yet)` で止まります。`~`、`-`、リダクション演算子でも、`$fell`、`$changed`、`$sampled` でも同じです。`!$isunknown(b)`、比較、二項演算子は動きます。
- 再現例：[not_of_past.sv](tool-gaps/not_of_past.sv)。
- 影響：よくある形の多くのプロパティ。メッセージが否定を指さないので、原因を見つけるのに時間がかかります。
- 回避策：`$past(b) == 1'b0` のような比較。

## G8 条件つきの $past

2026-12-20、[APB エージェントの試行](m3-trials.ja.md)で見つけました。

- 起きること：プロパティの中の `$past(b, 1, enable)` は、シミュレーションの前に、終了値 2 と `unsupported: $past with a gating expression (not implemented yet)` で止まります。`enable` の代わりに定数を書いても同じです。`$past(b, 2)` と、クロックを渡す引数は動きます。
- 再現例：[past_with_gate.sv](tool-gaps/past_with_gate.sv)。
- 影響：何かが有効だった最後のサイクルについてのプロパティ。
- 回避策：有効だった最後のサイクルの値を保つレジスタを、プロパティの外に置きます。

## G9 アンパック構造体のキューの添字に使う $

2026-12-20、[APB エージェントの試行](m3-trials.ja.md)で見つけました。

- 起きること：`log` がアンパック構造体のキューのとき、`log[$].number` は、シミュレーションの前に、終了値 2 と `unsupported: '$' in a select of a container of unpacked structures (not implemented yet)` で止まります。`log[$]` と `log[$-1].number` も、読むときも書くときも同じです。`int` のキューと、パック構造体のキューでは動きます。
- 再現例：[last_of_queue.sv](tool-gaps/last_of_queue.sv)。
- 影響：記録のいちばん新しい要素を見るテストベンチ。
- 回避策：`log[log.size()-1].number`。
