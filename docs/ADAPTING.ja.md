# 自分の設計でテンプレートを使う

[English](ADAPTING.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

確認した版：kirimasim 0.7.1、UVM 2020.3.2。

何を差し替え、何を残すか、テンプレートが合わないのはどこかをまとめます。各段階の詳しい説明と理由は、[環境構築の手引き](guide/building.ja.md)にあります。このページは、その地図です。書いてあることは、「未試行」とある行を除いて、[2 つ目の設計](notes/m9-second-design.ja.md) `pkt_sum` で確かめました。

## テンプレートが合うかを見る

| 設計にあるもの | テンプレートにあるもの |
| --- | --- |
| クロック 1 つと、アクティブ Low の同期リセット | すべて使える |
| 複数のクロック、または非同期リセット | [対象外](PLAN.ja.md#19-対象外)。生成したレジスタブロック、フォーマルの対象、kirimasim-unr には、クロック 1 つと同期リセットが要る。クロックごとに `clk_rst_if` を置いたシミュレーションなら動く可能性がある。未試行 |
| データ 32 ビットの APB にあるレジスタ | レジスタブロック、レジスタモデル、C のヘッダー、表。すべて 1 つの記述から作る |
| 別のバスにあるレジスタ | レジスタモデル、C のヘッダー、表は、記述から作れる。レジスタブロックは APB だけに対応する。そのバスのエージェントとアダプタが要る。未試行 |
| レジスタなし | 手引きの段階 2 を省く。未試行 |
| AXI4 でメモリを読み書きするポート | エージェント `axi4_mem` がメモリの役をする。幅は `axi4_pkg.sv` にある。試したのは題材の幅だけ |
| `valid` と `ready` のストリーム | `scripts/new_agent.py` がエージェントを書く。信号は 64 ビットまで |
| ほかのバス | `new_agent.py` のスケルトンに手を入れるか、[プロンプト](ai/PROMPT_AGENT.ja.md)で下書きする |
| イベントやイネーブルのような、バスではない単独の入力 | エージェントはない。その信号と、それを動かすタスクを持つインターフェースがあれば足りる。タスクは、テストかそのシーケンスから呼ぶ |
| VHDL、アナログ、遅延付きのネットリスト | なし。シミュレータが読むのは SystemVerilog で、計画でも対象外 |

エージェントは、プロトコルの一部を[扱いません](guide/environment.ja.md#エージェントが扱わないもの)。頼る前に、この一覧を読んでください。ツールが受け付けないものは、回避策とともに[ツールの不足](notes/tool-gaps.ja.md)にあります。

## 既存の案件と比べる

テンプレートのクローンで [compare_project.py](../scripts/compare_project.py) を動かします。`dv.py create` が生成するファイルをメモリ上で用意し、既存の案件と比べます。どちらのディレクトリにも書き込みません。両コマンドで同じ案件名を使い、`--copyright` を指定する場合はその値もそろえます。どちらもテンプレートの `HEAD` にコミット済みの内容を使います。

```sh
python3 scripts/compare_project.py --name my_soc ../my_soc
```

生成予定のファイルごとに相対パスを表示します。既存の案件だけにあるファイルは比較の対象外です。

| 結果 | すること |
| --- | --- |
| `new` | 同じ場所にファイルがありません。取り込むものを選びます。 |
| `identical` | バイト単位で一致します。既存のファイルを残します。 |
| `review` | 内容が異なる、ディレクトリが必要な場所にファイルがある、種類が異なるなどの理由を表示します。シンボリックリンクはたどりません。 |

確認が必要なファイルがあっても、比較が完了すれば終了コードは 0 です。既存のディレクトリにはシンボリックリンクを含まないパスを指定します。ディレクトリがない場合や読み取りに失敗した場合は、0 以外で終了します。

取り込むファイルを選ぶときは、別の新しい場所に案件を生成します。`create --apply` は従来どおり既存のディレクトリを拒否します。

```sh
python3 scripts/dv.py create --name my_soc --output ../my_soc_preview --apply
```

たとえば `tb/agents/irq/` の 2 ファイルがともに `new` なら、その 2 ファイルだけを既存の案件の同じ場所にコピーします。UVM を使える環境で `irq_if.sv`、`irq_agent_pkg.sv` の順にコンパイルします。既存の CI、README、計画書は残し、必要な変更だけを手で取り込んで、案件の検査を動かします。

## 差し替えるものと残すもの

![自分で書くもの、コマンドが作るもの、残るもの](diagrams/adapt_parts.ja.svg)

| 部分 | すること |
| --- | --- |
| `docs/dut/<名前>_spec.docx`、`vplan/` | `dv.py` が作る空のファイルから、自分で書く |
| `rtl/`、`rtl/regs/<名前>_regs.toml` | 自分で書く。`rtl/common/sync_fifo.sv` は、使っても使わなくても、ブロックの一覧の記述とともに残す。使わないなら、シート `strategy` の行にそう書く |
| `rtl/regs/*.sv`、`tb/ral/`、`docs/dut/registers.md` | `gen_regs.py` が作る。手で直さない |
| `docs/strategy/blocks.toml` | 自分のブロックを足す |
| `tb/env/`、`tb/seq/`、`tb/tests/`、`tb/refmodel/`、`tb/sva/`、`tb/formal/`、`tb/tb_top.sv` | 自分で書く |
| `tb/sim.toml` | 自分のファイル、最上位のモジュール、テストを並べる。スクリプトは、このファイルとブロックの一覧から設計を知る |
| `tb/agents/` | 設計に要るものを残し、自分のものを横に足す |
| `tb/common/` | 残す。クロックとリセット、レジスタへのアクセス、テストの目標がある |
| `scripts/`、`regress/runners/`、`tools/`、`.github/workflows/` | 残す。自分の設計のために変える必要があれば、それはテンプレートの誤り |
| `project.toml` | 規則を入れるか切るかを決める |
| `mutants/` | 自分のバグを入れる |

2 つ目の設計のファイルは 66 個です。手で書いたのは 24 個で、うち 9 個は入れるバグです。42 個はコマンドが作りました。スクリプトも共有のエージェントも、変えていません。

## 進め方

`dv.py init` か `dv.py create` で案件を作り、検査が通ったところから始めます（[段階 0](guide/building.ja.md#段階-0複製から案件を作る)）。

1. 仕様書を書き、文章を取り出します（[段階 1](guide/building.ja.md#段階-1仕様書)）。
2. レジスタを記述し、ファイルを作ります（[段階 2](guide/building.ja.md#段階-2レジスタ記述)）。
3. 項目表を作ります（[段階 4](guide/building.ja.md#段階-4検証項目表)）。優先度 1 の項目を、まず少しだけ書きます。
4. 小さなブロックにプロパティを付けて RTL を書き、ブロックを一覧に載せます（[段階 3](guide/building.ja.md#段階-3ブロック)と[段階 6](guide/building.ja.md#段階-6設計とプロパティ)）。`dv.py formal` は、テストベンチがないうちからブロックを調べられます。
5. 計画を作ります（[段階 5](guide/building.ja.md#段階-5検証計画)）。ブロックの一覧より後にするのは、`dv.py assess` が一覧にあるファイルを読み、1 つでもなければ止まるからです。RTL が後になるときは、いまあるブロックだけを一覧に載せ、増えたら段階 5 のコマンドをもう一度実行します。
6. 足りないエージェントを始めます。

   ```sh
   python3 scripts/new_agent.py stream --payload data:8 last:1
   ```

7. 下の「最小の環境」を、テスト 1 つで作ります。`dv.py sim --test t_smoke` で動かします。
8. 仕様書から参照モデルを書き、次にスコアボードとほかのテストを書きます（[段階 7](guide/building.ja.md#段階-7参照モデルと入れるバグ) から[段階 9](guide/building.ja.md#段階-9環境テスト最初の回帰)）。
9. 早いうちにバグを入れます。1 つにつき数行で、テストが正しい場所を見ているかどうかが分かります。
10. `dv.py regress` を動かし、届かなかったものを見て、[段階 10](guide/building.ja.md#段階-10性能) から[段階 13](guide/building.ja.md#段階-13回帰報告書サインオフ) へ進みます。

どの段階の後でも、`python3 tools/local_ci.py` を動かします。検査の横の `none` は、その種類のものがまだないという意味です。

## 最小の環境

どの案件にも、読んで参考にできる小さなテストベンチが 1 つあります。[tests/reuse/tb_timer.sv](../tests/reuse/tb_timer.sv) と、その一覧 [sim.toml](../tests/reuse/sim.toml) です。タイマーのレジスタテストで、エージェントの設定の作り方と渡し方、レジスタモデルのつなぎ方、`tb/common/` の使い方が分かります。`new_agent.py` のエージェントには、`tests/sims/agents/tb_<名前>.sv` に例があります。送り側と受け側の `role` の設定も、そこで分かります。

`pkt_sum` の環境は、これより大きなものです。このリポジトリには入っていません。エージェントのほかに次のファイルでできています。

| ファイル | 行数 | すること |
| --- | --- | --- |
| `tb/tb_top.sv` | 26 | 設計とインターフェースを置き、`run_test()` を呼ぶ |
| `tb/env/pkt_sum_env.svh` | 62 | エージェントとスコアボードを作り、つなぐ |
| `tb/env/pkt_sum_scoreboard.svh` | 64 | 1 バイトずつ参照モデルに渡し、結果を比べる |
| `tb/env/pkt_sum_coverage.svh` | 22 | カバーグループ 1 つ |
| `tb/env/pkt_sum_env_pkg.sv` | 18 | これらのファイルのパッケージ |
| `tb/refmodel/pkt_sum_model.cpp` | 22 | 仕様書が求めることを C++ で書いたもの |
| `tb/tests/pkt_sum_test_pkg.sv` | 311 | テスト 7 つ |

最上位のモジュールは、インターフェースをつなぎ、テストに渡します。

```systemverilog
module tb_top;
  import uvm_pkg::*;
  import pkt_sum_test_pkg::*;

  clk_rst_if clk_rst ();
  wire clk = clk_rst.clk, rst_n = clk_rst.rst_n;
  apb_if    apb (.clk, .rst_n);
  stream_if in_bus (.clk, .rst_n);
  // ... ほかのインターフェースと、設計 u_dut

  initial begin
    uvm_config_db #(virtual clk_rst_if)::set(null, "uvm_test_top", "clk_rst", clk_rst);
    uvm_config_db #(virtual apb_if)::set(null, "uvm_test_top", "apb", apb);
    uvm_config_db #(virtual stream_if)::set(null, "uvm_test_top", "in", in_bus);
    run_test();
  end
endmodule
```

`tb/sim.toml` には、コンパイルの順番でファイルを、続けてテストを並べます。

```toml
[[build]]
name = "pkt_sum"
top = "tb_top"
design = "pkt_sum"
include = ["tb/agents/apb", "tb/agents/stream", "tb/env"]
files = ["tb/common/clk_rst_if.sv", "tb/common/tb_util_pkg.sv", "tb/agents/apb/apb_if.sv", "tb/agents/apb/apb_agent_pkg.sv"]   # 以下、続く
dpi = ["tb/refmodel/pkt_sum_model.cpp"]
scope = "tb_top.u_dut"

[[test]]
name = "t_smoke"
build = "pkt_sum"
kind = "scoreboard"
```

キー `kind` は、テストが合格と数えられるために、ログにどの行が要るかを決めます。エラーなしで終わっても、何も比べていないテストは合格になりません。すべてのキーは[リファレンス](manual/REFERENCE.ja.md#テストベンチとテスト)に、スコアボードが書く行は[ログの行](manual/REFERENCE.ja.md#ログの行)にあります。

## 新しい案件でつまずくところ

| 見えること | 原因 | すること |
| --- | --- | --- |
| 仮定やアサーションが、最初のサンプルで破れる | 最初のリセットの前は、レジスタも入力も不定 | プロパティの初めに `rst_n` を置く |
| `kirimasim-formal-native refuses the block: invalid or unsupported: expected a signal` | 生成したレジスタブロック（[G24](notes/tool-gaps.ja.md#g24-組み合わせ回路でのベクタの一部への代入)） | ブロックの一覧に `refused_by = ["native"]` と書く |
| `kirimasim-formal-native refuses the block: invalid or unsupported: unconnected port`、または `child output requires a matching whole signal` | インスタンスの出力をつながないままにしたか、`{a, b}` につないだ（[G26](notes/tool-gaps.ja.md#g26-つながないままのインスタンスの出力)、[G27](notes/tool-gaps.ja.md#g27-複数の信号につないだインスタンスの出力)） | 名前を付けた信号につなぎ、`assign` で分ける。または `refused_by` |
| どのシードでも、どの検査器でも、届かないカバーがある | その場合が起こりえないことが多い | 仕様書を見る。起こりえないことを求めている場合がある |
| テストは失敗したのに、`mutate.py` が `MISSED` と言う | `Expects` の行が別のメッセージを、または `Check` の行が別の項目を指している | 出たメッセージを読み、行を直す。失敗したテストがなければ、テストに穴がある |
| ディレクトリがあるため、コマンドが書かない | 古い結果を新しいものと取り違えないように、実行ごとに別のディレクトリを使う | 別の `--out` を指定する |
| 項目が、どの回帰でも「not run」のまま | テストも証拠もないか、人だけが判断できる | `dv.py vplan check --signoff` が、テストのない項目を挙げる |

## テンプレートの新しい版を取り込む

`dv.py create` が表示するコミットを記録しておきます。新しいクローンで[既存の案件と比べ](#既存の案件と比べる)、`scripts/`、`regress/runners/`、`tools/`、`tb/common/` の変更を確認します。必要な修正を手で取り込み、案件で `python3 tools/local_ci.py` を動かします。版の更新を一通り試すところまでは確認していません。
