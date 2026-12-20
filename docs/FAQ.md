# FAQ

[日本語](FAQ.ja.md) · This English text is the main version; where the two differ, this text holds.

Questions met while building and using the environment. Each milestone adds its own.

## General

### What can I do with this repository now?

Read the specification and the RTL of the example design, [run its tests](manual/USER_MANUAL.md#run-a-test) in a UVM environment, run a [regression](manual/USER_MANUAL.md#run-a-regression) with its coverage, plant bugs in the design, and draft a verification item table for a design of your own. The [plan](PLAN.md#15-milestones) lists what comes later, such as the limits of the performance and the sign-off.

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

### Do more seeds reach the bins that are left?

Only where the chance is fair. The solver gives the weights of a `dist` quite exactly: in three times 600 random commands, the four operations came 128 to 165 times each, and the four special lengths in 39 to 43 of 100 commands, where the weights give 40. But a value that has one chance in 4096 does not come. Give such a value a weight, or set it in a directed test ([chapter 7 of the course](learn/07-random.md)).

### Is `--tier=native` faster?

Little, for these tests. On 2026-12-20 a test of 1.0 s on the VM took 1.3 s, and one of 21 to 26 s took 19 to 25 s, on macOS arm64 while other programs ran. It also needs a C++20 compiler. So the default of kirimasim, the VM, is used.

### A test went on until the limit of time. What is wrong?

A wait without a limit. The design stopped, and the test waits for something that does not come. Each wait of the environment has a limit of 20000 cycles and reports `HANG`. Use `wait_done`, `wait_held` and `take` in place of a loop of your own.

### Why does a simulation get slower the more data it keeps?

Passing a large array that is a member of a class by reference, or copying one, takes time for each element. The memory of the agent therefore keeps lines of 8 bytes and not single bytes, and the tests use the same places again ([description of the environment](guide/environment.md#the-memory)).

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
