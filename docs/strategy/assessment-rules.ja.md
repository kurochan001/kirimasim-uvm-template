# ブロック評価の規則

[English](assessment-rules.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

`dv.py assess` は、各ブロックの事実を集め、検証手段の候補を下書きします（[計画](../PLAN.ja.md)の 5.1 節）。この文書には、集める事実、規則、`assess.json` の形式があります。2 つのフォーマル検査器があれば、スクリプトは M6 の事実をすべて測ります。なければそれらの状態は `not_run` になり、候補を出す規則は S1 だけです。`--unr` を付けると、kirimasim-unr に尋ねるブロックについて、M7 の事実も加わります。例の数値は架空です。

![ブロックの事実から、人が選ぶ方法まで](../diagrams/assess_flow.ja.svg)

評価は何も決めません。人が下書きを読んで選び、理由を戦略のシートに書きます。

## 入力

[blocks.toml](blocks.toml) がブロックの一覧です。キーの意味はファイルの先頭にあります。

## 事実

事実には状態があります。値を持つのは `measured` だけです。

| 状態 | 意味 |
| --- | --- |
| `measured` | ツールが報告した。値は数、文字列、リスト、真偽のどれか |
| `refused` | ツールがブロックを受け付けない。ツールが示した理由を残す |
| `timeout` | ファイルに書いた制限時間の中で終わらなかった |
| `error` | 別の理由でツールが失敗した、または出力を読めなかった |
| `not_reported` | シリーズのどのツールも、この事実を報告しない |
| `not_run` | ツールがなかった、またはこの事実を加えるマイルストーンがまだ来ていない |

| 事実 | 値 | 出どころ | いつから |
| --- | --- | --- | --- |
| `ports` | 各ポートの名前、方向、幅 | `kirimasim inspect` | M2 |
| `parameters` | 各パラメータの名前と値 | `kirimasim inspect` | M2 |
| `instances` | ブロックの下のインスタンスのパス | `kirimasim inspect` | M2 |
| `state_bits`、`memory_bits` | レジスタとメモリのビット数 | 2 つの検査器の報告。両者は一致しなければならない（[試行](../notes/m2-formal.ja.md#状態のビット数)）。この実行のために、小さなプロパティをブロックの中か外側に置く。kirimasim の SIR では分からない。レジスタとほかの変数を区別せずに並べるためである | M6 |
| `accepts.native`、`accepts.fork` | kirimasim-formal-native、kirimasim-formal がブロックを受け付ければ真 | 検査器の実行 | M6 |
| `accepts.unr` | 取りこぼした点のどれかに kirimasim-unr が答えれば真、どれも受け付けなければ偽。取りこぼしがないブロックでは測らない | `--unr` を付けたときの `dv.py unr` | M7 |
| `depth.native`、`depth.fork` | 深さ 4、8、16、… のうち、検査器が制限時間の中ですべてのアサーションに答える最大のもの。フォーマルの対象だけで、`--max-depth` を付けたときだけ | 検査器の実行 | M6 |
| `missed_covers` | どの実行も届かなかった、ブロックの cover のラベル。フォーマルの対象だけ | 統合したカバレッジ。`dv.py unr --coverage` を通す | M7 |
| `unr` | kirimasim-unr の答えごとの点の数 | `--unr` を付けたときの `dv.py unr` | M7 |

## 規則

規則は事実を見て候補を挙げます。ある手段を「向かない」とは言いません。規則に要る事実が `measured` でなければ、その規則は候補を出さず、その事実を未確定として並べます。`accepts.*` では、拒否も答えとして扱います。

| 規則 | 候補 | 条件 | 理由 |
| --- | --- | --- | --- |
| S1 | シミュレーション | いつも | どのブロックも、設計全体のシミュレーションで動く。長い手順でのデータの流れとエラーからの回復を扱えるのは、シミュレーションだけである |
| P1 | フォーマル：性質 | ブロックにクロックがあり、`accepts.native` と `accepts.fork` が真 | 独立した 2 つの検査器の結果を比べられる |
| P2 | フォーマル：性質（検査器は 1 つ） | ブロックにクロックがあり、2 つのうち 1 つが真 | 結果を別の検査器で確かめられない。戦略にそう書く必要がある |
| A1 | フォーマルの性質の代わりに、シミュレーションのアサーション | 2 つとも `refused` | 同じ性質をシミュレーションで動かせる。受け付けなかった理由は、手段の限界の欄に書く |
| E1 | フォーマル：等価性 | ブロックに `same_as` があり、2 つのブロックのポートが同じで、`state_bits` がどちらも 0 | 状態がなければ 1 回のサンプルですべての入力を調べるので、深さ 2 の有界検査で足りる（[計画](../PLAN.ja.md)の 8.2 節） |
| U1 | UNR | `accepts.unr` が真で、`missed_covers` が空でない | 刺激で届くかどうかを kirimasim-unr が示せる |

中に別のブロックを持つブロックの候補 P1 と P2 は、検査器がそのブロックを読めるという意味で、それ以上のことは言いません。`dv.py formal` は、[ソースをつないで](../guide/formal-tools.ja.md#中に別のブロックを持つブロック)調べます。結果はリセットから始まり、深さに限りがあります。そのため、中の小さな部品も、それぞれ対象にします。

次の 2 つは人が判断します。下書きでは、候補の横にそう書きます。

- `depth.native` と `depth.fork` の深さで足りるか。これは性質によります。1000 サイクルのタイマーは、深さ 50 では調べられません。下書きには、深さと制限時間を示します。
- 状態のビット数が小さいと言えるか。評価は数を示すだけで、線を引きません。大きさより、検査器が届いた深さの方が多くを語るからです。

人が採らなかった候補も、下書きに残します。選んだ手段とその理由は、戦略のシートに書きます。

## assess.json の形式

スキーマは `kirimasim-assess/1` です。キーの意味を変える版には、新しい番号を付けます。

| キー | 内容 |
| --- | --- |
| `schema` | `kirimasim-assess/1` |
| `tools` | 動かした各ツールの版またはコミット |
| `machine` | システムとプロセッサの種類。たとえば `Linux` と `x86_64`。マシンの名前は書かない |
| `limits` | 検査器の 1 回の実行の `seconds` と、`max_depth` |
| `blocks` | ブロックごとに 1 つの要素を持つリスト |
| `blocks[].name`、`top`、`clock`、`reset`、`same_as` | `blocks.toml` から写す。ないキーは省く |
| `blocks[].sources` | 各ソースのパスと SHA-256 |
| `blocks[].facts` | 上の表の事実ごとに、`state`、測れたときの `value`、`tool`、ツールが示した理由の `detail` |
| `blocks[].candidates` | `rule`、`method`、規則が見た事実の名前の `facts` |
| `blocks[].open` | 規則に要るのに、なかった事実 |

1 つのブロックの例です。架空の値で、短くしてあります。

```json
{
  "schema": "kirimasim-assess/1",
  "tools": {"kirimasim": "0.7.1", "kirimasim-formal-native": "1cecfc1441c5"},
  "machine": {"system": "Linux", "processor": "x86_64"},
  "limits": {"seconds": 60, "max_depth": 100},
  "blocks": [
    {
      "name": "cmd_dma_arb",
      "top": "cmd_dma_arb",
      "clock": "clk",
      "reset": "rst_n",
      "sources": [{"path": "rtl/cmd_dma_arb.sv", "sha256": "..."}],
      "facts": {
        "accepts.native": {"state": "measured", "value": true, "tool": "kirimasim-formal-native"},
        "accepts.fork": {"state": "refused", "tool": "kirimasim-formal", "detail": "the reason that the tool gave"},
        "state_bits": {"state": "not_reported"}
      },
      "candidates": [
        {"rule": "S1", "method": "simulation", "facts": []},
        {"rule": "P2", "method": "formal_property", "facts": ["accepts.native", "accepts.fork"]}
      ],
      "open": ["state_bits"]
    }
  ]
}
```

`assess.md` は、同じデータから、人が読む表として書き出します。
