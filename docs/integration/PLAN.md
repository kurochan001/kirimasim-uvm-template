# Plan of the integration with kirimasim-vscode

[日本語](PLAN.ja.md) · This English text is the main version; where the two differ, this text holds.

Written 2026-12-20, at the maintainer's request. Version 1.

The button New UVM Project of kirimasim-vscode is to make a new verification project out of this template. This plan stands beside the [development plan](../PLAN.md). It changes none of the milestones M0 to M9, none of their acceptance criteria and none of the principles. Its steps are called U0 to U9.

## Rules of this plan

- The rules of [AGENTS.md](../../AGENTS.md) and [CONTRIBUTING.md](../../CONTRIBUTING.md) hold here too. A step ends with a report, and the next one begins with the maintainer's go.
- The [JSON Schema](../../schemas/create-1.schema.json) of this repository is the master of the contract. The extension follows it.
- Each repository has its own commits. Work on this one does not change kirimasim-vscode, and the other way round.
- `dv.py init` stays as it is, for a copy made with "Use this template".
- Nothing here needs the network, and nothing calls an AI service.

## Steps

| Step | Content | Repository | Needs | State |
| --- | --- | --- | --- | --- |
| U0 | The contract of the command line and the JSON | This one | - | Done. The maintainer approved it on 2026-12-20 |
| U1 | `dv.py create` | This one | U0 | Done. The maintainer approved it on 2026-12-20 |
| U2 | The button New UVM Project: the form, the preview, the errors, opening the project | kirimasim-vscode | U0 | Written, since [`3ad7f33`](https://github.com/kurochan001/kirimasim-vscode/commit/3ad7f330c5387dc7de5888b4f575700fa047e293) of 2026-12-20. Its acceptance is open |
| U3 | Tests of both together with the real template | Both | U1, U2 | The part of this repository is done. The records of kirimasim-vscode say that its part passes ([results](acceptance.md#results)). Its acceptance is open |
| U4 | Versions of the template: fetching a pinned one, updating it, telling which one a project came from | Both | U3, a release of this repository (M9) | Not started |
| U5 | The UVM Project Wizard: more choices in the form, such as the rules of `project.toml` | Both | U3 | Not started |
| U6 | UVM code for a given design | This one | M9, whose `new_agent.py` makes the skeleton of an agent | Not started |
| U7 | `kirimasim inspect` as the source of the ports and parameters of a design | Both | U6 | Not started |
| U8 | Smoke tests and regressions from the extension | Both | M8 | Not started |
| U9 | The verification plan, the coverage and the sign-off in the extension | Both | M7, M8 | Not started |

### What each step has to show

| Step | Acceptance |
| --- | --- |
| U0 | The schema, the examples and the codes fit each other and the command, and a unit test compares them. The pages of this directory are enough to write the extension |
| U1 | The [acceptance tests](acceptance.md) of this repository pass |
| U2 | The extension makes a project with a stand-in for the command, shows each error at its field, and can cancel. Its own rules of acceptance hold |
| U3 | The [list for both sides](acceptance.md#on-the-side-of-kirimasim-vscode) passes on macOS and Linux |
| U4 | A project names the version of its template, and the extension fetches a version only after the user agreed, and checks it |
| U5 | Each choice of the form is an option of the command, with a place in the contract |
| U6 | The code for a second design compiles and runs a test. What was not checked is marked as a draft |
| U7 | The ports of the example design are read without an error, and a construct that cannot be read is reported |
| U8 | A run from the extension gives the same verdict as the same command in a terminal |
| U9 | The extension shows what `dv.py` has written, and approves nothing by itself |

The content of U4 to U9 is a first sketch. Each of them gets a proposal of its own before its work.

## What this work decided

| Question | Decision | Why |
| --- | --- | --- |
| A new command, or options for `init`? | `create` is new, and `init` keeps its meaning | `init` changes a copy in its place. `create` leaves the template as it is and writes elsewhere. Their safety checks are different |
| What do both share? | The classes of the files, the rewriting, the links, the settings, and the checks of the name and the copyright line, all in `scripts/init.py` | A test compares the two results file by file |
| Which files does `create` read? | Those of the commit `HEAD`, from Git | A file that is not committed cannot get into a project, and the commit names the content |
| What binds a preview to its run? | `planId`, the SHA-256 of the whole plan, with `--expect-plan-id` | The commit alone would miss a change of the arguments |
| How does the project appear? | A temporary directory beside the output, read back, then renamed in one step | A half of a project is never visible, and nothing is replaced |
| What checks the schema in the tests? | A small validator in `tests/test_create.py`, for the keywords in use. It refuses any other keyword | A validator from outside is a new dependency, and needs an approval |

### The list of files and the making of a project are apart

`scripts/init.py` gets a `Source`: the names of the files, and a function that reads one. It does not know Git. The class `Commit` in `scripts/create.py` is the only source today. A distribution without Git needs a second one, for example with a list of the files, their SHA-256 and the revision, written when the archive is made.

That second source is not written. `create` therefore needs a clone with Git, and answers `TEMPLATE_INVALID` otherwise. An archive from GitHub has no such list, so it does not work either.

## What the study of the repository found

| Finding | What was done |
| --- | --- |
| `init` refuses to run in the template, and needs a tree without changes. The extension starts from just such a clone | The checks of `init` stay. `create` has checks of its own for its case |
| A project without a Git repository cannot run `tools/local_ci.py`, which asks Git for the files | `--git-init`, and the text after a run without it says so |
| `dv.py` ended with a trace under Python 3.9, which is `python3` on a fresh macOS | It names the version that it needs now, and `create` does so in JSON |
| Since M6, a project of `init` kept three formal targets of the example, whose script it does not have. Its check `formal` failed | Corrected for both commands, with a unit test |
| A copy with the name `cmd_dma` would mix up with the example | Both commands refuse it |
| A project gets the record of the trials in `docs/notes/` too, with a draft of covergroups for the example, `cmd_dma_coverage_draft.svh` | Taken out for both commands, as the maintainer chose on 2026-12-20. The links to it lead to the template |
| The development plan has no word on this integration. Its section 12 lists the commands without `create` | Plan 0.22 adds it, with the maintainer's approval |
| U6 and U7 touch the generation of code and the reading of RTL, which the development plan has for M9 and `dv.py assess` | Not part of this work. Each needs a proposal that says how it fits |

## Approvals

On 2026-12-20 the maintainer approved the recommendation of every row.

| Question | Recommended |
| --- | --- |
| The contract: the members, the codes, the exit codes and `planId` ([page](create-json.md)) | Approve it as it stands, before U2 begins. A later change of a meaning makes version 2 |
| The order and the content of U0 to U9 | Approve U0 to U3. Decide on U4 to U9 with their proposals |
| Section 12 of the development plan | Add the command and `schemas/` there as plan 0.22, without a change of a milestone |
| The draft of covergroups in `docs/notes/m4-trials/` | Keep it out of a project from both commands, in a commit of its own |

## Not confirmed

| What | How to check it |
| --- | --- |
| `create` in WSL. Its tests pass on ubuntu-24.04 | A trial by hand |
| The oldest version of Git that works | Try older versions, when somebody needs one |
| A file system without the rename of POSIX, such as some network drives | Try it there. The command answers with an error when the rename fails |
| Whether Word opens the specification of a project that the extension made. kirimasim-vscode checked the file on disk alone | A person opens it in Word |
