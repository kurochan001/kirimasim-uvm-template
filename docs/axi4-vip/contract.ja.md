# AXI4 メモリとモニタの契約

[English](contract.md) · 英語版が正本です。

[V0](PLAN.ja.md) はメモリマップド AXI4 を対象とし、幅の組み合わせをビルドごとに 1 つにします。基準の番地、データ、ID は順に 32、64、4 ビットです。ここではシミュレータ上の契約を定めます。全行で [Arm IHI 0022H](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/IHI0022H_amba_axi_protocol_spec.pdf?hash=6325311012DDADF238C35A6C0FD734E520754F82&la=en&revision=71bd7c57-2ed7-487b-bc3e-68c4ab56fa5f) との人による照合が残っています。X・Z の検査と試験終了時の扱いは検証の方針です。試験結果だけで規格適合は保証できません。

## 公開インターフェースとタイミング

UVM の後に [axi4_pkg](../../tb/agents/axi4_mem/axi4_pkg.sv)、[axi4_if](../../tb/agents/axi4_mem/axi4_if.sv)、[axi4_mem_agent_pkg](../../tb/agents/axi4_mem/axi4_mem_agent_pkg.sv) の順でコンパイルします。`axi4_mem_agent` ごとに仮想インターフェースを `vif` に入れた `axi4_mem_cfg` を `cfg` として与えます。既定のアクティブ側は疎なメモリ、応答器、ドライバを持ちます。観測だけを行う場合は `is_active = UVM_PASSIVE` とします。`coverage_on` は個別に選びます。同じピンを観測する場合は `checks_on` の値をそろえます。V0 では最後の代入が警告なしで優先される可能性があります。

- [モニタ](../../tb/agents/axi4_mem/axi4_mem_monitor.svh)は番地の受理時に `request_ap` にアイテムを出します。要求の各フィールドを直ちに保存します。同じオブジェクトにビートと時刻が加わり、最後の読み出しまたは B の受理時に `ap` に出ます。読み出し応答はビートごと、書き込み応答は 1 個です。`worst()` は応答コードの最大値を返します。
- `cycle_t` で立ち上がりを数えます。番地の待ちは `address_cycle - valid_cycle` です。時間のカバレッジは AR から最初の R、最後の W から B の各受理までを測ります。W が AW より先に来る場合があるため、AW と最後の W の遅い方から B までも測ります。既定の設定で他に保留がなく応答をすぐ受け取れるとき、最初の応答は要求が揃った次のサイクルに届きます。
- [応答器](../../tb/agents/axi4_mem/axi4_mem_responder.svh)は AR の受理時、または AW と全 W データが揃った時に動きます。ビートの番地ごとに最初に該当した `cfg.answer` の範囲を使います。SLVERR または DECERR の書き込みは全バイトを保持します。読み出しエラーではラインを反転します。これはメモリモデルの方針です。リセットで処理中の転送を破棄し、B が未完了でも確定したバイトを保持します。
- 待たせる割合、読み出し遅延、ビート間隔、書き込み応答遅延、順序の入れ替え、読み出しの交互送信を設定できます。`ready_after_valid` と `aw_after_w` で依存関係を試します。応答器は受理前に設定します。制限時間は試験側で管理します。

## V0 時点の規則対応表

最初の 13 行で[インターフェース](../../tb/agents/axi4_mem/axi4_if.sv)の 25 ラベルすべてを扱い、最後の 3 行に[モニタの報告](../../tb/agents/axi4_mem/axi4_mem_monitor.svh)を示します。末尾の 2 列は[規則の試験](../../tests/sims/agents/tb_axi4_rules.sv)または[メモリの試験](../../tests/sims/agents/tb_axi4_mem.sv)にある例です。ラベルの検出はその検査を実行したことを示します。すべての条件を尽くした保証はありません。

| 節 | ラベル | 対象 | 正常例 | 故障の注入例 |
| --- | --- | --- | --- | --- |
| A3.1 | `ap_reset` | リセット中のエッジの次に 5 本の VALID がすべて低いことを検査。 | `short_reset` | `reset` |
| A3.2 | `ap_valid_known`, `ap_ready_known` | アイドルも含め、ハンドシェイク信号の値が確定。 | `legal` | `valid_known ready_known` |
| A3.2 | `ap_aw_hold`, `ap_ar_hold` | 受理まで番地と属性を保持。 | `short_reset` | `aw_changes ar_drops` |
| A3.2 | `ap_w_hold`, `ap_r_hold`, `ap_b_hold` | 待ち中は提示した内容と VALID を維持。リセットで解除。 | `short_reset` | `w_changes r_changes b_drops` |
| A2, A3.2, A4 | `ap_aw_known`, `ap_ar_known` | 有効時の ID、番地、転送形状、キャッシュ・保護属性が確定。 | `legal` | `aw_known ar_known` |
| A3.2, A3.4 | `ap_w_known` | WLAST、ストローブと有効なバイトを検査。ストローブのないデータは除外。 | `legal` | `w_strobe_known w_data_known` |
| A3.2, A3.4, A5 | `ap_b_known`, `ap_r_known`, `ap_r_data_known` | 応答、ID、RLAST と選択された読み出しレーンが確定。エラーでもデータを検査。 | `legal` | `b_known r_known r_data_known` |
| A3.4 | `ap_aw_shape`, `ap_ar_shape` | 予約種別、過大なビート、長すぎる FIXED、WRAP の長さ・整列の誤りを拒否。 | `legal` | `aw_fixed_17 ar_wrap_3 ar_wrap_unaligned` |
| A3.4 | `ap_aw_4k`, `ap_ar_4k` | 非整列開始を含め、INCR を最初のビートの整列番地から検査。 | `legal` | `aw_4k ar_4k` |
| A4.3 | `ap_aw_cache`, `ap_ar_cache` | ビット 1 が 0 なら 3 と 2 も 0。他の属性の意味は未検査。 | `cache_legal` | `aw_cache ar_cache` |
| A3.3, A5–A6 | `ap_b_wanted`, `ap_r_wanted` | READY が低くても VALID 時に同じ ID で前のサイクルまでに揃った書き込みか受理済みの読み出しを要求。 | `legal` | `b_with_last_data r_with_address` |
| A3.4, A5 | `ap_w_last`, `ap_r_last` | LAST を期待ビートと照合。W と AW は順番に、R は ID ごとに追跡。 | `legal` | `w_last_before_address r_last_early` |
| A3.4 | `ap_w_lanes` | 番地に対応するバイトレーンの部分集合だけを許可。すべて無効でもよい。 | `legal` | `w_lane_narrow w_lane_unaligned` |
| A2, A3.2 | `AXI4_UNKNOWN` | ハンドシェイクの内容を 2 値への変換前に検査。 | `at once` | `unknown 0–5` |
| A3.3, A5 | `AXI4_STRAY` | 受け付けた R または B に対応できる要求がない場合に検出。 | `in order` | `stray data / stray response` |
| 試験 | `AXI4_OPEN` | チェックフェーズで未完了の要求か番地待ちのデータを報告。 | `hold` | `open` |

