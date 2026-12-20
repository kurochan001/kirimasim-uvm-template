# dv.py create の JSON

[English](create-json.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

`dv.py create --json` は、1 つの JSON 文書で答えます。このページは、kirimasim-vscode のように、それを読むプログラムとの取り決めです。取り決めの正本は [JSON Schema](../../schemas/create-1.schema.json) です。隣にある[サンプル](../../schemas/examples/create-1/created.json)は、実際の応答のパスだけを中立なものに置き換えたものです。コマンドの呼び出し方は [VS Code から dv.py create を呼ぶ](vscode.ja.md)に、オプションは[リファレンス](../manual/REFERENCE.ja.md#新しいディレクトリに作る案件)にあります。

## 出力と終了コード

`--json` を付けると、標準出力に出るのは 1 つの JSON 文書だけです。文書は ASCII だけで書かれ、ほかの文字は `\uXXXX` になります。端末の文字コードには左右されません。人に向けたメッセージは、標準エラー出力に出ます。

| `status` | 終了コード | 意味 |
| --- | --- | --- |
| `preview` | 0 | 案件を作れる。何も書いていない |
| `created` | 0 | 案件のすべてが `project.output` にある |
| `error` | 1、2、3 | 案件は作られていない。終了コードは最初のエラーのもの |

| 終了コード | 意味 |
| --- | --- |
| 1 | 引数の形は正しいが、案件を作れなかった |
| 2 | 引数が正しくない。利用者が直せる |
| 3 | コマンドに必要なものが、そのマシンにない |

次の場合は、文書が出ません。

- `--help` は使い方を表示し、0 で終わります。
- このコマンドができる前のテンプレートは、2 で終わり、標準出力は空です。
- Python の起動中、つまり最初の 0.1 秒ほどの間に止められたプロセスは、何も返しません。その時点では、何も書いていません。
- SIGKILL やシステムに止められたプロセスは、何も返しません。その場合、出力先の隣に一時ディレクトリ `.kirimasim-create-…` が残ることがあります。どこからも使われないものです。

## 項目

| 項目 | 現れる場合 | 内容 |
| --- | --- | --- |
| `schema` | すべて | `kirimasim-uvm-template.create/1` |
| `status` | すべて | `preview`、`created`、`error` のどれか |
| `project.name` | すべて | 名前。エラーでは、渡された文字列か `null` |
| `project.output` | すべて | 新しいディレクトリの絶対パス。親のシンボリックリンクは解決済み。エラーでは、渡された文字列のままのことも、`null` のこともある |
| `template.name` | すべて | テンプレートの名前。テンプレートを読む前のエラーでは `null` |
| `template.revision` | すべて | すべてのファイルの元になったコミット、または `null` |
| `planId` | 成功 | 案件をファイルの中身まで含めて表す値。[後で説明](#planid) |
| `summary.files` | 成功 | ファイルの数。Git のファイルは含まない |
| `summary.directories` | 成功 | `project.output` の下にあるディレクトリの数 |
| `entryPoints.readme` | 成功 | 案件の README |
| `entryPoints.specification` | 成功 | これから書き込む仕様書の Word ファイル |
| `entryPoints.guide` | 成功 | 作業を順に案内する手引き |
| `files` | 成功、`--list` を付けたとき | すべてのファイルの `path` と `origin`。パスの順 |
| `warnings` | すべて | `code` と `message` のリスト。空のことが多い |
| `errors` | すべて | `code` と `message` のリスト。成功なら空 |

`entryPoints` と `files` のパスは、`project.output` からの相対パスで、区切りは `/` です。`origin` は次のどれかです。

| `origin` | 意味 |
| --- | --- |
| `copied` | テンプレートと同じ |
| `relinked` | 案件にないファイルへのリンクを、テンプレートのリポジトリへ向けた文書 |
| `generated` | この案件のために書いたもの。最初の文書、設定、仕様書 |

`message` は人に向けた英語の文章で、いつでも変わることがあります。プログラムは `code` を見ます。

## エラー

| コード | 終了コード | 意味 | 対処 |
| --- | --- | --- | --- |
| `INVALID_ARGUMENTS` | 2 | オプションが足りない、知らないものがある、値がない。または `--expect-plan-id` の後が planId の形でない | 呼び出しを直す |
| `INVALID_PROJECT_NAME` | 2 | 名前が、英小文字で始まる英小文字・数字・`_` の並びでない。または題材の設計の名前と同じ | 別の名前にする |
| `INVALID_COPYRIGHT` | 2 | 行が空、バッククォートがある、または 1 行でない | 別の行にする |
| `INVALID_OUTPUT_PATH` | 2 | パスが新しいディレクトリを表していない、親がない、またはテンプレートの中かリポジトリの管理データの中にある | 別のパスにする |
| `OUTPUT_ALREADY_EXISTS` | 1 | その名前のものが既にある。空のディレクトリや、行き先のないリンクも含む。それには手を付けていない | 別のパスにする |
| `PERMISSION_DENIED` | 1 | 親ディレクトリを読む権限か、書く権限がない | 別のパスにするか、権限を直す |
| `TEMPLATE_INVALID` | 1 | テンプレートが Git の複製でない、コミットがない、既に案件である、または案件に入れてはいけないファイルがコミットにある | テンプレートを複製し直す |
| `TEMPLATE_CHANGED` | 1 | 計画が `--expect-plan-id` のものと違う。プレビューの後で、テンプレートか引数が変わった | プレビューをやり直す |
| `GENERATION_FAILED` | 1 | ディスクがいっぱいなどの理由で書けなかった。またはコマンドのバグ | メッセージを見る |
| `VALIDATION_FAILED` | 1 | できたファイルが計画と違う。公開はしていない | もう一度試し、直らなければ報告する |
| `GIT_INIT_FAILED` | 1 | `git init` が失敗した。案件は公開していない | `--git-init` を外すか、Git の設定を直す |
| `INTERRUPTED` | 1 | 案件を公開する前に、SIGINT、SIGTERM、SIGHUP のどれかを受けた | 利用者が止めたのなら、何もしなくてよい |
| `TOOL_MISSING` | 3 | Git か Python 3.11 がない。または Windows で直接動かした | 導入するか、WSL を使う |

複数の引数が正しくないときは、`errors` にそのすべてが入ります。フォームは、直す欄を一度に示せます。オプションの不足や知らないオプションによる `INVALID_ARGUMENTS` だけは、単独で返ります。そのときは、ほかの引数を読めないからです。

エラーの後には、案件の一部が残ることも、元からあったものが変わることもありません。一時ディレクトリを消せなかったときは、警告 `TEMPORARY_FILES_LEFT` がその場所を伝えます。

## 警告

| コード | 意味 |
| --- | --- |
| `TEMPLATE_HAS_LOCAL_CHANGES` | テンプレートに、コミットしていない変更かファイルがある。案件には入らない |
| `OUTPUT_INSIDE_REPOSITORY` | 親ディレクトリが Git リポジトリの中にある。案件もその中に入ることになる |
| `TEMPORARY_FILES_LEFT` | 一時ディレクトリを消せなかった。メッセージにそのパスがある |

警告は、終了コードを変えません。

## planId

プレビューと `--apply` の実行は別々のプロセスなので、その間にテンプレートが変わることがあります。`planId` は、この 2 つを結び付けます。

1. プレビューが `planId` を返します。
2. 呼び出す側は、ほかの引数を変えずに `--apply --expect-plan-id <planId>` を付けて渡します。
3. コマンドは計画を作り直します。結果が違えば、何も書かずに `TEMPLATE_CHANGED` で止まります。

`planId` は、次の値の SHA-256 に `sha256:` を付けたものです。名前、解決済みの出力先、著作権の行、`--git-init` の有無、テンプレートのコミット、そして各ファイルのパス・モード・SHA-256。どれが変わっても、値は変わります。テンプレートに新しいコミットがあれば、案件のファイルが同じでも変わります。呼び出す側は文字列を比べるだけで、自分では計算しません。

`--expect-plan-id` を付けなければ、比較はしません。警告は計画に含みません。

## 互換性

`schema` の末尾の数字が、取り決めの版です。

| 変更 | 版 |
| --- | --- |
| 省略できる項目の追加、エラーや警告のコードの追加、`message` の文章の変更 | 1 のまま |
| 項目やコードの削除、名前・型・意味の変更、コードに対する終了コードの変更 | 2 になり、別のスキーマができる |

読む側は、次のようにします。

- 知らない `schema` は受け付けず、その文字列を表示する。
- 知らない項目は無視する。
- 知らないコードは、`status` と終了コードで扱いを決め、`message` を表示する。
- スキーマは、呼び出す側のテストで、対象にするテンプレートの版のものを使う。実行時に、手元の古いスキーマにコードがないという理由で応答を拒まない。

## サンプル

| ファイル | 場合 |
| --- | --- |
| [preview.json](../../schemas/examples/create-1/preview.json) | プレビュー |
| [preview-list.json](../../schemas/examples/create-1/preview-list.json) | `--list` を付けたプレビュー。一覧は 6 ファイルに縮めてある |
| [preview-warning.json](../../schemas/examples/create-1/preview-warning.json) | 警告のあるプレビュー |
| [created.json](../../schemas/examples/create-1/created.json) | 案件を作った |
| [error-invalid-arguments.json](../../schemas/examples/create-1/error-invalid-arguments.json) | オプションが足りない。終了コード 2 |
| [error-several.json](../../schemas/examples/create-1/error-several.json) | 2 つの引数が正しくない。終了コード 2 |
| [error-output-already-exists.json](../../schemas/examples/create-1/error-output-already-exists.json) | 出力先が既にある。終了コード 1 |
| [error-template-changed.json](../../schemas/examples/create-1/error-template-changed.json) | 計画がプレビューと違う。終了コード 1 |

`tests/test_create.py` が、これらのファイルとコマンドの応答をスキーマで検査します。このページのコードが、スキーマとコマンドのものと同じことも比べます。
