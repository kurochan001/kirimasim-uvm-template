# 連携の受け入れ試験

[English](acceptance.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

[計画](PLAN.ja.md)の段階 U0、U1、U3 を受け入れる前に成り立つべきことと、その確かめ方です。結果のない項目は、合格ではありません。

## このリポジトリ側

Python 3.11 以降と Git で、単体試験を実行します。シミュレータもネットワークも要りません。

```sh
python3 -m unittest tests.test_create tests.test_init
```

試験は、このリポジトリのファイルに 1 つのコミットを付けたテンプレートを、一時ディレクトリに作ります。そのパスと出力先のパスには、空白と日本語が入っています。下の名前は、`tests/test_create.py` の試験のメソッドです。

### 取り決め

| ID | 成り立つべきこと | 試験 |
| --- | --- | --- |
| A-01 | どのサンプルもスキーマに適合し、誤りのある文書は適合しない | `test_the_examples_fit_the_schema`、`test_what_does_not_fit` |
| A-02 | スキーマ、コマンド、文書のコードと終了コードが同じ | `test_the_codes` |
| A-03 | 試験でのどの答えもスキーマに適合し、終了コードが `status` に合う | すべての試験（`checked`） |
| A-04 | 正しくないコマンドラインにも JSON で答える | `test_a_wrong_command_line_is_answered_in_json` |
| A-05 | 正しくない引数のすべてを、1 つの答えで伝える | `test_every_wrong_argument_is_named` |
| A-06 | 古い Python と、Git がないことを、JSON で伝える | `test_an_old_python`、`test_git_is_missing` |
| A-07 | Windows での直接の実行は、分かるメッセージで断る | `test_windows` |

### 案件

| ID | 成り立つべきこと | 試験 |
| --- | --- | --- |
| A-10 | 案件ができ、答えにあるファイルと入口が正しい | `test_the_project` |
| A-11 | `--copyright` の有無のどちらでも、中身が `dv.py init` と同じ | `test_the_same_as_init` |
| A-12 | 題材の設計とその試験がなく、エージェントと `tb/common/` はテンプレートと同じ | `test_the_project` |
| A-13 | `project.toml` が案件のもので、名前と著作権の行が入っている | `test_the_project` |
| A-14 | 仕様書の Word ファイルがあり、開ける | `test_the_project` |
| A-15 | `--git-init` は、コミットも、ステージしたファイルも、リモートもないリポジトリを作る。付けなければ作らない | `test_git_init`、`test_the_project` |
| A-16 | 新しい案件で、テンプレートの検査が通る | 手で行う（下を参照） |

### 安全性

| ID | 成り立つべきこと | 試験 |
| --- | --- | --- |
| A-20 | プレビューは、テンプレートの中も、出力先の隣も変えない | `test_a_preview_changes_nothing` |
| A-21 | `--apply` も、テンプレートを変えない。Git のデータやキャッシュも含む | `test_the_project` |
| A-22 | コミットしていないファイル、変更、ステージしただけのファイルは、案件に入らない | `test_only_the_commit_counts` |
| A-23 | コミットに秘密情報、シンボリックリンク、分類のないファイルがあれば止まる | `test_what_is_no_template` |
| A-24 | 既にあるファイル、ディレクトリ、リンクは断り、手を付けない | `test_what_exists_is_never_touched` |
| A-25 | 出力先がテンプレートやその中なら断る。リンクを通した場合も同じ | `test_the_template_is_no_place_for_a_project` |
| A-26 | 作っている間に出力先に現れたものには、手を付けない | `test_somebody_takes_the_name_first`、`test_a_file_comes_between_the_name_and_the_project` |
| A-27 | 4 つを同時に動かすと、1 つだけが案件を作る | `test_two_at_a_time` |
| A-28 | プレビューの後のテンプレートや引数の変化を見つける | `test_a_change_after_the_preview` |
| A-29 | どの失敗の後にも、案件の一部が残らない | `FailureTest` |
| A-30 | 止められたコマンドは、答えを返し、何も残さない | `test_the_caller_ends_the_command`、`test_the_process_is_ended` |
| A-31 | 環境にある Git の変数が、コマンドを別の場所へ向けない | `test_git_is_not_led_elsewhere` |
| A-32 | コミットのファイル名で、案件の外に出ることはできない | `test_names_that_leave_the_project` |

### 変わらないこと

| ID | 成り立つべきこと | 試験 |
| --- | --- | --- |
| A-40 | `dv.py init` が今までどおり動く | `tests/test_init.py` と、`tools/local_ci.py` の検査 `init` |

### 手で行う試験

1. テンプレートの複製で、その隣に案件を作ります。先にプレビューを見ます。

   ```sh
   python3 scripts/dv.py create --name my_dma --output /path/to/my_dma
   python3 scripts/dv.py create --name my_dma --output /path/to/my_dma --git-init --apply
   ```

2. 案件でファイルをコミットし、`python3 tools/local_ci.py` を実行します。不合格の検査があってはいけません。まだ対象のない検査は `none` で正しいです。
3. [開発者向けの文書の例](vscode.ja.md#例)を Node.js で動かします。

## kirimasim-vscode 側

U3 の項目です。U2 のボタンが必要です。kirimasim-vscode には、これらを確かめる[独自の手順](https://github.com/kurochan001/kirimasim-vscode/blob/ea637e255d0fac2d2bd934bbae081e6ea69d7283/docs/acceptance.ja.md#uvm-プロジェクト連携)があります。

| ID | 成り立つべきこと |
| --- | --- |
| B-01 | 本物のテンプレートで、フォームから案件を作り、VS Code で開ける。macOS と Linux の両方 |
| B-02 | プレビューに、解決済みのパス、版、ファイルの数、すべての警告が出る |
| B-03 | 終了コード 2 のエラーが、それぞれの欄に出る。利用者の入力は消えない |
| B-04 | 既にあるディレクトリは断り、中のファイルは変わらない |
| B-05 | プレビューと実行の間にテンプレートへコミットすると、新しいプレビューに戻る |
| B-06 | 中止すると、ディレクトリが残らない。完成していたときは、案件があることを伝える |
| B-07 | Python がない、古い、Git がない、テンプレートに `create` がない。それぞれを説明する |
| B-08 | 空白と日本語を含むディレクトリで動く |
| B-09 | Remote SSH では、リモート側に案件ができる |
| B-10 | 信頼していないワークスペースでは、ボタンが何もしない |
| B-11 | ネットワークがなくても、すべて動く |

## 結果

2026-12-20、macOS 27.2.1（arm64）、Git 2.55.0。

| 項目 | 結果 |
| --- | --- |
| A-01 から A-15、A-20 から A-32 | 合格。`tests/test_create.py` の 45 件の試験、Python 3.14.7 |
| A-16 | 合格。`--git-init` で作った案件で、`tools/local_ci.py` の 9 つの検査が合格し、不合格はない。`items`、`smoke`、`init` は `none`、`commits` は無効。最初の試行は `formal` で不合格だった（下を参照） |
| A-40 | 合格。`tests/test_init.py` の 15 件の試験と、検査 `init` |
| 開発者向けの例 | Node.js 26.13.1 で動いた。プレビュー、空白・引用符・日本語を含むパスの案件、2 回目の拒否、Python 3.9、Python がない場合、テンプレートでないディレクトリ。始めてから 0.09 秒で止めたコマンドは、答えを返さず、何も残さなかった |
| B-01 から B-11 | kirimasim-vscode で実行した。ここでは繰り返していない。その[記録](https://github.com/kurochan001/kirimasim-vscode/blob/ea637e255d0fac2d2bd934bbae081e6ea69d7283/docs/history.ja.md#new-uvm-projectu0u2u3)によれば、独自の手順は 2026-12-20 に macOS arm64 で合格した。本物のテンプレートを使う試験は、2026-12-20 に Ubuntu arm64、2026-12-22 に Remote SSH、2026-12-23 に WSL2 で合格した。ID ごとの結果は書かれていない。仕様書は Word で開いていない。保守者は 2026-12-23 に、この記録で U2 と U3 を受け入れた |
| Linux | ubuntu-24.04 と Python 3.12.16 の [CI の実行](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728452)で、A-06 の古い Python の試験を除いて合格。この試験はそこでは飛ばされていた。今は、どのマシンでも動く |
| WSL2 | 2026-12-23 に、x86-64 の Ubuntu 24.04.4、Git 2.43.0、Python 3.12.3 で合格。`tests/test_create.py` の 45 件と `tests/test_init.py` の 16 件の試験と、手で行う手順の 1 と 2。案件のパスには空白と日本語を含めた。案件では 9 つの検査が合格し、不合格はない |

A-16 の試行で、`dv.py init` にも共通する不具合が見つかりました。M6 のフォーマルの検査を加えてから、案件の `docs/strategy/blocks.toml` に CRC のモジュールの組が残り、それを作るスクリプトは案件にありませんでした。今は取り除いており、そうした残りを単体試験が探します。
