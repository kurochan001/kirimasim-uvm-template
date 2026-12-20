# The JSON of dv.py create

[日本語](create-json.ja.md) · This English text is the main version; where the two differ, this text holds.

`dv.py create --json` answers with one JSON document. This page is the contract for the programs that read it, such as kirimasim-vscode. The [JSON Schema](../../schemas/create-1.schema.json) is the master of the contract, and the [examples](../../schemas/examples/create-1/created.json) beside it are real answers with a neutral path. How to start the command is in [Calling dv.py create from VS Code](vscode.md), and its options are in the [reference](../manual/REFERENCE.md#a-project-in-a-new-directory).

## Output and exit code

With `--json`, the standard output holds one JSON document and nothing else. The document is ASCII: other letters are written as `\uXXXX`, so the encoding of the terminal does not matter. Messages for people go to the standard error output.

| `status` | Exit code | Meaning |
| --- | --- | --- |
| `preview` | 0 | The project can be made. Nothing was written |
| `created` | 0 | The whole project is at `project.output` |
| `error` | 1, 2 or 3 | No project was made. The exit code is that of the first error |

| Exit code | Meaning |
| --- | --- |
| 1 | The project could not be made, though the arguments are well formed |
| 2 | An argument is wrong. The user can correct it |
| 3 | The machine lacks something that the command needs |

Some cases give no document:

- `--help` prints the help and ends with 0.
- A template from before this command ends with 2, and the standard output is empty.
- A process that is stopped while Python still starts, in about its first tenth of a second, gives nothing. Nothing was written then.
- A process that is killed with SIGKILL, or that the system ends, gives nothing. A temporary directory `.kirimasim-create-…` may then be left beside the output. Nothing needs it.

## Members

| Member | In | Content |
| --- | --- | --- |
| `schema` | All | `kirimasim-uvm-template.create/1` |
| `status` | All | `preview`, `created` or `error` |
| `project.name` | All | The name. In an error it is what was given, or `null` |
| `project.output` | All | The absolute path of the new directory, with the symbolic links of its parent resolved. In an error it may be the text that was given, or `null` |
| `template.name` | All | The name of the template. `null` when an error came before the template was read |
| `template.revision` | All | The commit from which every file comes, or `null` |
| `planId` | Success | Names the project with all of its files. See [below](#planid) |
| `summary.files` | Success | The number of files, without those of Git |
| `summary.directories` | Success | The number of directories below `project.output` |
| `entryPoints.readme` | Success | The README of the project |
| `entryPoints.specification` | Success | The Word file of the specification, to be filled in |
| `entryPoints.guide` | Success | The guide that leads through the work |
| `files` | Success, with `--list` | Every file with `path` and `origin`, in the order of the paths |
| `warnings` | All | A list of `code` and `message`, often empty |
| `errors` | All | A list of `code` and `message`. Empty after a success |

The paths in `entryPoints` and `files` are relative to `project.output`, with `/` between their parts. `origin` is one of these:

| `origin` | Meaning |
| --- | --- |
| `copied` | As the template has it |
| `relinked` | A document in which links to files that a project does not have lead to the repository of the template |
| `generated` | Written for this project: the first documents, the settings and the specification |

`message` is English text for a person, and may change at any time. A program looks at `code`.

## Errors

| Code | Exit code | Meaning | What helps |
| --- | --- | --- | --- |
| `INVALID_ARGUMENTS` | 2 | An option is missing, unknown or without its value, or the text after `--expect-plan-id` is no planId | Correct the call |
| `INVALID_PROJECT_NAME` | 2 | The name is not made of small letters, digits and `_` with a letter first, or it is the name of the example design | Another name |
| `INVALID_COPYRIGHT` | 2 | The line is empty, has a backquote, or is more than one line | Another line |
| `INVALID_OUTPUT_PATH` | 2 | The path names no new directory, its parent does not exist, or it lies inside the template or the data of a repository | Another path |
| `OUTPUT_ALREADY_EXISTS` | 1 | Something has this name, such as an empty directory or a link that leads nowhere. It was left as it is | Another path |
| `PERMISSION_DENIED` | 1 | The parent directory may not be read or written | Another path, or other rights |
| `TEMPLATE_INVALID` | 1 | The template is no clone with Git, has no commit, is a project already, or its commit has a file that may not get into a project | Another clone of the template |
| `TEMPLATE_CHANGED` | 1 | The plan is not the one of `--expect-plan-id`. The template or an argument changed after the preview | A new preview |
| `GENERATION_FAILED` | 1 | Writing failed, for example on a full disk, or the command has a bug | The message says more |
| `VALIDATION_FAILED` | 1 | The finished files are not those of the plan. They were not published | Try again, then report it |
| `GIT_INIT_FAILED` | 1 | `git init` failed. The project was not published | Without `--git-init`, or a correction of the settings of Git |
| `INTERRUPTED` | 1 | The command got SIGINT, SIGTERM or SIGHUP before the project was published | Nothing, when the user wanted it |
| `TOOL_MISSING` | 3 | Git or Python 3.11 is missing, or the system is Windows itself | Install it, or use WSL |

When several arguments are wrong, `errors` names each of them, so that a form can mark all fields at once. `INVALID_ARGUMENTS` from a missing or unknown option comes alone, because the other arguments are not read then.

After an error, nothing of the project is left and nothing that was there before is changed. If a temporary directory could not be removed, the warning `TEMPORARY_FILES_LEFT` names it.

## Warnings

| Code | Meaning |
| --- | --- |
| `TEMPLATE_HAS_LOCAL_CHANGES` | The template has changes or files that are not committed. The project is made without them |
| `OUTPUT_INSIDE_REPOSITORY` | The parent directory belongs to a Git repository, so the project would lie inside of it |
| `TEMPORARY_FILES_LEFT` | The temporary directory could not be removed. The message has its path |

A warning does not change the exit code.

## planId

A preview and the run with `--apply` are two processes, and the template can change between them. `planId` ties them together:

1. The preview gives a `planId`.
2. The caller gives it back with `--apply --expect-plan-id <planId>`, and with the same other arguments.
3. The command plans again. When the result is another, it stops with `TEMPLATE_CHANGED` before it writes anything.

`planId` is `sha256:` with the SHA-256 of these values: the name, the resolved output, the copyright line, whether `--git-init` is given, the commit of the template, and the path, the mode and the SHA-256 of each file. So it changes with each of them. A new commit of the template changes it even when no file of the project changes. A caller compares the text and does not compute it.

Without `--expect-plan-id` the comparison is left out. Warnings are not part of the plan.

## Compatibility

The number at the end of `schema` is the version of the contract.

| Change | Version |
| --- | --- |
| A new optional member, a new code of an error or a warning, another text of a `message` | Stays 1 |
| A member or a code that goes away, gets another name, another type or another meaning, another exit code for a code | 2, with a schema of its own |

For a reader this means:

- Refuse a `schema` that you do not know, and show its text.
- Ignore a member that you do not know.
- Treat an unknown code by `status` and the exit code, and show its `message`.
- Use the schema in the tests of the caller, with the revision of the template that the tests are for. Do not refuse an answer at run time because a code is not in an older copy of the schema.

## Examples

| File | Case |
| --- | --- |
| [preview.json](../../schemas/examples/create-1/preview.json) | A preview |
| [preview-list.json](../../schemas/examples/create-1/preview-list.json) | A preview with `--list`. The list is shortened to six files |
| [preview-warning.json](../../schemas/examples/create-1/preview-warning.json) | A preview with a warning |
| [created.json](../../schemas/examples/create-1/created.json) | A project that was made |
| [error-invalid-arguments.json](../../schemas/examples/create-1/error-invalid-arguments.json) | An option is missing. Exit code 2 |
| [error-several.json](../../schemas/examples/create-1/error-several.json) | Two arguments are wrong. Exit code 2 |
| [error-output-already-exists.json](../../schemas/examples/create-1/error-output-already-exists.json) | The output exists. Exit code 1 |
| [error-template-changed.json](../../schemas/examples/create-1/error-template-changed.json) | The plan is not the one of the preview. Exit code 1 |

`tests/test_create.py` checks these files, and the answers of the command, against the schema. It also compares the codes of this page with those of the schema and of the command.
