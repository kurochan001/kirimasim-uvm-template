# Acceptance tests of the integration

[日本語](acceptance.ja.md) · This English text is the main version; where the two differ, this text holds.

What has to hold before the steps U0, U1 and U3 of the [plan](PLAN.md) are accepted, and how each point is checked. A point without a result is not a pass.

## On the side of this repository

Run the unit tests with Python 3.11 or later and Git. They need no simulator and no network:

```sh
python3 -m unittest tests.test_create tests.test_init
```

The tests make a template in a temporary directory, out of the files of this repository with one commit. Its path and those of the outputs have blanks and Japanese letters. The names below are those of the test methods in `tests/test_create.py`.

### The contract

| ID | What has to hold | Test |
| --- | --- | --- |
| A-01 | Each example fits the schema, and a document with a fault does not | `test_the_examples_fit_the_schema`, `test_what_does_not_fit` |
| A-02 | The schema, the command and the page name the same codes and exit codes | `test_the_codes` |
| A-03 | Each answer in the tests fits the schema, and its exit code fits `status` | Every test, in `checked` |
| A-04 | A wrong command line is answered in JSON | `test_a_wrong_command_line_is_answered_in_json` |
| A-05 | Every wrong argument is named in one answer | `test_every_wrong_argument_is_named` |
| A-06 | An old Python and a missing Git are answered in JSON | `test_an_old_python`, `test_git_is_missing` |
| A-07 | Windows itself is refused with a clear message | `test_windows` |

### The project

| ID | What has to hold | Test |
| --- | --- | --- |
| A-10 | The project is made, and the answer names its files and entry points rightly | `test_the_project` |
| A-11 | Its content is that of `dv.py init`, with and without `--copyright` | `test_the_same_as_init` |
| A-12 | The example design and its tests are gone, and the agents and `tb/common/` are as in the template | `test_the_project` |
| A-13 | `project.toml` is that of a project, with the name and the copyright line | `test_the_project` |
| A-14 | The Word file of the specification is there and can be opened | `test_the_project` |
| A-15 | `--git-init` makes a repository without a commit, a staged file or a remote. Without it there is none | `test_git_init`, `test_the_project` |
| A-16 | The checks of the template pass in a new project | By hand, see below |

### Safety

| ID | What has to hold | Test |
| --- | --- | --- |
| A-20 | A preview changes nothing, neither in the template nor beside the output | `test_a_preview_changes_nothing` |
| A-21 | `--apply` does not change the template, not even the data of Git or a cache | `test_the_project` |
| A-22 | Files that are not committed, changed or only staged do not get into a project | `test_only_the_commit_counts` |
| A-23 | A committed secret, a symbolic link and a file without a class stop the command | `test_what_is_no_template` |
| A-24 | An existing file, directory or link is refused and left as it is | `test_what_exists_is_never_touched` |
| A-25 | The template and everything inside it are refused as output, through a link too | `test_the_template_is_no_place_for_a_project` |
| A-26 | Something that appears at the output while the project is made is left as it is | `test_somebody_takes_the_name_first`, `test_a_file_comes_between_the_name_and_the_project` |
| A-27 | Of four commands at a time, one makes the project | `test_two_at_a_time` |
| A-28 | A change of the template or of an argument after the preview is found | `test_a_change_after_the_preview` |
| A-29 | After each failure, nothing of the project is left | `FailureTest` |
| A-30 | A stopped command answers and leaves nothing | `test_the_caller_ends_the_command`, `test_the_process_is_ended` |
| A-31 | The variables of Git in the environment do not lead the command elsewhere | `test_git_is_not_led_elsewhere` |
| A-32 | The file names of a commit cannot lead out of the project | `test_names_that_leave_the_project` |

### What stays

| ID | What has to hold | Test |
| --- | --- | --- |
| A-40 | `dv.py init` works as before | `tests/test_init.py`, and the check `init` of `tools/local_ci.py` |

