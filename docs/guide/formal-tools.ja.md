# フォーマル検査器

[English](formal-tools.md) · 英語版が正です。違いがあるときは英語版に従います。

2 つのフォーマル検査器をビルドし、ブロックに対して走らせ、結果を読む方法です。性質の検査の考え方は、[計画](../PLAN.ja.md#8-フォーマル検証)の 8 節を見てください。有界検査などの言葉は[用語集](../GLOSSARY.ja.md)にあります。

## 必要なもの

kirimasim シリーズの 2 つの検査器が、同じファイルを調べます。探索のコードは共有していないので、一方の誤りは結果の違いとして現れます。

| 検査器 | ソルバ | ビルドに使うもの |
| --- | --- | --- |
| kirimasim-formal-native | Z3 | CMake 3.28 以降、Ninja、C++23 のコンパイラ |
| kirimasim-formal | CaDiCaL | Rust 1.100.0、C++ コンパイラ、Make、Tcl 8.6 |

コミットは [tools.lock.json](../../tools.lock.json) に、ライセンスは [M2 の記録](../notes/m2-formal.ja.md#kirimasim-formal-に要るもの)にあります。シミュレーションには、どちらの検査器も要りません。検査器がないとき、チェック `formal` は「実行していない」と報告します。

## ビルドする

先に、表のツールを入れます。Ubuntu では管理者の権限が、macOS では Homebrew が要ります。

| システム | パッケージ |
| --- | --- |
| Ubuntu 24.04 | `sudo apt-get install cmake ninja-build g++ make tcl8.6-dev` |
| macOS | `brew install cmake ninja tcl-tk@8`。コンパイラは Xcode のコマンドラインツールのもの |

Rust は [rustup](https://rustup.rs/) で入れます。kirimasim-formal のクローンが Rust の版を指定しているので、`cargo` を最初に呼んだときに rustup がその版を取得します。GitHub のマシンでの最初のビルドは、kirimasim-formal-native に約 5 分、kirimasim-formal に約 3 分かかりました。

どちらも、このリポジトリの外で、シリーズのほかのクローンと並べてビルドします。`KIRIMA_TOOLS` は、それらを置いたディレクトリです。

```sh
git clone https://github.com/kurochan001/kirimasim-formal-native.git
git -C kirimasim-formal-native checkout 1cecfc1441c5ddbf17314d57e6d51d0dad388bf1
git clone https://github.com/kurochan001/kirimasim-formal.git
git -C kirimasim-formal checkout 5cca4536bf33f9ae9902353e4c453a467b581f0f
git clone https://github.com/arminbiere/cadical.git
git -C cadical checkout c60730422e758ef1cebe7aeddf2dda31c996bf04
export KIRIMA_TOOLS="$PWD"
```

kirimasim-formal-native は、Z3 を Python のパッケージから使います。最初の `cmake` は、パーサ slang をネットワークから取得します。

```sh
python3 -m venv z3
z3/bin/python -m pip install --only-binary :all: z3-solver==5.3.3.0
Z3_ROOT="$(z3/bin/python -c 'import pathlib, z3; print(pathlib.Path(z3.__file__).parent)')"
cmake -S kirimasim-formal-native -B kirimasim-formal-native/build -G Ninja -DCMAKE_BUILD_TYPE=Release -DZ3_ROOT="$Z3_ROOT"
cmake --build kirimasim-formal-native/build --target kirimasim-formal-native
```

実行ファイルは Z3 のライブラリをこのディレクトリ `z3` から読むので、あとで動かさないでください。

Tcl 8.6 は Ubuntu では `tcl8.6-dev`、macOS では Homebrew の `tcl-tk@8` から入れます。次の設定は macOS でのみ、`cargo` を実行する前に行います。

```sh
export INFORMAL_TCL_LIB_DIR="$(brew --prefix tcl-tk@8)/lib"
```

どちらの OS でも、CaDiCaL、kirimasim-formal の順でビルドします。

```sh
export INFORMAL_CADICAL_DIR="$PWD/cadical"
(cd cadical && ./configure -fPIC && make)
(cd kirimasim-formal && cargo build --locked --release -p informal-cli)
```

両方が動くことは、このリポジトリの先頭で、小さな対象を 1 つ調べて確かめます。

```sh
python3 scripts/dv.py formal --block cmd_dma_irq --out work/formal_first
```

この手順は macOS arm64 で実行しました。ワークフロー `.github/workflows/formal.yml` に、同じ手順の ubuntu-24.04 版があります。そこでも、最初の[実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728489)で通りました。

## 検査を走らせる

このリポジトリのルートに戻ります。[準備編の手順 7](../learn/00-run-template.ja.md#7-フォーマル検証)では、割り込み回路の検査から反例の再現までを試せます。[手順 10](../learn/00-run-template.ja.md#10-未達の場合がどのプロパティを破るかを調べる) では、反例の波形を Surfer で表示します。

```sh
python3 scripts/dv.py formal --out work/formal
python3 scripts/dv.py formal --block cmd_dma_irq --out work/formal_irq
```

対象ごとに 1 行で、成り立つ assertion の数と到達した cover の数を示します。合格を妨げるものは、すべてその下に並びます。

```text
pass  cmd_dma_irq        2 samples  8 of 8 assertions hold, 5 of 5 covers are reached  (kirimasim-formal-native 0.4 s, kirimasim-formal 0.3 s)
```

| 表示 | 意味 |
| --- | --- |
| `violated at sample 3` | 反例。最初のサンプルは 0。kirimasim での再現でも、同じ assertion が同じサンプルで破れるかどうかを同じ行に示す |
| `unreached within 16 samples` | cover に届く経路がない。深さが足りないか、仮定が厳しすぎる |
| `no answer within the limit of time` | 何も分からない。合格には数えない |
| `the checkers contradict each other` | どちらかが誤っている。記録する。合格にはしない |
| `the answer of one checker alone` | 注記。もう一方は時間内に答えがなかったか、そのブロックを受け付けない |

上限は、1 つの問いに 20 秒、1 つの検査器の 1 つの対象に 240 秒です。`--seconds` と `--total` で変えられます。答えは検査器が使えた時間で変わるので、同時にほかのものを走らせないでください。答えがなかったときは、何かを直す前に、その対象だけをもう一度走らせます。

`tools/local_ci.py --only formal` は、すべての対象と、フォーマルの性質を名指しするすべてのミュータントを走らせます。`dv.py regress --formal` は、検証項目表のうちフォーマルの性質に基づく項目を走らせます。

## 対象を増やす

1. 性質を、モジュール自身の論理の下に書く。シミュレーションと 2 つの検査器が同じファイルを読む。検査器が受け付ける書き方は、計画の 8.1 節にある。
2. [blocks.toml](../strategy/blocks.toml) のブロックに、キー `formal` でサンプル数を書く。
3. 走らせる。次にバグを植えて、性質が破れることを見る（[ミュータント](../manual/REFERENCE.ja.md#ミュータントの先頭)）。

意味のある結果を得る道は 2 つあります。

### リセットから始める

最初のサンプルをリセット中とし、検査器はそこからのすべての経路をたどります。

```systemverilog
logic started_q = 1'b0;
always_ff @(posedge clk) started_q <= 1'b1;
am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
```

結果は、サンプル数より先については何も言いません。16 サンプルでは、45 回の選択という上限も、256 エントリのキューも視野に入りません。

### 健全な状態から始める

状態についていつでも成り立つことを、1 つの信号で書き表します。そして、それに合うどの状態からでも検査器に始めさせます。

```systemverilog
am_first: assume property (@(posedge clk) !started_q |-> !rst_n || sound);
ap_sound: assert property (@(posedge clk) rst_n && started_q |-> sound);
```

`ap_sound` は 2 つのことを同時に示します。リセットの次は健全な状態であること、そして、どの健全な状態からも 1 サイクルで健全な状態に移ることです。つまり設計は健全な状態から出ません。そのすべてで成り立つ性質は、何サイクル後でも成り立ちます。2 サンプルで足り、深くしても時間がかかるだけです。

- `sound` が言いすぎていれば、`ap_sound` が破れる。強すぎる仮定は隠れない。
- `sound` が言い足りなければ、設計が決して入らない状態から性質が破れる。反例を読み、最初の状態のおかしな点を `sound` に足す。
- cover は、リセットからは届かない健全な状態から始まることがあり、シミュレーションはその状態から始められない。cover は到達できることを示すものなので、リセットの後だけを数える。下の 3 つのブロックでは、レジスタ `from_reset_q` がその役目をする。

  ```systemverilog
  logic from_reset_q = 1'b0;
  always_ff @(posedge clk) if (!rst_n) from_reset_q <= 1'b1;
  cp_both: cover property (@(posedge clk) rst_n && from_reset_q && by_time && cpl);
  ```

- この形で書くブロックでは、すべてのレジスタをリセットする。リセットのないレジスタは、何かが書かれるまでシミュレーションでは X なので、cover への道筋を kirimasim-unr が再生できない。
- assertion より多くのサンプルが要る cover には、キー `formal_covers` で深さを与える。`cmd_dma_arb` と `cmd_dma_irq` の cover には 3 サンプルが要る。リセットに 1 つ、その後に 1 つか 2 つである。

`cmd_dma_arb`、`cmd_dma_burst`、`cmd_dma_irq` は、この方法で書いてあります。

## 2 つのモジュールを比べる

`blocks.toml` の `[[equivalence]]` は、同じポートを持つ 2 つのモジュールと、それを書き出すスクリプトを指定します。検査器は両方に同じ入力を与え、出力ごとに 1 つの assertion を調べます。組は状態を持てません。そのため 1 サンプルですべての場合が分かります。

幅の広い XOR の回路は、ソルバには難問です。CRC の 2 つの形は、データが 8 ビットと 16 ビットなら終わり、64 ビットでは終わりません。`cmd_dma_crc_bytes` はこれを避けています。どちらの側も XOR だけでできているので、1 ビットだけが 1 の入力のすべてで一致すれば、どの入力でも一致します。この組の入力は、1 にするビットの番号とバイト数です。XOR しかないことは、ユニットテストが確かめます。

## 反例を読む

`--out` のディレクトリには、対象ごとのディレクトリがあります。その中の `replay_<ラベル>` に、反例を kirimasim で再現するテスト、そのログ、波形 `replay.vcd` があります。再現では、レジスタを反例の最初の状態にします。メモリの語は設定できないので、設計が書くまで X です。

再現で反例が確かめられると、`dv.py formal` は、どの入力で、どのサンプルに、どのプロパティが破れるかを表示します。次は、バグ `irq_early` を入れたコピーでの出力です。表より上の行は省いています。

```text
      ap_not_early breaks at sample 0: rising edge 1 of the clock, at 5 ns.
      Values are hexadecimal, read just before the edge.
      design.sv:70: ap_not_early: assert property (@(posedge clk) rst_n && settled_q && timeout == timeout_q && set && !by_count |-> age_q == {1'b0, timeout});

      sample        0
      ns            5
      property
        rst_n       1
        settled_q   1
        timeout    80
        timeout_q  80
        set         1
        by_count    0
        age_q      7f
      others
        count_q     5
        pending_q   4
        timer_q     2

      ap_not_early: work/bug/cmd_dma_irq/replay_ap_not_early/counterexample.txt
        surfer -c work/bug/cmd_dma_irq/replay_ap_not_early/view.sucl work/bug/cmd_dma_irq/replay_ap_not_early/replay.vcd
```

1 列が 1 サンプルで、クロックの立ち上がり直前の状態です。行は 3 つのグループに分かれます。

| グループ | 信号 |
| --- | --- |
| `property` | プロパティの文に出てくる信号。文の中の順に並ぶ。関数や名前付きプロパティの中の名前はたどらない |
| `inputs` | そのほかの入力 |
| `others` | レジスタ。kirimasim-formal だけが反例を出したときは、配線と出力も入る |

プロパティに出てこない信号のうち、どのサンプルでも値が同じものは表に出しません。サンプルが 1 つだけのときは、0 のものを省きます。省いた信号は `counterexample.txt` の終わりに並びます。いくつものプロパティが破れたときは、いちばん短い反例の表を表示します。残りはファイルの名前を示します。

最後の行は、波形を [Surfer](https://surfer-project.org/) で開くコマンドです。Surfer はオープンソースのビューアで、自分で導入します。`view.sucl` は表と同じ信号を並べ、プロパティが破れる立ち上がりの 1 ns 前にカーソルを置きます。Surfer 0.7.0 で試しました。ここのコマンドが Surfer を起動することはありません。`replay.vcd` は、ほかのビューアでも開けます。`scripts/mutate.py --formal` も、バグごとに同じファイルを `<out>/<バグ>/out/<対象>/` に書きます。
