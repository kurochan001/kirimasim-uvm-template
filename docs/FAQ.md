# FAQ

[日本語](FAQ.ja.md) · This English text is the main version; where the two differ, this text holds.

Questions met while building and using the environment. Each milestone adds its own.

## General

### What can I do with this repository now?

Read the specification and the RTL of the example design, [simulate it](manual/USER_MANUAL.md#simulate-the-parts) against its reference model, plant bugs in it, and draft a verification item table for a design of your own. The agents for the buses are there. The UVM environment that joins them to a design comes with M4 of the [plan](PLAN.md#15-milestones).

### What do I do first after copying the template?

Run `python3 scripts/dv.py init --name <your block>`. It shows what it would remove and write, and `--apply` does it. Until then the example design is in the way: the commands find its workbooks beside yours, and the checks hold your files to the rules of this repository. The [user manual](manual/USER_MANUAL.md#make-a-project-from-a-copy) has the details.

### Which simulators and tools do I need?

Only open-source ones: kirimasim, Python and a C++ compiler now, and the other tools of the series later. The [user manual](manual/USER_MANUAL.md#set-up) lists them. No commercial tool runs or judges anything here.

### Why is UVM not in the repository?

The plan keeps third-party libraries out. `dv.py fetch-uvm` fetches the release from Accellera and checks its SHA-256, so that everyone uses the same files.

### Why does UVM come from Accellera and not from GitHub?

The tags of `accellera-official/uvm-core` on GitHub ended at 2020.3.1 on 2026-12-19, and the template uses 2020.3.2.

## Running tests

### My test ended with exit code 0. Did it pass?

Not necessarily. UVM reports an error as a message, and the run still ends with exit code 0. In the trials of M0, each of the three faulty designs ended with 0. Use [`scripts/verdict.py`](manual/USER_MANUAL.md#judge-a-run).

### Why does a run need `--max-time`?

A test that waits for something that never comes would not end. With `--max-time` the run stops with exit code 4 and the reason `time_limit`, and the verdict is a failure.

### Is `--uvm-dpi` the default?

Yes, from M0 on. UVM 2020.3.2 passed the trials with it, without a UVM warning. With `UVM_NO_DPI` the same tests pass too, with 2 warnings, and UVM says that it may drop that mode. It stays as a fallback ([results](notes/m0-probes.md#test-selection-and-uvms-dpi)).

### Why are 200 random values not enough for a small cross?

The solver does not spread values evenly. In the trial, a write of 1 to 64 bytes did not come once in 200 calls. Reach each possible combination with directed values too, and put the impossible ones in `ignore_bins` ([results](notes/m0-probes.md#constrained-randomization)).

## Limits of the tools

### Can I pass a dynamic array or a queue to DPI-C?

Not with kirimasim 0.7.0: it ends with exit code 2 and `DPI-C open array actual without fixed unpacked storage`. An array of fixed size works. This is gap G1 in the [tool gaps](notes/tool-gaps.md).

### My DPI-C library does not load on macOS. Why?

If the message names a symbol such as `_svGetArrElemPtr1`, the library uses functions of `svdpi.h`, which the macOS archive of kirimasim 0.6.2 does not export. The archive of 0.7.0 exports them. This was gap G2 in the [tool gaps](notes/tool-gaps.md).

### kirimasim-unr refuses my simulation. What does it accept?

It reads the command line in the result file. It refuses options that it does not know, such as `--timescale`, and it needs to find the sources: with an absolute path in `--result`, the paths of the sources must be absolute too ([results](notes/m0-probes.md#input-form-of-kirimasim-unr)).

## AI assistants

### What may I give to an AI assistant?

The specification and the files of the example are invented, so any assistant can work on them. A real design or specification goes only to an assistant that your organization approves for it. It never goes into this repository or an issue.

### May an assistant decide that a test passed?

No. Scripts and tools judge, and people approve. Section 2.1 of the [plan](PLAN.md#21-work-given-to-ai-assistants) lists what is and is not given to an assistant.
