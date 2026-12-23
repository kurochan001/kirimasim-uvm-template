# VS Code から dv.py create を呼ぶ

[English](vscode.md) · 英語版が正本です。日英が食い違うときは英語版に従います。

kirimasim-vscode の開発者に向けた文書です。New UVM Project ボタンを作るために、このリポジトリについて知っておくことをまとめました。ほかに読むのは、[JSON の仕様](create-json.ja.md)と[スキーマ](../../schemas/create-1.schema.json)だけです。U0 から U9 の段階は[連携の計画](PLAN.ja.md)にあります。

## 分担

| 部分 | リポジトリ |
| --- | --- |
| 引数の検査、ファイルの選択と書き込み、`git init`、JSON の取り決め | このリポジトリ |
| ボタン、フォーム、Python とテンプレートの場所、プレビューとエラーの表示、できた案件を開くこと | kirimasim-vscode |

拡張機能は、テンプレートのファイルを自分で分類、コピー、書き換えしません。名前の規則も、自分では持ちません。コマンドの答えを見せます。

## 必要なもの

| 必要なもの | 版 | 状態 |
| --- | --- | --- |
| Python | 3.11 以降。標準ライブラリだけを使う | macOS の 3.14 と Linux の 3.12 で確認。古い Python でも、`TOOL_MISSING` の JSON が返る |
| Git | 下限の版は分かっていない | 2.43.0 と 2.55.0 で確認 |
| macOS（arm64）、Linux（x86-64） | - | macOS 27 と、CI の ubuntu-24.04 で試験に合格 |
| Windows | 対応しない。WSL の中は Linux として扱う | WSL2 の Ubuntu 24.04 で試験に合格 |
| テンプレート | `schemas/create-1.schema.json` がある、Git の複製 | `.git` のないディレクトリには、まだ対応しない |
| ネットワーク | 使わない | - |

設定 `kirimasim.pythonPath` の Python を使えます。拡張機能の読み取りサービスが 3.12 以降を必要とするからです。macOS では、`python3` とだけ書くと Apple の 3.9 になることがあります。

テンプレートは、拡張機能が動く側にある複製です。Remote SSH や WSL なら、リモート側になります。そのディレクトリは、拡張機能が利用者に尋ねてかまいません。複製の取得と更新は、段階 U4 で扱います。

## 呼び出し

```text
<python> <テンプレート>/scripts/dv.py create --json --name <名前> --output <絶対パス>
         [--copyright <行>] [--git-init] [--list]
         [--apply --expect-plan-id <planId>]
```

- プロセスは、シェルを通さず、引数のリストで起動します。そうすれば、パスに空白、引用符、日本語があっても、特別な書き方は要りません。
- `--output` には絶対パスを渡します。`~` は展開しません。相対パスは、プロセスの作業ディレクトリが起点になります。
- 出力先の親は、先に存在している必要があります。コマンドが作るのは 1 つのディレクトリだけで、親は作りません。
- 標準出力を最後まで読んでから解析します。終了コードと `status` は、合わせて見ます。
- 標準エラー出力は、記録に残します。警告とエラーを人向けに繰り返したものと、バグのときの詳細が入ります。
- 中止するときは SIGTERM を送り、そのまま答えを待ちます。答えは、何も残っていない `INTERRUPTED` か、既に完成していたときの `created` です。最初から SIGKILL を使うと、一時ディレクトリが残ります。

コマンドは端末を必要とせず、何も尋ねません。テンプレートの中には何も書きません。Python のキャッシュも作りません。

## 流れ

![プログラムと dv.py create のやり取り](../diagrams/create_flow.ja.svg)

1. 利用者が、名前と親ディレクトリを入力します。必要なら、著作権の行と、Git リポジトリを作るかどうかも選びます。
2. `--apply` なしで呼びます。終了コード 2 のエラーは、フォームの欄に対応します。`INVALID_PROJECT_NAME` は名前、`INVALID_COPYRIGHT` は著作権の行、`INVALID_OUTPUT_PATH` はディレクトリです。`OUTPUT_ALREADY_EXISTS` と `PERMISSION_DENIED` も、ディレクトリの欄のものです。
3. `project.output`、`template.revision`、`summary`、すべての警告を見せ、利用者に確かめてもらいます。
4. 同じ引数に `--apply` と `--expect-plan-id` を足して、もう一度呼びます。
5. `TEMPLATE_CHANGED` なら、2 に戻ります。`--expect-plan-id` を外して通してはいけません。
6. `created` なら、`project.output` を開くかどうかを尋ね、次に `entryPoints.readme` を開きます。`entryPoints.specification` は Word ファイルなので、システムの既定のアプリで開きます。

