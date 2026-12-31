# リファレンス

[English](REFERENCE.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

確認した版：kirimasim 0.7.1。

人とスクリプトが共に使うファイルの形式です。後のマイルストーンが、ほかの形式を加えます。コマンドの使い方は[ユーザーマニュアル](USER_MANUAL.ja.md)にあります。

## リポジトリの設定

`project.toml` は、このリポジトリが何であるかと、リポジトリ自身の決まりのうちどれを検査で守らせるかを書くファイルです。案件のものは `dv.py init` と `dv.py create` が書きます。キーの不足、知らないキー、型の違う値は、どれもエラーです。検査が気づかないうちに弱くなることを防ぐためです。

| キー | 内容 |
| --- | --- |
| `schema` | `kirimasim-uvm-template.project/1` |
| `name` | リポジトリの名前 |
| `role` | `template`。そこから作ったリポジトリでは `project`。テンプレートでは、すべての決まりが有効 |
| `authors` | スクリプトがブックに書く作成者 |
| `[template]` の `repository` | テンプレートのアドレス。案件にないファイルへのリンクは、ここを指す |
| `[licence]` の `header` | 自分で書くソースファイルの先頭の行。コメントの記号は書かない。生成器も同じ行を書く。空のリストなら、生成したファイルにも付かない |

`[checks]` のキーは `true` か `false` です。

| キー | 決まり | 検査 | 新しい案件では |
| --- | --- | --- | --- |
| `licence_lines` | ソースファイルは、`header` か、テンプレートの 2 行で始まる | `licence` | `--copyright` を付ければ有効 |
| `office_names` | Word と Excel のファイルに、人や会社の名前がない | `content` | 無効 |
| `noreply_address` | コミットのアドレスが noreply のもの | `commits` | 無効 |
| `commit_messages` | 1 行目は 72 文字まで。2 種類のトレーラーを使わない | `commits` | 無効 |
| `language_pairs` | どの文書にも、見出しのそろった英語版と日本語版がある | `docs` | 無効 |
| `no_bold` | 文書に太字がない | `docs` | 無効 |

ここで無効にできる検査は、これだけです。リンク、特定のマシンのパス、ブックの検査、シミュレーション、ミュータントは、どの案件でも有効です。

## 新しいディレクトリに作る案件

`dv.py create` は、テンプレートの複製から案件を作ります（[手順](USER_MANUAL.ja.md#新しいディレクトリに案件を作る)）。

| オプション | 意味 |
| --- | --- |
| `--name <名前>` | 設計の名前。英小文字で始まる、英小文字・数字・`_` の並び。必須 |
| `--output <ディレクトリ>` | 新しいディレクトリ。まだ存在せず、親は存在し、テンプレートの外にあること。`~` は展開しない。必須 |
| `--copyright <行>` | 自分のソースファイルの先頭の行。付けなければ、決まり `licence_lines` は無効 |
| `--apply` | 案件を作る。付けなければ、何をするかを表示するだけ |
| `--expect-plan-id <planId>` | 計画がプレビューのものと違えば、`TEMPLATE_CHANGED` で止まる |
| `--git-init` | 案件を Git リポジトリにする。ステージもコミットもしない |
| `--list` | すべてのファイルの名前を出す |
| `--json` | 標準出力に 1 つの JSON 文書を書く。メッセージは標準エラー出力に出る |

オプションは省略せずに書きます。終了コードは、プレビューと案件の作成が 0、作れなかったときが 1、引数の誤りが 2、Git・Python 3.12・対応するシステムのどれかがないときが 3 です。エラーのコードは[取り決め](../integration/create-json.ja.md#エラー)にあり、正本は [JSON Schema](../../schemas/create-1.schema.json) です。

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
| `builds` | kirimasim-regress の形。このテンプレートのランナーには要らない | kirimasim-regress |
| `defaults` | 項目：`timeout`（`25m`）、`out_arg`（`--out`）、`junit`（`junit.xml`）、`seed_arg`（`--seed={seed}`）、`wave_arg`（`--waves`）。行に別の値がないテストすべてに効く。後の 4 つは、ランナーにこのまま要る | kirimasim-regress |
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
| 測定値 | [測定値の上限](../guide/vplan.ja.md#測定値の上限)を JSON で。この列ができる前の表も読める | 任意 |
| フォーマル | ランナー `formal.py` を使う項目では `{"manifest": "formal.json"}`。kirimasim-regress の報告に、各プロパティの状態と深さが載る。この列ができる前の表も読める | 任意 |
| 機能カバレッジ | `sim.py` の行には `coverage-cases.json`。各テストの結果ファイルを列挙する | 任意 |
| 実験の証跡 | `sim.py` の行には `experiment.json`。ビルドの入力とシミュレータの版を回帰間で比較する | 任意 |

項目の先頭行の「カバレッジの目標」に、たとえば `[{"group":"apb_agent_pkg::apb_coverage::transfers","percent":100}]` と書きます。目標があると、`dv.py regress` はシミュレーションに `--coverage` を付けます。項目ごとに、その項目のテストだけを使い、ビルド別に判定します。全テストが合格しても、目標を満たさなければその項目は不合格です。`sim/summary.md` と `sim/report.xlsx` に未達ビンが出ます。以前の項目表も読み込めます。

### テストのある行

「スクリプト」の列には、`regress/runners/` のランナーを書きます。例を 3 つ挙げます。

| 動かすもの | テスト | スクリプト | 引数 | 種 | タグ | フォーマル |
| --- | --- | --- | --- | --- | --- | --- |
| シミュレーション | `t_regs` | `regress/runners/sim.py` | `--test t_regs` | `3` | `functional; smoke` | |
| 回帰のカバレッジの中のアサーションと cover | `e_ports` | `regress/runners/evidence.py` | `--assert ap_widths --cover cp_compared` | | `evidence` | |
| フォーマルの対象のプロパティ | `f_arb` | `regress/runners/formal.py` | `--block my_arb --assert ap_onehot --cover cp_both` | | `formal` | `{"manifest": "formal.json"}` |

- 「テスト」の列の名前は、シートの中で 1 度だけ使えます。1 つのテストが複数の項目に役立つときは、1 つの項目に書き、ほかの項目のためには、テストを分けるか、もう 1 つ書きます。
- 「種」には、シードの個数（1 以上）か、角かっことセミコロンの一覧 `[1; 7]` を書きます。夜間回帰は、個数なら新しいシードを引き、一覧ならそのまま使います。
- 1 つの項目に 2 つ目のテストを足すときは、その下の行に、ID を空にして書きます。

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
| エラー | Args に書いたテスト、アサーション、cover、カバーグループがソースにないこと。Script のファイルがないこと |
| 警告 | 引用した段落の文、引用した行のセルのうち、どの引用にもないもの |
| 警告 | 要求が引用している文章に付いた注記 |
| 警告 | テンプレートにない列と、Excel のテーブルの外にある行 |
| `--signoff` でエラー | レビューのない行、テストのない検証項目、回答のない質問。手段が `review` の検証項目には、テストは要らない |

引用は、Unicode の正規化（NFKC）をし、空白を 1 つにそろえ、引用符とダッシュを単純な形にし、`|` を除いてから比べます。大文字と小文字は区別します。

## 検証計画のブック

戦略、完了の基準、リスク、スケジュールを入れる Excel のブックです。空のブックは `dv.py vplan template --kind plan` が書きます。[docs/templates](../templates/plan_template.xlsx) にもあり、[日本語の見出し](../templates/plan_template.ja.xlsx)のものもあります。

### 計画のシート

| シート | 1 行あたり | 列 |
| --- | --- | --- |
| `guide` | 列 1 つ | そこに書くこと |
| `overview` | 項目 1 つ | `name`、`version`、`source.spec`、`source.spec_sha256`、`source.items`、`source.items_sha256`、`scope.in`、`scope.out`、`first_week`、`signoff_week`。空でよいのは `first_week` だけ |
| `strategy` | ブロックか機能 | ブロックまたは機能、手段、候補、足りない事実、理由、限界、担当、状態 |
| `criteria` | 完了の基準 1 つ | ID、基準、測るもの、目標、出所、状態 |
| `risks` | リスク 1 つ | ID、リスク、影響、起こりやすさ、対策、担当、状態 |
| `environment` | `tools.lock.json` のツール 1 つ | 名前、版、役割 |
| `team` | 担当 1 人 | 担当、備考。表の右の W1 から W52 に人日 |
| `schedule` | 作業かマイルストーン 1 つ | ID、作業、対象、先に終わる作業、工数、見積もりの根拠、担当、開始週、終了週、状態。表の右に、2 つの日付と棒。行がなければ棒も出ない |
| `progress` | 回帰の記録 1 回 | 日付、週、実行、計画した項目、テストのある項目、合格した項目、機能カバレッジ、コードカバレッジ、未回答の質問、未解決の失敗。表の右に、最後の行までの項目の数のグラフ |
| `drafting` | 行を下書きした回 | 検証項目表と同じ |

`strategy`、`criteria`、`risks`、`schedule` には、下書き、レビュー、レビュー日の列もあります。

| 列 | 値 |
| --- | --- |
| 手段 | 検証項目表と同じもの。`;` で区切る |
| 測るもの | `regression`、`functional coverage`、`code coverage`、`UNR`、`formal`、`mutants`、`review`、`questions`、`manual` |
| `strategy` と `criteria` の状態 | `draft`、`reviewed`、`changed`、`out of scope` |
| `risks` の状態 | `open`、`accepted`、`closed` |
| `schedule` の状態 | `planned`、`in progress`、`late`、`done`。棒の色が決まる |
| 影響、起こりやすさ | `low`、`medium`、`high` |
| 対象 | ブロックの名前、検証項目の ID、`ARB-*` のような項目の分野。`;` で区切る |
| ID | `C-01`、`R-01`、`T-01` など |

### progress の値

| 列 | 値の出所 |
| --- | --- |
| 日付、実行 | 回帰が終わった日（UTC）と、そのディレクトリの名前。選ばなかった実行があれば `(partial)` が付く |
| 週 | `--week`、または日付と `first_week`。どちらもなければ空 |
| 計画した項目、テストのある項目 | 検証項目表。対象外の項目は除く |
| 合格した項目 | kirimasim-regress の判定。必須のカバレッジの目標も含む |
| 機能カバレッジ | `--coverage`：集計対象のビンのうち、しきい値に達したものの割合。[まとめ](#カバレッジのまとめ)を渡したときは、最初のビルドの値 |
| コードカバレッジ | `--coverage`：1 回以上通った点の、全点に対する割合。`line`、`branch`、`toggle` を分けて書く。kirimasim が unmeasured に挙げる点は、どちらの数にも入れない。まとめを渡したときは、設計のコードだけ |
| 未回答の質問 | 検証項目表の、回答のない質問 |
| 未解決の失敗 | 不合格、エラー、時間切れになったテスト。既知の失敗も含む |

割合は小数第 1 位に切り捨てます。`100.0 %` は、残りが 1 つもないことを表します。空のセルは測っていない値で、0 ではありません。

### 計画の検査

| 段階 | 問題 |
| --- | --- |
| エラー | `strategy` に行のない [blocks.toml](../strategy/blocks.toml) のブロック |
| エラー | どの作業の対象でもないブロックや検証項目。何にも当てはまらない対象の名前 |
| エラー | 実在しない作業や、後で終わる作業に依存する作業。循環 |
| エラー | サインオフの週より後の作業。その週にマイルストーンがないこと |
| エラー | 2 週以上にわたるマイルストーン（工数 0 の作業）。根拠のない工数 |
| エラー | `team` にいない担当 |
| エラー | `tools.lock.json` と違う版。いまのものではない仕様書や検証項目表 |
| エラー | 2 度使った ID、必要なのに空のセル、一覧にない値、表の中の数式 |
| 警告 | `team` の人日より多い作業を持つ週のある担当。作業の工数は、その週に均等に割る |
| 一覧に出す | 手段が候補と違う `strategy` の行。誤りではない |
| `--signoff` でエラー | レビューのない行 |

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

## レジスタ記述

`scripts/gen_regs.py` は、スキーマ `kirimasim-uvm-template.regs/1` のファイル `rtl/regs/<名前>_regs.toml` を読みます。知らないキーはエラーです。

| 部分 | 内容 |
| --- | --- |
| `[block]` | 小文字の名前 `name` と、アドレスのビット数 `address_width` |
| `[outputs]` | 書き出す 5 つのファイルのパス。`rtl`、`uvm`、`header`、`document`、`document_ja`。最後の 1 つは省略できる |
| `[parameters.<名前>]` | レジスタの個数を決めるパラメータの `default`、`min`、`max`。省略できる |
| `[conditions.<名前>]` | 書き込みを受け付ける条件。`all_zero` のフィールドがすべて 0 の間、または `any_one` のどれかが 1 の間に成り立つ。`text` と `text_ja` に言葉で書く。省略できる |
| `[[register]]` | `name`、`offset`、フィールドのリスト `field`。`count`（パラメータの名前）と `stride` を付けると、同じレジスタが複数並ぶ |

フィールドのキーは次のとおりです。

| キー | 内容 |
| --- | --- |
| `name` | 大文字、数字、下線 |
| `bits` | `"7"` または `"7:0"` |
| `access` | `RW`、`RO`、`W1C`（ハードウェアが 1 にし、ソフトウェアが 1 を書いて消す。同じサイクルなら 1 にする方が勝つ）、`WO`（ドアベル。ストローブと値だけで、何も保存しない） |
| `reset` | リセット後の値。`WO` のフィールドにはない |
| `constant` | 常にリセット値のままの `RO` のフィールドなら `true` |
| `min`、`max` | 書き込める値の範囲 |
| `less_than` | 書く値がそれより小さくなければならないフィールド。`REGISTER.FIELD` の形で書く。複数並ぶレジスタでは、同じ番号のもの |
| `writable` | 書き込みを受け付ける条件 |
| `set_when` | 1 ビットのフィールドを 0 から 1 に変えられる条件 |
| `rise` | `true` なら、0 から 1 に変わるサイクルだけ 1 になる出力を RTL に付ける |
| `text`、`text_ja` | レジスタの表に載せる説明。`text_ja` が要るのは、`[outputs]` に `document_ja` があるとき |

これらの制限で拒否した書き込みは、[PSLVERR](../GLOSSARY.ja.md#pslverr) で終わり、何も変えません。値に制限があるレジスタ、`set_when` があるレジスタ、ドアベルのあるレジスタは、UVM の bit-bash シーケンスから外れます。

### 生成したブロックの動作

レジスタブロックは、データ 32 ビットの APB4 で動きます。仕様書には、ブロックができる前に、次の決まりが要ります。

| アクセス | 起きること |
| --- | --- |
| すべてのアクセス | PREADY はいつも 1 なので、ウェイトはない。書き込みは、アクセスフェーズを終える立ち上がりエッジで効く |
| レジスタのないアドレス。4 の倍数でないアドレスも含む | PSLVERR。読み出しは 0 を返す |
| PSTRB が 0xF でない書き込み | PSLVERR。何も変わらない |
| 制限か条件に合わない書き込み | PSLVERR。何も変わらない |
| `RO` のフィールドか予約ビットへの書き込み | PSLVERR なしで無視する |
| `WO` のフィールドか予約ビットの読み出し | 0 |

レジスタは全体を一度に書きます。1 つのフィールドが値を断れば、ほかのフィールドも元のままです。設計の側のポートには、`ctrl_enable` のように、レジスタとフィールドの名前が小文字で付きます。

| アクセス | ポート |
| --- | --- |
| `RW` | `ctrl_enable_o`。`rise` があれば `ctrl_enable_rise_o` も |
| `RO` | `ctrl_enable_i`。`constant` ならなし |
| `W1C` | `ctrl_enable_set_i`、`ctrl_enable_o`、`ctrl_enable_clear_o` |
| `WO` | 値の `ctrl_enable_o` と、書き込みのサイクルだけ 1 になる `ctrl_enable_we_o` |

## ブックの TOML の写し

| ファイル | 内容 |
| --- | --- |
| `<名前>_plan.toml` | 計画の、`guide` 以外のすべてのシートのすべての行。`dv.py vplan export` が書く |
| `<名前>_items.sheets.toml` | 検証項目表について、同じもの |
| `<名前>_items.toml` | kirimasim-regress が読む形の検証項目。このテンプレートだけの列は入らない。同じコマンドが呼ぶ `kirimasim-regress plan export` が書く |

git とスクリプトのためのものです。正本はブックです。初めの 2 つは、次の形です（スキーマは `kirimasim-uvm-template.sheets/1`）。

| 部分 | 意味 |
| --- | --- |
| `schema`、`kind`、`headings` | ファイルの形、`items` か `plan` か、ブックの見出しの言語（`en` か `ja`） |
| `[[<シート>]]` | 1 つの行。シートの順に並ぶ |
| キー | 英語の見出しを小文字にし、空白を `_` にしたもの。例：`id`、`depends_on`、`reviewed_by`。見出しが日本語のブックでも同じ。空のセルにはキーがない |
| 値 | セルが数値なら数値、ほかは文字列。`;` で区切った値は 1 つの文字列のまま |
| `[[team]]` の `days` | 各週の人日。例：`{ W1 = 5, W2 = 2.5 }` |

スケジュールの横の日付は数式なので、テンプレートが持っています。

## テストベンチとテスト

`tb/sim.toml` に一覧があります。`dv.py build`、`dv.py sim`、回帰のランナーがこれを読むので、スクリプトは設計の名前を持ちません。`--file` で別の一覧を指定できます。`tests/reuse/` の 2 つ目の設計の一覧がその例です。知らないキー、2 度使った名前、実在しないファイルはエラーです。

`[[build]]` は、テストベンチ 1 つを表します。

| キー | 内容 |
| --- | --- |
| `name` | 英字、数字、`_` |
| `base` | 上に書いたビルド。そのキーをすべて引き継ぎ、ここに書いたものだけを変える |
| `top` | 最上位のモジュール |
| `design` | [blocks.toml](../strategy/blocks.toml) のブロック。そのファイルが先頭に来て、そのコードカバレッジが設計のものになる |
| `files` | 残りのファイル。コンパイルの順に書く |
| `include` | `` `include `` のためのディレクトリ |
| `defines` | マクロ。`NUM_SQ=4` など |
| `dpi` | DPI-C の関数の C++ ソース |
| `scope` | コードカバレッジを測るインスタンス。その下も含む。既定は `top` |
| `fails` | 文字列。このビルドは、これを含むエラーで止まらなければならない。テストは持たない。ビルドが成功しても、別の理由で止まっても、不合格 |

`[[test]]` は、UVM のテスト 1 つを表します。

| キー | 内容 |
| --- | --- |
| `name` | テストのクラス |
| `build` | テストベンチ |
| `kind` | `uvm`、`register`、`scoreboard` のどれか。必要な[ログの行](#ログの行)が決まる |
| `max_time` | シミュレーション時間の上限。既定は `50ms` |
| `inputs` | 実行時に読み込むファイルを、プラス引数の名前とプロジェクトからの相対パスで指定する表。省略可 |

メモリイメージを読み込むテストベンチなら、対象の `[[test]]` に次の行を加えます。

```toml
inputs = { image = "images/hello.hex", expected = "vectors/hello.txt" }
```

ランナーは `+image=images/hello.hex` と `+expected=vectors/hello.txt` を別々の引数で渡します。テストベンチでは `$value$plusargs` で各パスを受け取れます。イメージの差し替えだけで再ビルドが起きないように、入力データはインクルードや DPI のディレクトリなど、ビルド時に調べる範囲の外に置きます。

名前には英数字と下線を使い、重複を避けます。`UVM_` で始まる名前と `PERF_FILE`、`DV_SYNC_RANDOM`、`DV_SYNC_SEED` は予約済みです。ファイルはプロジェクト内の通常ファイルとし、`--file` 指定時もプロジェクトのルートからの相対パスで指定します。`..` やプロジェクトの外を指すリンクは使えません。実行するテストのファイルだけを用意すれば動かせます。

入力を指定すると、`run.json` に `inputs` と `inputs_sha256` が加わります。`inputs.image` などの各欄にパスとファイルの SHA-256 を記録します。`inputs_sha256` は引数名とパスも含む表全体のハッシュです。シミュレーションの前後でファイルを照合します。実行中は変更しないでください。

再現を確認するには、元のテストとシードで `dv.py sim --expect-inputs <inputs_sha256>` を使います。表示される再実行コマンドにはこのハッシュが入ります。ファイルがない場合や入力が変わった場合はシミュレータの起動前に止まります。回帰で波形を取るときも初回の記録と照合し、時間切れで記録が残らなかった場合は `inputs.json` を使います。別のファームウェアを試すときは `--expect-inputs` を外し、新しい `--out` を指定します。

回帰は、ジョブごとに `regress/runners/` のスクリプトを起動します。検証項目表の Script の列がスクリプトを、Args の列がオプションを決めます。

| スクリプト | オプション | すること |
| --- | --- | --- |
| `sim.py` | `--test <名前> ...`、`--build <名前>` | 1 つ以上のテストを、ジョブのシードで実行する。`--build` を付けると、テストに書いてあるものとは別のビルドで実行する。すべてのテストが合格したとき、ジョブが合格する。`--waves` を付けると、テストごとに波形を書く |
| `build.py` | `--build <名前> ...` | ビルドする。キー `fails` のあるビルドは、そのとおりに断られれば合格 |
| `evidence.py` | [項目の証跡](#項目の証跡) | 回帰のカバレッジを読む |
| `formal.py` | [項目のフォーマルの性質](#項目のフォーマルの性質) | 2 つの検査器に尋ねる |

`--waves` は、Args の列には書きません。不合格のジョブの 2 回目の実行に、`wave_arg` から渡ります（[マニュアル](USER_MANUAL.ja.md#不合格の波形を残す)）。どのランナーも受け付けますが、これで動きが変わるのは `sim.py` だけです。

## ログの行

テストが report フェーズで表示し、`scripts/verdict.py` が読みます。行がなければ不合格です。

| 行 | 種類 | 合格の条件 |
| --- | --- | --- |
| `SCOREBOARD: expected <n> completed <n> extra <n> missing <n> duplicate <n>` | `scoreboard` | 期待するトランザクションが 1 つ以上あり、すべて完了し、残りの 3 つが 0 |
| `REGISTERS: operations <n> failed <n>` | `register` | 操作が 1 回以上あり、失敗が 0 |

`GOALS: named <n> reached <n>` は、人が読むための行です。達しなかった目標は UVM のエラーにもなるので、実行は不合格になります。

## 実行のファイル

`dv.py sim` と回帰のランナーが、実行のディレクトリに書きます。

| ファイル | 内容 |
| --- | --- |
| `run.log` | kirimasim の出力 |
| `result.json` | kirimasim の結果ファイル |
| `inputs.json` | 実行時の入力ファイルを指定したテストで、シミュレーション開始前に書く入力の表 |
| `run.json` | スキーマは `kirimasim-uvm-template.run/1`。テスト、ビルド、`uvm`、シード、`passed`、不合格の理由、UVM のエラーの ID、カバレッジを測ったか、ビルドのダイジェスト |
| `coverage.json` | `--cov` のとき。kirimasim のカバレッジファイル |
| `waves.fst` | `--waves` のとき。波形 |
| `perf.json` | 測るテストベンチが書く。[測定値](#測定値) |
| `measurements.json` | 同じ値を、kirimasim-regress が読む形で書いたもの |
| `junit.xml` | ランナーが書く。kirimasim-regress のためのもので、ジョブのテストごとにテストケースが 1 つ |

ダイジェストは、オプション、ツールの版、ビルドのすべてのファイルの内容から求めます。`dv.py cov-report` は、これを使って、違うソースの実行を断ります。

各 `include` ディレクトリと各 DPI ソースの親ディレクトリは、配下のファイルも調べます。`work/build` と重ならないように、たとえば `include = ["rtl"]`、`dpi = ["dpi/ref.cpp"]` と指定します。プロジェクト直下を対象にすると自分の出力が入力に含まれるため、`include = ["."]` と直下の DPI ソースはコンパイル前にエラーになります。ディレクトリへのシンボリックリンクも解決して調べます。コンパイル中に入力が変わった場合は、編集が終わってから再実行してください。

`run.json` の `uvm` は `accellera`、`kirima`、`kirima-fix` のいずれかです。`sync_random` は段数のランダム化を指定したか、`sync_stages` は識別子から段数への対応です。指定時には `--seed` と同じ数を `+DV_SYNC_RANDOM +DV_SYNC_SEED=<数>` で渡します。各モデルは `DV_SYNC id=<識別子> seed=<数> stages=<段数>` を 1 行出します。指定を省いたときは 2 段で、対応表は空です。

`sim.py` はジョブの出力先に `coverage-cases.json` を書きます。`--no-cov` のときは省きます。各ケースの `run` は結果ファイルへの相対パスです。テストが 1 つなら `result.json`、複数なら `<テスト名>/result.json` です。`experiment.json` の `design_fingerprint` は通常ビルドのダイジェストです。ビルドが複数ある場合や実行時入力がある場合は、テスト名、ビルドと入力のダイジェストを並べ替えてからまとめてハッシュを取ります。シミュレータの版がそろわないときは証跡を書かず、比較結果は未確認になります。

### ランナーの終了コード

`regress/runners/` のスクリプトは次のコードを返します。`dv.py` とシミュレータ自身の終了コードはそれぞれ別に定めています。

| コード | 意味 |
| --- | --- |
| 0 | 全件合格 |
| 1 | 実行した検査が不合格。期待したビルド拒否が起きなかった場合も含む |
| 2 | コマンドラインの誤り |
| 3 | ツールや UVM ライブラリが見つからない |
| 4 | ビルド失敗、入力不備などで検査を開始できない |

3 と 4 のときは `junit.xml` に `setup` というケースを追加します。`<error>` の `message` 属性に原因の先頭行、本文に詳細が入ります。同じジョブで既に完了したケースも残ります。実行した検査の不合格は `<failure>` で示します。

新しい項目表の `defaults` には `error_exit_codes` に `3; 4` が入ります。これにより kirimasim-regress は両方を `error` に分類します。

## 回帰のまとめ

[JSON Schema](../../schemas/regression-1.schema.json) と[失敗の例](../../schemas/examples/regression-1/failures.json)があります。パスはすべて `summary.json` のあるディレクトリを基準にします。以前のファイルでは、新しい項目がないことがあります。`again` は人が確認して使う文字列です。読み手のプログラムからは実行しません。

`dv.py regress` は、`--out` のディレクトリに次のファイルを書きます。絶対パスは入りません。

| ファイル | 内容 |
| --- | --- |
| `summary.json` | スキーマは `kirimasim-uvm-template.regression/1`。下の表のとおり |
| `summary.md` | 同じ内容を人が読む形にしたもの。不合格が先に来る |
| `junit.xml` | すべての段階のジョブ。CI のためのもの。`--wave-rerun` のとき、不合格のジョブの 2 回目は、`t_smoke/1/attempt-2` のような別のケースになる |
| `sim/report.xlsx`。`evidence` と `formal` にも同じもの | 段階ごとの、kirimasim-regress の Excel レポート |

| キー | 内容 |
| --- | --- |
| `run`、`date` | ディレクトリの名前と日付 |
| `source.commit`、`source.changed` | 始めたときのコミットと、それと違うファイルがあったか。Git の外では、どちらも `null` |
| `tools` | ツールごとの版 |
| `master_seed` | 新しいシードの元になった数。シードが検証項目表のものなら `null` |
| `sync_random.requested`、`.active` | ランダム化を指定したシミュレーションの数と、そのうち段数の記録がある数 |
| `parts.<段階>` | タグ、始まりと終わりの時刻、`jobs`、結果の種類ごとのジョブ数 `results`。このファイルのどの数にも、不合格のジョブの 2 回目の実行は入らない |
| `partial` | 最後まで終わらなかった部分があるか |
| `items` | 項目ごとの、すべての段階を合わせた合否 |
| `simulations.runs`、`.passed` | シミュレーションの数。テストがいくつかあるジョブは、その数だけ数える |
| `formal` | アサーションと cover について、答えの種類ごとの数 |
| `coverage.<ビルド>` | 実行の数と、届いた点の数と全点の数の組。`covergroups`、`covers`、`line`、`branch`、`toggle` |
| `groups` | 段階ごとに `triage` が分類した症状。識別子 `id`、症状 `signature`、件数 `count`、代表例 `representative`（項目、テスト、シード、試行番号）。同じ症状でも原因が違うことがある |
| `failures[].attempt`、`.directory`、`.log` | 試行番号、試行ディレクトリ（なければ `null`）、ジョブのログ（なければ空文字列） |
| `failures[].runs[]` | 不合格のシミュレーションの `test`、`build`、`seed` と表示用の `run`、`reason`、`again`。`log`、`result`、`waves` はそれぞれ `run.log`、`result.json`、`waves.fst` があるときだけ入る |
| `failures` | 不合格のジョブごとの段階、項目、テスト、シード、結果、理由と、実行ごとの再現のコマンド |
| `failures[].rerun` | `--wave-rerun` のとき。2 回目の結果の種類 `result` と、その波形の `waves`。`waves` は、このファイルのディレクトリからのパス。2 回とも合格したテストは載せない。ほかのときは `null` |
| `seeds` | テストごとのシード |

## 測定値

テストベンチは plusarg `+PERF_FILE=<ファイル>` を受け取り、測ったものをそこに書けます。`dv.py perf <ディレクトリ>` で表示します。スキーマは `kirimasim-uvm-template.perf/1` です。

| キー | 内容 |
| --- | --- |
| `values` | `name`、`unit`、`value` を文字列で持つオブジェクトの並び。値は符号のない十進数。同じ名前は 1 度だけ |
| `stages` | 段階の名前を順に並べたもの。最初が起点。例では `ring`、`fetch`、`first_read`、`last_write`、`done`、`notice`。`commands` があるときに要る |
| `commands` | 完了した仕事（コマンドやパケット）ごとに 1 つのオブジェクト。各段階のクロックのエッジを持つ。ない段階は 0。`len` のような整数を並べて置いてもよい |

この形でないファイルがあると、実行は不合格です。`dv.py sim` とランナーは、この値から `measurements.json` を書きます。スキーマは `kirimasim-regress.measurements/1` です。kirimasim-regress が「測定値」の列と比べます。

## カバレッジのまとめ

`dv.py cov-report` は、スキーマ `kirimasim-uvm-template.coverage-summary/1` の `summary.json`、人のための `coverage.md`、ビルドごとに統合した kirimasim のファイルを書きます。統合するのは合格した実行だけです。

機能カバレッジの集計と未達一覧からは、`default` ビン（`coverpoint-default-bin`）と、`option.weight` が 0 のカバーポイントやクロスのビンを除きます。正の重みの大きさにかかわらず、各ビンを 1 回ずつ数えます。統合したファイルには除外した行も残ります。`dv.py vplan progress` で kirimasim のファイルを直接読むときも同じ基準で数えます。以前の `summary.json` の集計値を更新するには、元の実行に対して `dv.py cov-report` をやり直してください。

| キー | 内容 |
| --- | --- |
| `runs` | 実行ごとのテスト、シード、ビルド、`passed`。`assertions` は、不合格の実行が報告したアサーションのラベル |
| `builds.<名前>.runs`、`.merged` | 統合した実行の数と、統合したファイルの名前 |
| `.groups.<カバーグループ>` | `hit` と `bins`。`missed` は、しきい値に達していないビン |
| `.covers` | cover 文ごとの成立した回数 |
| `.code.design` | `line`、`branch`、`toggle` ごとの、通った点の数と全点の数 |
| `.code.properties`、`.code.checkers` | 設計の中のプロパティと、`bind` で取り付けたモジュールの、同じ数。設計の数には入れない。プロパティとは、プロパティ文と、ファイルの行 `// Properties ---` より下のすべて |
| `.missed` | どの実行も通らなかった設計の点。インスタンスごと |
| `covers` | すべてのビルドの cover 文とその位置。`successes` はビルドをまたいだ合計 |
| `never.bins`、`never.covers`、`never.code` | どのビルドのどの実行も通らなかった、カバーグループのビン、cover 文、設計の点。後の 2 つは位置つき。`dv.py unr` はここから始める |

kirimasim は式と FSM のカバレッジにも対応しています。このテンプレートの `scripts/sim.py` が指定するのは `--code-coverage=line,branch,toggle` です。集計に式と FSM の値は含まれません。0.7.4 では、モジュールに置いた並行アサーションの行を数えません。0.7.1 では数えていましたが、cover が一致していても 0 のままでした。アサーションの前件が成立したかどうかは、プロパティの結果と cover で確かめます。行の実行回数だけでは判定できません。

## 項目の証跡

`regress/runners/evidence.py` は、1 つのテストでは示せない項目を判定します。上のまとめを読みます。

| オプション | 合格の条件 |
| --- | --- |
| `--assert <ラベル> ...` | アサーションがソースにあり、どの実行も報告していない。`--cover` を必ず添える |
| `--cover <ラベル> ...` | 合格した実行の少なくとも 1 つで成立した |
| `--group <名前> ...` | 1 つのビルドが、カバーグループの集計対象のビンすべてに達した |
| `--summary <ファイル>` | まとめ。なければ変数 `DV_COVERAGE` を使う。`dv.py regress --evidence` が設定する |

ハードウェアを生成するループの中のラベルには、`last_strobes[1].cp_last` のようにスコープを付けます。

## 項目のフォーマルの性質

`regress/runners/formal.py` は、[フォーマルの対象](../guide/formal-tools.ja.md)のプロパティで項目を判定します。2 つの検査器を走らせます。

| オプション | 内容 |
| --- | --- |
| `--block <対象> ...` | 対象。キー `formal` を持つブロックか、等価性の組。項目が名指ししないものも含め、対象のすべてのプロパティが合格しなければならない |
| `--assert <ラベル> ...` | 項目が拠りどころにするアサーション。`--cover` を必ず添える。等価性の組では使わない。中に別のブロックを持つ対象では、契約の `u_fifo.am_push` のように、`dv.py formal` が表示するパスをラベルの前に付ける |
| `--cover <ラベル> ...` | 到達しなければならない cover。generate のループの中のラベルは、`bursts[2].cp` のようにスコープを前に付ける |
| `--depth <n>` | 項目が求める最小のサンプル数 |

`formal.json` と `junit.xml` を書きます。検査器がないときの終了値は 3 です。

## kirimasim-unr の答え

`dv.py unr` は、スキーマ `kirimasim-uvm-template.unr/1` の `unr.json` と、人のための `unr.md` を書きます。答えの意味は[どのテストも届かなかった点の手引き](../guide/unr.ja.md#答えを読む)にあります。

| キー | 内容 |
| --- | --- |
| `tools` | kirimasim-unr と 2 つの検査器のコミット |
| `asked` | `what the regression missed`。`--coverage` がなければ `every cover` |
| `blocks[].state` | `done`、取りこぼしがなければ `nothing`、外したときは `left out`（理由は `detail`）、`refused`、`error` |
| `.missed` | どの実行も届かなかった cover のラベル。`--coverage` がなければ null |
| `.proof` | `tried`、または証明を試さなかった理由 |
| `.points[]` | `id`、`kind`（`cover` か `toggle`）、`place`（ファイルと行）、`regression`（回帰での点の名前）、`verdict`、`reason`、`said`（kirimasim-unr の日本語の説明） |
| `.points[].way` | `REACHABLE` のとき、点に届くまでの各サンプルの入力。最後のサンプルの番号は `sample` |
| `.points[].candidate` | 人がレビューする点なら真。証明された点が候補にならない理由は `withheld`、外すと証明が成り立たなくなる仮定は `needs` |

`<出力先>/<ブロック>/` に、ソース、テストベンチ、`plan.json` があり、その `analysis/` に、kirimasim-unr が書いたすべてのファイルがあります。2 回尋ねたときは `plan2.json` と `analysis2/` もあります。`--coverage` なしでは、どこからも届かない cover が 1 つあるだけで、ブロックの証明がすべて使えなくなるためです。

`unr/<ブロック>/toggles.toml` の 1 項目は次のとおりです。

| キー | 内容 |
| --- | --- |
| `signal` | クロックの立ち上がりの `always_ff` が書くレジスタ |
| `bits` | ビットの番号 |
| `rise`、`fall` | 変化の条件。エッジの直前の値で書く。`{n}` はビットの番号に置き換わる。少なくとも一方を書く |

## ミュータントの先頭

ファイル `mutants/<名前>.patch` は、キーを 1 つずつ書いた 4 行か 5 行で始まります。その後に、リポジトリの先頭からのパスを使った unified 形式のパッチが続きます。

| キー | 内容 |
| --- | --- |
| `What` | バグ。1 文で書く |
| `Block` | 変える `blocks.toml` のブロック |
| `Check` | 失敗するはずの `tests/sims/run.py` のシミュレーション。または項目の ID。その項目のテストを、kirimasim-regress が上限も含めて不合格と判定するはず。項目のフォーマルの対象は動かさない |
| `Expects` | バグを報告するはずのプロパティのラベル、またはメッセージの一部。ラベルは、シミュレーションでも項目のテストでも使える |
| `Formal` | 一部のパッチだけ。`mutate.py --formal` が反例を見つけるはずのアサーション。`<対象>/<ラベル>` と書けば、等価性の組のような、ブロックとは別の対象を指定できる。中のブロックのラベルには、`my_top/u_fifo.am_push` のようにパスを付ける |

`mutate.py` は、`--out` のディレクトリに `mutants.json` を書きます。スキーマは `kirimasim-uvm-template.mutants/1` です。`source` は[回帰のまとめ](#回帰のまとめ)と同じです。`mutants` には、ミュータントごとの名前、バグ、チェック、状態が入ります。状態は `detected`、`missed`、`not run` のどれかです。

## サインオフ記録

`dv.py signoff` は、記録を Markdown で、日英の両方で書きます。`project.toml` に `language_pairs = false` とあれば、英語だけを書きます。節の説明は[手引き](../signoff/README.ja.md)にあります。

| オプション | 意味 |
| --- | --- |
| `--regression <ディレクトリ>` | サインオフの根拠にする回帰。`dv.py regress` の出力 |
| `--nightly <ディレクトリ> ...` | 夜間回帰。古い順に並べる。最後に何回続けて合格したかが記録に入る |
| `--mutants <ファイル>` | `mutants.json` |
| `--out <ファイル>` | 記録。名前は `.md` で終える。日本語版は `.ja.md` になる |

開いたままの点があっても、終了値は 0 です。それを示すための記録だからです。

## 報告書の数字

`dv.py figures` は、`schema = "kirimasim-uvm-template.figures/1"` の TOML の一覧を読みます。

| 項目 | キー | 内容 |
| --- | --- | --- |
| `[[figure]]` | `text` | 報告書の中の、数字の前後の言葉 |
| | `value` | 報告書に書いたとおりの数字 |
| | `source` | `--source <名前>=<ファイル>` で渡したファイルの名前。JSON か TOML |
| | `at` | ファイルの中の場所 |
| `[[plain]]` | `text`、`why` | 結果ではない数と、その理由。人が読むように表示される |

| 場所 | 値 |
| --- | --- |
| `simulations.runs`、`progress[-1].items_passed` | そのパスの値。`[-1]` は並びの最後 |
| `schedule[T-49].end_week` | 並びの中で、`id` が `T-49` の項目の値 |
| `count(items)`、`count(items, pass)` | 項目の数、またはその値を持つ項目の数 |
| `share(coverage.<ビルド>.line)` | 届いた点の数と全点の数の組から求めた百分率。`coverage.md` と同じく、小数第 2 位以下を切り捨てる。100.0 % は、すべてに届いたことを表す |

コードと、C-01 のような名前の中の数は、一覧に要りません。ほかの数はすべて要ります。日付も `[[figure]]` に書けます。一覧にない日付は、人が読むように表示されます。

## ブロック評価

`dv.py assess` は、スキーマ `kirimasim-assess/1` の `assess.json` を書きます。形式は、事実とその状態とともに[評価の規則](../strategy/assessment-rules.ja.md#assessjson-の形式)にあります。
