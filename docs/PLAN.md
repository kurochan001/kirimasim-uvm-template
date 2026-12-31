# kirimasim-uvm-template development plan

[日本語](PLAN.ja.md) · This English text is the main version; where the two differ, this text holds.

Written 2026-12-19. Plan version 0.40. The maintainer approved version 0.9 on 2026-12-19. Claude Code and Codex implement the repository from this plan. Version 0.2 adds the block assessment that drafts the choice of methods (section 5.1), as the maintainer chose on 2026-12-19. Version 0.3 takes in the points of a review of 2026-12-19, each checked against its source first ([review record](notes/review-2026-12-19.md)). Version 0.4 adds the documents (section 14.2): a description of the environment, manuals, a guide to building an environment, a course for beginners, a FAQ and a glossary. Version 0.5 takes in a review of plan 0.4 ([review record](notes/review-2026-12-19-plan-0.4.md)): the equivalence example, the form of the formal properties, UVM's DPI, the merging of coverage, and several corrections. Version 0.6, at the maintainer's request, plans the verification plan as it is made in practice today (section 6): the specification comes as a Word file, the verification item table is kept in Excel, and the first draft of the table is often made with an AI assistant such as Claude, ChatGPT or Microsoft 365 Copilot. Version 0.7 adds, as parts of the template, a specification template in Word and an item table template in Excel, each with the example filled in: the specification of the example DUT, and the item table that Claude drafts from it (section 6.1). Version 0.8 adds the verification plan workbook, with the strategy, the completion criteria, the risks and the schedule, drafted with an AI assistant in the same way and checked by scripts (section 5.2). The item table is renamed `cmd_dma_items.xlsx`, and section 6 is called the verification item table. Version 0.9 lists the other work that an AI assistant can draft, with how each draft is checked and when it is tried (section 2.1), and gathers the prompts in `docs/ai/`. Version 0.10 records the approval, the choices of section 16 and the results of M0 (section 17). It changes no milestone and no acceptance criterion. Version 0.11 takes in the layout of the item table that the maintainer approved on 2026-12-19 ([proposal](notes/m1b-layout-proposal.md)), and describes the commands of section 6 as they are written. Version 0.12 does the same for the layout of the plan workbook, approved on 2026-12-20 ([proposal](notes/m1c-layout-proposal.md), section 5.2), and records the experiments on the first checker (sections 8 and 17). Version 0.13 records those on the second checker, and the maintainer's choice of 2026-12-20 for the 64 bits of the CRC (section 8.2). Version 0.14 replaces the text copies of the two workbooks by TOML copies, from which a workbook can be written again, as the maintainer chose on 2026-12-20 (sections 5.2, 6 and 12). Version 0.15 gives the imagined project of the example 24 weeks instead of 20, as the maintainer chose on the same day (section 5.2). Version 0.16 says which of the agents have a driver and a sequencer, as they were built in M3 (section 7.2). Version 0.17 adds the milestone M3b, which makes a project out of a copy of the template (sections 12, 14.1 and 15), as the maintainer chose on 2026-12-20 after a [review](notes/review-2026-12-20.md). Version 0.18 says how M4 gives a result to an item that many tests show (section 6.1), where the checkers stand (section 7.1) and what M4 measured (sections 17 and 18). Version 0.19 does the same for M5 (sections 7.6 and 17), gives another example of a bug that breaks a limit (section 15), and names the overview of the example design (section 14.2). Version 0.20 gives the checks of a command, the error log and the counters modules of their own, which are formal targets (section 4.4). Version 0.21 records M6: a formal target may start from any state that fits an invariant (section 8.1), the step of the CRC has a module of its own and is compared on single bits (sections 4.4 and 8.2), and the answer of kirimasim-unr on each block moves to M7 (section 5.1). The maintainer approved the two rules of version 0.21 in sections 8.1 and 8.2 on 2026-12-20. Version 0.22 names the command `dv.py create` and its schema in section 12. They belong to the [plan of the integration with kirimasim-vscode](integration/PLAN.md), which changes no milestone here. Version 0.23 brings the table of commands of section 12 in line with `dv.py --help`, as the maintainer chose on 2026-12-21: `dv.py formal` chooses its checkers with `--checker` and also checks the pairs of an equivalence, so there is no `dv.py equiv`, and `dv.py perf` is added. `dv.py unr` comes with M7. It changes no milestone. Version 0.24 updates the pinned version of kirimasim and records the two workflows in section 13. Version 0.25 records M7: how `dv.py unr` asks about the missed points of the small blocks, and that it judges no item of the table, so it has no runner (sections 9, 10 and 12), and what M7 measured (sections 17 and 18). It changes no milestone and no acceptance criterion. Version 0.26 takes the runner for UNR out of the row of M8 (section 15), as the maintainer chose on 2026-12-22, and names version 1.3 of the specification (section 16). Version 0.27 records M8: the commands `dv.py signoff` and `dv.py figures` (section 12), the nightly regression with new seeds and its summary (section 10), and the workflows as they are (section 13.2). It drops `regress/config.toml`, which would have nothing to say, and has a guide in `docs/signoff/` in place of a template, because a command writes the record. It changes no milestone and no acceptance criterion. Version 0.28 records the results of M8 (section 17) and what stays not confirmed after it (section 18). The maintainer approved versions 0.27 and 0.28 on 2026-12-23. Version 0.29 records that the checks pass on WSL2 (section 17), and leaves the whole regression there as not confirmed (section 18). It changes no milestone and no acceptance criterion. Version 0.30 records the results of M9: the second design, `new_agent.py` and the reader test (sections 14.1 and 17), that `assess.py` needed no change for another design (section 5.1), and what stays not confirmed (section 18). It changes no milestone and no acceptance criterion. Version 0.31 lets the property checks take a block with other blocks inside (section 8.1), after the maintainer approved the [proposal](notes/formal-files-proposal.md) on 2026-12-23. It changes no milestone and no acceptance criterion. Version 0.32 records that the whole regression passes on WSL2 (sections 17 and 18). It changes no milestone and no acceptance criterion. Version 0.33 makes `cmd_dma_wr` a formal target (section 4.4), as step F2 of the same proposal says. It changes no milestone and no acceptance criterion. Version 0.34 does the same for `cmd_dma_top` in step F3. It changes no milestone and no acceptance criterion. Version 0.35 does the same for `cmd_dma_rd` in step F4, the last one. It changes no milestone and no acceptance criterion. Version 0.36 records in section 16 and two other places that the maintainer decided on 2026-12-24 to register the template in kirima-meta. Version 0.37 adds the option `--wave-rerun` of `dv.py regress` (sections 10 to 12, with its trials in sections 17 and 18), after the maintainer gave the go for [issue 1](https://github.com/kurochan001/kirimasim-uvm-template/issues/1) on 2026-12-27. It changes no milestone and no acceptance criterion. Version 0.38 moves the pin to kirimasim 0.7.4 (section 13), as the maintainer approved on the same day. It changes no milestone and no acceptance criterion. Version 0.39 records the first run of `kirimasim-main.yml` (sections 17 and 18). For it, `cov-report` takes the sources of the simulator in use too (section 7.5). It changes no milestone and no acceptance criterion. Version 0.40 records the second run, which passes (section 17), and takes its row out of section 18.

The plan builds a UVM verification environment that runs end to end on the tools of the kirimasim series alone. The finished repository is a template, copied for each new design under test (DUT).

## Contents

