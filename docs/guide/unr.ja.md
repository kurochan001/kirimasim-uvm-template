# どのテストも届かなかった点

[English](unr.md) · 英語版が正です。違いがあるときは英語版に従います。

テストが取りこぼした点に、そもそも届くことができるのかを kirimasim-unr に尋ね、答えを読み、点ごとの扱いを決める方法です。考え方は[計画](../PLAN.ja.md#9-カバレッジの取り纏めと-unr)の 9 節にあります。[チュートリアルの手順 8](../learn/00-run-template.ja.md#8-unr-で未達の原因を調べて検証パターンを追加する) では、同じことを 1 つの点について手作業で行います。[手順 10](../learn/00-run-template.ja.md#10-未達の場合がどのプロパティを破るかを調べる) は `REACHABLE` の答えから先へ進み、その場合に破れるプロパティを探します。

## 必要なもの

| ツール | 使い道 |
| --- | --- |
| kirimasim | ブロックのシミュレーションと、点への道筋の再生 |
| kirimasim-unr と Python 3.12 以降 | 計画、比較、判定 |
| [2 つのフォーマル検査器](formal-tools.ja.md#ビルドする) | 点への道筋の探索 |
| 証明書の検査器 | 道筋がないことの証明。これがないと、どの点も `UNREACHABLE` にはならない |

証明書の検査器は AIGER、Certifaiger、Kissat で、どれも MIT ライセンスです。コミットは [tools.lock.json](../../tools.lock.json) にあります。kirimasim-unr のスクリプトが、新しいディレクトリに取得してビルドします。

```sh
"$KIRIMA_TOOLS/kirimasim-unr/tools/build-proof-tools.sh" "$KIRIMA_TOOLS/proof-tools"
```

git、make、C コンパイラ、C++23 のコンパイラが要ります。`dv.py unr` は、`KIRIMA_TOOLS` の下のこのディレクトリか、`PROOF_TOOLS` が指すディレクトリを使います。macOS arm64 と Linux x86-64 で実行しました。

## 尋ねる

```sh
python3 scripts/dv.py regress --tag functional --out work/regression
python3 scripts/dv.py unr --coverage work/regression --out work/unr
```

`dv.py regress` と `dv.py cov-report` は、どのビルドのどの実行も届かなかった点を `coverage.md` の終わりに並べます。`dv.py unr` は、その中から、各フォーマルの対象の cover を取り出します。`--block <名前>` で一部のブロックだけを尋ねます。`--coverage` がなければ、ブロックのすべての cover を尋ねます。

kirimasim-unr が読むのは 1 つのブロックのシミュレーションで、設計全体の回帰ではありません。そこで `dv.py unr` は、ブロックごとに小さなテストベンチを書きます。リセットをかけ、その後は何もしないものです。回帰の点とは、ファイル、行、ラベルで対応させます。

ブロックごとに 1 行で、答えの数を示します。すべての答えと、道筋ごとの入力は `unr.md` にあります。

```text
cmd_dma_irq      2 REACHABLE
cmd_dma_log      13 REACHABLE, 1 UNREACHABLE
cmd_dma_stat     3 UNSUPPORTED
for a person to review: cmd_dma_log.started_q_0_fall
```

## 答えを読む

| 答え | 意味 | すること |
| --- | --- | --- |
| `REACHABLE` | 検査器が道筋を見つけ、手を加えていないブロックで、kirimasim がその道筋どおりに点に届いた | テストを書く。`unr.md` の入力がその手がかりになる |
| `UNREACHABLE` | ブロックの仮定の下では、道筋がない。証明は別のプログラムが確かめた | 人がレビューする。それまでは何も除外しない |
| `INCONCLUSIVE` | 決めた深さまでに道筋がなく、証明もできなかった。`SHELL_COVERED` のときは、もっと長い道筋がある。理由の欄にサンプル数が出る | 穴のまま残す。もっと深く探すか（[blocks.toml](../strategy/blocks.toml) の `formal_covers`、最大 256）、テストを試す |
| `UNSUPPORTED`、`NOT_GIVEN` | この種類の点はツールの対象外。複数サイクルの cover と、生成ブロックの中にプロパティを持つブロック | UNR としては穴のまま残す。cover に届くことは `dv.py formal` で示せる |
| `ERROR`、`DISAGREEMENT`、`INCONSISTENT`、`MAPPING_ERROR` | 2 つのプログラムの答えが食い違うか、計画に誤りがある | この答えは使わない。先に原因を直す。コマンドは 1 で終わる |

`unr.md` の Review の列には、`UNREACHABLE` の点が候補かどうかと、証明がどの仮定を必要とするかが出ます。候補でない点には、`UNINITIALIZED_STATE` などの理由があります（[G22](../notes/tool-gaps.ja.md)）。

注意が 3 つあります。

- 答えは、ブロック単体についてのものです。ブロックの中の道筋には、設計のほかの部分が決して与えない入力が要ることがあります。`cmd_dma_log` の `addr_q[0]` は `REACHABLE` ですが、そこに届くアドレスは、どれも境界に揃っています。このときの穴は設計全体のもので、その理由は人が書きます。
- 証明の価値は、ブロックの仮定の正しさで決まります。`--coverage` を付けると、回帰が届いた cover にその仮定の下でも届くことを確かめ、届かなければどの証明も使いません。付けないと、設計に何が必要かを示すものがないので、この確認に通らない点は候補になりません。
- 点を消すために RTL や仮定を変えてはいけません。届くべき点に設計が届かないなら、それはバグです。

## レジスタについて尋ねる

cover はラベルだけで尋ねられます。レジスタのトグルでは、変化ごとの条件を人が書きます。ツールが、その条件をシミュレータの数えた回数と比べるためです。例は [cmd_dma_log](../../unr/cmd_dma_log/toggles.toml) です。

```toml
[[toggle]]
signal = "sq_q"
bits = [0, 1]
rise = "!sq_q[{n}] && rst_n && open && valid_set && (fetch_error ? fetch_sq[{n}] : sq[{n}])"
```

1. `unr/<ブロック>/toggles.toml` を作ります。条件は、クロックのエッジでそのビットが変わるサイクルに真になる式です。
2. ブロック単体のテストベンチ `unr/<ブロック>/tb.sv` を書きます。プラス引数がなければ何もせず、`+events` を付けると、仮定の範囲でブロックをランダムに動かすものです。条件は、両方の実行でシミュレータの回数と一致したときだけ信用されます。
3. `dv.py unr --block <ブロック> --out <ディレクトリ>` を実行します。条件が間違っていれば `MAPPING_ERROR` になります。

この方法で尋ねられるのは、クロックの立ち上がりの `always_ff` が書くレジスタだけです。入力と、`assign` のネットは尋ねられません。リセット値が 0 のレジスタは、立ち上がりを尋ねます。立ち下がりには答えが出ません。最初のリセットまで、シミュレーションではレジスタが X ですが、検査器はそこに 1 を置くことがあるためです（[G20](../notes/tool-gaps.ja.md)）。

## レビューする

`UNREACHABLE` の点は候補になります。カバレッジからは何も除外しません。人が `docs/reviews/` の記録に、判断と理由と、それが成り立つ条件を書きます。RTL か仮定が変われば、その判断は無効です。

1. ブロックの計画 `<出力先>/<ブロック>/plan.json` で、仮定を読みます。設計はそのどれも守っていますか。シミュレーションでは仮定がアサーションとして動くので、テストが及ぶ範囲については回帰が示しています。
2. 証明がどの仮定を必要とするかを、Review の列で読みます。1 つも要らなければ、ブロックだけでその点に届かないと言えます。要るものがあれば、点に届かないことの確かさは、その仮定の正しさと同じです。
3. 判断します。消すべき使われないコード、ビルドしない構成、バグ、受け入れる点のどれかです。

題材の記録は [2026-12-22 のレビュー](../reviews/unr-2026-12-22.ja.md)です。
