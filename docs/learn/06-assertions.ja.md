# 第 6 章：アサーション

[English](06-assertions.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

確認した版：kirimasim 0.7.1、UVM 2020.3.2。
この章を終えると、アサーションとその cover を書き、設計を変えずに取り付けられます。

## 毎サイクル成り立つ規則

スコアボードは、コマンドが完了したときに見ます。しかし、1 サイクルごとの規則もあります。「VALID は READY まで 1 のまま」「PREADY は常に 1」などです。これは[アサーション](../GLOSSARY.ja.md#sva)で書きます。シミュレータが、すべてのテストで、クロックのエッジごとに確かめます。誰かが呼ぶ必要はありません。

```systemverilog
ap_ar_fixed: assert property (@(posedge clk) disable iff (!rst_n) m_axi_arvalid |-> m_axi_arsize == 3'd3)
  else $error("ap_ar_fixed: ARSIZE is not 3");
```

| 部分 | 意味 |
| --- | --- |
| `ap_ar_fixed` | ラベル。報告、検証項目表、ミュータントがこれを使う |
| `@(posedge clk)` | いつ見るか。値は、エッジの直前のもの |
| `disable iff (!rst_n)` | リセット中は見ない |
| `a \|-> b` | `a` が成り立つとき、同じサイクルで `b` が成り立つ。`\|=>` なら次のサイクル |

2 つの矢印の違いは 1 サイクルだけで、ここがいちばん間違えやすいところです。図は、両方を同じ信号で比べたものです。

![2 つの含意を、同じ信号で比べる](../diagrams/implication.ja.svg)

アサーションがエッジで見るのは、その直前の信号の値です。エッジ 2 では両方が 1 なので、`a |-> b` は成立します。`a |=> b` はエッジ 3 を見ますが、`b` はもう 0 なので不成立です。エッジ 5 と 6 では逆になります。4 つの結果は、kirimasim 0.7.1 のシミュレーションで得たものです。

`a` が一度も成り立たなければ、アサーションは何も確かめずに通ります。そこで、どのアサーションにも [cover](../GLOSSARY.ja.md#cover-property) を添えます。その場合が何回起きたかを数えます。

## どこに置くか

| 場所 | 何のためか |
| --- | --- |
| エージェントのインターフェース | バスの規則。どの設計でも使う |
| RTL のモジュールの中 | そのブロックの規則。フォーマルのツールも使う |
| `tb/sva/` のチェッカー。[bind](../GLOSSARY.ja.md#bind) で取り付ける | この設計についての仕様書の規則。RTL を書いていない人が書く |

`bind` は、ビルドのときに、チェッカーのインスタンスを設計の中に置きます。設計のファイルは変わりません。`.*` と書くと、チェッカーの各ポートが、同じ名前の信号につながります。

## 演習

仕様書の 6.4 節は、完了エントリの書き込みがエラーで終わったとき、CQ_TAIL は変わらないと言っています。この文のアサーションを書きます。リポジトリの写しを使うか、最後に変更を戻します。

1. 完了エントリの書き込みがエラーで終わったことは、どの信号で分かりますか。エントリの AXI の ID は 0 です。`BRESP[1]` は、SLVERR と DECERR のとき 1 です。
2. チェッカー `tb/sva/my_tail_checker.sv` を書きます。必要なポート、アサーション `ap_tail_stays`、cover `cp_refused` を 1 つずつ入れ、`cmd_dma_top` に bind します。レジスタの信号は 8 ビットの `cq_tail` です。
3. `tb/sim.toml` の `files` の、`tb/tb_top.sv` の前に、このファイルを足します。
4. 書き込みエラーが起きるテストと、起きないテストを動かします。テストごとにカバレッジを集計します。

   ```sh
   python3 scripts/dv.py sim --test t_err_entry --cov --out work/learn/t_err_entry
   python3 scripts/dv.py cov-report work/learn --out work/learn_coverage
   python3 scripts/dv.py sim --test t_smoke --cov --out work/learn_smoke/t_smoke
   python3 scripts/dv.py cov-report work/learn_smoke --out work/learn_smoke_coverage
   ```

   それぞれの `summary.json` で、`builds` → `cmd_dma` → `covers` の中にある `tb_top.u_dut.u_my_tail_checker.cp_refused` の値を調べます。

5. バグを入れてテストを動かし、`work/sim/t_err_entry-1/run.log` で `ap_tail_stays` を探します。

   ```sh
   git apply mutants/cq_tail_after_error.patch
   python3 scripts/dv.py sim --test t_err_entry
   ```

6. `git apply -R mutants/cq_tail_after_error.patch` でバグを戻します。演習を終えたら、追加したチェッカーと `tb/sim.toml` の追記も取り除きます。

## 解答例

```systemverilog
module my_tail_checker (
  input logic       clk, rst_n, m_axi_bvalid, m_axi_bready, m_axi_bid,
  input logic [1:0] m_axi_bresp,
  input logic [7:0] cq_tail
);
  logic refused;   // the write of a completion entry ends with an error
  assign refused = m_axi_bvalid && m_axi_bready && m_axi_bid == 1'b0 && m_axi_bresp[1];

  ap_tail_stays: assert property (@(posedge clk) disable iff (!rst_n) refused |=> $stable(cq_tail))
    else $error("ap_tail_stays: CQ_TAIL moved after an error");
  cp_refused: cover property (@(posedge clk) disable iff (!rst_n) refused);
endmodule

bind cmd_dma_top my_tail_checker u_my_tail_checker (.*);
```

シード 1 で、パッチを当てる前は両方のテストが合格します。実際に規則を確かめたのは片方だけです。

| テスト | `cp_refused` | チェッカーが観測したこと |
| --- | ---: | --- |
| `t_err_entry` | 6 | 6 回の書き込みエラーのいずれでも、次のサイクルで CQ_TAIL は変わらなかった |
| `t_smoke` | 0 | 書き込みエラーがなく、検査の条件が一度も成立しなかった |

パッチを当てると、`t_err_entry` で `ap_tail_stays` が 6 回失敗します。最初の失敗は 10535 ns です。同じ時刻に RTL のアサーション `ap_tail_kept` も失敗します。これには専用のメッセージがなく、ログには `rtl/cmd_dma_cq.sv` と行番号、`Assertion failed` だけが出ます。`tb/sva/cmd_dma_state_checker.sv` のチェッカーも、その後のサイクルごとに間違ったテイルを報告し、その数は 1000 回を超えます。自分で追加したアサーションの失敗回数を調べるには、`ap_tail_stays` を含む行だけを数えます。テスト自身が最初の `UVM_ERROR` を出すのは、110 ns 後の 10645 ns に CQ_TAIL を読み出したときです。

## 問い

1. `cp_refused` に、アサーションと同じだけの価値があるのはなぜですか。
2. `t_err_entry` は CQ_TAIL を読むので、このアサーションがなくてもバグを見つけます。アサーションは何を加えますか。
3. チェッカーが、`cmd_dma_cq` の中の信号 `fail` ではなく、ポートを見るのはなぜですか。
4. `refused |-> $stable(cq_tail)` と書いた人がいます。正しい設計は通ります。このアサーションはバグを見つけますか。

## 答え

1. これがないと、その場合が起きたかどうかを誰も知りません。`t_smoke` のアサーションは、0 回のうち 0 回通っただけです。
2. すべてのテストの、すべてのサイクルで見ます。そして、誤りのサイクルで失敗します。テストがレジスタを読むのはしばらく後で、しかも誰かが思いついたところだけです。
3. `fail` は設計の考えです。設計がその計算を間違えれば、アサーションも同じように間違えます。仕様書が語っているのはポートです。
4. 見つけません。`|->` は応答のサイクルを見て、その前のサイクルと比べます。CQ_TAIL が動くのは 1 サイクル後です。通るアサーションは、一度バグで試す必要があります。
