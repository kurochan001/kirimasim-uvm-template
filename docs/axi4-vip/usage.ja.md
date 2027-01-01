# AXI4 の要求側、メモリ、モニタの接続

[English](usage.md) · 英語版が正本です。

[メモリマップド AXI4 の対応範囲](contract.ja.md)でビルドごとに 1 組の幅を使います。既定は番地 32、データ 64、ID 4 ビットです。対象範囲の制約は[計画](PLAN.ja.md)にあります。規則と規格本文の人による照合は残っています。

## 接続方法を選ぶ

| 検証対象 | 作成する部品 | 例 |
| --- | --- | --- |
| 要求側 | アクティブに設定した `axi4_mem_cfg` と `axi4_mem_agent` | [2 つの独立したメモリに接続した要求側](../../tests/sims/agents/tb_axi4_width.sv) |
| 応答側 | `axi4_manager` と検査用の受動の `axi4_mem_agent` | [要求側の試験](../../tests/sims/agents/tb_axi4_manager.sv)を `+define+KIRIMA_TEST_TARGET` でビルドし、[手書きの応答回路](../../tests/sims/agents/tb_axi4_target.svh)に接続 |
| 両端とも接続済み | `is_active = UVM_PASSIVE` の `axi4_mem_agent` | 同じ試験に `+AXI4_OBSERVER` を付け、追加モニタの有無でピンを比較 |
| 検証対象の準備前 | `axi4_manager` とアクティブな `axi4_mem_agent` | 同じ試験で応答回路のビルド指定を省略 |

UVM、`tb/agents/axi4_mem/axi4_pkg.sv`、`tb/agents/axi4_mem/axi4_if.sv` の順でコンパイルします。要求側には [axi4_manager_pkg.sv](../../tb/agents/axi4_manager/axi4_manager_pkg.sv)、メモリやモニタには [axi4_mem_agent_pkg.sv](../../tb/agents/axi4_mem/axi4_mem_agent_pkg.sv) を加えます。各パッケージのディレクトリをインクルードパスに入れます。双方が `axi4_pkg` をインポートします。要求側はメモリのパッケージに依存しません。両方を使う試験では `tests/sims/agents` もインクルードパスに加えます。

`axi4_if` を作り、クロックと負論理のリセットを外側から与えます。各エージェントに個別の設定を `cfg` という名前で渡し、`vif` に同じ仮想インターフェースを入れます。要求側は `uvm_config_db #(axi4_manager_cfg)`、メモリと受動モニタは `uvm_config_db #(axi4_mem_cfg)` を使います。`checks_on` はそろえます。インターフェースの各側を駆動できるのは 1 つまでです。検証対象がすでに駆動している出力に別のドライバを接続しないでください。[契約](contract.ja.md)に沿って `peer.monitor.request_ap` と `peer.monitor.ap` を観測します。

## 要求を渡す

`axi4_manager_seq` を作ります。単発は `add_read(addr, id, size)` と `add_write(addr, data, id, size)` です。既定の ID は 0、サイズはバス幅全体です。サイズにはビート当たりのバイト数の底 2 の対数を指定します。データを物理レーンに置きます。部分書き込みでは `seq.requests[$].strb[0]` を有効レーンの部分集合に変更します。0 も使えます。

複数ビートは `add_burst(write, addr, id, count, size, kind)` を使います。個数は WRAP4 なら 4 のように実際のビート数を指定します。開始前に `seq.requests[$].data[i]` と必要に応じて `strb[i]` を埋めます。形状が不正なら追加せず偽を返します。ドライバが要求ごとの最終的なレーン、ビート数、キャッシュ属性、形状を検査します。拒否時は `AXI4_REQUEST` を報告し、ピンで転送せず不正を示す応答を返します。