案件の検査は、ファイルの一覧を Git から得ます。利用者に別の考えがなければ、`--git-init` を勧めてください。コマンドは、ステージもコミットもしません。最初のコミットは、利用者が行います。

呼び出すと、複製の中のスクリプトが動きます。利用者がそのディレクトリを信頼していることが前提です。信頼していないワークスペースでは、ボタンを無効にします。

## 例

次の関数は、コマンドを起動し、答えの枠組みを確かめます。Node.js の TypeScript で、ほかには何も使いません。

```ts
import { spawn } from 'node:child_process';
import { join } from 'node:path';

export interface Note { code: string; message: string }

export interface Answer {
  schema: string;
  status: 'preview' | 'created' | 'error';
  project: { name: string | null; output: string | null };
  template: { name: string | null; revision: string | null };
  planId?: string;
  summary?: { files: number; directories: number };
  entryPoints?: { readme: string; specification: string; guide: string };
  files?: { path: string; origin: string }[];
  warnings: Note[];
  errors: Note[];
}

export function create(python: string, template: string, options: string[], cancel?: AbortSignal): Promise<Answer> {
  return new Promise((resolve, reject) => {
    const script = join(template, 'scripts', 'dv.py');
    const child = spawn(python, [script, 'create', '--json', ...options], { shell: false, stdio: ['ignore', 'pipe', 'pipe'] });
    const out: Buffer[] = [];
    const log: Buffer[] = [];
    child.stdout.on('data', (part: Buffer) => out.push(part));
    child.stderr.on('data', (part: Buffer) => log.push(part));
    child.on('error', reject); // Python was not found
    cancel?.addEventListener('abort', () => child.kill('SIGTERM'), { once: true });
    child.on('close', (code) => {
      let answer: Answer | undefined;
      try {
        answer = JSON.parse(Buffer.concat(out).toString('utf8')) as Answer;
      } catch {
        // no document: see below
      }
      if (answer?.schema === 'kirimasim-uvm-template.create/1' && (answer.status === 'error') === (code !== 0)) {
        resolve(answer);
      } else {
        reject(new Error(`dv.py create gave no answer that this version knows, exit code ${code}: ${Buffer.concat(log).toString('utf8')}`));
      }
    });
  });
}
```

この関数で流れの 2 回の呼び出しを書くと、次のようになります。

```ts
const options = ['--name', 'my_dma', '--output', '/path/to/my_dma', '--git-init'];
const preview = await create(python, template, options);
if (preview.status === 'preview') {
  // show it, and go on when the user agrees
  const made = await create(python, template, [...options, '--apply', '--expect-plan-id', preview.planId!]);
}
```

## 答えが返らないとき

| 起きること | 原因 | 伝えること |
| --- | --- | --- |
| プロセスが始まらない | そのパスに Python がない | パスの設定 |
| 終了コード 2 で、標準出力が空 | テンプレートが、このコマンドより古い | 複製を更新する |
| 終了コード 2 で、Python が `dv.py` を開けない | そのディレクトリはテンプレートでない | 別のディレクトリを選ぶ |
| 送った SIGTERM で終わり、終了コードがない | Python の起動中に止めた。何も書いていない | 中止したこと |
| `schema` が別のもの | テンプレートが拡張機能より新しい | 拡張機能を更新する |

試行に使ったマシン（macOS、arm64）では、プレビューは 0.2 秒でした。遅いディスクを見込んでも、制限時間は 60 秒で足ります。超えたときは、上と同じ方法で中止します。

## このリポジトリを使わないテスト

[サンプル](../../schemas/examples/create-1/created.json)とスキーマは、拡張機能のテストにコピーして使えます。どちらもこのリポジトリのライセンス Apache-2.0 WITH LLVM-exception に従うので、出典とコミットを書き残してください。サンプルの 1 つを出力し、その終了コードで終わる小さなスクリプトを、コマンドの代わりにできます。本物のテンプレートを使う試験は段階 U3 で、その一覧は[受け入れ試験](acceptance.ja.md#kirimasim-vscode-側)にあります。
