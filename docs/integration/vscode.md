# Calling dv.py create from VS Code

[日本語](vscode.ja.md) · This English text is the main version; where the two differ, this text holds.

For the developers of kirimasim-vscode. This page has what the button New UVM Project needs to know about this repository. No other document of it is needed, except [the JSON](create-json.md) and its [schema](../../schemas/create-1.schema.json). The steps U0 to U9 of the work are in the [plan of the integration](PLAN.md).

## Who does what

| Part | Repository |
| --- | --- |
| Checking the arguments, choosing and writing the files, `git init`, the contract of the JSON | This one |
| The button, the form, finding Python and the template, showing the preview and the errors, opening the new project | kirimasim-vscode |

The extension does not sort, copy or rewrite a file of the template by itself, and does not repeat the rules for a name. It shows what the command answers.

## What has to be there

| Need | Version | State |
| --- | --- | --- |
| Python | 3.11 or later, with the standard library alone | Checked with 3.14 on macOS and 3.12 on Linux. An older Python gets an answer in JSON too, with `TOOL_MISSING` |
| Git | No oldest version is known | Checked with 2.43.0 and 2.55.0 |
| macOS on arm64, Linux on x86-64 | - | The tests pass on macOS 27 and, in CI, on ubuntu-24.04 |
| Windows | Not supported. In WSL the system is Linux | The tests pass on WSL2 with Ubuntu 24.04 |
| The template | A clone with Git that has `schemas/create-1.schema.json` | A directory without its `.git` is not supported yet |
| The network | Not needed | - |

The Python of the setting `kirimasim.pythonPath` fits, because the reader service of the extension needs 3.12 or later. On macOS, `python3` alone may be the 3.9 of Apple.

The template is a clone on the side where the extension runs. With Remote SSH or WSL, that is the remote side. The extension may ask the user for its directory. Fetching and updating a clone is the step U4.

## The call

```text
<python> <template>/scripts/dv.py create --json --name <name> --output <absolute path>
         [--copyright <line>] [--git-init] [--list]
         [--apply --expect-plan-id <planId>]
```

- Start the process with a list of arguments, without a shell. Blanks, quotes and Japanese letters in a path need no marks then.
- Give `--output` as an absolute path. `~` is not expanded, and a relative path counts from the directory of the process.
- The parent of the output has to exist. The command makes one directory and no parents.
- Read the standard output to its end, then parse it. Look at the exit code and `status` together.
- Keep the standard error output for a log. It repeats the warnings and errors for a person, and has the trace of a bug.
- To cancel, send SIGTERM and still wait for the answer. It is `INTERRUPTED` with nothing left, or `created` when the project was finished already. Do not begin with SIGKILL, which leaves a temporary directory.

The command needs no terminal and asks nothing. It writes nothing into the template, not even a cache of Python.

## The flow

![The calls between a program and dv.py create](../diagrams/create_flow.svg)

1. The user gives the name, the parent directory, and if wanted the copyright line and a Git repository.
2. Call the command without `--apply`. An error with exit code 2 belongs to a field of the form: `INVALID_PROJECT_NAME` to the name, `INVALID_COPYRIGHT` to the copyright line, `INVALID_OUTPUT_PATH` to the directory. `OUTPUT_ALREADY_EXISTS` and `PERMISSION_DENIED` belong to the directory too.
3. Show `project.output`, `template.revision`, `summary` and every warning, and let the user confirm.
4. Call the command again with the same arguments, `--apply` and `--expect-plan-id`.
5. After `TEMPLATE_CHANGED`, go back to step 2. Do not leave out `--expect-plan-id` to get through.
6. After `created`, offer to open `project.output`, and then `entryPoints.readme`. `entryPoints.specification` is a Word file, so open it with the program of the system.

The checks of a project ask Git for its files. So suggest `--git-init` unless the user has another repository in mind. The command stages and commits nothing. The first commit is the user's.

The call runs a script of the clone. So the user has to trust that directory, and the button stays off in a workspace that is not trusted.

## An example

The function below starts the command and checks the frame of its answer. It is TypeScript for Node.js, with nothing else.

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

The two calls of the flow, with this function:

```ts
const options = ['--name', 'my_dma', '--output', '/path/to/my_dma', '--git-init'];
const preview = await create(python, template, options);
if (preview.status === 'preview') {
  // show it, and go on when the user agrees
  const made = await create(python, template, [...options, '--apply', '--expect-plan-id', preview.planId!]);
}
```

## When no answer comes

| What happens | Cause | What to show |
| --- | --- | --- |
| The process does not start | Python is not at this path | The setting of the path |
| Exit code 2 and an empty standard output | The template is older than this command | Update the clone |
| Exit code 2, and Python cannot open `dv.py` | The directory is no template | Choose another directory |
| The process ends by your SIGTERM, without an exit code | It was stopped while Python still started. Nothing was written | That it was cancelled |
| Another `schema` | The template is newer than the extension | Update the extension |

A preview took 0.2 seconds on the machine of the trial (macOS, arm64). A time limit of 60 seconds leaves room for a slow disk. After it, cancel as above.

## Tests without this repository

The [examples](../../schemas/examples/create-1/created.json) and the schema can be copied into the tests of the extension. Both are under the licence of this repository, Apache-2.0 WITH LLVM-exception, so keep a note on where they come from and at which commit. A small script that prints one of the examples and ends with its exit code can stand for the command. The test with the real template is the step U3, and its list is in the [acceptance tests](acceptance.md#on-the-side-of-kirimasim-vscode).