- `seq.start(manager.sequencer)` で開始します。[ドライバ](../../tb/agents/axi4_manager/axi4_manager_driver.svh)は要求をコピーしてキューに入れた時に `item_done` を呼びます。`max_outstanding` は既定 8 で、ピンの駆動待ちと応答待ちの両方を数えます。正の値を指定します。試験では 4 です。AW と W は個別に進みます。応答は方向、ID、同一 ID 内での順序で対応付けます。
- シーケンスは UVM のトランザクション ID を使って個別の応答をすべて集めた後に戻ります。`seq.responses[i]` は要求順です。先の書き込みに依存する読み戻しは別のシーケンスにします。読み出しと書き込みをまたぐ一意の順序は仮定しません。エラーで完了したときは `completed()` が真、`okay()` が偽です。`resp` は R なら各ビート、B なら 1 回確認します。読み出しデータは指定のバイトだけが有効です。
- エッジ前に `pause_r` または `pause_b` を設定すると、次のサイクルで対応する READY が下がります。対応のない応答は `AXI4_RESPONSE` を報告し、要求は保留します。実際の応答が続かない場合に備え、試験の時間制限またはリセットを用意します。リセット時にはドライバのキューに入った要求ごとに `was_reset` を立てた応答を 1 件返します。`address_accepted` と `transferred` で進み具合を確認できます。シーケンサで待っていた要求はリセット後に発行できます。
- 応答方針、遅延、ID 間の選択、カバレッジは[メモリの契約](contract.ja.md)を参照してください。要求側もモニタも応答器内部のキューを見る必要はありません。

## 再利用の確認

3 種類のエージェントを同じ UVM 試験で使うには `python3 tests/sims/run.py --only vip_together --out work/three-buses` を実行します。[接続例](../../tests/sims/agents/tb_vip_together.sv)は独立した APB、AHB-Lite、AXI4 の各バスの番地 0x80 に別々の値を書き込みます。共通リセット後にそれぞれ元の値を読み戻し、全ビットを反転させてもう一度試します。[実行スクリプト](../../tests/sims/sims_vip.py)は APB 4 構成、AHB-Lite 2 構成、AXI4 3 構成の組み合わせ全 24 通りでデータの全ビット、順序、各インスタンスのカバレッジ記録数を検査します。1 ビルドで各プロトコルの幅は 1 種類です。ブリッジは使いません。

テンプレートまたは `dv.py init` で初期化したプロジェクトで新しい出力先を指定します。[実行スクリプト](../../tests/sims/sims_axi4.py)はコマンド、種、結果、ログを残します。メモリと再利用の試験ではカバレッジファイルも出します。

```sh
python3 tests/sims/run.py --only axi4_mem axi4_rules axi4_matrix axi4_order axi4_width axi4_manager axi4_reuse --out work/axi4-roles
```

macOS arm64、kirimasim 0.7.4、UVM 2020.3.2 で独立した応答回路には種 1、メモリには種 1 と 2 で要求を送りました。通常実行ごとに 21 要求が完了し、4 件がリセットで中断し、1 件の不正なストローブを駆動前に拒否しました。両方で部分書き込みと全バイト無効の書き込み、エラー、待ち、狭いアクセス、FIXED、WRAP、非整列の 256 ビート INCR を試しました。独立した応答回路の未完了要求は方向ごとに 1 件までです。

| 番地 / データ / ID | 各実行の検査数 | 受理済み未完了の最大数、応答回路 / メモリ |
| --- | --- | --- |
| 32 / 32 / 1 | 2475 | 2 / 4 |
| 32 / 64 / 4 | 3639 | 2 / 4 |
| 64 / 128 / 8 | 5967 | 2 / 4 |

意図した故障 2 件は既定の幅で独立した応答回路を使います。`+BAD_BYTE` は 0x100 の最初の読み出しバイトを 09 から 08 に変えます。`AXI4_DATA` が 1 件出ます。`+BAD_ID` は ID 1 の余分なビートでサイクル 10 に `ap_r_wanted`、`AXI4_STRAY`、`AXI4_RESPONSE` が各 1 件出ます。本来の ID 0 は完了する必要があります。時間切れはどちらも失敗です。

再利用の試験では追加モニタの有無で 5 チャネルを全エッジで比較します。種 1、既定の幅で応答回路は 1005 エッジ、メモリは 1016 エッジが一致しました。各モニタで完了 21 件、バースト 25/31 ビンに到達しました。時間は応答回路で 17/20、メモリで 16/20 ビンです。ここでは独立性を調べます。残りは[応答と時間の個別試験](contract.ja.md)で確認します。

規格との照合と公開の判断はテンプレートの保守者に残ります。幅の混在、AXI4-Lite、AXI4-Stream、オプション信号、排他アクセスは今回の範囲外です。追加する案件では検証対象の契約と独立した試験が必要です。他のシミュレータと実機は未確認です。