1. [Purpose](#1-purpose)
2. [The work covered and the tools used](#2-the-work-covered-and-the-tools-used)
3. [Principles](#3-principles)
4. [The example DUT: cmd_dma](#4-the-example-dut-cmd_dma)
5. [Verification strategy, plan and schedule](#5-verification-strategy-plan-and-schedule)
6. [Verification item table](#6-verification-item-table)
7. [The UVM environment](#7-the-uvm-environment)
8. [Formal verification](#8-formal-verification)
9. [Coverage closure and UNR](#9-coverage-closure-and-unr)
10. [Regression and reports](#10-regression-and-reports)
11. [Debugging](#11-debugging)
12. [Entry point and layout](#12-entry-point-and-layout)
13. [Pinned versions and CI](#13-pinned-versions-and-ci)
14. [Using the template, and the documents](#14-using-the-template-and-the-documents)
15. [Milestones](#15-milestones)
16. [Approvals this plan needs](#16-approvals-this-plan-needs)
17. [Confirmed (trials of 2026-12-19)](#17-confirmed-trials-of-2026-12-19)
18. [Not confirmed, and how to check](#18-not-confirmed-and-how-to-check)
19. [Out of scope](#19-out-of-scope)
20. [References](#20-references)

## 1. Purpose

- Build a UVM verification environment that carries the verification of an SoC block from start to finish on the kirimasim series:
  - choosing the methods for each block: simulation, formal property checks and equivalence checks;
  - the UVM environment itself, with coverage, checkers and performance measurement;
  - the verification plan, the test scenarios and the assertions;
  - running simulation and formal checks, and reporting the results.
- Follow today's practice for the verification plan: the specification is a Word file, the verification item table is an Excel workbook, and an AI assistant often drafts the table. The template adds the checks and the records that make such a draft safe to use. The same holds for the verification plan and its schedule. The template provides a specification template in Word, and templates of the verification plan with its schedule and of the item table in Excel. The examples are filled in for the example DUT, the Excel ones drafted by Claude (sections 5 and 6).
- Make it a template to copy when the verification of a new DUT starts. It is set as a GitHub "Template repository", so that "Use this template" creates a new repository.
- Run the kirimasim series in a way close to real use, and find what it lacks. Each gap is recorded as a request to the repository concerned. This repository does not change other repositories.

The example DUT is a DMA engine with command queues, a kind of block found in many SoCs (section 4). It is an example: the reusable parts of the template do not depend on a particular DUT.

## 2. The work covered and the tools used

| Work | What this repository provides | Tools |
| --- | --- | --- |
| Verification strategy, plan and schedule | A verification plan workbook in Excel with the strategy, the completion criteria, the risks and the schedule, as a template and as the example's filled-in workbook, drafted with an AI assistant and checked (`vplan/`, section 5.2); a block assessment that drafts the choice of methods (`scripts/assess.py`, section 5.1) | kirimasim (`inspect`), kirimasim-formal, kirimasim-formal-native, kirimasim-unr |
| Verification items | A specification template in Word and an item table template in Excel, each with an example. An item table in Excel, drafted from a Word specification by an AI assistant or a person, checked against the text of the specification and reviewed; it is also the regress plan (`vplan/`, `docs/ai/`, section 6) | `dv.py vplan`; kirimasim-regress (`plan validate`, `plan export`, `plan check`); an AI assistant of the user's choice, outside the repository |
| UVM environment | Agents, environment, sequences, tests (`tb/`) | kirimasim with Accellera UVM 2020.3.2 |
| Checkers | A scoreboard, a C++ reference model through DPI-C, SVA protocol checkers attached with `bind` | kirimasim (DPI-C, concurrent assertions) |
| Coverage collection | Covergroups, named `cover property` statements, collecting and merging code coverage | kirimasim (`--coverage`, `--code-coverage`), kirimasim's `tools/merge_coverage.py` |
| Performance monitor | Latency and throughput figures and their limits | kirimasim, kirimasim-regress M7 (judging measurements) |
| Formal: properties | Properties of small blocks and the commands that check them (`formal/`) | kirimasim-formal, kirimasim-formal-native |
| Formal: equivalence | A miter of two implementations and the commands that check it | kirimasim-formal-native, kirimasim-formal; SBY and EQY after approval (section 16) |
| Counterexample replay | Steps that turn a counterexample back into a four-state simulation of the original RTL | kirimasim |
| Missed coverage analysis | Searching for witnesses of missed `cover property` points, and candidates for proofs of unreachability | kirimasim-unr |
| Regression and summary | The plan, runners, nightly runs, Excel reports, a sign-off record | kirimasim-regress (JUnit, Excel, M7, M8) |
| Debugging | Waveform output and views of saved results | kirimasim (VCD, FST), Surfer, kirimasim-vscode |
| Documents | A description of the environment, a user manual and a reference, a guide to building an environment, a course for beginners, a FAQ and a glossary (section 14.2) | Commands checked by running them (`tools/check_docs.py`) |
| Version control of tools | Pinned tool versions (`tools.lock.json`) | kirima-meta (registered, section 16) |

Scripts are in Python, not Perl or Ruby: the scripts and the Python tools of the series (kirimasim-regress, kirimasim-unr) already use it, so no language is added.

### 2.1 Work given to AI assistants

Besides the verification plan (sections 5.2 and 6), an AI assistant can draft much of the work below. Each row says what the assistant drafts, how a script or a tool checks the draft, and the milestone that tries it.

| Work | The assistant drafts | How the draft is checked | Tried in |
| --- | --- | --- | --- |
| Register description | `rtl/regs/cmd_dma_regs.toml`, from the register table of the specification | `dv.py vplan check` compares it with the table; the tests of the generator | M1a |
| Mutants | Likely bugs, chosen from the specification in a session that has not seen the tests, then the patches of the RTL that put them in | Each mutant changes the behaviour of the design and names the check meant to find it (section 7.7) | M2 |
| Reference model | Parts of the C++ model, from the specification alone, in a session that has not seen the RTL | Unit tests with values from the specification, such as the CRC check value; comparison with the RTL in simulation | M2 |
| Properties | SVA from the statements of the specification | They compile; each fails on its mutant; its antecedent is reached, by a cover or the native checker's check of antecedents | M2, M6 |
| Agents, sequences and tests | UVM code from the item table and the protocol of each bus | It compiles and runs on kirimasim; the self-tests of the agents pass; each test name matches an item (section 6.3) | M3, M4 |
| Covergroups | Covergroups from the coverage goals of the item table | They compile; each goal is found in the coverage summary | M4 |
| Triage of failures | A summary of the failing runs with candidate causes, from excerpts of logs and waveforms | The fix makes the same test pass with the same seed. The grouping by symptom is kirimasim-regress's own | M4 to M8 |
| Coverage holes | Constraints or directed tests for the missed points | A new run reaches the points. Only UNR or formal checks may say that a point cannot be reached | M7 |
| Formal counterexamples | An account in words of what a counterexample does | The replay in kirimasim (section 8.3) | M6 |
| Bug reports | The report of a failure: the command, the seed, an excerpt of the log, the expected and the actual behaviour | The steps in the report reproduce the failure | M4 to M8 |
| Status reports | Weekly reports and the summary of the sign-off, in Word or Markdown, from the regression report and the progress sheet | Figures are copied from the outputs of the tools, never computed by the assistant; `dv.py figures` compares each figure in the text with its source | M8 |
| Reviews | A second opinion on the RTL against the specification, on the testbench code and on the plans | Each point is checked against its source before it is taken in | Every milestone |
| A new DUT | Renaming, a new agent and the changes that `docs/ADAPTING.md` lists | The checks of M9 | M9 |

Rules:

- An assistant does not judge its own work. Properties and the reference model are drafted from the specification alone, in sessions that have seen neither the RTL nor the tests, so that they neither copy an error of the RTL nor fit the tests. The bugs of the mutants are chosen in a session that has not seen the tests. A review is done by another session or another assistant.
- Not given to an assistant: pass and fail, the approval of exclusions, the acceptance of known failures and the sign-off; the reading of an unclear specification, which becomes a question to its authors; changing expected values or pass criteria so that a test passes; a claim that a point cannot be reached, which UNR or a formal check must prove.
- Every draft records the assistant, the model and the date: in the columns of a workbook, or in the commit that adds it (`Assisted-by`).
- Prompts live in `docs/ai/`, one per kind of work (`PROMPT_<work>.md`, with a Japanese version), each with a version that the record names.
- Claude Code and Codex, which build this repository, are assistants too. A trial uses a new session that sees only the inputs of its work, to show what a user of the template can expect. Each trial is recorded in `docs/ai/TRIALS.md`: the work, the assistant and the model, the inputs, what the checks found, what people changed, and the time spent.
- A real design or specification goes only to an assistant that the organization approves for it (section 6.4).

## 3. Principles

1. Only open-source tools run or judge the verification. No commercial simulator, formal tool or other EDA tool is run, and no output of one is committed. Word and Excel files are read and written with Python; Word, Excel or LibreOffice is needed only to edit them by hand. AI assistants come under principle 9.
2. Clean room. No source code under the GPL or LGPL is read (Icarus Verilog, Verilator and others). Files of other repositories (the examples of lsi-verification-handbook, the scripts of kirimasim-uvm-tests and so on) are not copied but linked. The text, figures and example code of IEEE 1800 and IEEE 1800.2 are not copied.
3. Every result can be reproduced from pinned versions (section 13).
4. What was not checked is written as "not confirmed", with a way to check it. Unsupported, undecided, timed-out and unmeasured results are never counted as passes or as unreachable. Missing evidence or provenance is never filled in by guessing.
5. Template first. Reusable parts (common classes, agents, scripts) and DUT-specific parts (RTL, registers, the specific part of the environment, the plan) are kept apart by directory and by name. Each reusable part has tests of its own.
6. Gaps in the tools are not hidden. When something does not run on the kirimasim series, make a minimal reproduction and record it in `docs/notes/tool-gaps.md`. Never weaken a check to make it pass. A workaround is labelled as one. Issues go to other repositories only when the maintainer says so.
7. The repository names no workplace and no person, holds no input or waveform of a real project, and no absolute path of one machine. Its motivation is to widen what the series can do for practical SoC verification.
8. Each document is written in English (`X.md`), which is the main version, with a Japanese version (`X.ja.md`) changed in the same commit. Bold is not used. Sentences are short.
9. An AI assistant drafts, scripts check, and people approve. Assistants are used as in practice: Claude Code and Codex build this repository, and the user's own assistant may draft the verification plan and the other work of section 2.1. Nothing that runs or judges the verification calls an AI service. A drafted row records which tool and model drafted it, is checked by a script where a check is possible, and counts only after a person approves it.

## 4. The example DUT: cmd_dma

### 4.1 Why this DUT

Many SoCs have blocks that take commands through queues in memory, move data by DMA and report completions, in I/O controllers, network adapters and accelerators among others. A small DUT of that shape has most of what is verified in practice: registers, a bus, queues, arbitration, data integrity, interrupts, errors and performance. It follows no published standard; it has a small specification of its own.

### 4.2 Features

The detailed specification is written in M1a as a Word file, `docs/dut/cmd_dma_spec.docx` (section 6.1), and the maintainer approves it. This section is its outline.

| Aspect | Content |
| --- | --- |
| Registers | An APB4 completer, 32 bits. ID and version; control (enable, arbitration mode); per queue, base and size, a tail doorbell and the head (read-only); the base, size and head doorbell of the completion queue; interrupt status (write 1 to clear), enable and coalescing (count and timeout); an error log; statistics (completions, bytes moved, busy cycles) |
| Host memory | An AXI4 manager. 64-bit data, 32-bit addresses. INCR bursts only, at most 16 beats, never crossing a 4 KiB boundary. At most 4 outstanding reads and 2 outstanding writes. Command fetch and data use different IDs, and responses of different IDs may return out of order. Whether read data of different IDs may be interleaved is decided in M1a (section 4.5) |
| Submission queues (SQ) | Parameter `NUM_SQ` (default 2, range 1 to 4). Each queue is a ring in host memory. A command is 32 bytes |
| Commands | NOP, COPY (read then write), FILL (write a pattern), CRC (read and compute a CRC only). Lengths of 1 to 4096 bytes, in a length field of at least 13 bits so that 4096 fits. Addresses aligned to 8 bytes; the write strobes of the last beat express the remainder. An invalid opcode, a length of 0 or a misaligned address completes with an error status |
| Arbitration | Round robin, or weighted round robin with weights 1 to 15, selected by a register |
| Data integrity | The CRC-32C of the data read, placed in the completion entry |
| Completion queue (CQ) | One CQ shared by all SQs. A 16-byte entry holds the command ID, the SQ number, the status, a phase bit, the SQ head and the CRC. When the CQ is full, the engine waits; nothing is dropped |
| Interrupts | One level output. It rises when the number of completions reaches a threshold, or when completions are pending and the timeout expires. Error completions have a bit of their own |
| AXI errors | On SLVERR or DECERR, the command completes with an error status and the error log keeps the address. An SQ whose command fetch fails stops until software enables it again |
| Performance requirement | Numbers are set in the specification, together with the interval they measure (section 4.5). For example, a 4096-byte COPY of at least 6.4 bytes per cycle (80% of the bus width) with zero-latency memory and no back-pressure: 512 read beats and 512 write beats in at most 640 cycles. Reading everything before writing takes at least 1,024 cycles (4 bytes per cycle), so this example needs reads and writes to overlap |

### 4.3 Clock and reset

- One clock, `clk`, used on its rising edge only.
- One synchronous, active-low reset, `rst_n`.

Reason: kirimasim-unr marks the missed points of a DUT as `CLOCK_NOT_SUPPORTED` when the DUT has any edge other than `posedge <clock>` (kirimasim-unr HANDOFF.md, as of 2026-12-14). The kirimasim-formal CLI asks for a self-contained SV file with `posedge clk` (README at `5cca453`). Concurrent assertions in kirimasim take one clock (REFERENCE_MANUAL; several clocks are planned in P16). Asynchronous resets and several clocks become extensions of the template once these tools support them (section 19).

### 4.4 Blocks and size

| Block | Role | Formal target |
| --- | --- | --- |
| `cmd_dma_regs` | Registers, generated from a register description (section 7.3) | No |
| `cmd_dma_arb` | SQ arbitration (RR and WRR) | Yes (properties) |
| `cmd_dma_fetch` | Command fetch | No |
| `cmd_dma_burst` | Splitting transfers into bursts (16 beats, 4 KiB boundaries) | Yes (properties) |
| `cmd_dma_rd` | AXI reads, data FIFO | Yes (properties, with the blocks inside, from a reset) |
| `cmd_dma_wr` | AXI writes | Yes (properties, with the blocks inside, from a reset) |
| `crc32c_ref`, `crc32c_x64` | Two implementations of CRC-32C in Verilog-2001: a reference built from one-bit steps, written without procedural loops or functions so that the native checker accepts it, and XOR matrices that a Python script generates | Yes (equivalence, at the width that section 8.2 finds provable) |
| `cmd_dma_crc` | One step of the CRC over 1 to 8 bytes, without state | Yes (equivalence, on single bits) |
| `cmd_dma_cq` | Completion entries, pointers, phase bit, full | Yes (properties) |
| `cmd_dma_irq` | Interrupt coalescing | Yes (properties) |
| `cmd_dma_check` | The checks of a command (section 5.4.3 of the specification) | Yes (properties) |
| `cmd_dma_log` | The error log | Yes (properties) |
| `cmd_dma_stat` | The counters of the statistics | Yes (properties) |
| `sync_fifo` | A generic synchronous FIFO (a common part) | Yes (properties) |
| `cmd_dma_top` | The top level | Yes (the contracts of the blocks inside, and properties of the ports, with a model of the outside, from a reset) |

- The RTL stays within about 3,000 lines in all. A formal target stays within about 300 lines, with little state.
- Formal targets are written self-contained, without package dependencies, and their parameters have default values (because of the constraints in section 8.1). Their clock port is named `clk`: kirimasim-unr fixes `formal.clock` to `clk`, and both checkers ask for `posedge clk`.
- No deliberate bug stays in the RTL behind an `ifdef`. Versions with a planted bug (mutants) are patches in `mutants/`, which a script applies to a working copy (sections 7.7 and 8.4).

### 4.5 Decisions for the specification (M1a)

The review of 2026-12-19 found points that the outline above leaves open. M1a decides them in the specification, and the maintainer reviews them with the specification.

- Errors at each place: command fetch, data read, data write and CQ write. For each, decide what stops (the command, the SQ or the engine), retries, how the pointers move, partial transfers, the error log, the interrupt and the condition to restart. A failed command fetch may leave the command ID unknown. A failed CQ write cannot report itself through the CQ. One option is to treat it as not done: keep the CQ pointer, hold an error state and an interrupt, and wait for software to recover, taking into account what the failed write may already have changed.
- Overlaps: whether two SQs may write the same destination, and whether the source and destination of a COPY may overlap. If they may, which data a read sees.
- Lengths: the length field holds 1 to 4096 (at least 13 bits), and 0 is an error. The values 1, 4095 and 4096, and transfers that cross a 4 KiB boundary (which the burst splitter divides), are tested.
- Performance: what is measured, that is when busy starts and ends, whether the command fetch and the CQ write are included, the back-pressure and the number of commands. The latency of a single command is specified apart from the throughput of a continuous stream.
- Read data interleaving: AXI4 lets a subordinate interleave the read data of different IDs, and this DUT issues reads with different IDs (command fetch and data). Decide among accepting interleaved read data (routing each beat by its RID), using one ID so that none can occur, and a stated constraint on the memory side. With a constraint, the specification says so and `axi4_mem_agent` does not interleave by default.

## 5. Verification strategy, plan and schedule

The strategy is written in the `strategy` sheet of the verification plan workbook (section 5.2), together with the completion criteria, the risks and the schedule. A strategy states:

- What is verified and what is not, with reasons.
- The risks: ambiguities of the specification, boundaries, coinciding events, errors, performance.
- Which method covers each block or feature, by the reasoning of this table:

| Method | Suits | Example in this DUT |
| --- | --- | --- |
| Vector-based (UVM, constrained random) | Data paths, long sequences, system behaviour, performance, recovery from errors | Command processing end to end, CRC values, restart after a full CQ, performance |
| Formal: properties | Control with little state and many combinations; corners that random stimulus reaches rarely | Mutual exclusion and freedom from starvation in arbitration, burst splitting, CQ pointers and phase, interrupt coalescing |
| Formal: equivalence | Optimizations, rewrites, generated RTL against a reference implementation | The reference CRC against the XOR-matrix CRC |
| UNR analysis | Deciding whether a point that simulation missed can be reached | Named `cover property` points of the formal targets |

- The sign-off criteria: every item passes; every required coverage goal is met, with exclusions approved by people; the results of formal checks, with the depth of each bounded result; the handling of known failures; every mutant detected.
- The limits of each method: a bounded result says nothing beyond its depth; two-state and four-state results differ; the number of simulation seeds is no proof of completeness.

The strategy is first drafted from the specification and the item table (M1c), and revised as the block assessment gathers facts from the RTL and the tools (M2, M6, M7).

### 5.1 Block assessment (decision support)

No tool, commercial or open source, decides a verification strategy. The tools of this kind link the plan to the specification and to the results. What the kirimasim series can add is facts about each block that bear on the choice of method, gathered by running its own tools. On 2026-12-19 the maintainer chose to grow this assessment inside the template first, and to move it into a repository of its own (provisional name `kirimasim-strategy`) only after M9 shows that it serves another DUT.

`scripts/assess.py` (run as `dv.py assess`) decides nothing. It writes a draft that people review and copy into the `strategy` sheet.

| Fact | Source | From |
| --- | --- | --- |
| Ports and their widths, parameters, the instance tree | `kirimasim inspect --depth=all --format=json` | M2 |
| Bits of state and memories | Whichever reports them: kirimasim's SIR (`--dump-sir=1`) or the formal checkers' reports. Which one does is not confirmed (section 18) | M2 |
| Whether each formal checker accepts the block, and the reason for a refusal (an edge other than `posedge clk`, an unsupported construct, a width) | Running each checker on the block's formal source (section 8.1) | M6 |
| Whether kirimasim-unr accepts the block, and the reason for a refusal | Running it. It needs a simulation of the block alone | M7 |
| The depth that a bounded check reaches within a fixed time, for each checker | Short runs, recording the time limit, the tool versions and the machine | M6 |
| Missed coverage points and UNR results of earlier runs | Merged coverage and UNR outputs | M7 |

- Input: a block list (`docs/strategy/blocks.toml`: name, top, sources, clock, reset).
- Output: `assess.json`, with a versioned schema (`kirimasim-assess/1`) and the version of every tool used, and `assess.md`, a table of candidate methods, their reasons and what is not confirmed. A refusal, a timeout or a missing fact is recorded as what it is, never turned into "suitable" or "unsuitable".
- The rules that turn facts into candidates are written in `docs/strategy/assessment-rules.md`, each with its reason. For example, a block with no edge other than `posedge clk`, accepted by both checkers and reaching the depth that its properties need, is a candidate for property checks. People may override any candidate; the strategy records the override and its reason.
- The assessment counts no bits from the RTL text by itself. A fact that no tool reports stays blank.
- For the spin-off, the script depends only on the Python standard library and the executables of the series, found through `tools.lock.json`, and has unit tests of its own. At the end of M9, if the trial on another DUT used it without changes to its code, the script, its tests and its documents can move to a new repository, leaving a thin call in `dv.py`. The trial of M9 used it without changes to its code: the entries in `blocks.toml` were enough. The maintainer decides (section 16).


### 5.2 The verification plan workbook and the schedule

The verification plan and its schedule are kept in Excel, like the item table, and an AI assistant drafts them in the same way (section 6.4). It drafts from the specification, the reviewed item table, the output of `assess.py` and a brief from the team. The template is `docs/templates/plan_template.xlsx`, with `plan_template.ja.xlsx` whose headings are in Japanese. The example is `vplan/cmd_dma_plan.xlsx`.

| Sheet | One row per | Columns |
| --- | --- | --- |
| `guide` | Column | What to write in it |
| `overview` | Field | The DUT; the version of this plan; the specification and the item table, each with its SHA-256; the scope, in and out; the first week of the project; the week of the sign-off |
| `strategy` | Block or feature | Methods, from the list of the item table; the candidates and the open facts of `assess.py`, written by a script; reason; limits of the methods; owner; the review columns |
| `criteria` | Completion criterion | ID, criterion, measure from a list, target, source of the measure, the review columns |
| `risks` | Risk | ID, risk, impact, likelihood, mitigation, owner, status, the review columns |
| `environment` | Tool | Name, version, role, filled from `tools.lock.json` |
| `team` | Owner | The role, and the person-days of each week beside the table |
| `schedule` | Task | ID, task, the blocks, items or areas of items covered, depends on, effort in person-days, basis of the estimate, owner, start week, end week, status, the review columns. Beside the table stand the dates and a bar for each task over 52 weeks, drawn by conditional formatting from its start and end weeks |
| `progress` | Snapshot | Date, week, regression, items planned, with a test and passed, functional and code coverage, open questions, open failures. Filled by `dv.py vplan progress`, with a chart of the items that ends at the last snapshot |
| `drafting` | Drafting session | As in the item table |

The maintainer approved this layout on 2026-12-20 ([proposal](notes/m1c-layout-proposal.md)). The [reference](manual/REFERENCE.md#verification-plan-workbook) has every column.

- The review columns are Status, Drafted by, Reviewed by and Review date, as in the item table. In `risks` and `schedule` Status says how the risk or the task stands, so the review there is Reviewed by with Review date alone.
- An area such as `ARB-*` stands for every item whose ID starts so. A milestone is a task with the effort 0 in one week.
- Weeks are counted from the first week of the project (W1, W2 and so on), so the template and the example carry no calendar dates. A real project writes the Monday of its first week in `overview`, and formulas show the dates.
- The brief from the team gives the number of people and their availability, the weeks when RTL drops arrive, fixed dates, and the team's own effort figures if it has them. The assistant does not invent these. Where it must estimate, it writes the basis in its column, and people correct the figures.
- `dv.py vplan check` (section 6.3) also checks this workbook:
  - every block of `docs/strategy/blocks.toml` is in `strategy`, with methods from the list, and each difference from `assess.py` is listed for review;
  - every criterion has a measure that a tool reports (regression results, functional and code coverage, the UNR review, formal results, mutants, reviewed rows, answered questions), or is marked manual;
  - the dependencies of each task exist and form no cycle; no task starts before its dependencies end; every block and every item of the item table belongs to a task; the sign-off comes after every task; an owner with more work in a week than the person-days of the sheet `team` is warned of;
  - every estimate has a basis; the versions in `environment` match `tools.lock.json`; the specification and the item table named in `overview` are the current ones.
- `dv.py vplan sources` writes the files that the plan rests on and the versions of the tools. `dv.py vplan assess` copies the candidates and the open facts of `assess.json`.
- `dv.py vplan export` writes every sheet but the guide into `vplan/cmd_dma_plan.toml`. The workbook is the master.
- `dv.py vplan progress <regress output>` adds a snapshot from a kirimasim-regress run and, with `--coverage`, a merged coverage file. kirimasim-regress judges each item, and a value that was not measured stays empty. The plan says when; the tools say how far.
- The schedule of the example is that of an imagined project of two engineers over 24 weeks, one of them for half the time. The brief said 20, and the work did not fit ([record](notes/m1c-trial-plan.md#the-work-does-not-fit)). Its progress sheet shows the regressions of M4 to M8, dated by the runs. They show the mechanism, and do not follow the imagined weeks.
- If an organization needs the plan as a Word document, an assistant can write one from the workbook. The template does not keep one; the workbook is the record.
- `docs/strategy/` keeps the block list, the assessment rules and a short guide to choosing methods, with the reasoning of the table above.

## 6. Verification item table

In practice, the specification comes as a Word file, the verification item table is kept in Excel, and the first draft of the table is now often made with an AI assistant such as Claude, ChatGPT or Microsoft 365 Copilot. The template supports that flow as it is. It adds what an assistant does not give: checks that each row rests on the text of the specification and that nothing in it is left out, and a record of who drafted and who approved each row (principle 9).

The template provides both ends of the flow as files to copy: a specification template in Word and an empty item table in Excel. Each comes with the example filled in: the specification of cmd_dma, written from the template, and the item table that Claude drafts from it, checked and reviewed. A new project copies the templates, or keeps its own specification and starts from the empty item table.

### 6.1 Templates, files and sheets

| Template | Path | Example filled in |
| --- | --- | --- |
| Specification (Word) | `docs/templates/spec_template.docx`, with `spec_template.ja.docx` | `docs/dut/cmd_dma_spec.docx`, with `cmd_dma_spec.ja.docx` |
| Verification item table (Excel) | `docs/templates/items_template.xlsx`, with `items_template.ja.xlsx`, whose headings are in Japanese; kirimasim-regress reads both sets of headings | `vplan/cmd_dma_items.xlsx` |

The specification template has the chapters that a block specification needs. Each chapter holds short guidance in a paragraph style of its own (`Guidance`), which the extractor skips and the writer deletes.

| Chapter | Content |
| --- | --- |
| 1 Overview | Purpose, block diagram, features, terms |
| 2 Interfaces | A table of the ports (name, direction, width, clock, description), and the protocol of each bus |
| 3 Clocks and reset | The clocks, the reset, and the state after reset |
| 4 Registers | A table with fixed headings: Offset, Register, Field, Bits, Access, Reset, Description |
| 5 Functions | One section per function, one behaviour per sentence or table row |
| 6 Errors | For each error: how it is detected, what stops, what is reported, how to recover |
| 7 Performance | What is measured, from which event to which, and the limits |
| 8 Parameters | Name, range, default |
| 9 Assumptions about the environment | What the block may assume of its inputs. They become formal assumptions, and checks in simulation |
| 10 Open points and revision history | Points still open, and the changes of each version |

- The guidance teaches what makes a specification easy to verify and to draft from: one behaviour per sentence; tables for lists of cases; a unit for every value; a reset value for every register and state; a behaviour for every error, or a statement that it is undefined; no "and so on" in a list that defines behaviour.
- Requirement IDs are optional. A paragraph that starts with `[R-<name>]` gives its ID to the extractor. The example does not use them, as most specifications do not.
- The template is a suggestion to the authors of a specification. The checks of section 6.3 work on any Word specification, written from the template or not.
- The first versions of the Word template and the example, in both languages, are written by the small writer in `tests/` that also builds the extractor's test files. The maintainer opens them in Word, checks them and saves them. From then on the Word files are the masters, edited in Word or LibreOffice.
- The item table templates are the empty workbooks of `dv.py vplan template --kind items`, with and without `--headings ja`. They are committed so that they open without Python. CI checks them against the command, cell by cell.

Files of the example:

| File | What it is | Master or generated |
| --- | --- | --- |
| `docs/dut/cmd_dma_spec.docx` | The example specification, written from the template: numbered headings, tables of registers and signals, figures with captions. A Japanese version (`cmd_dma_spec.ja.docx`) with the same structure is kept for readers | Master (section 16) |
| `vplan/spec.txt`, `vplan/spec.json` | The text extracted by `dv.py vplan extract`: each paragraph and table row with its heading path, its number and a hash of its text, and the SHA-256 of the Word file | Generated. Committed, so that git shows what changed in the specification |
| `vplan/cmd_dma_items.xlsx` | The verification item table and the regress plan, in one workbook | Master |
| `vplan/cmd_dma_items.toml`, `vplan/cmd_dma_items.sheets.toml` | The items as kirimasim-regress reads them, written by its `plan export`, and every sheet with all its columns, written by `dv.py vplan export` | Generated. Committed, so that git shows what changed in the workbook |
| `docs/ai/PROMPT_ITEMS.md`, `docs/ai/REVIEW.md` | The prompts for drafting the item table and for a second opinion, with the columns and the allowed values, and a checklist for the person who approves | Written by hand, in English and Japanese |

| Sheet | One row per | Columns |
| --- | --- | --- |
| `guide` | Column | What to write in each column of the other sheets, for people and for an assistant that sees the workbook alone |
| `requirements` | Requirement | Req ID, Section (number and heading), Quote (exact text from the specification), Statement (what must hold, in one sentence), Kind (function, register, interface, error, reset, performance, configuration), Status (draft, reviewed, changed, out of scope), Drafted by, Reviewed by, Review date, Notes |
| `plan` | Item and test, in the generic layout of kirimasim-regress | What is verified: ID, Title, Priority (1 for the first regression, 2 for the sign-off, 3 for wanted), Refs (Req IDs), Method (simulation, assertion, covergroup, formal property, equivalence, UNR, review), Scenario, Check, To cover. The review: Status, Drafted by, Reviewed by, Review date, Notes. How it runs, filled when the test exists: Test, Build, Script, Args, Seeds, Timeout, Tags, Coverage goals, Skip, Known issue |
| `spec_notes` | Section or paragraph that states no requirement | Section, Paragraph (the start of its text, empty for a whole section), Reason (informative, figure only, stated again elsewhere and so on), Drafted by, Reviewed by |
| `questions` | Point that the specification leaves open | ID, Section, Question, Raised by, Answer, Answered by |
| `drafting` | Drafting session | Date, Assistant, Model and version, Sections, Prompt version, Run by |
| `builds`, `defaults`, `about` | As kirimasim-regress reads them | `about` also holds the specification that the workbook was checked against, as `source.spec` and `source.spec_sha256`, and the register description as `source.registers`; regress accepts fields that start with `source.` |

- kirimasim-regress reads the sheets `plan`, `builds`, `defaults`, `about`, `coverage` and `exclusions`. It finds a column by its heading, in any place. It names each column of `plan` that it does not know in a warning and keeps it for its report (`plan/read.py` at `ee3f6af`). `plan export` leaves those columns out of the TOML copy, and a mapping cannot declare them (tried, [proposal](notes/m1b-layout-proposal.md#what-the-trial-showed)). So `dv.py vplan export` writes every sheet with all its columns into a TOML copy of its own, and `dv.py vplan restore` writes a workbook from that copy.
- A quote has one passage on each line of its cell. A table row is written with its cells joined by `|`, and the check ignores the separators. A passage may be a part of a paragraph.
- One item has one method. A requirement that is checked in two ways gets two items, each with its own result.
- An ID is `RQ-ARB-01` for a requirement and `ARB-01` for an item, where the middle part names the area. A number is never changed or used again.
- The allowed values are in English in the Japanese template too. Dates are text such as `2026-12-19`. In this repository the cells of people hold a role, such as `maintainer`, and no name (principle 7).
- An item without a test ends a regression with the verdict `not run`, and `kirimasim-regress run` still exits with 0. So `dv.py vplan check` counts these items, and the sign-off refuses them. An item that rests on an assertion, a cover or a covergroup, which many tests exercise, gets its result in a second step after the simulations (M4): `regress/runners/evidence.py` judges it from the coverage of the passing runs. An assertion passes when no run reported it and its cover was reached.
- `dv.py vplan template --kind items` writes an empty workbook with these sheets as Excel tables, and with lists of the allowed values of Kind, Method, Priority and Status, so that people and assistants keep to them. The check does not rely on the lists.
- `dv.py vplan registers` writes, from the register description (section 7.3), one requirement for each register (`RQ-REG-` and its name) and one for the limits on writes, and four items: reset values, access types, limits on writes, refused accesses (`REG-`). These rows are not edited by hand, but a person may add references to them.

### 6.2 Steps

| Step | Who or what | With |
| --- | --- | --- |
| 1. Extract the text of a released specification, with tracked changes accepted | Script | `dv.py vplan extract docs/dut/cmd_dma_spec.docx` |
| 2. The register rows: the access type, the reset value and the limits of each field | Script | `dv.py vplan registers` |
| 3. Draft the other requirements, items and questions | An AI assistant, or a person | The Word file (or `spec.txt`), the empty workbook and `PROMPT_ITEMS.md` |
| 4. Check the draft | Script | `dv.py vplan check` |
| 5. A second opinion, if wanted | Another assistant, or a new session of the same one | `REVIEW.md`. The differences are listed for the person who approves |
| 6. Review and approve each row | A person | Fills Reviewed by and the date, and sets Status to reviewed |
| 7. Answer the questions | The authors of the specification | Answers go into `questions`. A changed specification goes to step 8 |
| 8. A new version of the specification | Script, then steps 3 to 6 for the changed parts only | `dv.py vplan diff` lists the changed paragraphs, and the requirements and items that cite them. With `--mark` it sets their Status to changed |

### 6.3 What the checks find, and what they cannot

`dv.py vplan check` reads the workbook and `spec.json`, and first checks that `spec.json` was extracted from the Word file named in `about`. It reports each problem with its sheet and cell, as kirimasim-regress does.

- A Quote that is not in the specification, after white space, line breaks and full-width and half-width characters are normalized (NFKC), or that is in another section than the one cited. This catches a paraphrase or an invented requirement.
- A paragraph or table row that no requirement quotes and `spec_notes` does not cover. This catches an omission. A note can cover a whole section, such as the introduction. A sentence that is left out of a quoted paragraph is a warning.
- A requirement with no item, unless its Status is out of scope with a reason; an item whose Refs name no requirement; an ID used twice.
- A value outside the allowed lists; an empty Drafted by; a row not reviewed. Rows not reviewed, items without a test and questions without an answer do not stop a draft, but they stop the sign-off (section 10): with `--signoff` they are errors.
- A difference between the register table of the specification and the register description.
- What `plan validate` of kirimasim-regress finds in the workbook.
- From M2, the Method of each item against the candidates of `assess.py` (section 5.1), listed as differences to review, not as errors.
- From M4, names in the plan that must exist: tests, covergroups, and assertion and cover labels.

The checks cannot tell whether an item really verifies its requirement, or find what the specification does not say: a reset in the middle of a transfer, a counter that wraps, two commands at once. `REVIEW.md` lists such questions for the person who approves, and the prompt asks the assistant to write a question in `questions` instead of assuming an answer.

### 6.4 Using an assistant

- Any assistant that reads a Word file and writes rows of a table can draft. For example, Microsoft has announced that Copilot in Excel can reference Word files in an organization's data, and Claude and ChatGPT read attached files. What each assistant can do changes often, so the template depends on none of them. The prompt, the columns and the checks are the fixed part.
- The prompt asks for exact quotes; section numbers and headings; one testable statement per requirement; no requirement that the specification does not state (a question instead); a method from the list, with a reason; the assistant's name and model in Drafted by, and the session with its date in `drafting`; and, for a long specification, one chapter at a time.
- Nothing in `dv.py`, the scripts or CI calls an AI service. A draft differs from run to run. The reviewed workbook is the record.
- A real specification is confidential. Use only an assistant that the organization approves for it. The example specification is invented, so any assistant can be tried on it. A real specification never goes into this repository or an issue (principle 7).

### 6.5 The trial on the example (M1b)

- A new session of Claude that sees only the example specification, the item table template and the prompt fills the workbook, for example in the Claude app with the two files attached. Its draft is committed once under `docs/notes/` as a record, so that the changes made in review can be seen.
- The record gives the assistant, the model and the date, the time spent, and what the check found in the draft: quotes not found, paragraphs not covered, values outside the lists. Then what the review changed: rows removed and added, methods changed, questions raised.
- One more draft, from the Japanese specification into the Japanese template, shows how the assistant handles a Japanese specification. It is recorded only.
- The maintainer may repeat the trial with ChatGPT or Microsoft 365 Copilot. Until then, how they handle this specification is not confirmed (section 18).

### 6.6 Requirements tools

Requirements stay in the workbook. A requirements tool such as StrictDoc (Apache-2.0) can be added later if they outgrow it; it is a new dependency (section 16).

## 7. The UVM environment

### 7.1 Structure

```text
tb_top
├── cmd_dma_top (DUT)
│   └── bind: SVA checkers for the ports and for the register accesses
├── apb_if  ── apb_agent (active: driver, sequencer, monitor)
├── axi4_if ── axi4_mem_agent (responder: memory model, monitor)
├── irq_if  ── irq_agent (passive: monitor)
└── uvm_test
    └── cmd_dma_env
        ├── cmd_dma_env_cfg (configuration object)
        ├── RAL: cmd_dma_reg_block (generated), adapter, predictor
        ├── virtual sequencer
        ├── scoreboard ── C++ reference model (DPI-C)
        ├── coverage collector (subscriber)
        └── perf monitor
```

### 7.2 Agents (our own VIP)

The agents do not depend on the DUT and live in `tb/agents/`. Each has a configuration object, an interface with the protocol assertions, a transaction, a monitor and coverage. `apb_agent` and `axi4_mem_agent` have a driver. Only `apb_agent` has a sequencer and basic sequences: the memory answers what the design asks, in the cycle after the request (section 7.1 of the specification), and the interrupt is driven by the design alone.

| Agent | Role | Main settings |
| --- | --- | --- |
| `apb_agent` | APB4 requester for register access | Wait-state detection, handling of PSLVERR |
| `axi4_mem_agent` | AXI4 responder with a sparse memory model (an associative array) | Back-pressure probability on AR, AW and W; latency ranges of R and B; reordering of responses with different IDs; error responses by address range |
| `irq_agent` | Interrupt monitor, sending the times of rising and falling edges | None |

- Protocol assertions sit in the interfaces. APB: the order of setup and access, and address and control held during an access. AXI4: payload held from VALID until READY, WLAST on the last beat, the number of beats before RLAST, 4 KiB boundaries, no X on VALID after reset. Limits of this DUT (bursts of at most 16 beats) are checked through the environment's configuration, not in the agent.
- Drivers wait for the reset to end. Monitors check for X or Z on the bus before they convert a value to a two-state field (`$isunknown` on `logic` signals); an unknown value where the protocol needs a known one is an error.
- Each agent has a self-test that runs without the DUT (for example `apb_agent` with a small RTL completer, and `axi4_mem_agent` with a small RTL manager).

### 7.3 Register model (generated)

- One file, `rtl/regs/cmd_dma_regs.toml`, describes the registers.
- `scripts/gen_regs.py` (Python standard library only, with `tomllib`) generates:
  - the RTL register block (`cmd_dma_regs.sv`),
  - the UVM register model (`cmd_dma_reg_pkg.sv`),
  - a C header (`cmd_dma_regs.h`, used by the reference model and by a future driver example),
  - the register table of the documents (`docs/dut/registers.md`).
- The generated files are committed. CI generates them again and checks that nothing differs.
- Tests of the generator in `tests/` cover access types (RW, RO, W1C, write-only doorbells), reset values and reserved bits.
- `dv.py vplan check` compares the register table of the Word specification with this file, and `dv.py vplan registers` writes the register items of the plan from it (section 6). In a real project the register table may come from the specification, a spreadsheet or IP-XACT; the comparison is what the template provides.
- SystemRDL and IP-XACT are not used, to add no dependency. A converter can be added later if needed.

### 7.4 Checkers

- Scoreboard: the expected side never reads the memory model, because a wrong write by the DUT would then flow into the expectation. The sequence that submits a command also sends the command and the initial contents of its source region to the scoreboard, before the doorbell. The C++ reference model computes the expected completion status, CRC and destination contents from them. The observed side checks each AXI write as it happens (address, data, WSTRB, response): a write outside the expected regions, or a wrong strobe, is an error even if a later write puts the right value back. The scoreboard compares the CQ entries and the order of completions within each SQ. At the end of a test, every expected command has completed, or ended as the specification allows, with no duplicate, extra or missing completion. It logs `SCOREBOARD: expected <n> completed <n> extra 0 missing 0 duplicate 0`, which the regression's pass criteria use.
- Tests of the scoreboard itself: a stray write that is later overwritten, a wrong strobe on a partial write, a reused command ID, and several commands notified by one doorbell.
- C++ reference model: written in C++ in `tb/refmodel/` and called through DPI-C, with data passed as open arrays of fixed size. The model has unit tests of its own in C++, run in CI (including the CRC-32C check value `0xE3069283`).
- SVA: the properties of a formal target are written where simulation, the formal checkers and UNR can all read them; section 8.1 gives the two forms and how M2 chooses. What the specification says about the ports and the register accesses of the whole design is in two checker modules, attached with `bind`. Each has named `cover property` statements for coverage; the covers that UNR analyzes have a stricter form (section 9).

### 7.5 Coverage collection

- Functional coverage is collected by covergroups in a subscriber. For example:

| Covergroup | Content |
| --- | --- |
| `cg_cmd` | Opcode × length class (1–7, 8, 9–63, 64, 65–4095, 4096) × whether source and destination cross a 4 KiB boundary. Impossible combinations go in `ignore_bins` |
| `cg_sched` | SQ number × arbitration mode × number of waiting SQs; the smallest and largest weights |
| `cg_cq` | Waiting on a full CQ, a wrap that flips the phase, completion status |
| `cg_irq` | Notification by count, by timeout, events while disabled, a clear and a new event in the same cycle |
| `cg_axi` | Burst length, strobes of the last beat, response types, back-pressure levels, outstanding transactions |

- Assertion coverage: the named `cover property` statements of each checker.
- Code coverage: `--code-coverage=line,branch,toggle` with `--coverage-scope=tb_top.u_dut` counts the DUT's instance and everything under it. The checkers attached with `bind` sit under that instance and are counted too (confirmed, section 17), so `cov_report.py` reports them apart from the DUT, using the list of bind files. A property statement is a line point too (the checker's 3 line points were its 3 property statements), so properties embedded in a module (section 8.1) are listed apart by their labels. Expressions and FSMs are added after kirimasim's P12 M4 and M5.
- Merging: the coverage of passing runs only is merged with kirimasim's `tools/merge_coverage.py`. The release archive does not hold it, so it is run from a kirimasim source checkout outside this repository, at the pinned tag or at the commit of the simulator in use. The merge matches covergroup instances by their type and by the order in which the instances of that type were constructed, not by name (confirmed, section 17). So covergroups live only in components that every test of a build constructs in the same number and order, such as the coverage collector of the environment, never in transactions or sequences, and `cov_report.py` refuses to merge runs whose lists of instances differ. Until kirimasim-regress reads kirimasim coverage (the kirimasim part of regress M3 is not done, as read on 2026-12-18), `scripts/cov_report.py` writes a summary in Markdown and JSON: per covergroup, per code kind, and the list of missed points. Once regress reads it, the template switches to regress.
- Learned in the trials: the 81.5% of the randomization trial is 4 impossible cross bins plus one possible bin, READ with a length of 1 to 64 bytes, that 200 calls never produced (section 17). Impossible combinations go in `ignore_bins`, and each possible combination is also reached by directed values, not left to the solver's distribution.

### 7.6 Performance monitor

- `cmd_dma_perf_monitor` collects:
  - the latency of each command in cycles, from the accepted doorbell to the write response of its CQ entry,
  - throughput (bytes moved ÷ busy cycles),
  - utilization of AXI reads and writes (beats ÷ cycles), and the largest number of outstanding transactions,
  - the delay added by interrupt coalescing.
- At the end of a test it compares its figures with the DUT's statistics registers (completions, bytes moved, busy cycles).
- It writes `perf.json`, and the same values in the measurement format of kirimasim-regress M7. The limits (lower and upper bounds, or a target with a tolerance) are in the plan, and regress judges them. The format follows regress's `docs/notes/m7-measurements-proposal.md`.
- The limits are in the column Measurements of the item table. Each performance test also confirms the conditions of section 7.1 of the specification, cycle by cycle.
- Performance tests fix memory latency and back-pressure in their configuration, so that the figures do not depend on the seed.

### 7.7 Sequences and tests

- Sequences: registers (reset values, bit access, with attributes that exclude doorbells and W1C bits), initialization, command streams (constrained random), virtual sequences (several SQs, error injection, interrupt coalescing).
- The first tests (made in M4 and M5):

| Test | Content |
| --- | --- |
| `t_smoke` | One COPY |
| `t_reg_reset`, `t_reg_access` | Reset values, register access |
| `t_copy_rand` | Random commands on one SQ |
| `t_multi_sq` | Every SQ, RR and WRR |
| `t_4k_boundary` | Directed values around 4 KiB boundaries |
| `t_strobe` | Lengths of 1 to 16 bytes |
| `t_axi_error` | Injected error responses |
| `t_backpressure` | Heavy back-pressure and long latencies |
| `t_cq_full` | A full CQ and the restart |
| `t_irq_coalesce` | Notification by count and by time |
| `t_bad_cmd` | Invalid opcode, zero length, misalignment |
| `t_perf_copy` | Throughput and latency limits |

- Mutants: `mutants/` holds patches with bugs that must be detected (for example ignoring 4 KiB boundaries, not flipping the phase, clearing other bits on W1C, a wrong CRC bit). The regression checks that each mutant is detected by at least one test or property. A mutant counts as detected only when the unmodified design passes the same test and the mutant fails the check aimed at it (the patch names that check). The mutants of a block are written in M2 with its RTL, before the tests, so that they are not fitted to the tests.
- Traffic during a reset (a second reset) is a candidate for M5 or later.

### 7.8 Rules for running on kirimasim

- UVM is Accellera UVM 2020.3.2, fetched from the official distribution and checked by SHA-256 (section 13). Its sources are never edited and are not committed.
- UVM's DPI: M0 runs the trials with kirimasim's `--uvm-dpi` and with `-DUVM_NO_DPI`, and `--uvm-dpi` becomes the default if UVM 2020.3.2 passes with it. UVM itself warns that support for `UVM_NO_DPI` may be removed, and kirimasim's README names command-line access, regular expressions and HDL access as what `--uvm-dpi` enables. With UVM 2020.3.1 both conditions ran: `--uvm-dpi` gave no UVM warning and also ran from saved SIR, and `+UVM_TESTNAME` and `+UVM_VERBOSITY` worked in both (section 17). The other condition is kept as a fallback, and its results are recorded apart. M0 confirmed it with UVM 2020.3.2, so `--uvm-dpi` is the default.
- Old APIs absent from 2020.3, such as `uvm_test_done`, are not used.
- A variable with an initializer inside a procedure is declared `automatic` or `static` explicitly (kirimasim treats slang's `-Wexplicit-static` as an error; section 17).
- Watch for collisions with keywords (for example, `small` is a keyword).
- When a construct does not run on kirimasim, follow principle 6. kirimasim's support is described in its `docs/P1_SUPPORT.md` and `docs/REFERENCE_MANUAL.md`.
- Constraints are solved by Z3, so each `randomize()` takes time (about 20 ms per call in the trial of section 17). Randomize per command, not per beat.
- A failed `randomize()` stops the test with an error at once; the previous values are never used or sampled.
- The status of each register operation is checked right after it, and a read-back is compared with the value written, not only through the mirror.

## 8. Formal verification

### 8.1 Property checks

- Targets: the blocks marked "Yes (properties)" in section 4.4.
- Input: each checker takes one self-contained SV file. The kirimasim-formal CLI asks for "a trusted, self-contained SV file with one top, `posedge clk` and explicitly labeled top-level properties", and kirimasim-unr requires `formal.source` to be one of the sources of the simulation it reads (section 9). Two forms meet this, and M2 chooses with the experiment below:
  - (a) Embedded: the assertions, assumptions and covers of a formal target are written in its RTL module, in the subset that simulation and both checkers accept. The RTL file is the formal source. The UVM regression, the block-level simulation, the checkers and UNR read the same file, a cover has the same label and line everywhere, and in the UVM regression the block's assumptions run as checks against the rest of the DUT.
  - (b) Generated: `scripts/make_formal_source.py` combines the RTL of a block with its `bind` checker into one committed file, which CI regenerates and compares. The properties must then reach the top of that file, by inlining or by a wrapper. The native checker gives the properties of child instances paths relative to the top (its README, "Scope"), but the fork lists hierarchical labels as the next step of its P2, so a wrapper is not yet a form that both accept.
  - The experiment of M2 confirmed (a) for simulation and both checkers ([record](notes/m2-formal.md)), so (a) is used: there is no generated copy that could differ from the RTL under simulation. Its cost is that property statements appear in the module's line coverage (section 7.5).
  - A block with other blocks inside: `scripts/joined.py` joins the sources of the target into one file in the working directory, which is not committed. There, the input assumptions of the modules below the top are assertions, so that a parent that breaks one shows. One that only the outside can keep stays an assumption when `blocks.toml` names it, and the report lists it. The case of each has to occur. Both checkers give the properties of inner blocks their path from the top, and take a wrapper with a model of the outside ([trial](notes/formal-files-proposal.md#what-the-trial-showed)). These checks begin in reset and are bounded.
- Runs: kirimasim-formal-native and kirimasim-formal check the same input at the same depth, and the results are compared. When they disagree, the case is recorded as a fault of one of them or as input out of their scope, and it does not pass.
- The scope of each checker is respected:
  - kirimasim-formal-native: one clock, scalar and one-dimensional packed signals, small memories (README at `1cecfc1`).
  - kirimasim-formal: P1 complete, multi-bit support in progress in P2 (README at `5cca453`). It reads the five formal targets all the same. Its build steps are written for Linux x86-64, and it was built and run here on macOS arm64. Its command line allows 3 s for each property and 25 s in all ([tool gap](notes/tool-gaps.md#g5-fixed-time-limits-of-kirimasim-formal) G5).
  - Both checkers use exit code 2 for `INCONSISTENT` (no legal path through the depth) and for input they refuse. With a report whose verdict is `INCONSISTENT`, the assumptions are reviewed and any earlier counterexample is kept. Without a report, a reason that names an unsupported construct (the native checker's starts with `invalid or unsupported:`) records the block as out of scope, and simulation assertions check it instead. Any other exit code 2 or 3, or a missing or invalid report, is a run error, never "out of scope".
  - The native checker rejects, among others, `disable iff` (including `default disable iff`), asynchronous resets, references to package signals, indexed part-selects (`+:`, `-:`), multiplication and division, explicit X or Z, and delay ranges and other variable-length sequences (its README, "Scope"). Its source at `1cecfc1` lowers only blocks, `if`, `case` and assignments in procedures, so procedural loops and calls of user functions are refused too, and a continuous assignment drives a whole signal. Formal targets are written within these limits. A bounded response, such as freedom from starvation, is written with a helper counter, not with `##[m:n]` or `s_eventually`.
- Shared properties: in M2, one property is written to run unchanged in simulation and on both checkers, and the labels and the number of targets are compared in each tool. A property across a reset cannot always be shared: rewriting `disable iff` as an implication with the reset can change its meaning. Properties that cannot be shared are listed with their reasons. The experiment also settles form (a) or (b) above.
- A bounded result (`BOUNDED_SAFE`) is reported with its depth. It is not counted as a proof. Unbounded results, such as induction, are added once each checker's support settles (for example the experimental `--induct` of the native checker).
- A checker starts from any state. So each formal target says where it starts, in one of two ways. With `am_reset` the first sample is in reset. With `am_first` it is in reset or in any state that fits an invariant of the block, and `ap_sound` in the same target shows that a reset leads into the invariant and that each cycle keeps it. Two samples of the second form are the base and the step of an induction, so its result holds after any number of cycles. The checkers still call it bounded, and the strategy says which form a target has.
- Assumptions are limited to the reset, the input contracts of the target and those of an inner block that `blocks.toml` names, and to the invariant of `am_first`, which the same target has to show. No assumption is changed to make a cover disappear. When an assumption is added, the required behaviour's `cover` statements must stay reachable (detecting over-constraint).
- Mutants: each property must give a counterexample on its mutant.

### 8.2 Equivalence checks

- E1: a generated XOR matrix of CRC-32C against a reference built from one-bit steps. Both are combinational, and a miter compares their outputs in an `assert property`. A miter with no state checks every input combination in one sample, so a bounded check of depth 2 or more shows equivalence. Because the argument depends on it, the state list in the checker's report must show that the miter has no state. kirimasim-formal-native runs it, and kirimasim-formal too where it accepts the input.
  - The width is limited by the solver. A trial with Z3 5.5.0, outside the checkers, proved a matrix equal to a bit-serial form in 0.03 s for 8 data bits and in about 11 s for 16, and gave no answer in 60 s for 24 (section 17): XOR networks are hard for SAT-based checks. The native checker's default limit is 3 s per query, and `--query-timeout-ms` changes it.
  - So M2 measures E1 on the real checkers at 8, 16, 32 and 64 data bits, and records the time limits and versions. E1's formal scope is the widest width that completes. `crc32c_x64` beyond that width is checked by simulation against the C++ model, and the strategy records this as a limit of the method (section 5).
  - Measured on 2026-12-20 with both checkers and a limit of 120 s: 8 and 16 bits complete, 32 and 64 do not ([record](notes/m2-formal.md#comparing-the-two-forms-of-the-crc)). So the formal scope of E1 is 16 bits.
  - For the 64 bits, the maintainer chose on 2026-12-20 to keep the flat matrix, and to begin its simulation with 97 fixed inputs: zero, and each of the 96 input bits alone. Both forms are built from XOR alone, so forms that agree on these inputs agree on all. The strategy names this argument beside the result of the checkers.
  - The same argument covers the beats of 1 to 8 bytes (M6). `cmd_dma_crc_bytes` gives both sides zero or one single bit for each number of bytes, and both checkers show them equal. For this the step of the CRC moved from `cmd_dma_rd` into the module `cmd_dma_crc`. Its logic is the same.
  - The other way was to build the 64-bit data path from eight proven steps of 8 bits. It was not chosen, because it changes the design for the sake of the check.
  - If the widest provable width teaches too little, a second combinational example with few inputs is added, for example two forms of the round-robin grant logic.
- E2 (after approval): SBY or EQY (for example the YoWASP pip packages) checks E1 the same way, and compares the RTL of `crc32c_x64` with a netlist synthesized by Yosys. These are new dependencies, so the work starts after the approval of section 16.
- E3 (later): sequential equivalence (for example two implementations of the arbiter). It becomes a candidate once the series has checked InFormal's `check_sec` (work in the kirimasim-formal handoff of 2026-12-14).
- Results are written to the formal manifest of kirimasim-regress (`kirimasim-regress.formal/1`, with `kind` set to `equivalence`).

### 8.3 Replaying counterexamples

- A counterexample of a property check is replayed on the original block in a four-state kirimasim simulation. The same assertion must fail at the same sample.
- The tools of the series come first. kirimasim-formal-native's `tools/replay.py` takes a native report, a label, the source and the kirimasim executable, and kirimasim-unr replays the witnesses of covers. `scripts/replay.py` calls them and adds only what they lack, such as a counterexample of the fork that comes as a VCD. The native tool fits the blocks here: each counterexample of M6 was replayed with it. Words of a memory get no start value, as kirimasim runs no design in which a start value and `always_ff` both write them.
- A replay testbench is generated in a working directory and is not committed. Where this repository writes a replay of its own, it follows the ideas of kirimasim-formal-tests and kirimasim-unr without copying their code.

### 8.4 Checking with mutants

- `scripts/mutate.py` applies `mutants/<name>.patch` to a working copy and runs the given tests or formal checks.
- In the regression, a mutant test passes when it detects the bug.

## 9. Coverage closure and UNR

- After a regression, the merged coverage gives the list of missed points (section 7.5). The UVM regression chooses the candidates; kirimasim-unr does not read the regression directly.
- kirimasim-unr (read at `c29566a`) reads one simulation result with its own coverage file, and checks it closely:
  - `formal.source` must be one of the sources of that simulation.
  - A target's name is the plan's instance followed by the label, so the cover must sit directly in that instance. A cover in a checker attached with `bind` (`tb.dut.u_chk.c_all`) does not match.
  - The recorded command line may hold only `--top`, `--coverage`, `--result`, the sources and plusargs, and the options `--state=4`, `--seed`, `--fail-on-error`, `--code-coverage`, `--coverage-scope` and `--coverage-root`. Anything else is refused, among them `-sv_lib`, `--load-sir`, `--timescale`, `-D` and `-I`.
  - When the result records the SHA-256 of its coverage file, a merged file does not match it.
  - Every edge in the DUT must be `posedge clk`, and a cover must read `label: cover property (@(posedge clk) condition);` with a condition of one sample (no `##`, no default clocking).
- So UNR runs on a block-level simulation of each formal target, apart from the UVM regression. A small testbench compiles the formal source of section 8.1, whose top holds the UNR covers directly. `dv.py unr` writes one that gives a reset and then nothing. A block whose registers are asked has its own (`unr/<block>/tb.sv`). It runs with the options above and writes one coverage file per run, which is not merged. The temporal SVA stay in the checkers of the UVM environment.
- A point of the UVM regression and a point of the block-level run are matched by the requirement ID, the RTL version, the parameters, the observed condition, and the reset and input assumptions. A block-level proof may support an exclusion in the regression only when the block's assumptions are shown not to exclude behaviour that the system allows. When the match is unclear, the point stays undecided. With form (a) of section 8.1, the two points come from the same file, label and line, and the block's assumptions have run as checks in the UVM regression. That is evidence for the match, not a proof that the system allows nothing else.
- `dv.py unr` writes the plan of kirimasim-unr for each block: the targets, the block-level result and coverage, `formal.top`, `formal.source`, the clock, the inputs, the depth and the checkers. The covers come from the summary of the regression, the assumptions and their roles from the source. So no plan is committed that could differ from the RTL. Then it runs `analyze`, which includes `scan`. For a point with a witness, add a test that reaches it or review the constraints. Exclusion candidates need the baseline rerun (`--rerun-baseline`).
- Acceptance examples: a point already hit, a missed point whose witness replays, and a temporal cover that UNR refuses as unsupported. M0 checks the input form and `scan` on a toy block; M7 checks `analyze` and replay once the checkers are built.
- Proofs of unreachability (kirimasim-unr's path A) are used only when the certificate checkers (Certifaiger, AIGER, Kissat) were built on the user's machine (kirimasim-unr's `tools/build-proof-tools.sh`).
- People review the exclusion candidates and record the approval in `docs/reviews/unr-<date>.md`. UNR never applies an exclusion by itself. `--regress-out` also writes the `formal.json` that the regression reads.
- UNR of lines, branches and toggles (hand-written target tables) goes as far as showing the steps on one block. This is `cmd_dma_log`, with `unr/cmd_dma_log/toggles.toml`: the regression reached every register of `cmd_dma_irq`, but not all of the error log. It widens once the target generator of kirimasim-unr (D6) exists.
- Refusals by kirimasim-unr are recorded with their reasons. `dv.py unr` names them for each point, and the gaps behind them are G18 to G22 of the [tool gaps](notes/tool-gaps.md).
- A cover of a block that starts from any sound state (section 8.1) counts only after a reset. Otherwise a checker reaches it from a state that no simulation can begin in, and the replay fails.

## 10. Regression and reports

- `regress/` holds the runners of kirimasim-regress. Its plan is the TOML copy of the item table in `vplan/`.
  - The plan: verification items, tests, seeds, time limits, pass criteria, measurement limits and tags: `smoke`, `functional`, `perf`, `evidence` and `formal`. `nightly` is no tag of a row: `dv.py regress --tag nightly` runs every row, the functional ones with new seeds.
  - Seeds: a row has fixed ones, so that two regressions can be compared. New ones come from a master seed, which the summary names. `--master-seed` repeats them.
  - Runners: `regress/runners/sim.py` (runs a test from the built files and writes JUnit and measurements), `build.py` (makes builds, or sees that they are refused), `evidence.py` (judges assertions, covers and covergroups from the coverage of the regression), `formal.py` (runs property and equivalence checks and writes the formal manifest). kirimasim-unr has no runner: no item of the table rests on its answers, which are for people. Each starts commands as lists of arguments, never through a shell.
  - Waveforms: with `--wave-rerun` each failed job of the simulations runs a second time with the same seed. The field `wave_arg` of the item table gives the runner `--waves` then. The first result stands, and no number of the summary counts the second run.
- Pass criteria common to every simulation test:
  - The process exits with code 0. Use `--fail-on-error` so that a failed assertion or `$error` fails the run. The result file must record the same `exit_code` as a JSON integer. Values such as `false` and `0.0` fail this check.
  - The result file of `--result` shows a run that reached the end of simulation with no error, fatal or assertion failure.
  - The line `Running test <name>` names the requested test. If `args` in the result file contains one or more `+UVM_TESTNAME=<name>` arguments, each must name that same test.
  - The UVM summary is present with `UVM_ERROR :    0` and `UVM_FATAL :    0`, and there is no `UVM_ERROR` or `UVM_FATAL` message line. The forbidden patterns that regress suggests catch message lines only, so an error that is counted but not displayed passes without the summary counts.
- Pass criteria by kind of test: tests with a scoreboard require the scoreboard line of section 7.4 with no extra, missing or duplicate completion. Register tests compare no DMA command; they require the number of register operations and no failed status.
- Time limits: every test runs with `--max-time`, so that a test that never ends stops with exit code 4 and the reason `time_limit` (confirmed, section 17) and fails. The regress plan adds a wall-clock limit for each job.
- One implementation of the verdict: `scripts/verdict.py` applies these criteria to the log and the result file. `dv.py sim` and the regress runner both call it. It exists from M0, where the trials on faulty designs need it.
- The review applied the earlier example (exit code 0, no message line, one `SCOREBOARD: compared` line) to made-up logs: a log cut off after the comparison line, and an error counted only in the summary, both passed. Those two logs become tests of `verdict.py`.
- Outputs: `results.jsonl`, `summary.md`, `junit.xml`, and `report.xlsx` from `kirimasim-regress report`, for each step. `scripts/regression.py` adds the steps up in one `summary.json`, `summary.md` and `junit.xml`, with the commit, the versions of the tools and the seeds, and without an absolute path.
- Speed: the build saves SIR with `--dump-sir=1` and the tests run with `--load-sir`, as a trial (in kirimasim's README, the `spi_avip` tests from saved SIR took about half the time from source). A saved SIR ran with `-sv_lib` and a scalar DPI-C function (section 17); open arrays are checked in M0. A saved SIR keeps its code coverage selection, and `--load-sir` must give the same kinds and scope, so builds with and without code coverage are separate artifacts.
- Sign-off record: `dv.py signoff` writes it from the outputs of the tools, and leaves the cells for the decision empty. `docs/signoff/` holds a guide and an example. The record gathers the regression report, coverage, formal results, the review of UNR exclusions and the known failures in one place. It names as open every requirement and item without a review, every question without an answer, and a workbook that does not fit the version of the specification that is signed off. It lists each requirement with its items and their results, and each completion criterion of the plan workbook with its measure.

## 11. Debugging

- A failed test can be run again with the same seed and `--wave=<file>.fst` (`dv.py sim --test <name> --seed <n> --waves`). `dv.py regress --wave-rerun` does this for every failed job.
- The steps to use kirimasim-regress's `view` and `wave-diff` (Surfer) are written down.
- Check whether V0 and V1 of kirimasim-vscode open this repository's results (simulation, formal, UNR), and write the steps. The extension is not on the Marketplace, so the documents link to its steps for running from source.
- The user manual (section 14.2) explains how to read UVM logs (report IDs, `+UVM_VERBOSITY`).

## 12. Entry point and layout

There is one entry point, `scripts/dv.py` (Python 3.12 or later). It uses the standard library only, except the commands that read or write workbooks, which use openpyxl (section 16). Word files are read with the standard library.

| Command | What it does |
| --- | --- |
| `dv.py doctor` | Compares the tools present and their versions with `tools.lock.json` |
| `dv.py fetch-uvm [--archive <file>]` | Fetches UVM 2020.3.2 and checks its SHA-256. With `--archive` it takes an archive that the user downloaded, for an environment that cannot reach accellera.org, and checks the same SHA-256 |
| `dv.py init --name <name> [--copyright <line>] [--list] [--apply]` | Makes a project out of a copy of the template (section 14.1). Without `--apply` it shows what would change |
| `dv.py create --name <name> --output <directory> [--copyright <line>] [--git-init] [--list] [--json] [--expect-plan-id <planId>] [--apply]` | Makes the same project in a new directory, from the last commit of a clone of the template, and leaves the clone as it is. Programs call it with `--json` ([contract](integration/create-json.md)) |
| `dv.py vplan extract <docx>` | Extracts the text of the specification into `vplan/spec.txt` and `spec.json`. Refuses a file with tracked changes, and reports comments |
| `dv.py vplan template --kind items\|plan --out <file> [--headings ja] [--check]` | Writes an empty item table (section 6.1) or plan workbook (section 5.2). With `--check` it compares a committed template with the one it would write |
| `dv.py vplan registers` | Writes the register rows from the register description |
| `dv.py vplan check [--signoff]` | The checks of sections 5.2 and 6.3 |
| `dv.py vplan diff <docx> [--mark]` | Compares a new version of the specification with `spec.json`, and lists the requirements and items that cite a changed paragraph. With `--mark` it sets their Status to changed |
| `dv.py vplan sources` | Writes the specification, the item table and the versions of the tools into the plan workbook |
| `dv.py vplan assess [--assessment <file>]` | Copies the candidates and the open facts of `assess.json` into the strategy |
| `dv.py vplan progress <regress output> [--coverage <file>]` | Adds a snapshot of the progress to the plan workbook |
| `dv.py vplan export [--check]` | Writes the TOML copies of the workbooks, or compares them |
| `dv.py vplan restore <copy> --out <file>` | Writes a new workbook from the copy of every sheet |
| `dv.py assess [--block <name>] [--max-depth <n>] [--unr <dir>]` | Gathers the facts of section 5.1 and writes `assess.json` and `assess.md`. With both formal checkers, also their facts. With the results of `dv.py unr`, also the missed covers and the answers |
| `dv.py build [--name <build>] [--cov]` | Builds the DPI-C library and the saved SIR of each testbench of `tb/sim.toml` |
| `dv.py sim --test <name> [--seed <n>] [--waves] [--cov]` | Runs one test |
| `dv.py formal --out <dir> [--block <name>] [--checker native\|fork] [--depth <n>]` | Property checks of the formal targets, and equivalence checks of the pairs of `[[equivalence]]`, on both checkers (section 8) |
| `dv.py unr --out <dir> [--block <name>] [--coverage <dir>]` | Asks kirimasim-unr about the points that the regression missed (section 9) |
| `dv.py regress --tag <tag> --out <dir> [--evidence] [--formal] [--master-seed <n>] [--wave-rerun]` | Runs a regression with kirimasim-regress, merges its coverage and writes one summary. With the options it also judges the items that rest on assertions and covers, or on a formal target. `--tag nightly` runs all of it with new seeds. `--wave-rerun` writes the waveforms of the failures |
| `dv.py signoff --regression <dir> [--nightly <dir> ...] [--mutants <file>] --out <file>` | Writes the sign-off record in both languages (section 10) |
| `dv.py figures <report> --figures <file> --source <name>=<file> ...` | Compares the figures of a report with the files that they come from (section 2.1) |
| `dv.py cov-report <dir>` | Coverage summary |
| `dv.py perf <run directory>` | What the performance monitor measured in one run (section 7.6) |

```text
.
├── README.md, README.ja.md, LICENSE
├── AGENTS.md, CLAUDE.md, HANDOFF.md (with .ja.md)
├── tools.lock.json            versions of the tools used
├── project.toml               name and role of the repository, and the rules that its checks enforce
├── init/                      the class of every file for dv.py init and create, and the first documents of a project
├── schemas/                   the JSON Schema of dv.py create, with examples
├── requirements.txt          the Python packages of the workbook commands, pinned
├── docs/
│   ├── README.md              map of the documents, by reader and task
│   ├── PLAN.md                this plan
│   ├── guide/                 description of the environment, guide to building one
│   ├── manual/                user manual and reference
│   ├── learn/                 course for beginners, with exercises
│   ├── templates/             templates of the specification (Word), the plan and the item table (Excel)
│   ├── GLOSSARY.md, FAQ.md    glossary and frequent questions
│   ├── diagrams/              figures, each as X.svg and X.ja.svg
│   ├── strategy/              block list, assessment rules, guide to choosing methods
│   ├── ai/                    prompts for AI assistants, review checklist, record of trials
│   ├── integration/           the plan and the contract for kirimasim-vscode
│   ├── dut/                   the example DUT's specification (Word files) and register table
│   ├── signoff/               sign-off record
│   ├── reviews/               reviews such as UNR exclusions
│   ├── ADAPTING.md            how to use the template for a new DUT
│   └── notes/                 proposals, trial records, tool gaps
├── rtl/                       the example DUT (register description in regs/)
├── tb/
│   ├── common/                common base classes and report helpers
│   ├── agents/{apb,axi4_mem,irq}/
│   ├── env/                   the cmd_dma-specific environment
│   ├── ral/                   the generated register model
│   ├── sva/                   checkers per block, and bind files
│   ├── refmodel/              C++ reference model, DPI-C, unit tests
│   ├── seq/, tests/
│   └── tb_top.sv
├── formal/                    miters, check settings, expected results
├── unr/                       testbench and conditions of the registers for kirimasim-unr
├── vplan/                     the plan workbook, the item table, their TOML copies, the extracted specification
├── regress/                   runners (the plan is in vplan/)
├── mutants/                   patches with planted bugs
├── scripts/                   dv.py, toolchain.py, verdict.py, assess.py, vplan.py, items.py and generators
├── tests/                     unit tests of the scripts (unittest), self-tests of the parts in simulation (sims/)
├── tools/                     local_ci.py (every check before a push), check_docs.py
└── .github/workflows/
```

## 13. Pinned versions and CI

### 13.1 tools.lock.json

The exact revisions are in [tools.lock.json](../tools.lock.json). The [0.7.4 record](notes/kirimasim-0.7.4.md) lists the checks repeated on 2026-12-27.

| Tool | Pin | How to check |
| --- | --- | --- |
| kirimasim | [v0.7.4](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4) (`52b90da9e71d`). Use the same commit for `tools/merge_coverage.py`, which is available in the source checkout | Release SHA256SUMS for Linux x86-64 and macOS arm64, then `kirimasim --version` |
| UVM | Accellera UVM 2020.3.2. Archive SHA-256 `4664ac01…15eb`, Apache-2.0 (as recorded in kirimasim-uvm-tests's `third_party/uvm.lock`). Accellera's site is the only source found: the tags of `accellera-official/uvm-core` on GitHub ended at 2020.3.1 on 2026-12-19 | SHA-256 of the fetched archive |
| kirimasim-regress | `ee3f6af` | Commit |
| kirimasim-unr | `c29566a` | Commit |
| kirimasim-formal | `5cca453` | Commit |
| kirimasim-formal-native | `1cecfc1`. It was built with the slang fork that it pins (12.2.0) and the package `z3-solver` 5.3.3.0, both under MIT, outside this repository | Commit |
| kirimasim-vscode | `19292db` | Commit |
| Python | 3.12 (regress needs 3.12 or later, the kirimasim-vscode reader service 3.12 or later) | `python3 --version` |

### 13.2 CI

| Workflow | When | What |
| --- | --- | --- |
| `ci.yml` | Push to `main` or a pull request | Document checks, the extraction of the specification and `dv.py vplan check`, Python unit tests, a project made from a copy with `dv.py init`, C++ model unit tests, regenerating generated files without differences, short tests (tag `smoke`) on the kirimasim release. ubuntu-24.04, and from M4 on macOS (`macos-26`) too |
| `formal.yml` | Manual dispatch or a push to `main` affecting the selected paths, including `tools.lock.json` | Run both formal checkers, replay counterexamples from mutants, and ask kirimasim-unr about the blocks of `unr/`, on ubuntu-24.04 |
| `nightly.yml` | Every night. In a project only when its variable `NIGHTLY` is `on` | The whole regression with new seeds, the evidence, the formal checks, kirimasim-unr on the missed points, the report as an artifact |
| `kirimasim-main.yml` | Weekly. In a project only when its variable `KIRIMASIM_MAIN` is `on` | The self-tests of the parts, and the functional tests with the evidence, on kirimasim's latest `main`, to find changes in kirimasim early. The examples of the tool gaps run last, and a change there does not fail the workflow |

- The kirimasim release is installed with the action in kirimasim's `setup/` (kirimasim's USER_MANUAL, "Use a release in CI"), pinned twice: the action as `kurochan001/kirimasim/setup@v0.7.4`, and the release with `version: 0.7.4`, because the action's `version` defaults to `latest`.
- CI caches the UVM archive under its SHA-256, so that a run does not depend on the download site each time.
- The [CI diagram](manual/USER_MANUAL.md#run-every-check) shows how the checks are split. `formal.yml` and `nightly.yml` get the checkers from one action, `.github/actions/checkers`.
- The Formal workflow caches both executables and Z3. The cache key includes both checker revisions and the versions of CaDiCaL and Z3.
- No self-hosted runner is used.

## 14. Using the template, and the documents

### 14.1 Using the template

- `docs/ADAPTING.md` explains how to use the template for a new DUT. A table lists what to replace (`rtl/`, the register description, `tb/env/`, `tb/refmodel/`, the item table, the plan workbook) and what to keep (`tb/common/`, `tb/agents/`, `scripts/`, `regress/runners/`, CI).
- `scripts/new_agent.py` creates the skeleton of an agent for a new protocol (M9). The skeleton is a handshake with valid and ready that passes its own two tests, and its lines with `CHANGE` say what to replace.
- To check reuse, M9 applied the template to another small DUT, `pkt_sum`, in a working directory and recorded what had to change ([record](notes/m9-second-design.md)). Six errors of the shared parts came up and are corrected. The project made again from the corrected template passes with no shared file changed.
- The example cmd_dma stays in the template. `dv.py init` removes it from a copy, with the tests, the documents and the course that need it (M3b). `init/files.toml` sorts every file into one of four classes: example, development, replaced and shared. A unit test finds a file without a class, so each later milestone adds its files there.
- A file that a project keeps does not need one that it loses. Tests of the example stand in files of their own.
- The rules about the form of the repository, such as the licence lines and the pairs of languages, are keys of `project.toml`. The template keeps all of them, and a project starts without them. The checks of the verification have no key.
- A check with nothing to look at says `none`, which is not a pass. In the template it is a failure.

### 14.2 Documents

A template is used by people who did not build it, so the documents are part of the deliverable, not an afterthought. They are written for three kinds of reader:

| Reader | Needs |
| --- | --- |
| A person new to verification | What verification is, how this environment checks a design, and steps to try with their own hands |
| An engineer who builds an environment for a new DUT with the template | How the environment is made, what to replace, and how to run each part |
| A maintainer or an AI assistant | The rules, the plan and the handoff (AGENTS.md, this plan, HANDOFF.md) |

| Document | Path | Content | First version, completed |
| --- | --- | --- | --- |
| Documentation guide | `docs/README.md` | A map of the documents: what to read first, by reader and by task | M0, M9 |
| Description of the environment | `docs/guide/environment.md` | What the environment is made of and how a check works end to end: the components of section 7; the flow from a sequence through the DUT to the scoreboard; where coverage, assertions, the performance monitor, formal checks and UNR come in; the files and where each lives. With diagrams | M3, M7 |
| User manual | `docs/manual/USER_MANUAL.md` | Setting up the tools; every `dv.py` command with its options and an example; running a test, a regression, formal checks, UNR and coverage reports; reading results and logs; rerunning a failure with waveforms; troubleshooting | M0 (set-up), M8 |
| Reference | `docs/manual/REFERENCE.md` | The formats of the files people write or read: the register description, the block list, `tools.lock.json`, the sheets and columns of the item table and the plan workbook, `assess.json`, `perf.json`, and the log lines that the pass criteria read | M1b, M8 |
| Guide to building an environment | `docs/guide/building.md`, with `docs/ADAPTING.md` as its checklist | How to build a verification environment, in the order this template was built: specification, strategy, plan (drafted with an AI assistant, checked and reviewed), agents, register model, scoreboard and reference model, coverage, assertions, performance, formal, UNR, regression and sign-off. Each step says what was decided, why, and how it was checked. Each milestone adds its own step | M1a, M9 |
| Guide to AI assistants | `docs/guide/ai.md` | Which work to give an assistant and which not, the prompts, the checks of each draft, the rules of independence, and what the trials found | M2, M9 |
| Guide to the verification plan | `docs/guide/vplan.md` | From a Word specification to the Excel item table, plan and schedule with an AI assistant: the three templates, and writing a specification from the template; the prompts and the team's brief; giving the files to Claude, ChatGPT or Microsoft 365 Copilot and taking the workbook back; the checks, the review, tracking progress, and a new version of the specification. Steps with an assistant that was not tried are marked not confirmed | M1b, M9 |
| The example at a glance | `docs/dut/overview.md` | The example design in a few pages with figures: its blocks, its queues, a command from the doorbell to the interrupt. For readers who do not need the whole specification | M4, M9 |
| Course for beginners | `docs/learn/` | Verification for beginners, taught on this environment. Each chapter ends with an exercise on cmd_dma and self-check questions with their answers | M3, M9 |
| Glossary | `docs/GLOSSARY.md` | The terms of this repository, each with a short definition, where it is used, and the clause of the standard when there is one | M0, M9 |
| FAQ | `docs/FAQ.md` | Questions met while building and using the environment, including the tool limits recorded in `docs/notes/tool-gaps.md`, and what may be given to an AI assistant | M0, M9 |

Chapters of the course for beginners, each written when the milestone that builds its subject is done:

| Chapter | Subject | Exercise on cmd_dma | Milestone |
| --- | --- | --- | --- |
| 1 | What verification is: specification, verification plan, DUT, testbench, checks and coverage | Read one section of the Word specification, list what must be checked, and compare the list with the AI draft and the reviewed plan | M3 |
| 2 | Running the first test and reading its log and the UVM summary | Run `t_smoke` and find the scoreboard line | M4 |
| 3 | UVM building blocks: components and phases, transactions and sequences, driver, monitor and agent, TLM ports, configuration and the factory | Follow one APB access from the sequence to the monitor | M3 |
| 4 | The register model | Read and write a register through the model, and see the mirror | M4 |
| 5 | Checking: the scoreboard and the reference model through DPI-C | Run a mutant and find the cause from the log and the waveform | M4 |
| 6 | Assertions (SVA) and `bind` | Write an assertion that catches a mutant | M4 |
| 7 | Constrained random stimulus and seeds | Change a constraint and see what the coverage reaches | M4 |
| 8 | Coverage: functional, code and assertion coverage, and closing a hole | Add a coverpoint and close it | M4 |
| 9 | Measuring performance | Explain a throughput that misses its limit | M5 |
| 10 | Formal verification: properties, bounded checks, counterexamples and their replay, equivalence | Find a mutant with a property, and replay its counterexample | M6 |
| 11 | Missed coverage and UNR | Decide, with UNR, whether a missed cover can be reached | M7 |
| 12 | Regression, reports, progress and sign-off | Run a regression, read its report, and add its snapshot to the progress sheet | M8 |

Rules for the documents:

- Each document is in English, the main version, with a Japanese version changed in the same commit (principle 8). Sentences are short; bold is not used.
- Commands and code in the documents are checked. `tools/check_docs.py` runs the code blocks marked to be run (with `<!-- run -->` before the block), in CI where the tools are present. Outputs shown in a document are copied from real runs, with the tool versions. A snippet that was not run is labelled as not run.
- Each document states the versions of the tools it was checked with. When `tools.lock.json` changes, `check_docs.py` lists the documents to check again.
- A term links to the glossary where a document first uses it. `check_docs.py` checks that each such link has its entry.
- What is not confirmed is written as not confirmed. The text, figures and example code of IEEE 1800 and IEEE 1800.2 are not copied; clauses are cited by number.
- General verification methods are not repeated here at length. The course explains them through this environment, and links to the method documents of lsi-verification-handbook for more.
- Figures are SVG, made by hand or by a script, each with a Japanese version (`X.svg`, `X.ja.svg`). Before a commit, each figure is rendered and looked at, for overlapping text and for agreement with the text and the code.
- At the end of M9, a reader test: a session or a person that has not seen the work follows the course for beginners and the user manual from a fresh clone, and records where it got stuck. The documents are fixed from that record.

## 15. Milestones

Each milestone also writes the documents that section 14.2 assigns to it, in both languages; its acceptance includes them and `check_docs.py` passing. It also tries the work of section 2.1 that names it, and records each trial in `docs/ai/TRIALS.md`. At the end of each milestone, run `tools/local_ci.py`, report to the maintainer in Japanese what was run, its output, what was not run and what is not confirmed, and stop. Push only when the maintainer says so.

| Milestone | Content | Acceptance |
| --- | --- | --- |
| M0 Foundations | Rules (AGENTS.md, CONTRIBUTING.md), `tools.lock.json`, the skeleton of `dv.py` (`doctor`, `fetch-uvm`), `scripts/verdict.py` (section 10), `tools/local_ci.py`, `ci.yml`. Redo the trials of section 17 with UVM 2020.3.2 and the fixes of the review: the register trial waits for the reset, checks each status, detects X before converting to two-state values, and is run against three faulty designs (a write ignored once, PSLVERR, X in a read); the randomization trial reports counts per bin, excludes the 4 impossible bins and reaches the 5 possible ones with directed values; DPI-C with open arrays from source and from saved SIR; two tests chosen with `+UVM_TESTNAME`, with `--uvm-dpi` and with `UVM_NO_DPI` (section 7.8); the UNR input form and `scan` on a toy block. The first documents: `docs/README.md`, the set-up part of the user manual, the glossary and the FAQ, and `tools/check_docs.py` | CI passes on ubuntu-24.04. `dv.py doctor` reports version differences. A minimal UVM test passes on kirimasim with UVM 2020.3.2. Each faulty design fails for the intended reason. The trials are recorded in `docs/notes/m0-probes.md` |
| M1a Specification | The specification template (`spec_template.docx`) and its Japanese version; `docs/dut/cmd_dma_spec.docx` and its Japanese version, written from the template, with the decisions of section 4.5; the register description and `gen_regs.py`; `dv.py vplan extract`, tested on small Word files that the tests build and on files saved by Word that the maintainer supplies. The design of the assessment: the block list, the schema of `assess.json` and the first rules | The maintainer has opened the Word files in Word and saved them, and approves the specification (a stop point). The tests of the extractor and the generator pass. CI finds `spec.txt` up to date with the Word file |
| M1b Item table | A short proposal of the workbook's layout (section 6.1), then `dv.py vplan template --kind items`, `registers`, `check`, `diff` and `export`; the item table templates in English and Japanese; `PROMPT_ITEMS.md` and `REVIEW.md`; the trial of section 6.5; the reviewed workbook; the guide `docs/guide/vplan.md` | `dv.py vplan check` passes on the reviewed workbook: every quote found, every paragraph covered, every requirement linked to an item. `plan validate` of kirimasim-regress passes on the workbook and on both templates. The trial is recorded. In a changed copy of the specification (one paragraph changed, one added), `dv.py vplan diff` marks the right rows |
| M1c Plan and schedule | The plan workbook templates in English and Japanese (`dv.py vplan template --kind plan`), the checks of section 5.2, `PROMPT_PLAN.md`, `dv.py vplan progress`. The example plan workbook, drafted by a new session of Claude from the specification, the reviewed item table and a brief, then checked and reviewed. `docs/strategy/` with the block list, the assessment rules and the guide to choosing methods | `dv.py vplan check` passes on the plan workbook. The schedule covers every block and every item. The trial is recorded as that of the item table is |
| M2 RTL and reference model | The DUT's RTL (CRC in Verilog-2001), the generator of `crc32c_x64`, the C++ reference model and its unit tests, the properties and the mutants of each block. Three experiments on the checkers: the shared property and the form of the formal source (section 8.1), the widths at which E1 completes (section 8.2), and where the bits of state can be read (section 18). `assess.py` with the facts from `kirimasim inspect`, and the `strategy` sheet revised with them | `kirimasim parse` and `kirimasim inspect` pass. The experiments are recorded with their measurements. The model's tests pass. A short directed check (a small SV test) passes. `assess.py` has unit tests and its output for each block is in the `strategy` sheet |
| M3 Agents | `apb_agent`, `axi4_mem_agent` and `irq_agent`, each with its self-test and protocol assertions | The self-tests pass. Input that breaks a rule on purpose makes an assertion fail |
| M3b A project from a copy | `project.toml`, `dv.py init` with `init/`, the tests of the example apart from the shared ones, the states `none` and `off` of `tools/local_ci.py`, the steps for a copy in the README, the manual and the guide | In a copy, `dv.py init` gives a project that passes the checks of CI, named checks with nothing to look at aside. Ordinary files of a company pass there, and fail in the template. The commands of steps 4 and 5 of the guide find one workbook each. The template keeps every test, simulation and mutant that it had |
| M4 Environment and functional tests | RAL integration, the scoreboard, coverage collection, end-of-test checks, the functional tests of section 7.7, run with their seeds through a minimal kirimasim-regress plan and runner, and the first snapshot of progress (`dv.py vplan progress`). An early reuse check: a small second DUT (for example an APB register block) runs one register test with `apb_agent` alone, without the DMA RTL, AXI or the C++ model, and the places where scripts name the DUT are recorded | `smoke` and the functional tests pass with several seeds. At least half of the mutants are detected. The second DUT's register test passes |
| M5 Performance monitor | The performance monitor, comparison with the statistics registers, performance tests, M7 measurements. The plan and the runner of M4 gain the measurement limits | regress judges the performance limits. A mutant that breaks a limit (for example write data at half the rate) fails |
| M6 Formal | Property checks (two checkers), equivalence E1, counterexample replay, property mutants. `assess.py` adds the acceptance by each checker and the depth reached in a fixed time | Each property's result agrees between the two checkers, or the scope gap is recorded. Each mutant gives a counterexample that replays in kirimasim. The strategy's choice of methods is checked against the assessment, and each difference has a reason |
| M7 Coverage and UNR | Merged coverage and its summary, block-level simulations for UNR (section 9), UNR plans and runs, the record of the exclusion review. `assess.py` adds missed points and UNR results | The list of missed points is produced. The UNR results (witnesses, undecided points, candidates) are recorded, with a field for people's review |
| M8 Regression and reports | The whole regress plan (in the format chosen in section 16), the formal runner, `nightly.yml`, the Excel report, a filled-in sign-off record | `dv.py regress --tag nightly` passes and writes `report.xlsx` and JUnit. Every mutant is detected |
| M9 Template | `ADAPTING.md`, `new_agent.py`, the trial on another DUT (including `assess.py`), a tidy README, v0.1.0. The documents completed: the guide to building an environment, the review of the FAQ and the glossary, a check of every figure, and the reader test of section 14.2 | The trial is recorded, with what `assess.py` needed to change. The reader test is recorded and its findings are fixed. The maintainer decides about the spin-off of the assessment (registration in kirima-meta was decided on 2026-12-24, section 16) |

Stop points besides the end of each milestone:

- Before adding a new dependency (a pip package or a tool).
- When the DUT specification is settled (M1a).
- Before the layouts of the item table and the plan workbook are fixed (M1b, M1c).
- Before turning a gap of the kirimasim series into an issue.
- When the specification or an acceptance criterion would have to change.

## 16. Approvals this plan needs

On 2026-12-19 the maintainer approved plan 0.9 and chose the recommendation of every row below. A recommendation that waits for something still waits for it: the DUT specification for M1a, the form of the formal source for the experiment of M2, each new dependency except openpyxl for the time of its use, each issue in another repository for the maintainer's word, and the rows that M9 decides. The row on UVM's DPI waited for M0, which confirmed it (section 17).

| Item | Choices | Recommendation |
| --- | --- | --- |
| Name and visibility | Decided on 2026-12-19: `kurochan001/kirimasim-uvm-template`, a public template repository from the planning stage | As stated |
| License | `Apache-2.0 WITH LLVM-exception`, as the series | As stated. UVM is not committed; users fetch it |
| DUT specification | `docs/dut/cmd_dma_spec.docx` and its Japanese version, M1a | Approved at the end of M1a. The maintainer approved version 1.0 on 2026-12-19, and version 1.1, with the [answers](notes/m1b-questions.md) to the questions of M1b and of the trials of M2, on 2026-12-20. Version 1.2 has the answers to two [questions of the trials of M4](notes/m4-trials.md#questions-on-the-specification). The maintainer approved it on 2026-12-20 too. Version 1.3 has the answers to two [questions of the trial of M7](notes/m7-coverage.md#questions-on-the-specification). The maintainer approved it on 2026-12-23 |
| Format of the plan's master | (a) An Excel workbook as the master, with TOML copies beside it. (b) TOML only | (a), as in practice: the specification comes as a Word file, the item table is kept in Excel, and assistants read and write both. The first workbook comes from `dv.py vplan template` |
| Verification plan and schedule | (a) One Excel workbook with the strategy, the criteria, the risks, the schedule and the progress. (b) A Word document for the plan, and Excel for the schedule. (c) Markdown in the repository | (a). One file for an assistant to fill and for scripts to check. A Word document can be written from it when an organization needs one |
| Master of the specification template and the example | (a) The Word files, with the extracted text of the example committed beside it. (b) A text source from which the Word file is generated | (a). The flow is tried on a Word file as people write it, and git still shows each change through `spec.txt` |
| Reading and writing Word files | (a) The Python standard library: the extractor reads with `zipfile` and `xml.etree`, and a small writer in `tests/` builds the test files and the first versions of the Word files. (b) python-docx (MIT, version 1.2.0 on PyPI) | (a). No new dependency. The maintainer then saves the first versions in Word, so that the masters are files saved by Word |
| AI assistants | (a) The documents name Claude, ChatGPT and Microsoft 365 Copilot as examples; nothing in the repository calls an AI service; the trials use Claude, and the maintainer may try others. (b) Add a command that calls an assistant's API | (a). (b) needs API keys and a new dependency, and gives a different draft on each run |
| New dependencies | openpyxl (used by regress); SBY and EQY, for example from YoWASP (E2); the Rust toolchain (building kirimasim-formal); the certificate checkers (UNR path A) | openpyxl decided with the approvals of M0, as M1b reads and writes the workbook, kirimasim-regress depends on it and M4 runs it; this is apart from the choice of the plan's master format. The Rust toolchain and the build of the native checker are needed from the experiments of M2. The others each approved just before use, after checking their versions and licences |
| kirimasim version policy | (a) Pin a release and try `main` weekly. (b) Always `main` | (a) |
| UVM's DPI | (a) `--uvm-dpi` by default, with `UVM_NO_DPI` as the fallback. (b) The reverse | (a), if M0 confirms it with UVM 2020.3.2 (section 7.8) |
| Form of the formal source | (a) Properties embedded in the RTL module. (b) A file generated from a `bind` checker | (a), if the experiment of M2 confirms it (section 8.1) |
| Requests to other repositories | Whether to file the gaps found as issues | Record them automatically; the maintainer decides each issue |
| Registration in kirima-meta and the series tables | Whether and when to register | Decided on 2026-12-24: registered in [kirima-meta#9](https://github.com/kurochan001/kirima-meta/pull/9) without waiting for the end of M9 |
| Where the block assessment lives | Chosen on 2026-12-19: grow it here first. After M9: (a) a repository of its own (provisional name `kirimasim-strategy`), (b) keep it here, (c) move it into kirimasim-regress | Decide after M9, from the trial on another DUT |
| Publishing the documents | (a) Markdown read on GitHub. (b) A static site generator such as MkDocs | (a). (b) is a new dependency, decided after M9 |
| Requirements management | (a) The sheet `requirements` of the workbook, checked by `dv.py vplan check`. (b) A requirements tool such as StrictDoc | (a). (b) only if the requirements outgrow the plan |

## 17. Confirmed (trials of 2026-12-19)

Before writing this plan, three trials ran on the kirimasim 0.6.2 release. Their sources are in [`docs/notes/probes-2026-12-19/`](notes/probes-2026-12-19/README.md).

Environment: Ubuntu 24.04.5 LTS (x86-64, 2 vCPUs, glibc 2.39), the kirimasim 0.6.2 Linux x86-64 release (commit `e5be7a7c9d8d`, built with GNU 13.3.0), gcc 13.3.0, Python 3.13.18. accellera.org could not be reached from the working environment, so UVM came from tag `2020.3.1` (`78c06547`) of `accellera-official/uvm-core` on GitHub.

| Trial | Result |
| --- | --- |
| `bind` and SVA | A checker attached with `bind` appeared at `tb.dut.u_chk`. Properties with `default clocking`, `default disable iff` and `$onehot0` ran. The checker's `cover property` was counted in the coverage `directives` (51 attempts, 0 successes: an example of a UNR target) |
| DPI-C | A shared library built by gcc was loaded with `-sv_lib`, and gave the correct CRC-32C check value `e3069283` ("123456789") |
| Coverage and results | `--coverage`, `--code-coverage=line,branch,toggle` and `--result` were written. The result file's `stage` was `simulation`, with exit code 0 |
| UVM and RAL | A minimal environment with `uvm_reg_hw_reset_seq`, `write`, `mirror(UVM_CHECK)`, `read` and `uvm_reg_predictor` passed with 0 UVM_ERROR and 0 UVM_FATAL. The 2 UVM_WARNING messages concern `UVM_NO_DPI`. Wall time 0.8 s |
| Constrained random | 200 calls of `randomize()` with an implication, `inside` and arithmetic in the constraints all met the constraints. Wall time 3.9 to 4.0 s (about 20 ms per call). At seed 7: READ 48, WRITE 55, FLUSH 97 times; lengths of 1 to 64 only twice. 4 of the 9 cross bins were hit: the 4 impossible bins and READ with a length of 1 to 64 never were, which gives the 81.5% |
| slang's strictness | A variable with an initializer inside a procedure without `automatic` is an error. `small` is a keyword. The `0` flag of `%08h` gives a warning |
| Choosing tests without DPI (after the review) | With `-DUVM_NO_DPI` and `run_test()` without a name, `+UVM_TESTNAME=t_regs` and `+UVM_TESTNAME=t_other` each ran the named test, from source and from saved SIR. UVM 2020.3.1 then reads the plusarg with `$value$plusargs` and reports `NO_DPI_TSTNAME` |
| Saved SIR with DPI-C (after the review) | The bind_dpi trial, saved with `--dump-sir=1` and run with `--load-sir` and `-sv_lib`, printed the same CRC and coverage |
| Code coverage of bound checkers (after the review) | With `--coverage-scope=tb.dut`, the code points of the checker `tb.dut.u_chk` (3 lines, 20 toggle points) were counted besides the DUT's own |
| UVM's DPI (review of plan 0.4) | Compiled without `UVM_NO_DPI` and run with `--uvm-dpi`, the register trial passed with 0 UVM_WARNING, from source and from saved SIR, and `+UVM_TESTNAME` chose the test. Under `UVM_NO_DPI`, `+UVM_VERBOSITY=UVM_NONE` took effect (2 UVM_INFO instead of 7). Three runs of each condition took 0.66 to 0.88 s, with no clear difference |
| `--fail-on-error` and `--max-time` (review of plan 0.4) | With `--fail-on-error` the register trial ended with exit code 0 and no report counted. With `--max-time=100ns` it ended with exit code 4 and the reason `time_limit` |
| Merging covergroups (review of plan 0.4) | `tools/merge_coverage.py` of `v0.6.2` matches instances by type and construction order. Two runs that constructed objects of two classes in different orders merged correctly. A run that constructed one more object of a class first put its hits on another instance: the merge showed two instances at 50% where one monitor had seen both values |
| Feasibility of E1 (review of plan 0.4) | With Z3 5.5.0 (the `z3-solver` package, MIT), outside the checkers, a CRC-32C XOR matrix against a bit-serial form was proved equal in 0.03 s for 8 data bits and in about 11 s for 16, and had no answer in 60 s for 24. A planted fault at 8 bits was found in 0.01 s |

M0 ran with the kirimasim 0.6.2 release and UVM 2020.3.2, on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50440874326) on ubuntu-24.04 ([record](notes/m0-probes.md)):

| Trial of M0 | Result |
| --- | --- |
| UVM 2020.3.2 | The register test passed. Three faulty designs (a write ignored once, PSLVERR once, X in one read) each failed for the intended reason, all with exit code 0 |
| Choice of tests and UVM's DPI | `+UVM_TESTNAME` chose each of two tests, from source and from saved SIR. With `--uvm-dpi` there was no warning, with `UVM_NO_DPI` there were 2, and the time was the same. `--uvm-dpi` is the default |
| Constrained random | With the 4 impossible bins excluded, 200 random calls gave 75.6% to 100% over four seeds, and 9 directed values closed the rest |
| DPI-C with open arrays | Arrays of fixed size work in both directions, from source and from saved SIR. Dynamic arrays and queues are refused, and the macOS archive does not export the functions of `svdpi.h` ([tool gaps](notes/tool-gaps.md) G1 and G2). The passing runs used the Linux archive, and kirimasim built from source on macOS |
| Input form of kirimasim-unr | `scan` sorted 1 hit and 3 missed covers of a toy block. It refused a run with `--timescale` |

M2 has run so far with the kirimasim 0.7.0 archives, on macOS arm64 and in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50509656937) on ubuntu-24.04. Both checkers have run on macOS arm64 ([record](notes/m2-formal.md)):

| Trial of M2 | Result |
| --- | --- |
| Data of changing length through DPI-C | The reference model takes a fixed-size array of 4096 bytes with the length as an argument, in both directions |
| The limits of chapter 7 of the specification | With the memory of its section 7.1, a COPY of 4096 bytes took 515 cycles (limit 640), 64 COPY commands of 512 bytes 4993 cycles (limit 7168), and one NOP 11 cycles (limit 40) |
| Bits of state from `--dump-sir=1` | The SIR gives the width of each signal and lists registers and combinational variables alike, as `Var`. So it does not give the number of state bits (tried with `cmd_dma_arb`) |
| Form of the formal source | Both checkers read the RTL files of the five formal targets as they are, with the assumption `am_reset` added |
| The two checkers compared | The same labels, the same samples for the covers and for the planted bugs that both read. No result contradicts the other. At 16 samples, two assertions of `cmd_dma_burst` have an answer from kirimasim-formal alone |
| Widths of E1 | 8 and 16 bits of data complete on both checkers within 120 s, 32 and 64 do not |
| Bits of state from a checker | The report of kirimasim-formal-native lists each state signal with its width. For `sync_fifo` the sum equals a count by hand. The shell of kirimasim-formal gives the same sums with `get_design_info` |
| Constructs that kirimasim refuses | Two more: arrays of queues of unpacked structures, and a variable index inside a concurrent assertion ([tool gaps](notes/tool-gaps.md) G3 and G4) |

M4 ran with kirimasim 0.7.0 on macOS arm64, on 2026-12-20. The checks with its first part pass in [CI](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50580851216) too, on ubuntu-24.04 and for the first time on macOS (`macos-26`):

| Trial of M4 | Result |
| --- | --- |
| HDL access through UVM's DPI | `uvm_hdl_read` and `uvm_hdl_deposit` reach a signal of an instance, and `uvm_hdl_check_path` refuses a wrong name. One test reads the count of the interrupt block with it (INT-10), as the pins do not show it |
| The speed of `--tier=native` with UVM | One run at a time, three of each, with other programs running: a short test took 1.0 to 1.2 s on the VM and 1.3 to 3.0 s on the native tier, a long one 21 to 26 s and 19 to 25 s. The VM stays the default |
| UVM register coverage | A register with covergroups behind `UVM_CVR_FIELD_VALS` and `UVM_CVR_REG_BITS` samples both. The generated model has none, since `cg_cmd` and the checkers count what matters here |
| How the solver spreads values | In three times 600 commands the weights of `dist` came out as given: 39 to 43 in 100 for four lengths with 40 % of the weight, and 128 to 165 for each of four operations. So a rare value needs a weight of its own or a directed test. In M0 the spread had no `dist` |
| Coverage of the whole design | Twelve runs at a time took 67 runs in 2 minutes and 31 seconds. Code coverage of property statements: kirimasim counts 0 for their line points, also for those that were evaluated |
| Constructs that kirimasim refuses | Six more ([tool gaps](notes/tool-gaps.md), G10 to G15), each with a way around it |

M5 ran in the same way, on the same day ([record](notes/m5-performance.md)):

| Trial of M5 | Result |
| --- | --- |
| The format of measured values | kirimasim-regress reads `measurements.json` from the directory of a run, and compares each value with the limits of the plan as decimal numbers. A missing value and a wrong unit are errors |
| The limits in the environment | 11, 515 and 4993 cycles, as in M2 |
| A bug that only makes the design slow | `wr_half_rate` needs 1026 cycles instead of 515. The test passes, and the regression fails with the limit |
| Shorter bursts | Bursts of 8 beats do not change the values, since the addresses go out ahead of the data. So this is no example of a broken limit |

M6 ran in the same way, on the same day ([record](notes/m6-formal.md)):

| Trial of M6 | Result |
| --- | --- |
| The formal targets | 12 pass on macOS arm64. Both checkers gave each answer, but for `cmd_dma_regs`, which kirimasim-formal-native refuses |
| Limits beyond 16 samples | Three blocks begin in any state of an invariant, which the same check shows. 2 samples then show 45 choices, 33 bursts and every timeout |
| The replay | The 24 counterexamples of the mutants with a property break the same property at the same sample in kirimasim |
| The CRC of 1 to 8 bytes | Both checkers show both sides equal on zero and each single bit, for each number of bytes |
| The depth in 30 s | 4 to 64 samples. The bits of state do not tell it: 62 bits reach 8 samples, and 96 bits reach 64 |
| CI on ubuntu-24.04 | Both checkers build, and the check `formal` passes, in the first [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/50617728489) of its workflow. It took 12 minutes: 4.5 and 3 to build the checkers, and 4.5 for the check. The cache was empty |

M7 ran in the same way, on 2026-12-22, with kirimasim 0.7.1 ([record](notes/m7-coverage.md)):

| Trial of M7 | Result |
| --- | --- |
| Tests for missed points, written by an assistant | 51 of 129 points reached with three seeds, in 18 minutes. No bug of the design, and one error of a covergroup |
| Two sets of covergroups, written apart | 19 of 45 cases had no bin in ours. Over the same 38 runs both count the same, but for commands that are dropped |
| Toggles | They showed that nearly all data was always in the same 2 MiB. Two bugs that lose an upper address bit, planted by hand, passed the test that was tried on each, and fail it now |
| kirimasim-unr on the small blocks | It answers for `cmd_dma_check`, `cmd_dma_irq` and `cmd_dma_log`. It does not take covers of several cycles, nor `cmd_dma_burst`, whose covers stand in a generate block |
| Proofs | One point is a candidate, with a checked certificate. A proof counts only when the assumptions leave the other covers possible |

M8 ran in the same way, on 2026-12-23 ([record](notes/m8-regression.md)):

| Trial of M8 | Result |
| --- | --- |
| New seeds | The first four nightly runs showed errors in six tests and in one count of the scoreboard. None of the failures was one of the design. Then three runs in a row passed, with 321 simulations each |
| The time of a nightly run | 12 to 26 minutes with 10 or 12 jobs on macOS arm64, 3 to 4 of them for the formal targets. 50 minutes on ubuntu-24.04 at GitHub, where the first [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51235899899) of `nightly.yml` passed |
| The planted bugs | All 38 are found, in one minute |
| A status report written by an assistant | 27 figures are those of their source. `dv.py figures` found the one wrong figure of the draft, and finds each figure that is changed by one afterwards ([record](notes/m8-trials.md)) |

M9 applied the template to a second design on 2026-12-23, on macOS arm64 ([record](notes/m9-second-design.md)):

| Trial of M9 | Result |
| --- | --- |
| The second design | 24 files by hand and 42 from the commands. 12 of its 13 items pass, and the last one is a review. All ten planted bugs are found |
| The shared parts | No script and no shared agent had to change, after six corrections of the template |
| `scripts/assess.py` | No change of its code |
| `scripts/new_agent.py` | Its skeletons pass their own tests in 52 runs with different seeds and payloads. 41 faults planted in one by hand are all found |
| The regression of the example after the corrections | 323 simulations and 114 of the 117 items pass, as after M8 |
| The reader test | Four sessions that had not seen the work followed the course, the manual and `ADAPTING.md`, and wrote down 117 places. One stopped a reader and 19 cost time. The documents and the scripts are corrected ([record](notes/m9-reader-test.md)) |
| A design made from the documents alone | The fourth reader took `evt_count` from the specification to the sign-off record without a change of a shared file. 11 of its 12 items pass, and the last one is a review |

The checks ran on WSL2 on 2026-12-23, at `8c6c966`, and the whole regression at `ca32532`. The system there is Ubuntu 24.04.4 for x86-64, with the kernel 6.18.58.1:

| Trial on WSL2 | Result |
| --- | --- |
| The tools | `dv.py doctor` finds the pinned versions. The Linux archive of kirimasim runs, and both formal checkers and the checkers of certificates build |
| The checks of `tools/local_ci.py` | All 15 pass, `formal` and `unr` among them. Other work kept the machine busy, and no checker ran out of time |
| The whole regression, `dv.py regress --tag functional --evidence --formal` | 323 simulations and 114 of the 117 items pass, with the same coverage as on macOS arm64 at `db035c2`. It took 32 minutes with 10 jobs, 3 of them for the formal targets. A first run with 14 jobs, beside other heavy work, did not pass: `t_sq_wrap_4sq` reached its time limit of 25 minutes, and everything else passed |
| `dv.py create` | Its 45 tests pass. A project made by hand, at a path with a blank and Japanese letters, passes its checks ([results](integration/acceptance.md#results)) |

The option `--wave-rerun` ran on 2026-12-27 on Ubuntu 24.04 (x86-64, two CPUs), with kirimasim 0.7.1, kirimasim-regress at `ee3f6af` and UVM 2020.3.1. The pinned UVM 2020.3.2 could not be reached from there:

| Trial of `--wave-rerun` | Result |
| --- | --- |
| The tag `smoke` with the bug `crc_lost_term`, with and without the option | 9 of the 11 jobs fail, and each of them leaves a waveform. Jobs, simulations, seeds, verdicts and coverage are the same |
| A job with six tests, of which two fail | The summary names the waveforms of these two |
| Jobs that reach their limit of time, set to 4 s | Their waveforms go up to the stop, and pywellen reads them |

`kirimasim-main.yml` ran on GitHub for the first time on 2026-12-27, at `0d1e4fc` with kirimasim at `3cc747303988`, and failed ([run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/51998828306)). After the correction its steps ran on the same day on Ubuntu 24.04 (x86-64, two CPUs), with UVM 2020.3.1, the release 0.7.4 of kirimasim and its sources. The pinned version was still 0.7.1 there:

| Trial of `kirimasim-main.yml` | Result |
| --- | --- |
| The first run on GitHub | It took 81 minutes, 24 of them for the build of kirimasim. The simulations of the blocks and all 217 jobs passed. Then `cov-report` refused the sources, because they were not at the pinned commit |
| `dv.py regress --tag functional --evidence`, after the correction | 323 simulations and 107 of the 117 items pass. Seven more rest on a formal target alone, and three are reviews. The coverage of the build with two queues has the percentages of the snapshot `f4-1`, which used 0.7.1. It took 102 minutes |
| The merge program of 0.7.1 on the coverage files of 0.7.4 | It gives the same file as the program of 0.7.4, for the 39 runs of one build. So the sources of the pinned commit still serve another simulator |
| The second [run](https://github.com/kurochan001/kirimasim-uvm-template/actions/runs/52054164597) on GitHub, started by hand at `fae6a85`, with kirimasim at `8b88934888ec`, 71 commits after 0.7.4, and UVM 2020.3.2 | It passes, with the coverage added up. All 217 jobs with their 323 simulations and the 27 items that rest on assertions and covers pass: 107 of the 117 items. The build with two queues reaches 705 of 721 bins, 575 of 576 lines and 434 of 435 branches, as [with 0.7.4](notes/kirimasim-0.7.4.md). The examples of the tool gaps give the results of 0.7.4. It took 87 minutes, 27 of them for the build of kirimasim |

## 18. Not confirmed, and how to check

| Not confirmed | How to check | When |
| --- | --- | --- |
| When kirimasim-regress will read kirimasim coverage. Its plan at `ee3f6af` names no date: this part of its M3b waits for P5.5 and P10 M2b of kirimasim. Until then `scripts/cov_report.py` adds the runs and `regress/runners/evidence.py` judges the covers | Read its HANDOFF.md and plan at each change of the pin. On 2026-12-23 it had no newer commit | At the next change of the pin |
| Whether kirimasim-vscode shows this repository's results as they should look. Its reader at `19292db`, called without the editor, opens a regression, the result and the coverage of a run and the merged coverage. It refuses the output of `analyze` of kirimasim-unr, because it reads that of `scan` | A person opens them in the editor | M9 |
| How cross-references and tables inside tables extract from a file that Word itself saved. Automatic heading numbers, the table of contents and plain tables extract correctly from the four files that the maintainer saved on 2026-12-19 | A small file that the maintainer saves with Word | M1a |
| Whether the bars of the schedule and the chart of progress show the same in LibreOffice as in Excel. In Excel, the maintainer found them in order on 2026-12-20, in a sample with made-up rows | Open the example in both: it has tasks and progress snapshots from M4 onward. The machine of M4 and M8 has no LibreOffice | M9 |
| Whether the assertions of the agents agree with the text of the APB and AXI specifications. They were written from knowledge of the protocols, and two sessions that did not see each other's work agree on them | A person compares each assertion with the specifications of Arm | After version 0.1.0, as the maintainer decided on 2026-12-23. The changelog names it as open |
| How well an assistant does each work of section 2.1 | The trials recorded in `docs/ai/TRIALS.md` | M1a to M9 |
| Whether a person gets through the course and the manual. The reader test of M9 was done by sessions of an assistant, on the pages before their correction, and without the builds of the checkers and the programs with a window | A person who has not seen the work follows them from a fresh clone and writes down where it stops | After M9 |
| How ChatGPT and Microsoft 365 Copilot handle the example specification and the prompt | The maintainer repeats the trial of section 6.5 | M1b or later |
| Whether the steps for a copy hold for a repository that GitHub makes with "Use this template". The check `init` makes its copy from the files of the working tree | The maintainer makes a trial repository and follows the README | After the push of M3b |
| Whether the trial of `--wave-rerun` gives the same with UVM 2020.3.2 and on macOS. The unit tests run a rerun there without a simulator, and `tests/sims/run.py` writes a waveform | Plant `crc_lost_term` in a copy, and run the tag `smoke` with and without the option | At the next work on a machine with the pinned UVM |

## 19. Out of scope

- Several clocks, asynchronous resets, CDC and low power (UPF). They are planned as extensions of the template once the tools support them.
- Gate-level timing simulation (SDF).
- Verification of a whole SoC, and co-verification with software.
- Adopting third-party VIP. If needed, it is planned after checking its licence and its behaviour on kirimasim (for example, kirimasim's P7 records that the AVIPs use `uvm_test_done` and stop with UVM 2020.3).
- Calling AI services from `dv.py`, the scripts or CI (section 16).
- Project management tools such as Microsoft Project or Jira; calendars, holidays and the levelling of people's work.
- Specifications in PDF. The extractor reads Word files only; a PDF is converted by the user, or the Word original is used.
- Comparison with commercial tools.
- VHDL and analog.

## 20. References

### 20.1 Revisions read (2026-12-19)

| Repository | Commit |
| --- | --- |
| kirimasim | `03905277` |
| kirimasim-regress | `ee3f6af` |
| kirimasim-unr | `c29566a` |
| kirimasim-formal | `5cca453` |
| kirimasim-formal-native | `1cecfc1` |
| kirimasim-formal-tests | `43058a8` |
| kirimasim-vscode | `19292db` |
| kirimasim-uvm-tests | `e1b1b374` |
| lsi-verification-handbook | `7293e38` |

The READMEs, plans, HANDOFF.md files and parts of the specifications were read. No other tool of the series was built or run. For the review of plan 0.4, the cited places of kirimasim-unr (`c29566a`), kirimasim-formal-native (`1cecfc1`) and kirimasim (`v0.6.2`) were read again.

### 20.2 Related repositories

- [kirimasim](https://github.com/kurochan001/kirimasim): the simulator
- [kirimasim-uvm-tests](https://github.com/kurochan001/kirimasim-uvm-tests): UVM conformance tests; the pinned UVM release and how it is fetched
- [kirimasim-regress](https://github.com/kurochan001/kirimasim-regress): regression and reports
- [kirimasim-unr](https://github.com/kurochan001/kirimasim-unr): analysis of missed coverage
- [kirimasim-formal](https://github.com/kurochan001/kirimasim-formal), [kirimasim-formal-native](https://github.com/kurochan001/kirimasim-formal-native), [kirimasim-formal-tests](https://github.com/kurochan001/kirimasim-formal-tests): formal verification
- [kirimasim-vscode](https://github.com/kurochan001/kirimasim-vscode): viewing results
- [kirima-meta](https://github.com/kurochan001/kirima-meta): versions across the series

### 20.3 Related examples in lsi-verification-handbook (to read, not to copy)

`local-uvm`, `local-uvm-reg-sequences`, `local-uvm-outstanding`, `local-generated-ral`, `local-descriptor-dma`, `local-performance-monitor`, `local-functional-coverage`, `local-code-coverage`, `local-coverage-unreachable`, `local-equivalence`, `local-formal-replay`, `local-regression-report`. The method documents (`docs/method/`) and record templates (`docs/templates/`) are references too.

### 20.4 Drafting verification plans with AI assistants (read 2026-12-19)

Read for background. No text or code is taken from them.

- Microsoft 365 Insider blog, [Search and import data with Copilot in Excel](https://techcommunity.microsoft.com/blog/microsoft365insiderblog/search-and-import-data-with-copilot-in-excel/4377024): Copilot in Excel can reference Word, Excel, PowerPoint and PDF files.
- [From Concept to Practice: an Automated LLM-aided UVM Machine for RTL Verification](https://arxiv.org/abs/2504.19959): an agent picks function points from the specification.
- [A Multi-Agent Generative AI Framework for IC Module-Level Verification Automation](https://arxiv.org/abs/2507.21694): an agent that generates the verification plan from a parsed specification.
- [GRPO with State Mutations: Improving LLM-Based Hardware Test Plan Generation](https://arxiv.org/abs/2601.07593): a study of how well models reason from a specification to a test plan.
