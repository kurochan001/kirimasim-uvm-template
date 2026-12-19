# リファレンス

[English](REFERENCE.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

確認した版：kirimasim 0.7.0。

人とスクリプトが共に使うファイルの形式です。最初の部分は検証項目表です（M1b）。後のマイルストーンが、ほかの形式を加えます。コマンドの使い方は[ユーザーマニュアル](USER_MANUAL.ja.md)にあります。

## 検証項目表

Excel のブックです。空のブックは `dv.py vplan template --kind items` が書きます。[docs/templates](../templates/items_template.xlsx) にもあり、[日本語の見出し](../templates/items_template.ja.xlsx)のものもあります。スクリプトは、どちらの言語の見出しでも列を探し、列の位置は問いません。自分で足した列には警告を出し、そのまま残します。

### シート

| シート | 1 行あたり | 読むもの |
| --- | --- | --- |
| `guide` | 列 1 つ。そこに書くこと | 人とアシスタント |
| `requirements` | 仕様書の要求 1 つ | `dv.py` |
| `plan` | 検証項目 1 つと、その 2 つ目からのテスト | `dv.py` と kirimasim-regress |
| `spec_notes` | 要求を述べていない文章 | `dv.py` |
| `questions` | 仕様書が決めていない点 | `dv.py` |
| `drafting` | 行を下書きした回 | `dv.py` |
| `builds`、`defaults` | kirimasim-regress の形 | kirimasim-regress |
| `about` | 項目：`name`、`source.spec`、`source.spec_sha256`、`source.registers` | `dv.py` と kirimasim-regress |

### requirements の列

| 列 | 内容 | 必要か |
| --- | --- | --- |
| 要求 ID | `RQ-<分野>-<番号>`。`RQ-REG-` は生成した行に使う | 必要 |
| 節 | 節の番号と見出し | 番号が必要 |
| 引用 | その節の文そのまま。セルの 1 行に 1 か所。表の行はセルを `\|` でつなぐ | 必要 |
| 要求 | 成り立つべきことを 1 文で | 必要 |
| 種類 | `function`、`register`、`interface`、`error`、`reset`、`performance`、`configuration` | 必要 |
| 状態 | `draft`、`reviewed`、`changed`、`out of scope` | 必要 |
| 下書き | アシスタントとモデル、コマンド、または人の役割 | 必要 |
| レビュー、レビュー日 | 行を承認した人と、`2026-12-19` のような日付 | `reviewed` のとき |
| 備考 | 自由な文章 | `out of scope` のとき |

### plan の列

| 列 | 内容 | 必要か |
| --- | --- | --- |
| ID | `<分野>-<番号>`。`REG-` は生成した行に使う。上の検証項目の 2 つ目からのテストでは空 | 必要 |
| 項目 | 検証すること | 必要 |
| 優先度 | `1` 最初の回帰、`2` サインオフ、`3` できれば | 必要 |
| 参照 | 要求 ID を `;` で区切る | 必要 |
| 手段 | `simulation`、`assertion`、`covergroup`、`formal property`、`equivalence`、`UNR`、`review` | 必要 |
| シナリオ | 刺激がすること | `equivalence`、`UNR`、`review` では不要 |
| 確認内容 | 合格と不合格を分けること | 必要 |
| 網羅すること | 合格を数えるために、起きていなければならないこと | 任意 |
| 状態、下書き、レビュー、レビュー日、備考 | `requirements` と同じ | 同じ |
| テスト、ビルド、スクリプト、引数、種、時間の上限、タグ、カバレッジの目標、スキップ、既知の問題 | kirimasim-regress の形。テストができてから書く | 任意 |

### ほかのシートの列

| シート | 列 | 決まり |
| --- | --- | --- |
| `spec_notes` | 節、段落、理由、下書き、レビュー | 段落は、その節の文章 1 つの書き出しをそのまま。空なら、その節と下の節の全体。節 `0` は、最初の見出しより前の文章 |
| `questions` | ID、節、質問、質問者、回答、回答者 | 回答には回答者が必要 |
| `drafting` | 日付、アシスタント、モデルと版、対象の節、プロンプトの版、実行者 | 日付、アシスタント、実行者が必要 |

### 検査

`dv.py vplan check` は、問題ごとにシートとセルを表示します。仕様書の文章の問題では、その番号を角かっこで表示します。

| 重さ | 問題 |
| --- | --- |
| エラー | その節にない引用。その節の複数の文章に当てはまる引用 |
| エラー | どの引用にも注記にもない仕様書の文章。見出し、キャプション、表の見出し行は数えない |
| エラー | 検証項目のない要求と、要求のない参照。対象外の検証項目は数えない |
| エラー | 2 度使った ID、必要なのに空のセル、一覧にない値、数式 |
| エラー | 足りない、または手で直した生成行。レジスタ記述と違うレジスタの表 |
| エラー | ブック、取り出した文章、Word のファイルの版の食い違い |
| エラー | kirimasim-regress の `plan validate` がエラーとしたこと |
| 警告 | 引用した段落の文、引用した行のセルのうち、どの引用にもないもの |
| 警告 | 要求が引用している文章に付いた注記 |
| 警告 | テンプレートにない列と、Excel のテーブルの外にある行 |
| `--signoff` でエラー | レビューのない行、テストのない検証項目、回答のない質問。手段が `review` の検証項目には、テストは要らない |

引用は、Unicode の正規化（NFKC）をし、空白を 1 つにそろえ、引用符とダッシュを単純な形にし、`|` を除いてから比べます。大文字と小文字は区別します。

## 仕様書の文章

`dv.py vplan extract` は、スキーマ `kirimasim-uvm-template.spec/1` の `spec.json` を書き、同じ内容を人が読む形で `spec.txt` に書きます。

| キー | 内容 |
| --- | --- |
| `source`、`source_sha256` | Word のファイルとそのハッシュ |
| `sections` | `number`、`title`、`level`、`path`（上の見出し） |
| `items` | `5.3#2` のような `id`、`kind`、`section`、`text`、`sha256`。表の行には `table`、`cells`、`header` も付く |
| `left_out` | 文章に入らないものと、その数 |
| `comments` | ファイルにあるコメントの数 |

種類は `paragraph`、`list`、`caption`、`footnote`、`title`、`header`、`row` です。前に文章が足されると `id` の番号は変わるので、`id` ではなく、節と文を引用します。

## ブックのテキストの写し

| ファイル | 内容 |
| --- | --- |
| `<ブック>.txt` | `guide` 以外のすべてのシートのすべての行。1 つのセルを 1 行に、英語の見出しで書く。`dv.py vplan export` が書く |
| `<ブック>.toml` | kirimasim-regress が読む形の計画。このテンプレートだけの列は入らない。同じコマンドが呼ぶ `kirimasim-regress plan export` が書く |

どちらも git と読む人のためのものです。正本はブックです。

## ミュータントの先頭

ファイル `mutants/<名前>.patch` は、キーを 1 つずつ書いた 4 行で始まります。その後に、リポジトリの先頭からのパスを使った unified 形式のパッチが続きます。

| キー | 内容 |
| --- | --- |
| `What` | バグ。1 文で書く |
| `Block` | 変える `blocks.toml` のブロック |
| `Check` | 失敗するはずの `tests/sims/run.py` のシミュレーション |
| `Expects` | バグを報告するはずのプロパティのラベル、またはメッセージの一部 |

## ブロック評価

`dv.py assess` は、スキーマ `kirimasim-assess/1` の `assess.json` を書きます。形式は、事実とその状態とともに[評価の規則](../strategy/assessment-rules.ja.md#assessjson-の形式)にあります。
