# 用語集

[English](GLOSSARY.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

このリポジトリの用語です。短い定義、使う場所、規格にあるものはその節を書きます。「計画」は[開発計画](PLAN.ja.md)のことです。見出しは英語版と同じにしています。

## 分野別の用語

| 分野 | 用語 |
| --- | --- |
| 計画 | [要求](#requirement)、[引用](#quote)、[検証項目](#verification-item)、[検証計画](#verification-plan)、[優先度](#priority)、[ブロック](#block)、[評価](#assessment)、[除外](#exclusion)、[サインオフ](#sign-off)、[妥当性確認](#validation) |
| テストベンチと UVM | [テストベンチ](#testbench)、[UVM](#uvm)、[エージェント](#agent)、[受動のエージェント](#passive-agent)、[ドライバ](#driver)、[シーケンサ](#sequencer)、[シーケンス](#sequence)、[仮想シーケンス](#virtual-sequence)、[アイテム](#item)、[モニタ](#monitor)、[解析ポート](#analysis-port)、[仮想インターフェース](#virtual-interface)、[フェーズ](#phase)、[異議](#objection)、[ファクトリ](#factory)、[スケルトン](#skeleton) |
| レジスタ | [レジスタモデル](#register-model)、[ミラー](#mirror)、[volatile](#volatile)、[アダプター](#adapter)、[プレディクタ](#predictor)、[PSLVERR](#pslverr)、[W1C](#w1c) |
| チェック | [スコアボード](#scoreboard)、[参照モデル](#reference-model)、[DPI-C](#dpi-c)、[オープン配列](#open-array)、[チェッカー](#checker)、[bind](#bind)、[SVA](#sva)、[アサーション](#assertion)、[プロパティ](#property)、[サンプル値](#sampled-value)、[空虚な合格](#vacuous-pass)、[X](#x) |
| 入力 | [入力](#stimulus)、[ダイレクトテスト](#directed-test)、[制約付きランダム](#constrained-random)、[制約](#constraint)、[シード](#seed)、[目標](#goal) |
| カバレッジ | [カバレッジ](#coverage)、[機能カバレッジ](#functional-coverage)、[コードカバレッジ](#code-coverage)、[カバーグループ](#covergroup)、[カバーポイント](#coverpoint)、[ビン](#bin)、[クロス](#cross)、[cover property](#cover-property)、[証跡](#evidence) |
| フォーマル | [フォーマル検証](#formal-verification)、[フォーマルの対象](#formal-target)、[仮定](#assumption)、[契約](#contract)、[包み](#wrapper)、[サンプル](#sample)、[有界の検査](#bounded-check)、[深さ](#depth)、[不変条件](#invariant)、[証明](#proof)、[反例](#counterexample)、[到達例](#witness)、[等価性の検査](#equivalence-check)、[マイター](#miter)、[再生](#replay)、[UNR](#unr) |
| 性能 | [性能モニタ](#performance-monitor)、[レイテンシ](#latency)、[スループット](#throughput)、[上限](#limit) |
| 実行 | [ビルド](#build)、[保存 SIR](#saved-sir)、[ティア](#tier)、[結果のファイル](#result-file)、[判定](#verdict)、[波形](#waveform)、[スモークテスト](#smoke-test)、[回帰](#regression)、[夜間回帰](#nightly-regression)、[マスターシード](#master-seed)、[ランナー](#runner)、[タグ](#tag)、[固定した版](#pinned-version)、[ミュータント](#mutant)、[実行の入口](#entry-point)、[終了値](#exit-code)、[実行しない](#not-run) |
| バス | [APB](#apb)、[ウェイトステート](#wait-state)、[AXI4](#axi4)、[ハンドシェイク](#handshake)、[送り手と受け手](#source-and-sink)、[バースト](#burst)、[ビート](#beat)、[ストローブ](#strobe)、[応答](#response)、[未完了](#outstanding)、[インターリーブ](#interleaving)、[バックプレッシャー](#back-pressure) |
| 題材の cmd_dma | [DUT](#dut)、[キュー](#queue)、[ドアベル](#doorbell)、[フェッチ](#fetch)、[完了エントリ](#completion-entry)、[フェーズビット](#phase-bit)、[調停](#arbitration)、[ホスト](#host) |

## 混同しやすい言葉

| 言葉 | 違い |
| --- | --- |
| 検証、[妥当性確認](#validation) | 設計が仕様書のとおりに動くか。仕様書が、人の必要とすることを書いているか |
| [アサーション](#assertion)、[仮定](#assumption)、[cover property](#cover-property) | 必ず成り立つべきこと。入力が守ること。一度は起きてほしいこと |
| [機能カバレッジ](#functional-coverage)、[コードカバレッジ](#code-coverage) | 人が名前を付けた場合。設計にある行。どちらにも、相手にしか見えないものがある |
| [モニタ](#monitor)、[チェッカー](#checker)、[スコアボード](#scoreboard) | 1 つのバスで起きたことを見る。規則をサイクルごとに確かめる。コマンド全体を、すべきことと比べる |
| [有界の検査](#bounded-check)、[証明](#proof) | 決めた深さまで成り立つ。いつまでも成り立つ |
| [仮定](#assumption)、[契約](#contract)、[不変条件](#invariant) | 検査が前提とするもの。ブロックが入力について置く仮定。ブロックが自分の状態について保つもの |
| [サンプル](#sample)、サイクル | 検査器が信号を見る瞬間。瞬間と瞬間の間の時間。2 サンプルの間は 1 サイクルになる |
| テストベンチ、[包み](#wrapper) | シミュレーションで、選んだ入力を与える。フォーマルの検査で、外側が与えうるすべての入力を許す |
| [反例](#counterexample)、[到達例](#witness) | 性質を破る入力。cover に届く入力 |
| [アイテム](#item)、[検証項目](#verification-item) | UVM のトランザクション。検証項目表の 1 行 |
| [フェーズ](#phase)、[フェーズビット](#phase-bit)、[APB](#apb) のフェーズ | UVM のシミュレーションの段階。完了エントリのビット。1 回のアクセスの 2 つのサイクル |
| [ミラー](#mirror)、設計の値 | モデルが思っている値。フリップフロップが持つ値 |
| [ドライバ](#driver)、ドライバソフトウェア | 1 つのバスを受け持つ UVM のコンポーネント。ホストのプログラムで、`cmd_dma_host` がその役をする |
| [結果のファイル](#result-file)、[判定](#verdict) | シミュレータが報告すること。すべての証跡からスクリプトが出す結論 |
| [ビルド](#build)、実行 | コンパイルは一度だけ。実行はテストとシードごと |
| [実行しない](#not-run)、不合格 | ツールがないため、何も判定していない。実行して問題を見つけた。どちらも合格ではない |
| [レイテンシ](#latency)、[スループット](#throughput) | 1 つの仕事にかかる時間。一定の時間にこなす仕事の量 |

## Adapter

アダプター。[レジスタモデル](#register-model)のアクセスをエージェントの[アイテム](#item)に変え、答えを元に戻すオブジェクト。ここでは `tb/agents/apb/` の `apb_reg_adapter`。IEEE 1800.2。

## Agent

エージェント。1 つのバスを受け持つ [UVM](#uvm) のコンポーネントで、[ドライバ](#driver)、シーケンサ、[モニタ](#monitor)と、その設定からなる。受動のエージェントは、モニタを持ち、ドライバを持たない。計画の 7.2 節で使う。

## Analysis port

解析ポート。UVM のコンポーネントが、つながっている全員にアイテムを渡すポート。相手が誰かは知らない。[モニタ](#monitor)が `ap.write(item)` を呼ぶ。TLM ポート（transaction level modeling）の 1 つ。[講座の第 3 章](learn/03-uvm-blocks.ja.md#ポート)で説明する。IEEE 1800.2。

## APB

レジスタのための、Arm の単純なバス。1 回の転送で 1 ワードを、セットアップとアクセスの 2 つのフェーズで送る。バーストはない。題材は APB4 を使い、相手の役は `apb_agent`。

## Arbitration

調停。同じものを何人かが求めるとき、次が誰かを選ぶこと。cmd_dma は投入[キュー](#queue)の中から、ラウンドロビンか重み付きラウンドロビンで選ぶ（[例](dut/overview.ja.md#次のキューの選び方)）。

## Assertion

アサーション。必ず成り立つべきことの文。シミュレータがクロックのエッジごとに確かめ、破れると実行は不合格になる。ここではラベルを `ap_` で始める。書くための言語が [SVA](#sva)。IEEE 1800-2023 の 16.14.1 節。

## Assessment

評価。`dv.py assess` がすること。[ブロック](#block)ごとの事実を集め、手段の候補を挙げる。何も決めない。計画の 5.1 節で使う（[規則](strategy/assessment-rules.ja.md)）。

## Assumption

仮定。ブロックの入力がどう動くかの文。フォーマルの検査はそれを前提とし、シミュレーションはアサーションと同じように確かめる。厳しすぎる仮定はバグを隠す。ここではラベルを `am_` で始める。IEEE 1800-2023 の 16.14.2 節。

## AXI4

メモリのための、Arm のバス。5 つのチャネルがあり、それぞれに[ハンドシェイク](#handshake)がある。データは ID の付いた[バースト](#burst)で送る。題材はデータ 64 ビット、アドレス 32 ビットで、相手の役は `axi4_mem_agent`。

## Back-pressure

バックプレッシャー。受け手が READY を 0 にして、送り手を待たせること。メモリの設定 `ar_stall`、`aw_stall`、`w_stall` で作り、テスト `t_backpressure` で使う。

## Beat

ビート。[バースト](#burst)の中の、1 回の[ハンドシェイク](#handshake)で送るデータ。データが 64 ビットなら 8 バイト。

## Bin

[covergroup](#covergroup) の計数器。ある値や値の組み合わせが何回現れたかを数える。起こりえないものは `ignore_bins` で除く。計画の 7.5 節のカバレッジで使う。IEEE 1800-2023 の 19.5 節。

## bind

モジュールのソースを変えずに、チェッカーなどのインスタンスをその中に置く SystemVerilog の文。計画の 7.4 節のチェッカーで使う。IEEE 1800-2023 の 23.11 節。

## Block

ブロック。[blocks.toml](strategy/blocks.toml) に自分の行を持つ、設計の一部。ソース、最上位のモジュール、クロック、リセットを書く。[評価](#assessment)と計画の戦略には、ブロックごとに 1 行ある。

## Bounded check

有界の検査。決めたクロック数（深さ）までのすべての動きを調べるフォーマルの検査。それより先については何も言えないので、証明ではない。計画の 8 節で使う。

## Build

ビルド。一度コンパイルして保存したテストベンチ。実行は、それを読み込むだけで済む。一覧は `tb/sim.toml`、置き場所は `work/build/`。ソース、オプション、ツールが変わると作り直す。[保存 SIR](#saved-sir) も参照。

## Burst

バースト。1 つのアドレスに続く、いくつかの[ビート](#beat)。cmd_dma は 1 から 16 ビートを使う。AXI4 のバーストは 4096 バイトの倍数をまたがない（[例](dut/overview.ja.md#転送の分け方)）。

## Checker

チェッカー。設計についてのアサーションと cover を入れ、[bind](#bind) で取り付けるモジュール。題材のものは `tb/sva/` にある。普通のモジュールで、言語の構文 `checker` ではない。

## Code coverage

コードカバレッジ。設計のどの行と分岐が実行され、どのビットが変化したかの計測。結果が正しかったかは分からない。計画の 7.5 節で使う。kirimasim では `--code-coverage` で書き出す。

## Completion entry

完了エントリ。cmd_dma がコマンドごとに完了[キュー](#queue)に書く 16 バイト。ステータス、コマンドの ID、CRC、[フェーズビット](#phase-bit)が入る。仕様書の 5.7 節。

## Constrained random

制約付きランダム。制約が許す値の中から、ソルバーがランダムに選ぶ入力。シーケンスと、試行 `randomize` で使う。IEEE 1800-2023 の 18 節。

## Constraint

制約。ランダムな値が満たすべき条件。`dist` は一部の値に重みを付け、`soft` の制約はほかの制約に譲る。[講座の第 7 章](learn/07-random.ja.md)で説明する。IEEE 1800-2023 の 18.5 節。

## Contract

契約。ブロックが入力について置く[仮定](#assumption)。満杯の FIFO に push しない、のような、まわりのブロックに求めることである。ブロックを単独で調べるときは、これを前提とする。別のブロックの中では、アサーションとして検査する（[手引き](guide/formal-tools.ja.md#中に別のブロックを持つブロック)）。

## Counterexample

反例。性質を破る入力の列で、フォーマルの検査が見つける。計画の 8.3 節で使う。

## Cover property

書いた動きが何回起きたかを数える文。一度も起きなかったカバーは、テストが足りないのか、起こりえないのかを調べる対象になる。チェッカーと [UNR](#unr) で使う。IEEE 1800-2023 の 16.14.3 節。

## Coverage

カバレッジ。テストがまだしていないことは何か、という問いへの答え。[機能カバレッジ](#functional-coverage)と[コードカバレッジ](#code-coverage)がある。設計が正しいとは言わない。[講座の第 8 章](learn/08-coverage.ja.md)で説明する。

## Covergroup

テストで出したい値や組み合わせを書いたもの。[bin](#bin) ごとに数える。計画の 7.5 節で使う。IEEE 1800-2023 の 19.3 節。

## Coverpoint

カバーポイント。[カバーグループ](#covergroup)が見る 1 つの値。[ビン](#bin)に分ける。報告の `cp_len[4]` は、カバーポイント `cp_len` の 5 番目のビン。IEEE 1800-2023 の 19.5 節。

## Cross

クロス。2 つ以上の[カバーポイント](#coverpoint)の組み合わせ。組み合わせごとにビンがある。起こりえない組み合わせは除く。IEEE 1800-2023 の 19.6 節。

## Depth

深さ。[有界の検査](#bounded-check)が調べるクロックのサンプルの数。結果が言えるのは、そこまで。

## Directed test

ダイレクトテスト。値を人が決めたテスト。[制約付きランダム](#constrained-random)ではめったに出ない場合、たとえば 4096 に 1 つの値に届かせる。

## Doorbell

ドアベル。新しいコマンドや空いたエントリを知らせるために、ソフトウェアがインデックスを書くレジスタ。読み出しても値は返らない。題材では SQ_TAIL と CQ_HEAD。

## DPI-C

SystemVerilog と C・C++ の関数が互いに呼び出すためのインタフェース。参照モデルで使う。IEEE 1800-2023 の 35 節。

## Driver

ドライバ。トランザクションをバスの信号に変える UVM のコンポーネント。駆動するエージェントすべてで使う。IEEE 1800.2。

## DUT

検証の対象になる設計（design under test）。題材は `cmd_dma`（計画の 4 節）。

## Entry point

実行の入口。どの作業もここから始める 1 つのコマンド [scripts/dv.py](../scripts/dv.py)。コマンド行を読み、仕事をするスクリプトを呼ぶ。[dv.py の手引き](guide/dv-py.ja.md)が説明する。計画の 12 節で使う。

## Equivalence check

等価性の検査。2 つの実装が、同じ入力に同じ出力を返すことを調べるフォーマルの検査。CRC の 2 つの形で使う（計画の 8.2 節）。

## Evidence

証跡。1 つのテストでは示せない項目を示すもの。すべての実行で破れなかったアサーション、成立した cover、すべてのビンに届いたカバーグループ。シミュレーションの後に `regress/runners/evidence.py` が判定する（[リファレンス](manual/REFERENCE.ja.md#項目の証跡)）。

## Exclusion

除外。起こりえないので数えないことにした、カバレッジの点。仕様書の文か証明と、人の承認が要る。届きにくいことは理由にならない。

## Exit code

終了値。コマンドが終わるときの数。`dv.py` では、0 完了、1 問題あり、2 コマンド行の誤り、3 一部を[実行しない](#not-run)、4 調べるものがない。CI と `tools/local_ci.py` がこれを読む。それぞれがどこから来るかは [dv.py の手引き](guide/dv-py.ja.md#終了値)にある。

## Factory

ファクトリ。オブジェクトを作る UVM の仕組み。頼まれたクラスの代わりに別のクラスを渡すよう、テストから伝えられる。[講座の第 3 章](learn/03-uvm-blocks.ja.md#設定とファクトリ)で説明する。IEEE 1800.2。

## Fetch

フェッチ。cmd_dma が投入[キュー](#queue)からコマンドを 1 つ読み出す[バースト](#burst)。仕様書の 5.3 節。

## Formal target

フォーマルの対象。[blocks.toml](strategy/blocks.toml) にキー `formal` があるブロックか、比べる 2 つのモジュールの組。`dv.py formal` はすべてを、`--block` があればそれだけを調べる。

## Formal verification

フォーマル検証。テストがたまたま試した入力だけでなく、許される入力のすべてを、決めた深さまで、または制限なしに調べる検査。ここでは、性質の[有界の検査](#bounded-check)、[等価性の検査](#equivalence-check)、[UNR](#unr)。計画の 8 節と 9 節で使う。

## Functional coverage

機能カバレッジ。人が名前を付けた場合が何回起きたか。[カバーグループ](#covergroup)と [cover property](#cover-property) で数える。誰も名前を付けなかった場合は入らない。計画の 7.5 節で使う。

## Goal

目標。テストが始めに名前を挙げ、必ず届かなければならない場合。クラス `tb_goals` で扱う。届かない目標があると、`GOAL_OPEN` で不合格になる。検証項目表の列 To cover がもと。

## Handshake

ハンドシェイク。VALID と READY がどちらも 1 であるクロックのエッジ。バスが何かを送るのは、このときだけ。VALID は、一度 1 になるとハンドシェイクまで 1 のまま。

## Host

ホスト。ドライバソフトウェアの役をするコンポーネント `cmd_dma_host`。コマンドをメモリに書き、[ドアベル](#doorbell)を鳴らし、[完了エントリ](#completion-entry)を受け取る。

## Interleaving

インターリーブ。ID の違う 2 つの[バースト](#burst)の読み出しデータが、ビートごとに混ざること。AXI4 で許されている。メモリの設定 `interleave` で作る。

## Invariant

不変条件。ブロックの状態についての文で、リセットの次に成り立ち、どのサイクルでも保たれるもの。それに合うどの状態からでも始めるフォーマルの検査は、2 サンプルで足りる（[手引き](guide/formal-tools.ja.md#健全な状態から始める)）。

## Item

アイテム。1 つのトランザクションを表す UVM のオブジェクト。たとえば APB の 1 回の読み出し。クラスは `uvm_sequence_item` から作る。[検証項目](#verification-item)（verification item）とは別のもの。IEEE 1800.2。

## Latency

レイテンシ。要求から結果までの時間。ここではサイクルで数える。コマンドでは、[ドアベル](#doorbell)から[完了エントリ](#completion-entry)の応答まで。

## Limit

上限、下限。測った値に許される最大または最小の値。cmd_dma の上限は、仕様書の 7.2 節と、検証項目表の「測定値」の列にある。7.1 節の条件のもとでだけ成り立つ。

## Master seed

マスターシード。[回帰](#regression)が、すべてのジョブの[シード](#seed)を引く元になる 1 つの数。同じマスターシードを `dv.py regress --master-seed` に渡すと、一晩の回帰をそのまま繰り返せる。

## Mirror

ミラー。設計が持っていると[レジスタモデル](#register-model)が思っている値。モデルに伝わったアクセスで変わり、ハードウェアがレジスタを変えても変わらない。[講座の第 4 章](learn/04-register-model.ja.md)で説明する。

## Miter

マイター。2 つの実装に同じ入力を与え、出力を比べる回路。[等価性の検査](#equivalence-check)は、この比較が決して破れないことを示す。計画の 8.2 節で使う。

## Monitor

モニタ。バスを見て、見たものをトランザクションとして伝える UVM のコンポーネント。信号は駆動しない。すべてのエージェントで使う。IEEE 1800.2。

## Mutant

ミュータント。わざと故障を 1 つ入れた設計の写し。その故障を見つけるはずのテストや性質を確かめるために使う。計画の 7.7 節で使う。M0 の試行の故障のある設計も目的は同じ。

## Nightly regression

夜間回帰。毎晩、新しい[シード](#seed)で動かす[回帰](#regression)。まだどの実行も試していない場合を試すためのもの。ここでは `dv.py regress --tag nightly`。

## Not run

実行しない。ツールがないため、コマンドやチェックの一部が走らなかったこと。`dv.py` はそのとき[終了値](#exit-code) 3 で終わり、`tools/local_ci.py` は `PART` と表示する。合格ではないので、報告には何を実行しなかったかを書く。

## Objection

異議。run フェーズをまだ終わらせないよう、UVM のコンポーネントが伝える仕組み。テストは仕事の前に上げ、後で下ろす。ないと、テストは時刻 0 で終わる。IEEE 1800.2。

## Open array

オープン配列。`input byte data[]` のように、大きさを決めない [DPI-C](#dpi-c) 関数の引数。C の側は範囲を問い合わせる。kirimasim は固定長の配列を受け付け、0.7.2 からは動的配列とキューも受け付ける。スライスは受け付けない（[ツールの不足](notes/tool-gaps.ja.md)）。IEEE 1800-2023 の 35.5.6.1 節。

## Outstanding

未完了。始まって、まだ終わっていない[バースト](#burst)のこと。cmd_dma の未完了の読み出しは 4 つまで、書き込みは 2 つまで。正確なサイクルは仕様書の 2.3 節。

## Passive agent

受動のエージェント。バスを見るだけで、何も駆動しない[エージェント](#agent)。設定は `UVM_PASSIVE`。`irq_agent` はいつも受動。

## Performance monitor

性能モニタ。正しいかどうかではなく、いつ起きたかを記録する[モニタ](#monitor)。`cmd_dma_perf_monitor` は、測った値を `perf.json` に書く。

## Phase

フェーズ。UVM がすべてのコンポーネントで、決まった順番に呼ぶ関数やタスク。build、connect、run、report と、その間のもの。[講座の第 3 章](learn/03-uvm-blocks.ja.md#コンポーネントとフェーズ)で説明する。IEEE 1800.2。

## Phase bit

フェーズビット。[完了エントリ](#completion-entry)の中の、キューを 1 周するたびに反転するビット。ソフトウェアは、これで新しいエントリと前の周のエントリを見分ける（[図](dut/overview.ja.md#キュー)）。

## Pinned version

固定した版。[tools.lock.json](../tools.lock.json) に書いたツールの版。結果はその版で記録し、違いがあれば `dv.py doctor` が報告する。計画の 13 節で使う。

## Predictor

プレディクタ。モニタがバスで見たものから[ミラー](#mirror)を直す、UVM のコンポーネント。cmd_dma のものは、拒否されたアクセスの後ではミラーを変えない。IEEE 1800.2。

## Priority

優先度。検証項目表での、仕事の順番。`1` は最初の回帰に要るもの、`2` はサインオフに要るもの、`3` はあるとよいもの。

## Proof

証明。何サイクルでも成り立つ、フォーマルの結果。[有界の検査](#bounded-check)が証明になるのは、特別な場合だけ。状態のない回路や、[不変条件](#invariant)に合うすべての状態から始め、その不変条件も示す検査がそうである。

## Property

プロパティ（性質）。クロックをまたいだ、信号についての文。それをどう使うかを、`assert`、`assume`、`cover` が決める。IEEE 1800-2023 の 16.12 節。

## PSLVERR

APB バスで、応答する側がアクセスの失敗を知らせる信号。`apb_agent` と、試行 `registers` で使う。

## Queue

キュー。ここでは、メモリの中でエントリが輪になったもの。ヘッドとテイルを持つ。投入キュー（SQ）にはソフトウェアがコマンドを、完了キュー（CQ）にはエンジンが結果を入れる（[図](dut/overview.ja.md#キュー)）。SystemVerilog のキュー `int q[$]` とは別のもの。

## Quote

引用。`requirements` の行に入れる、仕様書の文そのまま。スクリプトが比べるので、作り出された要求と、変わった文が見つかる。[検証項目表](guide/vplan.ja.md)で使う。

## Reference model

参照モデル。設計がすることのもう 1 つの記述で、期待する結果を出す。cmd_dma のものは C++ で `tb/refmodel/` に書き、[DPI-C](#dpi-c) で呼ぶ。計画の 7.4 節で使う。

## Register model

レジスタモデル。設計のレジスタを、アドレス、フィールド、期待する値とともに表す UVM のオブジェクト。RAL とも呼ぶ。計画の 7.3 節で使う。IEEE 1800.2。

## Regression

回帰。多くのテストを多くのシードで動かし、結果を 1 つの報告にまとめること。計画の 10 節で使う。

## Replay

再生。[反例](#counterexample)や[到達例](#witness)の入力で動かすシミュレーション。フォーマルのツールが言ったことが、kirimasim でも同じサンプルで起きなければならない。計画の 8.3 節で使う。

## Requirement

要求。仕様書が求める動作 1 つ。シート `requirements` の 1 行で、[引用](#quote)を付ける。どの要求にも、[検証項目](#verification-item)が 1 つ以上要る。

## Response

応答。バーストへの AXI4 の答え。OKAY と EXOKAY は成功、SLVERR と DECERR はエラー。メモリの `answer()` で、アドレスの範囲ごとに決める。

## Result file

結果のファイル。kirimasim が `--result` で書く JSON のファイル。実行の終わり方、終了値、エラーの件数が入る。`scripts/verdict.py` が読む。

## Runner

ランナー。kirimasim-regress がジョブごとに起動するスクリプト。`regress/runners/sim.py` は 1 つのテストを 1 つのシードで動かし、`evidence.py` は[証跡](#evidence)を判定する。

## Sample

サンプル。フォーマルの検査器が、クロックの立ち上がりの直前に、すべての信号を 1 回見ること。最初の番号は 0。サンプルの数が、検査の[深さ](#depth)になる。

## Sampled value

サンプル値。クロックのエッジの直前の、信号の値。アサーションはこの値を見るので、あるエッジで起きた変化は次のエッジで見える。IEEE 1800-2023 の 16.5 節。

## Saved SIR

保存 SIR。kirimasim の中間表現にした設計。`--dump-sir=1` で保存し、`--load-sir` で動かす。ソースを読み直す時間を省ける。

## Scoreboard

スコアボード。設計がしたことを、するはずだったことと比べるコンポーネント。計画の 7.4 節で使う。IEEE 1800.2。

## Seed

シード。ランダムな選択の出発点になる数。ソースとツールが同じなら、同じシードで同じ実行になる。kirimasim では `--seed` で渡す。

## Sequence

シーケンス。[アイテム](#item)を 1 つずつ作る UVM のオブジェクト。何を起こすかを書き、信号の動き方は書かない。cmd_dma のものは `tb/seq/` にある。SVA にもシーケンスがあり、そちらは時間にわたる信号の動きを書く。IEEE 1800.2。

## Sequencer

シーケンサ。[シーケンス](#sequence)と[ドライバ](#driver)の間に立つ、UVM のコンポーネント。次にどのアイテムを渡すかを決める。IEEE 1800.2。

## Sign-off

サインオフ。検証が終わったという決定。計画で先に決めた基準に照らして、人が決める。残っているものは `dv.py vplan check --signoff` が見つける。人が判断するための[記録](signoff/README.ja.md)は `dv.py signoff` が書く。

## Skeleton

スケルトン。`scripts/new_agent.py` が新しいバスのために書く、[エージェント](#agent)のファイル一式。`valid` と `ready` の[ハンドシェイク](#handshake)用で、そのままで動く。`CHANGE` のある行に、自分用に変えるところが書いてある（[ユーザーマニュアル](manual/USER_MANUAL.ja.md#新しいバスのエージェントを始める)）。

## Smoke test

スモークテスト。そもそも動くかどうかを見る短いテスト。最初に動かすのは `t_smoke` で、タグ `smoke` には 7 つある。

## Source and sink

送り手と受け手。[ハンドシェイク](#handshake)の両側。送り手は valid とデータを、受け手は ready を出す。[スケルトン](#skeleton)のエージェントは、どちらの役もできる。

## Stimulus

入力（スティミュラス）。テストベンチが設計の入力に与えるもの。[ダイレクトテスト](#directed-test)と[制約付きランダム](#constrained-random)で作る。

## Strobe

ストローブ。書き込みの 1 バイトが有効かどうかを示すビット。8 バイトのバスで 5 バイトを書くとき、5 個が 1 になる。AXI4 では WSTRB、APB では PSTRB。[スコアボード](#scoreboard)が確かめる。

## SVA

SystemVerilog のアサーション。クロックをまたいで成り立つべきことを書く文。チェッカーとフォーマルの検査で使う。IEEE 1800-2023 の 16 節。

## Tag

タグ。テストをグループに入れる、検証項目表の言葉。`dv.py regress --tag smoke` は、そのグループのテストを動かす。

## Testbench

テストベンチ。設計を囲み、入力を動かして出力を見るプログラム。ここでは `tb/tb_top.sv` のモジュールと、`tb/` の UVM のクラス（[図](guide/environment.ja.md#部品)）。

## Throughput

スループット。一定の時間にこなす仕事の量。ここでは busy の 1 サイクルあたりのバイト数。cmd_dma では、バスの幅の 8 が最大。

## Tier

ティア。kirimasim が設計を動かす方法。ここで既定の仮想マシン（VM）と、`--tier=native` で使う、コンパイルした C++ がある（[FAQ](FAQ.ja.md#--tiernative-のほうが速いですか)）。

## UNR

到達不能性の解析。どのテストも到達しなかったカバレッジの点を、到達できるもの、到達できないと証明したもの、決まらないものに分ける。計画の 9 節で、kirimasim-unr を使って行う。

## UVM

Universal Verification Methodology。環境の土台になる、SystemVerilog のクラスのライブラリ。テンプレートは Accellera UVM 2020.3.2 を使う。IEEE 1800.2。

## Vacuous pass

空虚な合格。条件が一度も成り立たず、何も確かめていないアサーションの合格。アサーションに添えた [cover property](#cover-property) で分かる。

## Validation

妥当性確認。仕様書が、使う人の必要とすることを書いているか、という問い。[検証](learn/01-verification.ja.md#なぜ要るのか)の問いは別で、設計が仕様書のとおりに動くか、である。

## Verdict

判定。1 回の実行の合否と、その理由。決めるのは `scripts/verdict.py` だけ（[ユーザーマニュアル](manual/USER_MANUAL.ja.md#実行を判定する)）。

## Verification item

検証項目。検証項目表の 1 行。何を、どの要求のために、どの手段で確かめ、何が合否を分けるかを書く。計画の 6 節で使う（[手引き](guide/vplan.ja.md)）。

## Verification plan

検証計画。どの手段で、誰が、いつまでに確かめ、最後に何に達するかを書いたブック。何を確かめるかを書いた検証項目表と対になる。計画の 5.2 節で使う。

## Virtual interface

仮想インターフェース。SystemVerilog のインターフェースのインスタンスを指す変数。テストベンチのクラスは、これを通して信号に触れる。各[エージェント](#agent)の設定で使う。IEEE 1800-2023 の 25.9 節。

## Virtual sequence

仮想シーケンス。特定のバスのアイテムを作るのではなく、ホスト、レジスタモデル、設定を合わせて使い、シナリオ全体を書く[シーケンス](#sequence)。cmd_dma のどのテストも、これを 1 つ動かす。

## Volatile

volatile。状態のビットのように、ハードウェアが自分で変えるレジスタのフィールドのこと。その[ミラー](#mirror)は、最後のアクセスの記憶にすぎない。

## W1C

Write 1 to clear（1 を書くと 0 になる）。ハードウェアが 1 にする状態ビットの、アクセスの種類。ソフトウェアが 1 を書くと 0 になり、0 を書いても変わらない。書き込みと同じサイクルにハードウェアが 1 にすると、1 のまま残る。ほかに RW（読み書き）、RO（読み出しだけ）、WO（書き込みだけ）がある。

## Wait state

ウェイトステート。APB のコンプリータが PREADY を 0 にして、リクエスタを待たせるサイクル。cmd_dma にはない。上限は設定 `max_wait_states`。

## Waveform

波形。時間に沿った信号の記録。`--waves` を付けると、FST 形式の `waves.fst` を書き、ビューアで見る。`dv.py regress --wave-rerun` は、不合格のジョブごとに書く。VCD は、同じもののための古い形式。

## Witness

到達例。カバーに到達する入力の列。[反例](#counterexample)と対になる。計画の 9 節で使う。

## Wrapper

包み。[フォーマルの対象](#formal-target)を囲むモジュール。バスマスターやメモリなど、外側のモデルと、ポートのプロパティを持つ。blocks.toml の `formal_wrapper` に書く。フォーマルの検査器だけが使う（[手引き](guide/formal-tools.ja.md#外側のモデル)）。

## X

4 値の論理の不定値。2 値の型に変換すると 0 になるので、モニタは先に X を調べる。IEEE 1800-2023 の 6.3.1 節。
