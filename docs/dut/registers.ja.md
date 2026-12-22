# cmd_dma のレジスタ

[English](registers.md) · 英語版が正本です。違いがあるときは英語版に従います。

`rtl/regs/cmd_dma_regs.toml` から `scripts/gen_regs.py` が生成したファイルです。手で編集しません。意味と動作は仕様書に書いてあります。

n は 0 から始まる番号です。NUM_SQ は 1 から 4、既定は 2。

## レジスタとフィールド

| オフセット | レジスタ | フィールド | ビット | アクセス | リセット値 | 説明 |
| --- | --- | --- | --- | --- | --- | --- |
| 0x000 | ID | DEVICE | 31:16 | RO | 0xCDA0 | このブロックを表す値。 |
| 0x000 | ID | MAJOR | 15:8 | RO | 0x1 | 仕様のメジャー版。 |
| 0x000 | ID | MINOR | 7:0 | RO | 0x3 | 仕様のマイナー版。 |
| 0x004 | CTRL | ENABLE | 0 | RW | 0x0 | 1 のとき、エンジンはコマンドを読み出す。0 から 1 への変化で、すべてのキューが空になる。 |
| 0x008 | STATUS | BUSY | 0 | RO | 0x0 | 5.1 節の定義で、エンジンに仕事がある間 1。 |
| 0x008 | STATUS | CQ_FULL | 1 | RO | 0x0 | 完了キューの空きを待つ完了がある間 1。 |
| 0x008 | STATUS | HALTED | 2 | RO | 0x0 | 完了キューへの書き込みのエラーの後、CTRL.ENABLE が 0 から 1 になるまで 1。 |
| 0x00C | ARB | MODE | 0 | RW | 0x0 | 0 はラウンドロビン、1 は重み付きラウンドロビン。 |
| 0x010 | INT_STATUS | CPL | 0 | W1C | 0x0 | まとめた完了の通知がある。 |
| 0x010 | INT_STATUS | CMD_ERR | 1 | W1C | 0x0 | OK 以外のステータスで完了したコマンドがある。 |
| 0x010 | INT_STATUS | FETCH_ERR | 2 | W1C | 0x0 | コマンドの読み出しのエラーで止まった投入キューがある。 |
| 0x010 | INT_STATUS | CQ_ERR | 3 | W1C | 0x0 | 完了キューへの書き込みのエラーで、エンジンが止まった。 |
| 0x014 | INT_ENABLE | CPL | 0 | RW | 0x0 | INT_STATUS.CPL で irq を 1 にする。 |
| 0x014 | INT_ENABLE | CMD_ERR | 1 | RW | 0x0 | INT_STATUS.CMD_ERR で irq を 1 にする。 |
| 0x014 | INT_ENABLE | FETCH_ERR | 2 | RW | 0x0 | INT_STATUS.FETCH_ERR で irq を 1 にする。 |
| 0x014 | INT_ENABLE | CQ_ERR | 3 | RW | 0x0 | INT_STATUS.CQ_ERR で irq を 1 にする。 |
| 0x018 | INT_COALESCE | COUNT | 7:0 | RW | 0x1 | INT_STATUS.CPL を 1 にする完了の数。 |
| 0x018 | INT_COALESCE | TIMEOUT | 31:16 | RW | 0x0 | 保留中の完了が INT_STATUS.CPL を 1 にするまでのクロック数。0 は時間による通知なし。 |
| 0x020 | ERR_INFO | VALID | 0 | W1C | 0x0 | エラーログにエラーがある。 |
| 0x020 | ERR_INFO | OVERFLOW | 1 | W1C | 0x0 | VALID が 1 の間に、別のエラーが起きた。 |
| 0x020 | ERR_INFO | PLACE | 5:4 | RO | 0x0 | 0 はコマンドの読み出し、1 はデータの読み出し、2 はデータの書き込み、3 は完了の書き込み。 |
| 0x020 | ERR_INFO | RESP | 9:8 | RO | 0x0 | AXI の応答。2 は SLVERR、3 は DECERR。 |
| 0x020 | ERR_INFO | SQ | 13:12 | RO | 0x0 | コマンドの投入キューの番号。 |
| 0x024 | ERR_ADDR | ADDR | 31:0 | RO | 0x0 | エラーになったバーストの先頭アドレス。 |
| 0x030 | STAT_CPL | COUNT | 31:0 | RO | 0x0 | エラーなしで書き込んだ完了の数。 |
| 0x034 | STAT_BYTES | COUNT | 31:0 | RO | 0x0 | OK で完了した COPY、FILL、CRC の LEN の合計。 |
| 0x038 | STAT_CYCLES | COUNT | 31:0 | RO | 0x0 | STATUS.BUSY が 1 だったクロック数。 |
| 0x03C | STAT_CLEAR | CLEAR | 0 | WO | - | 1 を書くと、3 つの統計レジスタが 0 になる。 |
| 0x040 | CQ_BASE | ADDR | 31:4 | RW | 0x0 | 完了キューのアドレスのビット 31 から 4。 |
| 0x044 | CQ_SIZE | ENTRIES | 8:0 | RW | 0x2 | 完了キューのエントリ数。 |
| 0x048 | CQ_HEAD | INDEX | 7:0 | WO | - | ドアベル。ソフトウェアが次に読むエントリ。 |
| 0x04C | CQ_TAIL | INDEX | 7:0 | RO | 0x0 | エンジンが次に書くエントリ。 |
| 0x100 + 0x20 × n | SQ_BASE[n] | ADDR | 31:5 | RW | 0x0 | 投入キューのアドレスのビット 31 から 5。 |
| 0x104 + 0x20 × n | SQ_SIZE[n] | ENTRIES | 8:0 | RW | 0x2 | 投入キューのエントリ数。 |
| 0x108 + 0x20 × n | SQ_CTRL[n] | ENABLE | 0 | RW | 0x0 | 1 のとき、エンジンはこのキューのコマンドを読み出す。0 から 1 への変化で SQ_STATUS.STOPPED が 0 になる。 |
| 0x10C + 0x20 × n | SQ_WEIGHT[n] | WEIGHT | 3:0 | RW | 0x1 | 重み付きラウンドロビンの 1 回の順番で、このキューから取るコマンドの数。 |
| 0x110 + 0x20 × n | SQ_TAIL[n] | INDEX | 7:0 | WO | - | ドアベル。ソフトウェアが最後に書いたコマンドの次のエントリ。 |
| 0x114 + 0x20 × n | SQ_HEAD[n] | INDEX | 7:0 | RO | 0x0 | エンジンが最後に読み出したコマンドの次のエントリ。 |
| 0x118 + 0x20 × n | SQ_STATUS[n] | STOPPED | 0 | RO | 0x0 | このキューのコマンドの読み出しのエラーの後 1。 |

## 書き込みの制限

制限に合わない書き込みは PSLVERR で終わり、何も変えません。

| フィールド | 書ける値 | 書ける時 |
| --- | --- | --- |
| CTRL.ENABLE | すべての値 | 0 から 1 への変化は、CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| ARB.MODE | すべての値 | CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| INT_COALESCE.COUNT | 1 から 255 | CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| INT_COALESCE.TIMEOUT | すべての値 | CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| CQ_BASE.ADDR | すべての値 | CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| CQ_SIZE.ENTRIES | 2 から 256 | CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| CQ_HEAD.INDEX | 0 以上 CQ_SIZE.ENTRIES 未満 | CTRL.ENABLE または STATUS.BUSY が 1 の間 |
| SQ_BASE[n].ADDR | すべての値 | CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| SQ_SIZE[n].ENTRIES | 2 から 256 | CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| SQ_WEIGHT[n].WEIGHT | 1 から 15 | CTRL.ENABLE と STATUS.BUSY がどちらも 0 の間 |
| SQ_TAIL[n].INDEX | 0 以上 SQ_SIZE[n].ENTRIES 未満 | CTRL.ENABLE が 1 の間 |