### By hand

1. In a clone of the template, make a project beside it, and look at the preview first:

   ```sh
   python3 scripts/dv.py create --name my_dma --output /path/to/my_dma
   python3 scripts/dv.py create --name my_dma --output /path/to/my_dma --git-init --apply
   ```

2. In the project, commit the files, and run `python3 tools/local_ci.py`. No check may fail. `none` is right for the checks that have nothing to look at yet.
3. Run the example of the [page for the developers](vscode.md#an-example) with Node.js.

## On the side of kirimasim-vscode

These are the points of U3. They need the button of U2. kirimasim-vscode has [its own procedure](https://github.com/kurochan001/kirimasim-vscode/blob/ea637e255d0fac2d2bd934bbae081e6ea69d7283/docs/acceptance.md#uvm-project-integration) for them.

| ID | What has to hold |
| --- | --- |
| B-01 | With the real template, the form leads to a project that opens in VS Code, on macOS and on Linux |
| B-02 | The preview shows the resolved path, the revision, the number of files and each warning |
| B-03 | Each error with exit code 2 is shown at its field, and the text of the user stays |
| B-04 | An existing directory is refused, and its files are unchanged |
| B-05 | A commit in the template between the preview and the run leads to a new preview |
| B-06 | Cancelling leaves no directory, or the finished project with a word that it is there |
| B-07 | A Python that is missing or too old, a missing Git and a template without `create` are each explained |
| B-08 | A directory with blanks and Japanese letters works |
| B-09 | Over Remote SSH, the project is made on the remote side |
| B-10 | In a workspace that is not trusted, the button does nothing |
| B-11 | Without a network, all of this works |

## Results

2026-12-20, macOS 27.2.1 on arm64, Git 2.55.0:

| Points | Result |
| --- | --- |
| A-01 to A-15, A-20 to A-32 | Pass: the 45 tests of `tests/test_create.py`, with Python 3.14.7 |
| A-16 | Pass. In a project made with `--git-init`, 9 checks of `tools/local_ci.py` pass and none fails. `items`, `smoke` and `init` say `none`, and `commits` is off. The first trial failed in `formal`, see below |
| A-40 | Pass: the 15 tests of `tests/test_init.py`, and the check `init` |
| Example for the developers | Runs with Node.js 26.13.1: a preview, a project at a path with blanks, quotes and Japanese letters, a second run that is refused, Python 3.9, no Python, and a directory that is no template. A command stopped in its first 0.09 seconds gave no answer and left nothing |
| B-01 to B-11 | Run in kirimasim-vscode, and not repeated here. Its [records](https://github.com/kurochan001/kirimasim-vscode/blob/ea637e255d0fac2d2bd934bbae081e6ea69d7283/docs/history.md#new-uvm-project-u0-u2-u3) say that its procedure passed on macOS arm64 on 2026-12-20. Its suites with the real template passed on Ubuntu arm64 on 2026-12-20, over Remote SSH on 2026-12-22 and on WSL2 on 2026-12-23. They give no result for each ID. The specification was not opened in Word. The maintainer accepted U2 and U3 on 2026-12-23 with these records |
| Linux | In a [run of CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728452) on ubuntu-24.04 with Python 3.12.16, the tests pass but for that of A-06 on an old Python. It was left out there, and runs on every machine since |
| WSL2 | Pass on 2026-12-23, on Ubuntu 24.04.4 for x86-64 with Git 2.43.0 and Python 3.12.3: the 45 tests of `tests/test_create.py`, the 16 tests of `tests/test_init.py`, and the steps 1 and 2 by hand. The path of the project had a blank and Japanese letters. 9 of its checks pass and none fails |

The trial of A-16 found a fault that `dv.py init` had too, since the formal checks of M6: a project kept the pairs of CRC modules in `docs/strategy/blocks.toml`, whose script it does not have. They are taken out now, and a unit test looks for such a rest.
