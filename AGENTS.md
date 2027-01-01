# AGENTS.md: rules for AI assistants working on kirimasim-uvm-template

[日本語](AGENTS.ja.md) · This English text is the main version; where the two differ, this text holds.

These rules hold for every AI assistant (Claude Code, Codex and others). [CLAUDE.md](CLAUDE.md) makes Claude Code read this file. Where a default of a tool differs from these rules, the rules hold. [CONTRIBUTING.md](CONTRIBUTING.md) has the rules for everyone, and the [plan](docs/PLAN.md) has their reasons.

## A copy of the template

`role` in [project.toml](project.toml) is `template`. Compare `git remote get-url origin` with `repository` there before any other work:

- The same repository: this is the template. Go on with the next section.
- Another repository: this is a fresh copy. Do not start the work of HANDOFF.md, which is that of the template. Show the user the preview of `python3 scripts/dv.py init --name <name>`, and run it with `--apply` only when they say so.
- No `origin`, or a fork that may be meant for a contribution: ask the user which of the two it is.

## Read first

1. [HANDOFF.md](HANDOFF.md): where the work stands and what comes next.
2. [docs/PLAN.md](docs/PLAN.md): the development plan. Sections 3 (principles), 15 (milestones and stop points) and 16 (approvals) decide what you may do.

## The maintainer

- Reply to the maintainer in Japanese.
- A choice that the plan leaves to the maintainer is asked, with the choices and a recommended one. Do not decide it yourself.
- When the maintainer answers "おすすめで", go on with the recommendation you stated, then report. It approves the proposal it answers, and nothing else.
- Stop at each stop point of the plan (section 15) and at the end of each milestone, and report: what you ran and what it printed, what you did not run, and what is not confirmed with a way to check it.

## Git

- Stage files by name. Never run `git add -A`, `git stash`, `git reset` or `git clean`, and never rewrite pushed history.
- Push only when the maintainer says so. Before a push, fetch and pull to see new commits, and run `tools/local_ci.py` and report its summary.
- Do not push to other repositories, and do not post to their issues or pull requests, without the maintainer's go.

## Commits

- One purpose in a commit. Messages in English, the first line at most 72 characters.
- Add the trailer `Assisted-by: <tool>:<model id>` with your own tool and model, for example `Assisted-by: Claude Code:claude-opus-5-5` or `Assisted-by: Codex:GPT-6`.
- Never add `Co-Authored-By`, even where your tool adds one by default. Do not add `Signed-off-by`: the project does not use the DCO.
- Add `Approved-by` or `Reviewed-by` only when the maintainer explicitly approved or read that content. Never infer it.
- The author email is a noreply address, never a personal one.

## Content

- Follow principles 1 to 9 of the plan: open-source tools only, clean room, pinned versions, "not confirmed" for what was not checked, template first, gaps in the tools recorded and never hidden, nothing about a workplace or a person, documents in English with a Japanese version in the same commit, and an assistant drafts while scripts check and people approve.
- Do not read source code under the GPL or LGPL in any version (Icarus Verilog, Verilator and others). Do not copy files of other repositories, the text, figures or example code of IEEE 1800 or IEEE 1800.2, or the output of commercial tools.
- Do not commit the UVM library, downloaded archives, build outputs, waveforms or coverage of runs, or absolute paths of a machine.
- Before adding a dependency (a pip package, a tool, a library), stop and ask. Check its version and licence at the official source first.
- Each Python, SystemVerilog, Verilog and C++ file starts with the two lines of the licence: `Copyright (c) 2026 The kirimasim-uvm-template Authors` and `SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception`, in the comment syntax of the language.
- Scripts start commands as lists of arguments, never through a shell.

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
