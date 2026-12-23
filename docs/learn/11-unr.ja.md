# 第 11 章：取りこぼしたカバレッジと UNR

[English](11-unr.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

2026-12-22 に、kirimasim 0.7.1、kirimasim-unr `c29566a`、kirimasim-formal-native `1cecfc1`、kirimasim-formal `5cca453` で実行しました。

この章を終えると、取りこぼしたカバレッジの点について、テストが足りないのか、そこに届く入力がないのかを言えます。そして、その答えが何に支えられているかを説明できます。

## 穴の理由は 2 つ

回帰が終わっても、[カバレッジ](08-coverage.ja.md)のいくつかの点は 0 のままです。理由は次のどちらかです。

- その場合を、どのテストも試していない。テストが足りません。
- そこに至る入力がない。点に意味がないか、設計の間違いを示しています。

どちらも数字は 0 なので、カバレッジからは区別できません。人は推測しますが、よく外れます。「それは起きない」という言葉は、たいてい、誰も考え抜いていない場合に出てきます。[到達不能](../GLOSSARY.ja.md#unr)の解析（UNR）は、この問いを[第 10 章](10-formal.ja.md)のフォーマルの検査器に渡します。

| 答え | どう示すか | すること |
| --- | --- | --- |
| `REACHABLE` | 検査器が入力を示し、シミュレータがその入力で点に届く | テストを書く |
| `UNREACHABLE` | 証明があり、別のプログラムがそれを確かめた | 人が判断する |
| `INCONCLUSIVE` | どちらも見つからなかった | 穴のまま残す |

図には、残りの 2 つの答えもあります。この 2 つが述べているのは道具のことで、点については何も言っていません。

![届かなかった点から、することまで](../diagrams/unr_answers.ja.svg)

読み違えやすいのは `INCONCLUSIVE` です。「見つからなかった」は「ない」ではありません。

## 何についての答えか

UNR が見るのは小さなブロック 1 つで、設計の全体ではありません。周りが決してしないことは、ブロックの[仮定](../GLOSSARY.ja.md#assumption)に書いてあります。このため、2 つの向きに注意が要ります。

- ブロックの中の道筋には、設計のほかの部分が決して与えない入力が要ることがあります。`REACHABLE` はテストの手がかりで、テストが書けるという約束ではありません。
- 証明は仮定を使います。設計が実際にすることを仮定が禁じていると、証明は正しくても、結論は間違いです。

1 つ目で失うのは 1 時間です。2 つ目は穴を隠します。演習では 2 つ目を扱います。

## 演習

リポジトリの写しを使います。[どのテストも届かなかった点の手引き](../guide/unr.ja.md#必要なもの)のツールと、UVM ライブラリが要ります。

1. `rtl/cmd_dma_irq.sv` の `cp_time_at_clear` の下に、cover を 4 つ足します。

   ```systemverilog
   cp_above: cover property (@(posedge clk) rst_n && from_reset_q && pending_q != 8'd0 && pending_q > count);
   cp_alone: cover property (@(posedge clk) rst_n && from_reset_q && set && pending_q == 8'd0 && !cpl);
   cp_no_count: cover property (@(posedge clk) rst_n && from_reset_q && cpl && count == 8'd0);
   cp_most: cover property (@(posedge clk) rst_n && from_reset_q && by_count && pending_q == 8'd254);
   ```

   順に、上限より多くの完了が待っている場合、知らせることがないのに割り込みが出る場合、上限が 0 のときに完了が来る場合、上限が最大の場合です。それぞれについて、予想を書いてください。
2. テストを 1 本、カバレッジ付きで動かし、`work/one-report/coverage.md` で `u_irq` を探します。

   ```sh
   python3 scripts/dv.py sim --test t_smoke --seed 1 --cov --out work/one
   python3 scripts/dv.py cov-report work/one --out work/one-report
   ```

3. このテストが取りこぼした点について尋ねます。30 秒ほどかかります。

   ```sh
   python3 scripts/dv.py unr --block cmd_dma_irq --coverage work/one-report --out work/unr_one
   ```

   `work/unr_one/unr.md` を、書いておいた予想と比べてください。仮定を必要とする証明が 1 つあります。どの仮定ですか。設計の中で、それを守っているのはどこですか。
4. `cp_most` の答えは `INCONCLUSIVE` です。理由の欄を読んでください。それから、テストで確かめます。

   ```sh
   python3 scripts/dv.py sim --test t_irq_coalesce --seed 1 --cov --out work/most
   python3 scripts/dv.py cov-report work/most --out work/most-report
   grep 'u_irq.cp_most":' work/most-report/summary.json
   ```

5. 今度は、強すぎる仮定を `ap_below` の上に足し、`--out` を別のディレクトリにして、もう一度尋ねます。カバレッジは手順 2 のものを使います。

   ```systemverilog
   am_no_clear: assume property (@(posedge clk) rst_n |-> !clear);
   ```

   どの答えが変わりましたか。
6. 手順 2 と同じように、別のディレクトリで `t_smoke` をもう一度動かします。シミュレーションは、この仮定をどう扱いますか。
7. 変更を戻します。

## 解答例

手順 3 の答えは、私たちの実行では次のとおりでした。

| 点 | 答え | 理由 |
| --- | --- | --- |
| `cp_above` | `REACHABLE` | 上限 128 で完了が 1 つ待っている間に、上限が 0 に変わる。ブロックは、設定が変わることを気にしない。そのときの動作は、仕様書の 5.8 節が決めていないので、テストを書いても比べるものがない |
| `cp_alone` | `UNREACHABLE` | `set` には、待っている完了か、いま来る完了が要る。証明に仮定は要らない |
| `cp_no_count` | `UNREACHABLE` | 証明には `am_count` が要る。上限が 0 のときに完了は来ない、という仮定である。守っているのはレジスタブロックで、COUNT に 1 未満の値を書くことを断る。リセット後の COUNT は 1 |
| `cp_most` | `INCONCLUSIVE` | 理由は `SHELL_COVERED, 256 samples` |
| `cp_both`、`cp_by_time`、`cp_count_before_time`、`cp_time_at_clear` | `REACHABLE` | `t_smoke` は短いテストなので届いていない |

証明された 2 つの点には、`no candidate: UNINITIALIZED_STATE` と出ます。これは[ツールの不足](../notes/tool-gaps.ja.md)（G22）で、証明が疑わしいという意味ではありません。

手順 4 の探索は 3 サンプルまでで、いちばん短い道筋は 256 サンプルです。リセットが 1 つと、完了が 255 個あります。証明のプログラムは道筋があることを見つけましたが、誰もそれを再生していません。`t_irq_coalesce` は、この点に 2 回届きました。`INCONCLUSIVE` を「起きない」と読んでいたら、ここで間違えていました。

手順 5 では、`cp_time_at_clear` が `REACHABLE` から `UNREACHABLE` に変わり、証明には `am_no_clear` が要ります。ブロックは同じです。答えは正しく、しかも役に立ちません。

手順 6 は失敗します。

```text
rtl/cmd_dma_irq.sv:64: error: Assertion failed [tb_top.u_dut.u_irq @ 325000ps]
```

シミュレータは、どの仮定もアサーションと同じように調べます。この仮定は、テストがエンジンを動かした途端に破れます。ですから、まず Review の列を見て、仮定が禁じていることを回帰が試したかどうかを問うてください。

## 確認の問い

1. 1 年間 0 のままだからという理由で、同僚がある点を除外しようとしています。何を求めますか。
2. ある点が `UNREACHABLE` で、仕様書にはその場合についての節があります。何が起きていますか。
3. 証明に仮定が 1 つ要り、それを破ったテストは回帰に 1 本もありません。その点には届かないと言えますか。
4. ブロックの RTL が変わりました。人がそこで除外した点は、どうなりますか。

## 答え

1. UNR かフォーマルの検査の答え、それが必要とする仮定、そして両方を読んだ人の判断です。時間の長さが示すのは、誰も試していないことだけです。
2. 設計にバグがあって仕様書の求める動作をしないか、仮定が間違っているかです。どちらの場合も、その点は除外しません。
3. 言い切れません。テストは仮定を否定しませんでしたが、証明もしていません。手順 3 のように、設計の中でその仮定を守っている部分を探し、そこでアサーションとして示します。
4. 新しい RTL でも UNR が同じ答えを出すまで、どの判断も無効です。証明は古い RTL についてのものでした。
