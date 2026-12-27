# ツールの不足

[English](tool-gaps.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

確認した版：kirimasim 0.7.4。

2026-12-22 に [Linux x86-64 用の 0.7.1](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.1)（`e7a1e0c8ec14`）で再確認しました。0.7.0 で失敗した再現例のうち、G8 と G10〜G17 の 9 件が動きました。残る 6 件は、この版でも動きませんでした。G23 は 0.7.1 で新しく見つけました。

2026-12-27 に [Linux x86-64 用の 0.7.4](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4)（`52b90da9e71d`）で再確認しました。G4、G6、G7、G9、G23 の再現例と、スライスを除く G1 が動きました。失敗するはずの変種は、予想したエッジで失敗しました。G3、G25、G1 のスライスは、今も終了値 2 で、下記の診断が出ます。題材の設計と環境にある回避策は残します。どの版でも動き、変えると回帰の全体をやり直すことになるからです。新しく書くコードでは、これらの書き方をそのまま使えます。

G2 は macOS 用のアーカイブ、G5 は別の検査器、G18〜G22 は kirimasim-unr、G24 と G26〜G29 はもう 1 つの検査器の制約です。表では[固定版](../../tools.lock.json)での結果と、Issue の状態を分けました。Issue の状態は、kirimasim のものが 2026-12-27、ほかが 2026-12-23 の時点です。表の後に発見時の症状と回避策を残しています（[計画](../PLAN.ja.md)の原則 6）。ほかのリポジトリへの Issue は保守者の承認後に提出します。

| 不足 | 初めて確認した版 | 固定版での結果 | Issue |
| --- | --- | --- | --- |
| G1 DPI-C のオープン配列に渡す動的配列とキュー | kirimasim 0.6.2 | 0.7.4 で動作（配列のスライスを除く） | [kirimasim #242](https://github.com/kurochan001/kirimasim/issues/242) 解決済み |
| G2 macOS 用アーカイブが `svdpi.h` の関数を公開していない | kirimasim 0.6.2 の macOS arm64 用アーカイブ | 0.7.0 で解消 | [kirimasim #289](https://github.com/kurochan001/kirimasim/issues/289) 解決済み |
| G3 アンパック構造体のキューの配列 | kirimasim 0.7.0 | 未対応 | [kirimasim #299](https://github.com/kurochan001/kirimasim/issues/299) 未解決 |
| G4 並行アサーションの中の、変数による添字 | kirimasim 0.7.0 | 0.7.4 で動作 | [kirimasim #228](https://github.com/kurochan001/kirimasim/issues/228) 解決済み |
| G5 コマンドの制限時間を変えられない | kirimasim-formal `5cca453` | 3 秒と 25 秒で固定 | [kirimasim-formal #6](https://github.com/kurochan001/kirimasim-formal/issues/6) 未解決 |
| G6 並行アサーションの中の関数呼び出し | kirimasim 0.7.0 | 0.7.4 で動作 | [kirimasim #308](https://github.com/kurochan001/kirimasim/issues/308) 解決済み |
| G7 並行アサーションの中の、`$past`、`$rose`、`$stable` の否定 | kirimasim 0.7.0 | 0.7.4 で動作 | [kirimasim #309](https://github.com/kurochan001/kirimasim/issues/309) 解決済み |
| G8 条件つきの `$past` | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #310](https://github.com/kurochan001/kirimasim/issues/310) 解決済み |
| G9 アンパック構造体のキューの添字に使う `$` | kirimasim 0.7.0 | 0.7.4 で動作 | [kirimasim #311](https://github.com/kurochan001/kirimasim/issues/311) 解決済み |
| G10 継承した仮想メソッドと同じ名前の、クラスのメンバー | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #316](https://github.com/kurochan001/kirimasim/issues/316) 解決済み |
| G11 DPI-C のオープン配列に渡す、クラスのメンバーの配列 | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #317](https://github.com/kurochan001/kirimasim/issues/317) 解決済み |
| G12 クラスのメンバーへの、配列全体の代入 | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #318](https://github.com/kurochan001/kirimasim/issues/318) 解決済み |
| G13 キューの配列であるメンバーを、2 つの添字で回る `foreach` | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #319](https://github.com/kurochan001/kirimasim/issues/319) 解決済み |
| G14 分岐カバレッジを測るときの、並行アサーションの中の `?:` | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #320](https://github.com/kurochan001/kirimasim/issues/320) 解決済み |
| G15 キューの `shuffle()` | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #321](https://github.com/kurochan001/kirimasim/issues/321) 解決済み |
| G16 クラスの中のアンパック構造体で、メンバーの一部のビットへの代入 | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #324](https://github.com/kurochan001/kirimasim/issues/324) 解決済み |
| G17 アンパック構造体の mailbox | kirimasim 0.7.0 | 0.7.1 で動作 | [kirimasim #325](https://github.com/kurochan001/kirimasim/issues/325) 解決済み |
| G18 リセットを通らない状態から始まる、cover への道筋 | kirimasim-unr `c29566a` | その点が `ERROR` | [kirimasim-unr #3](https://github.com/kurochan001/kirimasim-unr/issues/3) 未解決 |
| G19 メモリのあるブロックの、cover への道筋 | kirimasim-unr `c29566a` | その点が `ERROR` | [kirimasim-unr #4](https://github.com/kurochan001/kirimasim-unr/issues/4) 未解決 |
| G20 最初のリセットより前の、レジスタの立ち下がり | kirimasim-unr `c29566a` | `INCONCLUSIVE` | [kirimasim-unr #5](https://github.com/kurochan001/kirimasim-unr/issues/5) 未解決 |
| G21 生成ブロックの中のプロパティ | kirimasim-unr `c29566a`、kirimasim-formal `5cca453` | ブロック全体が `ERROR` | [kirimasim-unr #2](https://github.com/kurochan001/kirimasim-unr/issues/2)、[kirimasim-formal #8](https://github.com/kurochan001/kirimasim-formal/issues/8) 未解決 |
| G22 証明された点のブロックにある、複数サイクルのアサーション | kirimasim-unr `c29566a` | `UNREACHABLE` だが、候補にならない | [kirimasim-unr #6](https://github.com/kurochan001/kirimasim-unr/issues/6) 未解決 |
| G23 並行アサーションの中の、アンパック構造体のメンバー | kirimasim 0.7.1 | 0.7.4 で動作 | [kirimasim #345](https://github.com/kurochan001/kirimasim/issues/345) 解決済み |
| G24 組み合わせ回路での、ベクタの一部への代入 | kirimasim-formal-native `1cecfc1` | 未対応（README に記載あり） | [kirimasim-formal-native #14](https://github.com/kurochan001/kirimasim-formal-native/issues/14) 未解決 |
| G25 64 ビットを超える乱数変数と `default` の bin | kirimasim 0.7.1 | 未対応 | [kirimasim #349](https://github.com/kurochan001/kirimasim/issues/349) 未解決 |
| G26 つながないままのインスタンスの出力 | kirimasim-formal-native `1cecfc1` | 未対応（README に記載あり） | [kirimasim-formal-native #16](https://github.com/kurochan001/kirimasim-formal-native/issues/16) 未解決 |
| G27 複数の信号につないだインスタンスの出力 | kirimasim-formal-native `1cecfc1` | 未対応（README に記載あり） | [kirimasim-formal-native #17](https://github.com/kurochan001/kirimasim-formal-native/issues/17) 未解決 |
| G28 モジュールの中の `import` と、package の列挙型の値 | kirimasim-formal-native `1cecfc1` | 未対応 | [kirimasim-formal-native #18](https://github.com/kurochan001/kirimasim-formal-native/issues/18) 未解決 |
| G29 再生での、列挙型のレジスタの初期値 | kirimasim-formal-native `1cecfc1` | テストベンチがコンパイルできない | [kirimasim-formal-native #19](https://github.com/kurochan001/kirimasim-formal-native/issues/19) 未解決 |

G1 の Issue は M0 以前、G4 の Issue は M2 以前からありました。G2 の Issue は 2026-12-19 に提出し、同日に解決しました。G3 と G5〜G17 の Issue は 2026-12-20 に、G18〜G22 の Issue は 2026-12-22 に、G23〜G29 の Issue は 2026-12-23 に提出しました。

G1 と G2 は `python3 docs/notes/m0-probes/run.py --out work/gap-dpi --only dpi_arrays`、G3、G4、G6〜G17、G23、G25 は `python3 tests/sims/run.py --out work/gaps --only gaps` で再確認できます。新しい出力先を指定してください。G2 の確認には macOS arm64 で最初のコマンドを実行します。以下の追加確認では、再現例を一時的に変え、`--fail-on-error` を付けて実行しました。

## G1 DPI-C のオープン配列に渡す動的配列とキュー

2026-12-19 に [M0 の試行](m0-probes.ja.md#dpi-c-のオープン配列)で見つけました。

- 0.7.4 では、動的配列とキューを渡せます。`'{1, 2, 3}` の CRC-32C は、どちらも `f130f21e` です。空の配列と 4096 バイトの配列でも、正しい値になりました。`data[0:2]` のような固定長の配列のスライスは、今も拒否され、終了値 2 で `unsupported: DPI-C open array actual without fixed unpacked storage (not implemented yet)` と表示します。大きさを決めない `output` には、動的配列もキューも渡せません。メッセージは根拠に IEEE 1800-2023 の 7.7 節を挙げますが、規格の本文とは比べていません。
- 0.7.1 までは、動的配列やキューを[オープン配列](../GLOSSARY.ja.md#open-array)に渡すと、同じように終わりました。
- 再現例：スライスは [gap_slice.sv](m0-probes/dpi_arrays/gap_slice.sv)。試行 `dpi_arrays` は、この診断と、[gap_dynamic.sv](m0-probes/dpi_arrays/gap_dynamic.sv) と [gap_queue.sv](m0-probes/dpi_arrays/gap_queue.sv) の値を調べます。
- 影響：参照モデル（計画の 7.4 節）は、1 から 4096 バイトのデータを受け取ります。
- スライスと、前の版での回避策：最大の大きさの固定長の配列を渡し、長さを別の引数で渡します。固定長の配列は入力も出力も動きます。cmd_dma の参照モデルは、M2 からこの方法で、4096 バイトの配列を使ってデータを受け取ります。

## G2 macOS 用アーカイブが svdpi.h の関数を公開していない

2026-12-19 に [M0 の試行](m0-probes.ja.md#dpi-c-のオープン配列)で見つけました。

- 0.7.1 の macOS arm64 用アーカイブの Mach-O エクスポート表には、`_svGetArrElemPtr1` を含む `_sv` で始まる名前が 99 個ありました。今回、macOS 上でのライブラリの読み込みは未確認です。
- 0.6.2 では、`svdpi.h` の関数を呼ぶ DPI-C のライブラリを読み込めません。メッセージは `cannot load DPI library` と `symbol not found in flat namespace '_svGetArrElemPtr1'` で、終了値は 2 です。引数がスカラーだけのライブラリは動きます。
- 再現例：macOS で 0.6.2 を使い、 `KIRIMASIM` にアーカイブの実行ファイルを設定し、`python3 docs/notes/m0-probes/run.py --out work/g2 --only dpi_arrays` を実行します。`nm -gU bin/kirimasim` には、`_sv` で始まる名前が 1 つも出ません。
- 原因：kirimasim のリリースのワークフロー（`v0.6.2` の `.github/workflows/release.yml`）にある `strip` コマンドです。ここで `v0.6.2` のソースからビルドした実行ファイルは、この名前を 55 個公開します。`strip` の後は 0 個、`strip -x` の後は 55 個のままでした。Linux 用アーカイブにこの問題はありません。CI では、試行 `dpi_arrays` がそれで通っています。
- Issue での提案：macOS では `strip -x` を使う。こう処理して署名し直した実行ファイルで、オープン配列の小さな例が動きました。
- 解消：0.7.0 のアーカイブは、macOS では `strip -x` を使って作られました。macOS 用アーカイブは関数を公開しており、試行 `dpi_arrays` が通ります（2026-12-19）。
- 0.6.2 での回避策：`v0.6.2` のソースから kirimasim をビルドします。スクリプトは、アーカイブと同じ配置で、実行ファイルのディレクトリの隣に `include/svdpi.h` を探します。実行ファイルを `<ディレクトリ>/bin/` に、`svdpi.h` を `<ディレクトリ>/include/` にコピーしてください。この形のビルドで、すべての試行が通りました。

## G3 アンパック構造体のキューの配列

2026-12-19、cmd_dma のテストベンチを書いているときに見つけました。

- 起きること：アンパック構造体のキューを要素に持つ固定長の配列があると、シミュレーションの前に、終了値 2 で止まります。0.7.4 のメッセージは `unsupported: a fixed-size array of queues of unpacked structures (not implemented yet)` です。0.7.1 までは、構造体の名前だけが出ました。次のものはどれも動きます。その構造体の変数、構造体のキュー 1 つ、`int` のキューの配列、パック構造体のキューの配列、クラスのハンドルのキューの配列です。2026-12-20 にもう一度試しました。固定長の配列の中では、この構造体の動的配列と連想配列も拒否されます。別の構造体のメンバーにした、この構造体のキューも同じです。キューを要素に持つ動的配列と連想配列は動きます。
- 再現例：[array_of_queues.sv](tool-gaps/array_of_queues.sv)。
- 影響：スコアボードでは、期待するトランザクションのキューをチャネルごとに持つことがよくあります。
- 回避策：メンバーがすべて整数型なら、パック構造体にします。`tests/sims/dma/tb_dma.sv` ではこうしています。

## G4 並行アサーションの中の、変数による添字

2026-12-19、調停のプロパティを書いているときに見つけました。

- 0.7.4 では動きます。`value` を `4'b1011` にして添字を 1 ずつ増やすと、ビットが 0 になる 2 つのエッジだけで失敗しました。
- 0.7.1 までは、`index` が信号のとき、`value[index]` を含むプロパティは、シミュレーションの前に、終了値 2 と `unsupported: runtime selection in a sampled operand (not implemented yet)` で止まりました。定数の添字は動きました。
- 再現例：[sampled_index.sv](tool-gaps/sampled_index.sv)。
- 影響：いくつかの要求から選んだ 1 つについて述べるプロパティ。
- 前の版での回避策：プロパティの外の `assign` でビットを選び、その信号を使います。入力とともに変わる信号なので、サンプルされる値は同じです。`rtl/cmd_dma_arb.sv` ではこうしています。

## G5 kirimasim-formal の制限時間を変えられない

2026-12-20、[検査器の実験](m2-formal.ja.md#もう-1-つの検査器)で見つけました。

- 起きること：コマンド `kirimasim-formal TOP DEPTH SOURCE.sv NEW_DIR` の制限時間は、プロパティごとに 3 秒、全体で 25 秒です。変えるオプションはありません。もっと時間の要るプロパティは `INCONCLUSIVE` になり、終了値は 4 です。
- 再現例：`kirimasim-formal cmd_dma_burst 16 rtl/cmd_dma_burst.sv <新しいディレクトリ>`。`ap_total` が `INCONCLUSIVE` になります。実験に使ったマシンでは、約 6 秒かかるプロパティです。結果はマシンの速さで変わります。Issue には、もっと小さな設計があります。約 12 秒かかる、8 ビットの積の比較です。
- 影響：2 つの検査器で互いに確かめられる結果が減ります。速いマシンと遅いマシンで、結果が変わることもあります。
- 回避策：コマンドは、Tcl のスクリプト `run.tcl` を新しいディレクトリに残します。その写しの制限を変えて、`informal shell` で動かします。報告の形式は別のもので、すべてのプロパティの一覧との照合など、コマンドが行う検査は入りません。

## G6 並行アサーションの中の関数呼び出し

2026-12-20、AXI4 のインターフェースの規則を書いているときに見つけました。

- 0.7.4 では動きます。`$countones` も動きます。1 ずつ増える値では、`is_even(value)` は奇数のエッジだけで失敗しました。
- 0.7.1 までは、信号を引数にして関数を呼ぶプロパティは、シミュレーションの前に、終了値 2 と `unsupported: sampled operand of this form (not implemented yet)` で止まりました。引数が定数でも同じで、`$countones` も拒否されました。システム関数の `$stable`、`$past`、`$isunknown` は動きました。
- 再現例：[function_in_property.sv](tool-gaps/function_in_property.sv)。
- 影響：計算が要る規則。たとえば、バーストが 4 KiB の境界をまたがないこと。
- 前の版での回避策：プロパティの外の `assign` で関数を呼び、その信号を使います。入力とともに変わる信号なので、サンプルされる値は同じです。`tb/agents/axi4_mem/axi4_if.sv` ではこうしています。

## G7 並行アサーションの中の $past、$rose、$stable の否定

2026-12-20、[APB エージェントの試行](m3-trials.ja.md)で見つけました。

- 0.7.4 では動きます。エッジごとに変わる `b` では、`!$past(b)` と `!$rose(b)` が 1 つおきのエッジで、期待どおりに失敗しました。`!$stable(b)` は 1 度も失敗しませんでした。
- 0.7.1 までは、`!$past(b)`、`!$rose(b)`、`!$stable(b)` を使うプロパティは、シミュレーションの前に、終了値 2 と `unsupported: effectful sampled operand (not implemented yet)` で止まりました。`~`、`-`、リダクション演算子でも、`$fell`、`$changed`、`$sampled` でも同じでした。`!$isunknown(b)`、比較、二項演算子は動きました。
- 再現例：[not_of_past.sv](tool-gaps/not_of_past.sv)。
- 影響：よくある形の多くのプロパティ。メッセージが否定を指さないので、原因を見つけるのに時間がかかります。
- 前の版での回避策：`$past(b) == 1'b0` のような比較。

## G8 条件つきの $past

2026-12-20、[APB エージェントの試行](m3-trials.ja.md)で見つけました。

- 0.7.1 での追加確認では、`(enable, b)` を順に `(1, 1)`、`(0, 0)` とサンプルし、3 回目のエッジで `$past(b, 1, enable) == 1` が成立しました。前件のカバーは 1 回です。条件を外すと、同じアサーションが 25 ns で失敗しました（終了値 1）。
- 0.7.0 では、プロパティの中の `$past(b, 1, enable)` は、シミュレーションの前に、終了値 2 と `unsupported: $past with a gating expression (not implemented yet)` で止まります。`enable` の代わりに定数を書いても同じです。`$past(b, 2)` と、クロックを渡す引数は動きます。
- 再現例：[past_with_gate.sv](tool-gaps/past_with_gate.sv)。
- 影響：何かが有効だった最後のサイクルについてのプロパティ。
- 0.7.0 で回避するには、有効だった最後のサイクルの値を保つレジスタを、プロパティの外に置きます。

## G9 アンパック構造体のキューの添字に使う $

2026-12-20、[APB エージェントの試行](m3-trials.ja.md)で見つけました。

- 0.7.4 では、`log[$].number`、`log[$-1].number`、`log[$]` が正しい要素を読みます。`log[$].number` への代入は、最後の要素を変えます。
- 0.7.1 までの動作：`log` がアンパック構造体のキューのとき、`log[$].number` は、シミュレーションの前に、終了値 2 と `unsupported: '$' in a select of a container of unpacked structures (not implemented yet)` で止まります。`log[$]` と `log[$-1].number` も、読むときも書くときも同じです。`int` のキューと、パック構造体のキューでは動きます。
- 再現例：[last_of_queue.sv](tool-gaps/last_of_queue.sv)。
- 影響：記録のいちばん新しい要素を見るテストベンチ。
- 前の版での回避策：`log[log.size()-1].number`。

## G10 継承した仮想メソッドと同じ名前の、クラスのメンバー

2026-12-20、cmd_dma のスコアボードを書いているときに見つけました。

- 0.7.1 では、派生クラスの `dropped` に 3 を書き、`done 3` と表示しました。
- 0.7.0 では、基底クラスの仮想メソッドと同じ名前の変数を宣言したクラスがあると、シミュレーションの前に、終了値 3 と `internal error: SIR verifier: class !c0: concrete class leaves a virtual method abstract` で止まります。メッセージには、クラスの名前もメソッドの名前も出ません。仮想でないメソッドなら、同じように隠しても動きます。
- 再現例：[member_hides_method.sv](tool-gaps/member_hides_method.sv)。
- 影響：UVM のコンポーネントには、ありふれた名前の仮想メソッドがあります。コンポーネントに `dropped` や `raised` という名前のカウンターを置くだけで起きます。
- 0.7.0 で回避するには、変数を別の名前にします。`tb/env/cmd_dma_scoreboard.svh` では `discarded` です。

## G11 DPI-C のオープン配列に渡す、クラスのメンバーの配列

2026-12-20、cmd_dma のスコアボードを書いているときに見つけました。

- `gaps` は [M0 のライブラリ](m0-probes/dpi_arrays/ref.cpp)をビルドし、`-sv_lib` で読み込みます。クラスから固定長のメンバー配列を `probe_fill` に渡すと、8 バイトすべてが `47 + 3*i`（47～68）に一致しました。動的配列とキューには G1 の制約が残ります。
- 0.7.0 では、クラスのメンバーである固定長の配列を[オープン配列](../GLOSSARY.ja.md#open-array)に渡すと、シミュレーションの前に、終了値 2 と G1 のメッセージ `unsupported: DPI-C open array actual without fixed unpacked storage (not implemented yet)` で止まります。同じ配列でも、関数の変数なら動きます。
- 再現例：[member_array_to_dpi.sv](tool-gaps/member_array_to_dpi.sv)。
- 影響：リファレンスモデルに渡すデータを持つスコアボード。
- 0.7.0 で回避するには、モデルを呼ぶ関数の変数にします。`tb/env/cmd_dma_scoreboard.svh` がそうしています。

## G12 クラスのメンバーへの、配列全体の代入

2026-12-20、cmd_dma のスコアボードを書いているときに見つけました。

- 0.7.1 では 3～10 の 8 個の値がすべてコピーされます。テストは 1 バイトずつ照合し、先頭の値を `done 3` と表示します。
- 0.7.0 では、`data` がクラスのメンバーで、両辺が固定長のアンパック配列のとき、`data = from;` は、シミュレーションの前に、終了値 2 と `unsupported: aggregate assignment target (not implemented yet)` で止まります。逆向きの `from = data;` のメッセージは `unsupported: assignment of this unpacked array value (not implemented yet)` で、比較の `data == from` も断られます。`static` のメンバー、モジュールの配列、パック配列、キューでは動きます。
- 再現例：[member_array_assigned.sv](tool-gaps/member_array_assigned.sv)。
- 影響：配列の写しを持つクラス。
- 0.7.0 で回避するには、要素ごとのループにします。

## G13 キューの配列であるメンバーを、2 つの添字で回る foreach

2026-12-20、cmd_dma のスコアボードを書いているときに見つけました。

- 0.7.1 では、ループはキューの唯一の要素を読み、`done 3` と表示しました。
- 0.7.0 では、`waiting` がクラスのメンバーで、キューの固定長の配列のとき、`foreach (waiting[n, k])` は、シミュレーションの前に、終了値 2 と `unsupported: foreach of this fixed array representation (not implemented yet)` で止まります。同じ配列でもモジュールの変数なら動き、2 次元とも固定長のメンバーも動きます。
- 再現例：[foreach_two_indexes.sv](tool-gaps/foreach_two_indexes.sv)。
- 影響：チャネルごとの、終わっていないトランザクションを回るループ。
- 0.7.0 で回避するには、`foreach (waiting[n]) foreach (waiting[n][k])` のように、ループを 2 つにします。

## G14 分岐カバレッジを測るときの、並行アサーションの中の ?:

2026-12-20、cmd_dma をコードカバレッジつきで初めて動かしたときに見つけました。

- 0.7.1 では、分岐カバレッジを有効にして実行できました。カウンターを更新する式の真側は 1 回、偽側は 9 回でした。[変更履歴](https://github.com/kurochan001/kirimasim/blob/v0.7.1/CHANGELOG.ja.md)にあるとおり、プロパティ内の条件演算子自体には分岐の計測点が付きません。
- 0.7.0 では、`--code-coverage=branch` を付けると、`?:` のあるプロパティは、シミュレーションの前に、終了値 3 と `internal error: SIR verifier: process @3 tb.ap_limit bb0: syscall: concurrent property guard must be a pure integral expression` で止まります。分岐カバレッジなし、または行とトグルだけなら動きます。プロパティの中の `&&` は、分岐カバレッジつきでも動きます。
- 再現例：[conditional_in_property.sv](tool-gaps/conditional_in_property.sv)。`--code-coverage=branch --coverage=<ファイル>` を付けて動かします。
- 影響：上限が設定で変わる、設計の中のプロパティ。
- 0.7.0 で回避するには、プロパティの外の `assign` で値を選び、その信号を使います。`rtl/cmd_dma_arb.sv` がそうしています。

## G15 キューの shuffle()

2026-12-20、cmd_dma のシーケンスを書いているときに見つけました。

- 0.7.1 での追加確認では、シード 0〜7 で、毎回 `0, 1, 2, 3` のキューを 1 回並べ替えて中身を読みました。毎回すべての値が 1 個ずつ残り、8 回で 6 通りの並びになりました。別の例で、クラスハンドルのキューをメソッドに `ref` で渡して並べ替えました。シード 0 での値の並びは `1, 3, 2, 0` でした。
- 0.7.0 の kirimasim は終了値 2 と `error: unsupported: dynamic container method 'shuffle' (not implemented yet)` で止まります。
- 再現例：[queue_shuffle.sv](tool-gaps/queue_shuffle.sv)。自動検査ではシード 1 で 8 回試し、毎回 4 個の値が 1 個ずつ残ることと、少なくとも 1 回は順番が変わることを確かめます。
- 影響：コマンドの並びを乱数で入れ替えるシーケンス。
- 0.7.0 で回避するには、各要素を、乱数で選んだ場所の要素と入れ替えます。`tb/seq/cmd_dma_base_vseq.svh` がそうしています。

## G16 クラスの中のアンパック構造体の、メンバーの一部

2026-12-20、テストベンチで使いそうな書き方を確かめているときに見つけました。

- 0.7.1 では、下位 4 ビットへの代入で `flags 59`、さらにビット 7 に 1 を書くと `flags d9` になりました。
- 0.7.0 では、クラスがアンパック構造体のプロパティを持ち、`h.info.flags[3:0] = 4'h9` のように、メンバーの一部のビットに代入すると、kirimasim はシミュレーションの前にセグメンテーション違反で終わります。シェルでは終了値 139 と見えます。メッセージはありません。1 ビットへの代入でも同じです。
- 再現例：[part_of_member.sv](tool-gaps/part_of_member.sv)。
- 影響：ここでは、まだありません。トランザクションや設定は、フィールドを構造体にまとめることがよくあります。
- 0.7.0 で回避するには、`h.info.flags = {h.info.flags[7:4], 4'h9}` のように、メンバーの全体に代入します。パックした構造体でも動きます。構造体を変数に写し、変えてから書き戻しても動きます。

## G17 アンパック構造体の mailbox

2026-12-20、同じ確認で見つけました。

- 0.7.1 では、元の `put` と `get`、追加で試した `try_put` と `try_get` のどちらも、表示は `got 55 3` でした。
- 0.7.0 では、アンパック構造体 `beat_t` の `mailbox #(beat_t)` で `put` と `get`、または `try_put` と `try_get` を使うと、シミュレーションの前にセグメンテーション違反で終わります。メッセージはありません。
- 再現例：[mailbox_of_structs.sv](tool-gaps/mailbox_of_structs.sv)。
- 影響：ここでは、まだありません。UVM を使わないテストベンチは、プロセスの間のデータの受け渡しによく使います。
- 0.7.0 で回避するには、クラスかパックした構造体の mailbox を使います。アンパック構造体のキューも動きます。

## G18 リセットを通らない状態から始まる、cover への道筋

2026-12-22、`cmd_dma_arb` と `cmd_dma_irq` の点を kirimasim-unr に尋ねて見つけました。

- 起きること：この 2 つのブロックでは、フォーマル検査器が[どの健全な状態からでも始められます](../guide/formal-tools.ja.md#健全な状態から始める)。そのため、検査器は最初のサンプルで cover に届きます。kirimasim-unr がその道筋をシミュレーションで再生すると、その時点のレジスタは X なので、最初のサンプルの仮定が破れます。どの点も `ERROR`、理由は `WITNESS_VIOLATES_ASSUMPTION` になります。
- 再現例：`4996afd` より前の RTL で `dv.py unr --block cmd_dma_irq`。
- 影響：2 つのブロックの 15 個の cover は、どれも尋ねられませんでした。どのプログラムも正しく動いているのに、`ERROR` はツールの故障のように読めます。
- 回避策：cover はリセットの後だけを数え、すべてのレジスタをリセットします。すると 15 個とも `REACHABLE` になります。`cmd_dma_burst` の cover も同じ形にしました。

## G19 メモリのあるブロックの、cover への道筋

2026-12-22、`sync_fifo` の点を kirimasim-unr に尋ねて見つけました。

- 起きること：kirimasim-formal が見つけた道筋には、メモリの各ワードの値が入っています。kirimasim-unr は再生の波形に `mem[0]` を探しますが、kirimasim はアンパック配列を波形に書きません。その点は `ERROR`、理由は `REPLAY_SIGNAL_MISSING` になります。kirimasim-formal-native だけに尋ねると、リセットがメモリの値を決めないので、`INCONCLUSIVE`（`WITNESS_NEEDS_INITIAL_STATE`）です。
- 再現例：`dv.py unr --block sync_fifo --out work/gap-memory`。
- 影響：`sync_fifo` の 2 つの cover は尋ねられません。回帰はどちらにも届いています。
- 回避策：このツールの計画の中にはありません。テストで届かせます。

## G20 最初のリセットより前の、レジスタの立ち下がり

2026-12-22、`cmd_dma_log` のトグルで見つけました。

- 起きること：レジスタは、最初のリセットまで値を持ちません。検査器はそこに 1 を置くことがあり、リセットで 0 に下がる動きを見つけます。シミュレータは X からの変化を数えないので、再生しても点は増えず、答えは `INCONCLUSIVE`（`WITNESS_NEEDS_INITIAL_STATE`）になります。条件から最初のエッジを除くと、今度は `MAPPING_ERROR`（`DECISION_VIOLATED`）になります。条件とレジスタの変化がつねに一致することも、ツールが証明で確かめるためです。
- 再現例：[toggles.toml](../../unr/cmd_dma_log/toggles.toml) の `sq_q` の項目に `fall = "sq_q[{n}] && (!rst_n || (open && valid_set && !(fetch_error ? fetch_sq[{n}] : sq[{n}])))"` を足す。
- 影響：このような点が 1 つでもあると、同じ実行で到達不能と証明された点も候補になりません（`FOUR_STATE_GAP`）。
- 回避策：立ち上がりだけを尋ねます。一度上がったレジスタは、次のリセットで下がります。

## G21 生成ブロックの中のプロパティ

2026-12-22、`cmd_dma_burst` の点を kirimasim-unr に尋ねて見つけました。

- 起きること：`cmd_dma_burst` は、バーストの数ごとの cover をループで持ち、名前は `bursts[2].cp` のようになります。コマンド `kirimasim-formal` は終了値 3 と `unexpected hierarchy` で終わりますが、同じビルドの `informal` はこのブロックを受け付けます。kirimasim-formal-native も受け付けますが、その報告を kirimasim-unr が `REPORT_INVALID` として断ります。そのため、ブロックのほかの cover にも答えが出ません。
- 再現例：`target/release/` の実行ファイルで `kirimasim-formal cmd_dma_burst 3 rtl/cmd_dma_burst.sv work/gap-generate`。
- 影響：`cmd_dma_burst` の点は、どれも尋ねられません。回帰が取りこぼした 31 個は複数サイクルの cover なので、いずれにしても kirimasim-unr の対象外です。
- 回避策：`dv.py unr` は、このようなブロックを外し、その旨を報告します。`dv.py formal` は `informal` を使い、36 個の cover すべてに届くことを示します。

## G22 証明された点のブロックにある、複数サイクルのアサーション

2026-12-22、演習のために `cmd_dma_irq` へ足した cover で見つけました。

- 起きること：`|=>` を使うアサーションのために、kirimasim-formal は `informal_past_0` などのレジスタを自分で作ります。ブロックの波形にはないので、リセットで値が決まるかを kirimasim-unr は確かめられません。答えは、証明書を確かめた `UNREACHABLE` ですが、`UNINITIALIZED_STATE` を理由に候補から外します。
- 再現例：`cmd_dma_irq` に `cp_alone: cover property (@(posedge clk) rst_n && from_reset_q && set && pending_q == 8'd0 && !cpl);` を足し、テスト 1 本のカバレッジで `dv.py unr` を実行する。`|=>` を使う 2 つのアサーション `ap_cleared` と `ap_kept` を外すと、同じ点が候補になる。
- 影響：`cmd_dma_arb`、`cmd_dma_cq`、`cmd_dma_irq`、`cmd_dma_stat` では、到達不能と証明された点が候補になりません。
- 回避策：`unr.md` には `no candidate: UNINITIALIZED_STATE` と出ます。これらのアサーションを外したブロックの写しで、もう一度尋ねます。証明に要るのは仮定だけで、アサーションは要りません。

## G23 並行アサーションの中の、アンパック構造体のメンバー

2026-12-23、テストベンチが構造体の配列に持つコマンドについて、アサーションを書いたときに見つけました。

- 0.7.4 では、アサーションがアンパック構造体のメンバーを読めます。変数でも、配列の要素でも動きます。最初のエッジの後で 1 になる `entries[1].valid` は、そのエッジだけで失敗しました。
- 0.7.1 までは、アサーションが `entries[1].valid` のようなメンバーを読むと、終了値 2 で、`unsupported: nonintegral sampled operand` を出して終わりました。定数の添字で選んだアンパック配列の要素でも、同じメッセージが出ました。要素が 1 ビットでも、パック構造体でも同じです。パック構造体の変数なら動きます。
- 再現例：[struct_member_in_property.sv](tool-gaps/struct_member_in_property.sv)。
- 影響：チェッカは、自分の記録をプロパティの中で直接指せません。
- 前の版での回避策：`assign` で専用の信号に値を渡し、プロパティではその信号を読みます。`cmd_dma_state_checker.sv` はこの方法を使っています。

## G24 組み合わせ回路での、ベクタの一部への代入

2026-12-23、[2 つ目の設計](m9-second-design.ja.md)のレジスタブロックで見つけました。

- 起きること：`always_comb` の中でベクタに値を入れてから、`q[0] = a` のように一部のビットへ代入する場合です。kirimasim-formal-native は終了値 2 で、`invalid or unsupported: expected a signal` を出して終わります。README に「Assign whole signals」（信号の全体に代入する）とあり、文書に書かれた制限です。kirimasim-formal は受け付けます。
- 再現例：[part_assignment.sv](tool-gaps/part_assignment.sv)。`kirimasim-formal-native part_assignment 2 docs/notes/tool-gaps/part_assignment.sv <新しいディレクトリ>` で確かめます。2 つの代入を `q = {7'h00, a}` に変えると、答えは `BOUNDED_SAFE` になります。
- `main` での確認：2026-12-23 に macOS arm64 で `46b8c3a` を試しました。この形は、まだ断られます。
- 影響：`scripts/gen_regs.py` が書くレジスタブロックは、どれも読み出しデータをこの形で作ります。そのため、2 つの検査器のうち 1 つだけがこのブロックを調べられます。
- 回避策：[ブロックの一覧](../strategy/blocks.toml)に `refused_by = ["native"]` と書きます。kirimasim-formal の答えだけを使います。反例は、これまでどおり kirimasim で再生して確かめます。生成の形は変えていません。変えると、すべての設計の RTL が変わるからです。

## G25 64 ビットを超える乱数変数と default の bin

2026-12-23、データが 128 ビットのバスのエージェントで見つけました。

- 起きること：クラスに `rand bit [127:0] data` があると、シミュレーションの前に終了値 2 で終わり、`unsupported: rand variable wider than 64 bits (not implemented yet)` を出します。この幅の coverpoint に `default` の bin を書いたときも、同じ種類のメッセージが出ます。
- 再現例：[wide_random.sv](tool-gaps/wide_random.sv)。
- 0.7.4 での確認：2026-12-27 に Linux x86-64 で試しました。どちらも、まだ断られます。
- 影響：`scripts/new_agent.py` は、64 ビットを超える信号を受け付けません。
- 回避策：`rand bit [63:0] data[2]` のように、64 ビット以下のワードの乱数の配列にして、ドライバでつなぎます。2026-12-23 に 0.7.1 で試しました。

## G26 つながないままのインスタンスの出力

2026-12-23、[複数ファイルのフォーマル対象](formal-files-proposal.ja.md)の試行で見つけました。

- 起きること：`.spare()` のように出力をつながないままにすると、終了値 2 で、`invalid or unsupported: unconnected port: spare` を出して終わります。ポートの並びから省いても同じです。kirimasim-formal-native の README に書かれた制限です。kirimasim-formal は受け付けます。
- 再現例：[open_output.sv](tool-gaps/open_output.sv)。`kirimasim-formal-native open_output 3 docs/notes/tool-gaps/open_output.sv <新しいディレクトリ>` で確かめます。
- `main` での確認：2026-12-23 に macOS arm64 で `9c8b877` を試しました。まだ断られます。
- 影響：`cmd_dma_top` は、中のブロックの出力を 8 つ、つながないままにしています。このため、読めるのは kirimasim-formal だけです。`cmd_dma_wr` と `cmd_dma_rd` にも 4 つずつありましたが、いまは下の回避策を使っています。
- 回避策：名前を付けた信号につなぎ、誰も読まないようにします。または、[ブロックの一覧](../strategy/blocks.toml)に `refused_by = ["native"]` と書きます。

## G27 複数の信号につないだインスタンスの出力

2026-12-23、同じ試行で見つけました。

- 起きること：出力を `.q({high, low})` や `.q(bus[1:0])` のようにつなぐと、終了値 2 で、`invalid or unsupported: child output requires a matching whole signal` を出して終わります。README に書かれた制限です。kirimasim-formal は、どちらの形も受け付けます。メッセージには、ポートの名前もインスタンスの名前もありません。
- 再現例：[split_output.sv](tool-gaps/split_output.sv)。`kirimasim-formal-native split_output 3 docs/notes/tool-gaps/split_output.sv <新しいディレクトリ>` で確かめます。
- `main` での確認：2026-12-23 に macOS arm64 で `9c8b877` を試しました。どちらの形も、まだ断られます。
- 影響：`cmd_dma_wr` は、FIFO の 2 つのフィールドをこの形で分けています。`cmd_dma_top` も同じです。
- 回避策：1 つの信号につなぎ、`assign` で分けます。

## G28 モジュールの中の import と、package の列挙型の値

2026-12-23、同じ試行で見つけました。

- 起きること：モジュールの先頭か中に `import p::*;` があると、終了値 2 で、`invalid or unsupported: unsupported module member:` を出して終わります。式の中で列挙型の値 `p::RUN` を使うと、`expected an enum in the top module` になります。kirimasim-formal は、どちらも受け付けます。
- 再現例：[package_import.sv](tool-gaps/package_import.sv)。`kirimasim-formal-native package_import 3 docs/notes/tool-gaps/package_import.sv <新しいディレクトリ>` で確かめます。
- `main` での確認：2026-12-23 に macOS arm64 で `9c8b877` を試しました。まだ断られます。
- 影響：題材の RTL には package がないので、影響はありません。package を使う設計は多くあります。
- 回避策：型は `p::word_t`、定数は `p::N` と書くか、`import p::*;` をモジュールの外に置きます。3 つとも受け付けます。列挙型は、使うモジュールの中で宣言します。

## G29 再生での、列挙型のレジスタの初期値

2026-12-23、同じ試行で見つけました。

- 起きること：kirimasim-formal-native の `tools/replay.py` は、列挙型のレジスタを `--deposit` に渡すと、テストベンチに `force dut.state_q = 2'b00;` と書きます。キャストがないので型が合いません。kirimasim がテストベンチを断り、再生は確認されずに終わります。検査器の答えには影響しません。
- 再現例：[enum_start.sv](tool-gaps/enum_start.sv)。まず `kirimasim-formal-native --details enum_start 3 docs/notes/tool-gaps/enum_start.sv <ディレクトリ>` を動かします。次に `tools/replay.py <ディレクトリ>/report.json ap_go <新しいディレクトリ> --source docs/notes/tool-gaps/enum_start.sv --sim <kirimasim> --deposit state_q` を動かします。
- `main` での確認：2026-12-23 に macOS arm64 で `9c8b877` を試しました。同じ結果です。
- 影響：`cmd_dma_top` にこのようなレジスタがあります。1 ファイルの対象にはありません。
- 回避策：中に別のブロックを持ち、リセットから始まる対象は、入力だけを与えて再生します。1 ファイルの対象では、列挙型の代わりに `logic` と定数を使います。
