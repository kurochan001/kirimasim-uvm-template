# kirimasim-uvm-template が認めているオープンソースツールと用途

[English](OPEN_SOURCE_TOOLS.md) · [README](../README.ja.md) · [AI 開発方針](../AI_POLICY.ja.md)

同梱の例題を仕様と独立した検査に照らして確認します。生成した案件の要求は案件ごとに確認します。評価セッションには非公開の変異と正解を渡しません。

表では最低要件（≥）、固定版、動作確認例を区別します。ツールは記載した用途に限って使います。

| ツール | 認められている用途 | 利用条件と制限 | 根拠 |
| --- | --- | --- | --- |
| kirimasim、Accellera UVM、Kirima UVM | UVM テストを実行し、波形を調べます。 | シミュレータの版、ライブラリ、モード、シードを記録します。スコアボードは RTL から独立に検査します。 | [手引き](manual/USER_MANUAL.ja.md) · [local_ci.py](../tools/local_ci.py) |
| kirimasim-regress、openpyxl | 計画を検査し、ブックに基づく回帰試験を実行します。 | 元の試行を残します。スモークテストは表計算用パッケージを使わずに実行できます。 | [README](../README.ja.md) · [手引き](manual/USER_MANUAL.ja.md) |
| kirimasim-formal、kirimasim-formal-native、kirimasim-unr | プロパティ検査、反例再生、カバレッジの未達調査に使います。 | ブロック、深さ、仮定を示し、テストに追加する前に入力列を設計上で確認します。 | [formal.yml](../.github/workflows/formal.yml) · [README](../README.ja.md) |
| Python ≥ 3.12、unittest、Surfer | ローカル検査と波形表示に使います。 | 実行した検査の範囲を報告します。波形表示は期待値を変えずに失敗原因を調べるために使います。 | [local_ci.py](../tools/local_ci.py) · [README](../README.ja.md) |

## 一覧にない用途とソースコードの扱い

一覧にないツールや用途は、名前、版、目的、根拠にしたい情報を添えて事前に[保守者に確認](https://github.com/kurochan001/kirimasim-uvm-template/issues/new/choose)してください。CI で使用した実績だけで、出力を期待値の根拠にはできません。

ツールの実行許可はソースの閲覧や移植の許可を含みません。実装担当には GPL・LGPL のソースを渡しません。[商用 EDA ツールの制限と承認手順](../AI_POLICY.ja.md)に従ってください。
