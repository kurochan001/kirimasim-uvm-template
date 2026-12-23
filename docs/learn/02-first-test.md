# Chapter 2: running the first test and reading its log

[日本語](02-first-test.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.
After this chapter you can run a test, read its log, and say why a run passed.

## The test

`t_smoke` is the first test to run after each change. It switches the engine on, gives it one command, and waits for the completion. The command is a COPY of 64 bytes. The test touches every part: the registers, the memory, the engine and the checks.

## Exercise

1. Run it from the top of the repository:

   ```sh
   python3 scripts/dv.py sim --test t_smoke
   ```

   The first run builds the testbench, which takes longer. The last line is the verdict:

   ```text
   pass  t_smoke  seed 1  work/sim/t_smoke-1
   ```

2. Open `work/sim/t_smoke-1/run.log`. Find the four lines below. The names of the files are left out here:

   ```text
   UVM_INFO @ 0: reporter [RNTST] Running test t_smoke...
   UVM_INFO ... @ 1115000: uvm_test_top.env.scoreboard [SCOREBOARD] SCOREBOARD: expected 1 completed 1 extra 0 missing 0 duplicate 0
   UVM_INFO ... @ 1115000: reporter [REGISTERS] REGISTERS: operations 31 failed 0
   UVM_INFO ... @ 1115000: reporter [GOALS] GOALS: named 0 reached 0
   ```

3. Find the summary of UVM below them, with the number of messages for each severity.
4. Run the test again with `--seed 2`, and compare the two logs. What differs?
5. Run a test that does not exist: `python3 scripts/dv.py sim --test t_smok`. Read the message.
6. Make the run fail. Open `tb/seq/cmd_dma_command_vseqs.svh` and change `run_all(1)` in `cmd_dma_smoke_vseq` to `run_all(2)`: the test now waits for a command that nobody has given. Before you run it, write down what you expect. Run it, read the reasons, and undo the change.

What you should see:

- Step 4: only the first lines differ, with the seed and the paths. `t_smoke` gives one fixed command, so the seed changes nothing in it. Two seeds of `t_backpressure` give different commands.
- Step 6: the test waits until its limit and stops with `UVM_FATAL` and the ID `HANG`: `no completion entry 1 after 20000 cycles`.

Three kinds of lines in the log look odd and are no errors:

| Line | What it says |
| --- | --- |
| `[PERF]` | The values that the performance monitor has measured. [Chapter 9](09-performance.md) uses them |
| `GOALS: named 0 reached 0` | A test can name [goals](../GLOSSARY.md#goal), cases that it has to reach. This one names none |
| `property attempts still pending at end of simulation` | Assertions that had begun to look at something when the simulation ended. They have neither passed nor failed |

## How to read a message

Each line of UVM has the same parts:

| Part | In the second line above |
| --- | --- |
| Severity | `UVM_INFO`. The others are `UVM_WARNING`, `UVM_ERROR` and `UVM_FATAL` |
| File and line | Where the message stands in the source |
| Time | `@ 1115000`, in picoseconds: 1115 ns. The clock has a period of 10 ns, so this is cycle 111 when the first rising edge counts as 0 |
| Component | `uvm_test_top.env.scoreboard`, the path in the tree of the components |
| ID | `[SCOREBOARD]`. Search for it in the source to find the message |

Read a failing log from the top, and stop at the first error. What follows is often a consequence of it.

## Why a run passes

A log without an error is not enough. A test that never started has no error either. So `scripts/verdict.py` wants to see that something happened:

- The log names the test that you asked for, and has the summary of UVM with no error and no fatal.
- The line `SCOREBOARD` says that at least one command was expected, and that all were completed. `extra`, `missing` and `duplicate` are 0.
- The simulator wrote its result file and ended normally, with no failed assertion.

Each of the three sources sees what the others cannot:

![Three sources of evidence, and one verdict](../diagrams/verdict_sources.svg)

| Source | Alone, it misses |
| --- | --- |
| The exit code | Errors of UVM. The run still ends with 0 |
| The log | A simulator that stopped in the middle. The lines up to there look healthy |
| The result file | Errors of UVM, and whether the right test ran |

The [user manual](../manual/USER_MANUAL.md#judge-a-run) has the whole list, and the [description of the environment](../guide/environment.md#where-an-error-shows) says what each ID of an error means.

## Questions

1. `kirimasim` ends with exit code 0, and the log has one `UVM_ERROR`. Can this happen, and has the run passed?
2. The line says `expected 0 completed 0 extra 0 missing 0 duplicate 0`. Why is this a failure?
3. Where do you look first when the log ends without a summary of UVM?
4. `REGISTERS: operations 31`. The test gave one command. Where do 31 accesses come from?

## Answers

1. It can: UVM ends a test with errors in the normal way, when no option asks for something else. The run has failed. This is why a script decides from the log, the result file and the exit code together.
2. Nothing was checked. A scoreboard that is not connected, or a test that gives no command, would look like this.
3. At the last lines, and at the limit of time. The simulation was stopped from outside, crashed, or a `UVM_FATAL` ended it.
4. A single COPY led to 31 register accesses. The last three reads let the performance monitor compare the statistics with its own counts.

| Stage | Accesses | What happens |
| --- | ---: | --- |
| `host.start` | 14 | Five setup writes, four per queue for two queues, then enable the engine |
| `run_all` | 3 | Write SQ_TAIL and CQ_HEAD, then read STATUS once |
| `check_registers` | 11 | Check status, queues, statistics, errors and interrupts |
| `read_statistics` | 3 | Read STAT_CPL, STAT_BYTES and STAT_CYCLES |

This is the breakdown for `t_smoke` at seed 1. If `wait_idle` polls STATUS again, the count increases.
