# 第 2 章：最初のテストを動かし、ログを読む

[English](02-first-test.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

確認した版：kirimasim 0.7.0、UVM 2020.3.2。
この章を終えると、テストを動かし、ログを読み、その実行がなぜ合格なのかを言えます。

## テスト

`t_smoke` は、何かを変えるたびに最初に動かすテストです。エンジンを有効にし、コマンドを 1 つ渡し、完了を待ちます。コマンドは 64 バイトの COPY です。1 秒ほどで終わり、レジスタ、メモリ、エンジン、検査のすべてを通ります。

## 演習

1. リポジトリの先頭で動かします。

   ```sh
   python3 scripts/dv.py sim --test t_smoke
   ```

   最初の 1 回はテストベンチをビルドするので、長くかかります。最後の行が判定です。

   ```text
   pass  t_smoke  seed 1  work/sim/t_smoke-1
   ```

2. `work/sim/t_smoke-1/run.log` を開き、次の 4 行を探します。ここでは、ファイルの名前を省いています。

   ```text
   UVM_INFO @ 0: reporter [RNTST] Running test t_smoke...
   UVM_INFO ... @ 1055000: uvm_test_top.env.scoreboard [SCOREBOARD] SCOREBOARD: expected 1 completed 1 extra 0 missing 0 duplicate 0
   UVM_INFO ... @ 1055000: reporter [REGISTERS] REGISTERS: operations 28 failed 0
   UVM_INFO ... @ 1055000: reporter [GOALS] GOALS: named 0 reached 0
   ```

3. その下にある、UVM のまとめを探します。重さごとのメッセージの数があります。
4. `--seed 2` を付けてもう一度動かし、2 つのログを比べます。何が違いますか。
5. ないテストを動かします：`python3 scripts/dv.py sim --test t_smok`。メッセージを読みます。
6. 実行を不合格にします。`tb/seq/cmd_dma_command_vseqs.svh` を開き、`cmd_dma_smoke_vseq` の `run_all(1)` を `run_all(2)` に変えます。テストは、誰も渡していないコマンドを待つことになります。動かす前に、何が起きるかを書き留めます。動かして理由を読み、変更を戻します。

## メッセージの読み方

UVM の行は、どれも同じ部分でできています。

| 部分 | 上の 2 行目では |
| --- | --- |
| 重さ | `UVM_INFO`。ほかに `UVM_WARNING`、`UVM_ERROR`、`UVM_FATAL` がある |
| ファイルと行 | そのメッセージがソースのどこにあるか |
| 時刻 | `@ 1055000`。単位はピコ秒で、1055 ns。クロックの周期は 10 ns なので、105 サイクル目 |
| コンポーネント | `uvm_test_top.env.scoreboard`。コンポーネントの木の中のパス |
| ID | `[SCOREBOARD]`。ソースの中でこれを検索すると、そのメッセージが見つかる |

不合格のログは上から読み、最初のエラーで止まります。その後のものは、多くの場合その結果です。

## なぜ合格なのか

エラーのないログだけでは足りません。始まらなかったテストにも、エラーはありません。そこで `scripts/verdict.py` は、何かが起きたことを確かめます。

- ログに、指定したテストの名前がある。UVM のまとめがあり、エラーと fatal が 0 である。
- `SCOREBOARD` の行に、期待するコマンドが 1 つ以上あり、すべて完了している。`extra`、`missing`、`duplicate` が 0 である。
- シミュレータが結果ファイルを書いて普通に終わり、失敗したアサーションがない。

すべての条件は[ユーザーマニュアル](../manual/USER_MANUAL.ja.md#実行を判定する)に、エラーの ID の意味は[検証環境の説明](../guide/environment.ja.md#エラーの現れ方)にあります。

## 問い

1. `kirimasim` の終了値が 0 で、ログに `UVM_ERROR` が 1 つあります。こういうことは起きますか。この実行は合格ですか。
2. 行が `expected 0 completed 0 extra 0 missing 0 duplicate 0` でした。なぜ不合格なのですか。
3. ログが UVM のまとめなしで終わっています。最初にどこを見ますか。
4. `REGISTERS: operations 28` とあります。テストが渡したコマンドは 1 つです。28 回のアクセスはどこから来ますか。

## 答え

1. 起きます。特別なオプションがなければ、UVM はエラーのあるテストも普通に終わらせます。この実行は不合格です。だから、ログ、結果ファイル、終了値を合わせて、スクリプトが決めます。
2. 何も確かめていないからです。つながっていないスコアボードや、コマンドを渡さないテストが、こう見えます。
3. 最後の数行と、時間の上限です。外から止められたか、途中で落ちたか、`UVM_FATAL` で終わっています。
4. エンジンの設定、コマンドのドアベル、そしてテストの最後に、レジスタをあるべき値と比べるところからです。`cmd_dma_host.svh` と `check_registers` の呼び出しを数えてみてください。