同一 ID の同じ応答同士を入れ替えても検査側では区別できません。意味上の取り違えを検出するには、独立して求めたデータや応答の期待値が必要です。時間切れや未到達のビンだけで規格違反とは判断できません。排他アクセス（A7.2 節）、QoS、REGION、USER は対象外です。EXOKAY は診断用の注入だけです。

## V0 の基準と V1 の変更

[実行スクリプト](../../tests/sims/sims_axi4.py)に新しい出力先を指定します。V0 の試験対象は `4d1f2d6` と同じです。種ごとに JSON ファイルとテキストの集計を残します。

```sh
python3 tests/sims/run.py --only axi4_mem axi4_rules --out work/axi4-v0
```

macOS arm64、kirimasim 0.7.4、UVM 2020.3.2 で種 1 と 2 の各 23 部分、49,566 検査と 51,006 検査が通りました。種ごとに 2 個のモニタで想定した不定値 12 件、対応のない応答 4 件、未完了 2 件を報告しました。カバレッジはアクティブ側だけで採取しました。各種でバースト 29/31 ビン、時間 20/20 ビンに到達しました。未到達は書き込みの EXOKAY と DECERR に対応する `x_resp[5]` と `x_resp[7]` です。応答の注入を含む集計で、検証対象のカバレッジとは別に扱います。

規則の試験は 52 部分でリセット 2 件を含む 48 件の違反を報告しました。`ap_ar_4k` の 1 行をメモリ上で二重にしても、従来の集合比較は合格しました。この部分は 0x1801 と 0x1808 の両方を含みます。試験の見落としを再現しました。合法な番地での誤検出は観測していません。V1 で例を分け、回数を検査します。どちらの所見もツールの変更は不要です。幅を試すまで V1〜V3 の見積もりを維持します。

## V1 の検査

現在のツリーでは上のコマンドの `axi4_rules` の後に `axi4_matrix` を加えます。実行ごとの出力を分けて残します。[指向性試験](../../tests/sims/agents/tb_axi4_matrix.svh)は種 1 です。同じ 25 ラベルに対して規則の試験は 58 部分、期待する報告は 52 件になりました。両方の番地チャネルで合法な 0x1801 と境界を越える 0x1808 を別の部分にしました。作業用の写しで境界ぴったりの終了を拒むと両方の合法例、番地の最初のレーンを落とすと W の合法例で失敗しました。

| ファイル名の先頭 | 検査数 | バースト・時間の到達ビン | 対象 |
| --- | --- | --- | --- |
| `axi4_mem_1`、`axi4_mem_2` | 49,566 と 51,006 | それぞれ 27/31、20/20 | モニタの異常系を含むランダム試験と指向性試験。EXOKAY は注入せず、書き込み DECERR は応答表の試験で実行。 |
| `axi4_matrix` | 88,312 | 28/31、8/20 | 書き込み・読み出し 217 組と応答表。通常の方向 × 応答 6 ビンすべてに到達。遅延の振り分けは対象外。 |
| `axi4_injection` | 5 | 14/31、8/20 | 読み書きの EXOKAY と異なる応答を含む読み出しの診断だけ。排他アクセスの達成には数えない。 |

応答表の試験では[計画](PLAN.ja.md)にある FIXED の長さ 2 通りと INCR の 5 通り、WRAP の長さ 4 通りの各開始位置を、1〜8 バイトの全 4 サイズで試します。独立したバイト単位の計算により全無効と飛び飛びのストローブ、書き込み済みフラグ、周囲のバイトを検査します。書き込みだけ DECERR にする範囲を 3 ビートの中央に置き、B が 1 回、全バイトが不変、隣の書き込みが成功することを確認します。読み出しは OKAY、SLVERR、DECERR、OKAY の各応答を照合します。ここで未到達の 3 ビンは EXOKAY とその方向別 2 ビンです。ランダム試験と指向性試験はどちらも必要です。遅延の検査はランダム試験で行います。
