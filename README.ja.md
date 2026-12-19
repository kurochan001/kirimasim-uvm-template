# kirimasim-uvm-template

[English](README.md) · [開発計画](docs/PLAN.ja.md) · [引き継ぎ](HANDOFF.ja.md)

[![Status: planning](https://img.shields.io/badge/status-planning-875400)](docs/PLAN.ja.md)
[![License: Apache-2.0 WITH LLVM-exception](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue)](LICENSE)

kirimasim-uvm-template は、[kirimasim](https://github.com/kurochan001/kirimasim) シリーズのオープンソースのツールで動く UVM 検証環境のテンプレートになる予定です。新しい設計の検証を始めるときに、「Use this template」で複製して使います。

SoC のブロック検証の作業を、最初から最後まで扱います。

- Excel の検証計画書。シミュレーション、フォーマルの性質の検査、等価性の検査をどこに使うかを決める戦略、完了の基準、リスク、スケジュールを持ち、AI アシスタントで下書きして検査する
- Word の仕様書のテンプレートと、Excel の検証計画書（スケジュールを含む）と検証項目表のテンプレート（それぞれ記入例付き）
- Word の仕様書から、手で、または AI アシスタントで下書きし、仕様書の文に照らして検査し、レビューする Excel の検証項目表。要求をテスト、カバレッジ目標、アサーション、フォーマルの検査に結び付ける
- エージェント、レジスタモデル、C++ 参照モデルを使うスコアボード、機能カバレッジとコードカバレッジ、性能モニタを持つ UVM 環境
- 小さなブロックのフォーマル検査、反例の再生、カバレッジ未達の解析
- Excel の報告書を出す回帰と、サインオフの記録
- 多くの作業（計画、テスト、アサーション、ミュータント、失敗の解析、報告書）を下書きする AI アシスタント。下書きはスクリプトとツールで確かめ、人が承認する。プロンプトと試行の記録付き
- 文書：検証環境の説明、利用者マニュアル、検証環境を作るためのガイド、初心者向けの講座、FAQ、用語集

題材の設計は、多くの SoC にある種類のブロックである、コマンドキューを持つ小さな DMA エンジンです。

## 現状

計画段階です。[開発計画](docs/PLAN.ja.md)と[最初の試行](docs/notes/probes-2026-12-19/README.ja.md)の記録があり、動かすものはまだありません。計画は保守者の承認を待っています。Claude Code と Codex が、マイルストーンごとに実装します。

## ツール

| ツール | 役割 |
| --- | --- |
| [kirimasim](https://github.com/kurochan001/kirimasim) | SystemVerilog シミュレータ。UVM、DPI-C、アサーション、カバレッジ |
| [kirimasim-regress](https://github.com/kurochan001/kirimasim-regress) | 検証計画からの回帰と Excel の報告書 |
| [kirimasim-formal](https://github.com/kurochan001/kirimasim-formal)、[kirimasim-formal-native](https://github.com/kurochan001/kirimasim-formal-native) | アサーションとカバーの有界モデル検査 |
| [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr) | 未達のカバーの到達例と、検査した到達不能の証明 |
| [kirimasim-vscode](https://github.com/kurochan001/kirimasim-vscode) | 保存した結果を VS Code で見る |

Accellera UVM 2020.3.2 は、利用者が公式の配布元から取得します。このリポジトリには含めません。

## ライセンス

Apache License 2.0 with LLVM Exceptions（`Apache-2.0 WITH LLVM-exception`）。[LICENSE](LICENSE) を見てください。
