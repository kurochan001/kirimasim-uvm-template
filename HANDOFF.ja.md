# kirimasim-uvm-template 開発の引き継ぎ

[English](HANDOFF.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

2026-12-19 · Claude Code と Codex 向け

## 現在地

保守者は 2026-12-19 に計画 0.9 を承認し、[計画](docs/PLAN.ja.md)の 16 節のすべての行でおすすめを選びました。計画 0.10 にこれを記録しています。

M0 は終わりました。決まり（[CONTRIBUTING.ja.md](CONTRIBUTING.ja.md)）、[tools.lock.json](tools.lock.json)、`scripts/dv.py`（`doctor` と `fetch-uvm`）、`scripts/verdict.py`、`scripts/toolchain.py`、`tools/check_docs.py`、`tools/local_ci.py`、CI のワークフロー、単体試験、最初の文書（[案内](docs/README.ja.md)）、[M0 の試行](docs/notes/m0-probes.ja.md)があります。検査と試行は、UVM 2020.3.2 を使って、macOS arm64 と ubuntu-24.04 の [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50440874326) で通ります。macOS では、オープン配列の試行に、ソースからビルドした kirimasim が要ります（G2）。

保守者は 2026-12-19 に、M1a に進むよう言いました。

[ツールの不足](docs/notes/tool-gaps.ja.md)が 2 つ見つかりました。kirimasim 0.6.2 は DPI-C の動的配列とキューを拒否します（G1）。macOS 用アーカイブは `svdpi.h` の関数を公開していません（G2）。

## 最初の作業

1. [AGENTS.md](AGENTS.ja.md) と[計画](docs/PLAN.ja.md)の全体を読みます。
2. M1a（計画の 15 節）を進めます。
   - Word の仕様書のテンプレートとその日本語版を作る。そこから、計画の 4.5 節の決定を入れた cmd_dma の仕様書を、英語と日本語で作る。最初の版は `tests/` の小さな書き出し部で作る。
   - レジスタの記述と `scripts/gen_regs.py`。
   - `dv.py vplan extract` とその試験。
   - ブロック評価の設計。ブロックの一覧、`assess.json` のスキーマ、最初の規則。
   - `docs/guide/building.md` の最初の部分と、その日本語版。
3. Word のファイルができたら止まります。保守者が Word で開いて保存し、仕様を承認します。

## ツールの入手先

- kirimasim：0.6.2 のリリースアーカイブ（Linux x86-64 は glibc 2.38 以降、macOS arm64）。kirimasim の USER_MANUAL の「Build and version」と「Use a release in CI」を見ます。`--tier=native` には C++20 のコンパイラが要ります。
- UVM 2020.3.2：Accellera の公式の配布元。SHA-256 は kirimasim-uvm-tests の `third_party/uvm.lock` に記録されています。アーカイブをその値と比べ、値の出どころを記録します。
- kirimasim-regress、kirimasim-unr、kirimasim-formal、kirimasim-formal-native：このリポジトリの外に、`tools.lock.json` のコミットで clone し、各 README に従います。kirimasim-unr は M0（小さな試しのブロックでの `scan`）、2 つの検査器は M2 の実験、kirimasim-regress は M4 から使います。
- M1 では、Word のファイルの最初の版を保守者が Word で開いて保存します。仕様書を手で編集するための Word か LibreOffice と、M1b と M1c の試行（計画の 6.5 節と 5.2 節）のための AI アシスタントを使います。どちらも、その材料、空のブック、プロンプトだけを見せた新しいセッションで行います。後のマイルストーンでも、2.1 節のほかの作業を同じように試し、`docs/ai/TRIALS.md` に記録します。リポジトリのどこからも AI のサービスは呼びません。
- 固定したタグの kirimasim のソース（このリポジトリの外に clone）：`tools/merge_coverage.py` はリリースのアーカイブに入っていません。

## 保守者への質問

- 固定する kirimasim を、0.6.2 から、2026-12-19 に出た 0.7.0 に上げるか。0.7.0 のリリースノートに、G1 と G2 の修正はありません。
- M2 の実験でおすすめを確かめられなかったときの、フォーマル用のソースの形。E1 のフォーマルの範囲。
- cmd_dma の仕様（M1a の終わり）。
- 取り出しの試験のため、Word 自身で保存した小さなファイル（M1a）。
- どの新しい依存を認めるか（使う直前に 1 つずつ）。

## 未確認のこと

計画の 18 節に、未確認のことと、確かめ方と時期があります。確かめたら、このファイルも更新します。
