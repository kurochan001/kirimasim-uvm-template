# Contributing to kirimasim-uvm-template

[日本語](CONTRIBUTING.ja.md) · This English text is the main version; where the two differ, this text holds.

These rules hold for people. AI assistants follow them too, with the additions of [AGENTS.md](AGENTS.md). The reasons and the principles are in section 3 of the [plan](docs/PLAN.md#3-principles).

## Before you start

- Read the [plan](docs/PLAN.md). Its milestones (section 15) say what is worked on now. [HANDOFF.md](HANDOFF.md) says where the work stands.
- Set up the tools as the [user manual](docs/manual/USER_MANUAL.md) describes.
- For a change that the plan does not have, open an issue first.

## What may go in

- Only open-source tools run or judge the verification. Do not commit the output of a commercial tool.
- Write your own text and code. Do not copy files of other repositories, or the text, figures or example code of IEEE 1800 and IEEE 1800.2. Cite clauses by number.
- Do not read source code under the GPL or LGPL for this work, in any version (Icarus Verilog, Verilator and others).
- A new file needs a line in `init/files.toml`, which says what `dv.py init` does with it in a copy. A unit test finds a file without one. A file that a project keeps must not need one that it loses.
- Keep out: the UVM library, downloaded archives, build outputs, waveforms, coverage of runs, and paths of one machine.
- Name no workplace and no person, and use no input or waveform of a real project.
- A new dependency (a pip package, a tool, a library) needs the maintainer's approval first. Give its version and its licence from the official source.

## Results and gaps

- Write what you did not check as not confirmed, with a way to check it. A result that is unsupported, undecided, timed out or not measured is not a pass.
- When something does not run on the kirimasim series, do not weaken the check. Make a small reproduction and record it in [docs/notes/tool-gaps.md](docs/notes/tool-gaps.md). Call a workaround a workaround.
- Passing is decided in one place, `scripts/verdict.py`. Do not write pass criteria anywhere else.

## Code

- Scripts are in Python 3.12 or later and use the standard library. The commands that read or write workbooks may use openpyxl.
- Scripts start commands as lists of arguments, never through a shell.
- Each Python, SystemVerilog, Verilog and C++ file starts with the two lines of the licence, as a comment of its language:

  ```text
  Copyright (c) 2026 The kirimasim-uvm-template Authors
  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
  ```

- Reusable parts and parts of one design stay in separate files. Each reusable part has tests of its own, which run without the example design.
- The rules for SystemVerilog on kirimasim are in section 7.8 of the [plan](docs/PLAN.md#78-rules-for-running-on-kirimasim).

## Documents

- Each document has an English version (`X.md`), the main one, and a Japanese version (`X.ja.md`) changed in the same commit.
- Sentences are short. Bold is not used.
- Put `<!-- run -->` before a code block whose commands `tools/check_docs.py` should run. Say so when a command was not run.

## Commits and pull requests

- One purpose in a commit. The message is in English, and its first line has at most 72 characters.
- Stage files by name.
- The address of the author is a noreply address.
- When an AI assistant helped, add `Assisted-by: <tool>:<model id>`. `Co-Authored-By` and `Signed-off-by` are not used.
- Before a push, run every check and read what was not run:

  ```sh
  python3 tools/local_ci.py
  ```

## Licence

Contributions are under the licence of the repository, `Apache-2.0 WITH LLVM-exception` ([LICENSE](LICENSE)).

## AI assistance and verification evidence

Follow the [AI policy](AI_POLICY.md). Record AI assistance with `Assisted-by: <tool>:<model and version>`. Do not credit AI as a co-author. Separate changes to existing test expectations from implementation.

### Use of commercial simulators and other commercial EDA tools

Commercial software licenses may restrict reverse engineering, use of a product to develop competing products, and publication of comparisons and evaluation results.

To avoid license violations, keep development independent and make verification reproducible, this project prohibits the following activities regardless of the license terms of any individual product.

- Running commercial simulators or other commercial electronic design automation (EDA) tools for the purpose of development, investigation, comparison, or verification within this project
- Comparing behavior, performance or results with those of these products
- Reverse engineering these products or investigating how they work internally
- Asking a third party to perform any of the above activities
- Using or posting output or diagnostics from these products

This prohibition also covers third-party results, anonymized excerpts and summaries. Sharing this material through file attachments or external links is also prohibited.

Base implementation and verification on published standards and specifications, minimal examples you create to reproduce the behavior, analytical solutions, independent reference models and [open-source tools approved by the project](docs/OPEN_SOURCE_TOOLS.md).

When reporting a problem, cite the relevant clause or specification section and provide your own minimal example.
