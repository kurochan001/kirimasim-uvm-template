# kirimasim-uvm-template 開発の引き継ぎ

[English](HANDOFF.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

2026-12-19 · Claude Code と Codex 向け

## 現在地

リポジトリには[開発計画](docs/PLAN.ja.md)（版 0.9）があり、動かすものはまだありません。保守者は計画をまだ承認していません。[2026-12-19 の試行](docs/notes/probes-2026-12-19/README.ja.md)で、kirimasim 0.6.2 のリリースが、`bind` と SVA、DPI-C、カバレッジの出力、制約付きランダム、レジスタモデルを持つ最小の UVM 環境（UVM 2020.3.1）を動かせることを確かめました。計画 0.3 は 2026-12-19 のレビューを取り入れたもので、何を確かめ、どこに反映したかは[レビューの記録](docs/notes/review-2026-12-19.ja.md)にあります。計画 0.4 では文書（計画の 14.2 節）を加えました。各マイルストーンが、その分の文書を書きます。計画 0.5 は計画 0.4 のレビューを取り入れたものです。動かしたもの、読んだもの、M0 と M2 に残したことは[レビューの記録](docs/notes/review-2026-12-19-plan-0.4.ja.md)にあります。計画 0.6 では、検証計画を、いまの作り方に合わせて計画しました。Word の仕様書、Excel の検証項目表、AI アシスタントによる最初の下書きを、スクリプトで検査し、人が承認します（計画の 6 節）。計画 0.7 では、Word の仕様書のテンプレートと Excel の検証項目表のテンプレートを、それぞれ記入例付きで加えました。計画 0.8 では、戦略、完了の基準、リスク、スケジュールを持つ検証計画のブックを加え、同じように下書きし、検査します（計画の 5.2 節）。計画 0.9 では、AI アシスタントが下書きできるほかの作業と、その確かめ方、試す時期を挙げました（計画の 2.1 節）。

## 最初の作業

1. [AGENTS.md](AGENTS.ja.md) と[計画](docs/PLAN.ja.md)の全体を読みます。
2. 計画の 16 節の承認のうち、M0 に要るもの（ライセンス、kirimasim の版の方針、openpyxl）を、選択肢とおすすめを付けて日本語で保守者に聞きます。openpyxl は M1b でブックに使い、kirimasim-regress も依存しています。名前と公開範囲は決定済みです。答えがあるまで止まります。
3. 答えの後、M0（15 節）を進めます。
   - AGENTS.md と計画の 3 節から、CONTRIBUTING.md とその日本語版を作る。
   - `tools.lock.json` に 13.1 節の版を、1 つずつ確かめて書く。kirimasim のリリースとアーカイブの SHA-256、UVM 2020.3.2 のアーカイブと SHA-256、ほかのツールのコミット。
   - `scripts/dv.py` の `doctor` と `fetch-uvm`。`fetch-uvm` は UVM 2020.3.2 を Accellera の公式の配布元から取得し、SHA-256 を確かめ、`third_party/uvm/2020.3.2/` に展開する（コミットしない）。スクリプトは新しく書き、kirimasim-uvm-tests の `tools/fetch_uvm.py` は写さない。`fetch-uvm --archive <ファイル>` は、利用者が取得したアーカイブを受け取り、同じ SHA-256 を確かめる。accellera.org に接続できないときは、止まって保守者にアーカイブを頼む。別の UVM のリリースで代用しない。
   - `scripts/verdict.py`（計画の 10 節）：合格の基準のただ 1 つの実装。レビューの 2 つの模擬のログを含む単体試験を付ける。
   - `tools/local_ci.py`：`tools/check_docs.py` による文書の検査（リンク、`X.md` ごとに `X.ja.md` があること、用語集へのリンク、`<!-- run -->` を付けたコードブロックの実行）、ソースファイルのライセンスの行、Python の単体試験、kirimasim があるときの短いテスト。
   - 14.2 節の最初の文書を、それぞれ日本語版と一緒に作る。`docs/README.md`（文書の案内）、`docs/manual/USER_MANUAL.md` の準備の部分、`docs/GLOSSARY.md`、`docs/FAQ.md`。
   - `.github/workflows/ci.yml`：ubuntu-24.04 で、kirimasim の `setup/` のアクションでリリースを入れる。`kurochan001/kirimasim/setup@v0.6.2` と `version: 0.6.2` で固定する（13.2 節）。
   - 15 節の M0 の行にある直しを入れて、3 つの試行を UVM 2020.3.2 でやり直す。レジスタの試行はリセットの解除を待ち、操作ごとにステータスを確かめ、X を見つけ、3 つの故障のある DUT で動かす。乱数の試行は bin ごとの件数を出す。オープン配列の DPI-C をソースと保存 SIR で比べる。2 つのテストを `+UVM_TESTNAME` で選ぶことを、`--uvm-dpi` と `UVM_NO_DPI` の両方で試し、どちらを既定にすべきかを報告する（7.8 節）。小さな試しのブロックで UNR の入力の形と `scan` を確かめる。結果を `docs/notes/m0-probes.md` とその日本語版に書く。
4. M0 の終わりを報告して止まります。

## ツールの入手先

- kirimasim：0.6.2 のリリースアーカイブ（Linux x86-64 は glibc 2.38 以降、macOS arm64）。kirimasim の USER_MANUAL の「Build and version」と「Use a release in CI」を見ます。`--tier=native` には C++20 のコンパイラが要ります。
- UVM 2020.3.2：Accellera の公式の配布元。SHA-256 は kirimasim-uvm-tests の `third_party/uvm.lock` に記録されています。アーカイブをその値と比べ、値の出どころを記録します。
- kirimasim-regress、kirimasim-unr、kirimasim-formal、kirimasim-formal-native：このリポジトリの外に、`tools.lock.json` のコミットで clone し、各 README に従います。kirimasim-unr は M0（小さな試しのブロックでの `scan`）、2 つの検査器は M2 の実験、kirimasim-regress は M4 から使います。
- M1 では、Word のファイルの最初の版を保守者が Word で開いて保存します。仕様書を手で編集するための Word か LibreOffice と、M1b と M1c の試行（計画の 6.5 節と 5.2 節）のための AI アシスタントを使います。どちらも、その材料、空のブック、プロンプトだけを見せた新しいセッションで行います。後のマイルストーンでも、2.1 節のほかの作業を同じように試し、`docs/ai/TRIALS.md` に記録します。リポジトリのどこからも AI のサービスは呼びません。
- 固定したタグの kirimasim のソース（このリポジトリの外に clone）：`tools/merge_coverage.py` はリリースのアーカイブに入っていません。

## 保守者への質問

計画の 16 節の承認です。そのうち、M0 より後に決めるものは次のとおりです。

- `--uvm-dpi` を既定にするか（M0 の比較の後）。
- フォーマル用のソースの形と、E1 のフォーマルの範囲（M2 の実験の後）。
- M1 の前に：計画の正本の形式、題材の仕様書の正本、Word のファイルの読み方、AI アシスタントの使い方、検証計画書とスケジュールの形（16 節）。
- 取り出しの試験のため、Word 自身で保存した小さなファイル（M1a）。
- どの新しい依存を認めるか（使う直前に 1 つずつ）。

## 未確認のこと

計画の 18 節に、未確認のことと、確かめ方と時期があります。確かめたら、このファイルも更新します。
