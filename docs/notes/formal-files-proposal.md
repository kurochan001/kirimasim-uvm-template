# Proposal: formal targets of several files

[日本語](formal-files-proposal.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-23. State: the maintainer took the recommendation for all seven [questions](#questions-for-the-maintainer) on the same day. Step F1 is done: the [guide](../guide/formal-tools.md#a-block-with-other-blocks-inside) has the use, and [Decided while writing](#decided-while-writing) stands at the end. [F2](#step-f2-cmd_dma_wr), [F3](#step-f3-cmd_dma_top) and [F4](#step-f4-cmd_dma_rd) are done too. The text between is the proposal as it was approved, and "today" there is the time before F1.

`dv.py formal` takes a block with one source file. So the checks end at the small blocks, and nothing shows formally that the design connects them in the way that they expect. This proposal takes blocks with other blocks inside, up to the top of the design. It is the second of the three steps towards formal checks of any circuit. The first one was the table and the waveform of a counterexample.

## The main point

A small block assumes something about its inputs: `sync_fifo` assumes that nobody pushes while it is full. Here these assumptions are called its contract. In the check of the block alone they are needed. When the same text is checked inside its parent, a checker still takes them as given, and a parent that breaks them looks right.

The trial shows this with a bug in `cmd_dma_wr`: the limit of two outstanding bursts is taken away.

| The contracts of the inner blocks | What kirimasim-formal says of the bug, 12 samples |
| --- | --- |
| Stay assumptions | All 12 assertions hold. The bug is hidden |
| Become assertions | `u_addresses.am_push` and `u_bursts.am_push` are violated at sample 4 |

So joining the files is the small part of the work. The rule for the contracts is what gives the result its worth.

## What the trial showed

The trial ran on 2026-12-23 on macOS arm64, with the tools of [tools.lock.json](../../tools.lock.json), and with scripts outside this repository. Several checks ran at a time, so the times are a rough guide.

| Question | Result |
| --- | --- |
| Do the checkers take a design in several files? | kirimasim-formal-native and kirimasim-unr take one file. The sources joined into one file work for both checkers |
| Is the joined file the same design? | For the four blocks with several files, `kirimasim inspect` gives the same ports, parameters and instances for the joined file and for the separate ones |
| Do the checkers see the properties of inner blocks? | Yes, both, with a path such as `u_burst.am_next`. Section 8.1 of the plan expected this of one alone |
| Does each checker read the blocks? | kirimasim-formal reads all four. kirimasim-formal-native reads `cmd_dma_wr` and `cmd_dma_rd` after small changes of their text ([below](#6-forms-that-kirimasim-formal-native-refuses)), and refuses `cmd_dma_top` |
| Can a counterexample be replayed? | Yes, in all three that were tried, two of them at the top of the design ([below](#5-results-and-replay)) |

How far the checkers get, from a reset, with the contracts as assertions. The bits include those of the short model of the outside:

| Block | Files | Bits of state and of memories | Samples | kirimasim-formal | kirimasim-formal-native |
| --- | ---: | ---: | ---: | ---: | ---: |
| `cmd_dma_wr` | 3 | 344 and 76 | 16 | 1.1 s | 7.0 s |
| `cmd_dma_rd` | 5 | 282 and 4224 | 16 | 4.7 s | 63.6 s |
| `cmd_dma_top` | 15 | 1635 and 4650 | 24 | 24.6 s | Refused |
| `cmd_dma_top` | 15 | 1635 and 4650 | 32 | 131.2 s | Refused |

At the top, 24 samples are enough for one whole command: the registers are written, a command is fetched and executed, and its completion entry is acknowledged at sample 17. 30 contracts of the inner blocks hold there, and the case of each one occurs.

What this finds:

| Check | Bugs of `mutants/` | Found |
| --- | --- | --- |
| `cmd_dma_top`, 22 samples, with the contracts and the assertions of the FIFO, and no property of its own | 23, all but those of the arbiter, the burst splitter, the completion queue, the interrupt and the CRC | 2: `fifo_overwrite` and `regs_enable_while_busy` |
| `cmd_dma_wr`, 16 samples, with two properties of its own | Its 4 | 2: `wr_data_before_address` and `wr_full_strobe` |

- `regs_enable_while_busy` had no property in [M6](m6-formal.md#the-planted-bugs), because the rule needs the state of the engine, which is outside the register block. The contract of `cmd_dma_cq` finds it at the top.
- Contracts show wrong connections and wrong timing between blocks, and little else. The other bugs need properties of the parent, which somebody has to write. `wr_half_rate` makes the design slow and breaks no rule, so it stays with the performance tests.
- No error of the design was found.

## Proposed changes

### 1. The sources are joined in the working directory

`dv.py formal` writes the sources in the order of `blocks.toml` into one file below `--out`. Both checkers, the replay and the table read this file. It is not committed, so no copy can grow old. Each source keeps its number of lines, and the script turns a line of the joined file back into the file and the line of the source.

A source with `` `include `` is refused with a message at first. A package can stand before the modules that use it.

Not chosen: asking the tools to take several files. kirimasim-formal can do this in its shell, and two tools would have to change. The rule for the contracts needs a changed text in any case.

### 2. Contracts become assertions

In a target with several files, each assumption of a module below the top becomes an assertion in the joined file. The RTL stays as it is.

- The assumptions on the first sample, `am_reset` and `am_first`, stay. They begin with `!started_q`, by which `dv.py unr` knows them already.
- A contract that only the outside can keep stays an assumption when `blocks.toml` names it, with the reason in a comment. The trial has one: software moves the head of the completion queue only over entries that the engine has written (section 9.2 of the specification).
- The report lists every contract that is still assumed. Both checkers name the assumptions that they used. The script compares them with the list, and the target fails when there is one more.
- The case of each contract has to occur, as for the assertions of today. The script adds a cover for it, because only kirimasim-formal-native reports this by itself. A case that does not occur within the depth makes the target fail.

### 3. What a block has shown alone is not shown again

| In a module below the top | In the joined file |
| --- | --- |
| Contracts | Assertions |
| Covers | Left out. They ask what the block can do, and the target of the block answers this |
| Its own assertions, when the module is a target itself and has the same parameters there | Left out |
| Its own assertions in every other case | Stay |

This is a matter of time and of parameters. With all properties, `cmd_dma_wr` took kirimasim-formal-native 213 s for 16 samples, and three assertions had no answer. Without those of `cmd_dma_burst` it took 7 s. `sync_fifo` is a target with 4 words of 8 bits, and the design uses it with 2, 4 and 64 words of 6 to 175 bits. So its assertions stay, and hold there for the sizes of the design.

### 4. Where the rules of the outside stand

- A rule that is true in every simulation stands in the module of the parent as an assumption, as it does today. An example is that `bvalid` comes only after the last beat of data.
- At the top, the outside is a memory and a bus master. A short model of them needs simplifications, such as a memory that answers in order, and the simulation breaks these on purpose. So the model does not belong in the RTL. It gets a wrapper of its own in `tb/formal/`: a module that contains the block, the model and properties on the ports. The report names the simplifications.

The trial ran the top in both ways, with the same results.

In `blocks.toml` this gives two new keys, and `formal` may stand beside several sources:

```toml
[[block]]
name = "cmd_dma_top"
top = "cmd_dma_top"
sources = ["rtl/common/sync_fifo.sv", "...", "rtl/cmd_dma_top.sv"]
clock = "clk"
reset = "rst_n"
formal = 24
formal_wrapper = "tb/formal/cmd_dma_top_env.sv"
formal_assumed = ["u_cq.am_head"]   # 9.2: software moves the head only over entries that the engine has written
refused_by = ["native"]             # the ports of cmd_dma_regs have two dimensions
```

### 5. Results and replay

A target that begins in reset is replayed with its inputs alone. The registers start as X, as in every simulation, and the reset sets them. This is needed at the top for two reasons: the replay tool cannot set a register of an enumeration type, and `left_q` of `cmd_dma_rd` differed after the first edge, because it takes its value from a command in a memory, which nobody can set. All three counterexamples of the trial broke the same assertion at the same sample in this way. Where an X hides the failure, the replay says that it does not confirm it.

`counterexample.txt` names the signals of inner blocks with their path. The report of kirimasim-formal-native has them already. For kirimasim-formal the script has to read the inner scopes of the waveform.

### 6. Forms that kirimasim-formal-native refuses

| Form | Where | Way around it |
| --- | --- | --- |
| An output of an instance that is left open, `.full()` | 4 places in `cmd_dma_wr`, 4 in `cmd_dma_rd`, more at the top | A signal with a name, which nobody reads |
| An output that is connected to `{a, b}` | 1 place in `cmd_dma_wr`, more at the top | One signal, taken apart with `assign` |
| `import p::*;` in the head of a module | Not in this design | `p::name` works |
| In its replay tool: a start value for a register of an enumeration type | `cmd_dma_top` | The replay with the inputs alone |

The first three are still refused at its `main` (`46b8c3a`). With the ways around them both checkers give the same answers for `cmd_dma_wr`, and for `cmd_dma_rd`.

## What a result means

- These checks begin in reset and are bounded. 24 samples at the top are one command and not the wrap of a queue.
- `cmd_dma_arb`, `cmd_dma_burst` and `cmd_dma_irq` hold after any number of cycles, as long as their contracts hold. The parent shows the contracts for the depth of its own check, and no further.
- A target that one checker alone answers says so, as `cmd_dma_regs` does today.
- The simulation keeps checking every contract in every test. The formal check adds the inputs that no test gives.

## What stays out

- UNR for a block with several files. `dv.py unr` leaves such a block out, as today. Later it could ask whether a cover of an inner block can be reached inside its parent. Today a person answers this for the 30 numbers of bursts that no test reaches.
- Other parameters than the defaults, more than one clock, and an asynchronous reset.
- New items of the item table. An item can rest on such a target once its results are known, and a changed row needs an approval.

## Steps

Each step ends with a report.

| Step | Content | Done when |
| --- | --- | --- |
| F1 Scripts | The joined file, the contracts, the two keys, the cases, the replay and the table, with unit tests and a small design of two files in `tests/`. The guides, the reference, `ADAPTING.md` and the rules of the assessment | A wrong connection that is planted in the small design is found and replayed, and the 12 targets of today give the same results |
| F2 `cmd_dma_wr` | The text of the RTL for both checkers, the properties of the block, and the line `Formal` of its bugs | Both checkers agree, and two of its bugs break a property. The whole regression passes, because the RTL has changed |
| F3 `cmd_dma_top` | The wrapper with the model of the outside. The contracts of all inner blocks | Every contract holds and its case occurs. `regs_enable_while_busy` breaks one, and the replay confirms it |
| F4 `cmd_dma_rd` | As F2 | As F2, for the bugs that a property can show |

F2 to F4 change rows of the sheet `strategy`, which says today that these blocks get no formal property. These rows need a new approval. Section 8.1 of the plan changes with F1.

The check `formal` of `tools/local_ci.py` takes three to five minutes today. F2 and F3 add about a minute and a half on the machine of the trial.

## Questions for the maintainer

| | Question | Recommendation |
| --- | --- | --- |
| 1 | Are the sources joined in the working directory, or do we wait for tools that take several files? | Join them |
| 2 | Do contracts always become assertions, with each exception named in `blocks.toml` and in the report? | Yes |
| 3 | Is what a block has shown alone left out in the parent? | Yes |
| 4 | Do rules that a simulation breaks on purpose stand in a wrapper in `tb/formal/`? | Yes |
| 5 | In which order do the blocks come? | `cmd_dma_wr`, `cmd_dma_top`, `cmd_dma_rd`. The first one has two checkers and few files, the second one brings the most contracts |
| 6 | May the text of `cmd_dma_wr` and `cmd_dma_rd` change so that both checkers read it? The logic stays the same | Yes. The other way is `refused_by`, with the answer of one checker alone |
| 7 | May the four forms of the table above become issues of kirimasim-formal-native? | Yes. They go into the list of tool gaps with F1 |

## Not confirmed

- The times on ubuntu-24.04 at GitHub. The machines there are slower, and an answer depends on the time that a checker gets.
- Whether kirimasim-formal-native answers every property of `cmd_dma_wr` in time. With the two properties of the block itself, one of 16 assertions had no answer within 20 s for a question.
- How much of the properties of a parent can be written with little work. The trial wrote two for `cmd_dma_wr`.
- A design of another project. The trial used the example alone.

## Decided while writing

Step F1, 2026-12-23:

| Point | Choice | Reason |
| --- | --- | --- |
| Where the script stands | `scripts/joined.py` joins and changes the text, without a tool. `scripts/formal.py` asks `kirimasim inspect` for the instances and their parameters | A unit test can look at every rule without a checker |
| An assertion of an inner block that stays, and whose case does not occur | A note, and no problem | The parent may never bring the block into this case. It is no contract |
| A target with a wrapper | Its assertions are not left out in another parent | They hold under the rules of the wrapper alone |
| Two instances of one module, and a contract of one of them in `formal_assumed` | Refused with a message, unless every instance is named | The instances share one text |
| An assumption that a macro writes, or one without a label | The first makes the target fail, the second is refused | The script cannot change what it cannot read, and a report has to name what is assumed |
| The table of a counterexample | The block of the property and the one around it. More than 40 signals stay in `counterexample.txt` alone | In the trial the table at the top of the design had 191 rows |
| An input that is tied to a constant | The case of a contract on it cannot occur, so the target fails. There is no key for this | No contract of the example is in this place. It needs a decision when the first one is |
| The small design | `tests/formal/`, with `tests/formal/run.py`. The check `formal` runs it | It works in a project too, which has none of the blocks of the example |

Tried on 2026-12-23 on macOS arm64:

- `tests/formal/run.py`: the three targets pass, and the six planted faults are found. One of them comes from kirimasim-formal alone, so that its waveform is read too.
- In a copy of this repository with the environment of the trial, `dv.py formal` gives the results of the trial: `cmd_dma_wr` with 16 samples in 1.1 s, and `cmd_dma_top` with 24 samples in 30.4 s. The bug `regs_enable_while_busy` breaks `u_cq.am_clear` at sample 14, and the replay confirms it.
- The 12 targets of the repository and its 24 bugs with a line `Formal`: the same answers as before the change, for all 155 properties and pairs, and the same counterexamples.

## Step F2: cmd_dma_wr

Done on 2026-12-23. `cmd_dma_wr` is a formal target with the burst splitter and the two FIFOs inside. Its text has changed in the two places that the [table of the refused forms](#6-forms-that-kirimasim-formal-native-refuses) names, and the logic is the same.

The block had no property. It has 14 now. They speak of the ports, so they follow the specification and not the code:

| Section of the specification | Properties |
| --- | --- |
| 5.5 Data transfers | `ap_place`, `ap_form`, `ap_last`, `ap_strobes`, `ap_complete` |
| 2.3 AXI4 | `ap_aw_stays`, `ap_w_stays`, `ap_address_first`, `ap_two`, `ap_idle` |
| 6.2 Errors of data reads and data writes | `ap_data`, `ap_stop`, `ap_error` |
| None. The head of the source states it, so that a burst can always end | `ap_reads_first` |

Two assumptions stand for the outside. `am_start`: a transfer starts when the block is idle, with 1 to 4096 bytes. `am_response`: the memory answers a burst after it has taken its address and its last beat. Every simulation checks both.

| Point | Choice | Reason |
| --- | --- | --- |
| The number of samples | 12, and not the 16 of the trial | At 12 kirimasim-formal-native has an answer for every property but one. At 14 it had none within a minute. 12 samples hold a transfer of one beat, and a second one up to its end |
| `ap_reads_first` | kirimasim-formal alone answers it, in about 1 s. kirimasim-formal-native has no answer within 20 s | No other property finds a write that begins before its reads |
| How the strobes are checked | No count of the beats: a beat with fewer than 8 bytes is the last one of a burst, none comes after it, and it has been there when the transfer is complete | A comparison of two sums of beats was the slowest question for both checkers |
| `wr_half_rate` | Stays with the performance test PERF-02 | It breaks no rule of the specification |

Results on macOS arm64:

- 26 assertions hold and 12 covers are reached. kirimasim-formal takes 4 s, and kirimasim-formal-native 51 s.
- Six of the assertions are contracts of the inner blocks. The case of each occurs.
- `wr_data_before_address`, `wr_data_stops` and `wr_full_strobe` break a property at the samples 5, 4 and 6. Both checkers find them, and the replay confirms them. The proposal expected two of them.
- Fourteen more faults, planted by hand in copies and tried with kirimasim-formal, are all found: among them a wrong address, a burst that is one beat too long, a third burst, an early `idle`, and data that waits for AWREADY. Each of the 14 properties breaks for at least one fault or bug.
- The whole regression passes at `b8bf7a3` as before: 323 simulations and 114 of the 117 items, in 14 minutes. The other three are the reviews. The tests reach the six new covers. It is the snapshot `f2-1` in the sheet `progress`.

What it does not show: 12 samples do not see the last beat of a burst of 16, a long transfer, or a third transfer. The values of WDATA are not compared. The simulation covers these, with the reference model.

## Step F3: cmd_dma_top

Done on 2026-12-23. The whole design is a formal target, with [cmd_dma_top_env.sv](../../tb/formal/cmd_dma_top_env.sv) around it. No file of the RTL has changed.

The wrapper has a bus master and a memory. They leave this out, and the simulation does it:

- The memory answers reads and writes each in the order in which it took their addresses, and never mixes the beats of two bursts.
- The wrapper has no rule on what software may write. `formal_assumed` names the one contract that needs such a rule: `u_cq.am_head` says that the head of the completion queue moves only over entries that the engine has written (section 9.2 of the specification).

Everything else is free: every wait, every response, every word of the memory and so every command, and every access of the registers.

The wrapper has 11 properties of the ports:

| Section of the specification | Properties |
| --- | --- |
| 3 Clocks and reset | `ap_reset` |
| 2.3 AXI4 | `ap_ar_stays`, `ap_aw_stays`, `ap_w_stays`, `ap_ar_form`, `ap_aw_form`, `ap_four_reads`, `ap_two_writes`, `ap_address_first` |
| 5.7 Completion queue | `ap_entry_last` |
| None. The model counts on RREADY and BREADY being 1 | `ap_ready` |

| Point | Choice | Reason |
| --- | --- | --- |
| The number of samples | 24, as in the proposal | At 16 a third of the cases does not occur. At 20 all do. The bug `top_stop_kept` needs 23 |
| The proposal asked for the contracts alone | Properties of the ports too | Four of the bugs below break no contract, and the time is nearly the same |
| A variable index inside a property | The model gives the word a name first | kirimasim refuses the index, so no counterexample could be replayed |
| The name of a contract in the item table | `dv.py vplan check` knows labels with a path, such as `u_dut.u_cq.am_clear`, and the labels of the wrapper | An item could not name them before. No item does yet |

Results on macOS arm64:

- 58 assertions hold and 37 covers are reached, in 36 s. 32 of the assertions are contracts of the inner blocks, and the case of each occurs. kirimasim-formal alone reads the design.
- Four more bugs name a property now. None of them had one before, and the replay confirms each:

| Bug | Property | Sample |
| --- | --- | ---: |
| `regs_enable_while_busy` | `u_dut.u_cq.am_clear`, a contract | 14 |
| `top_fetch_not_counted` | `ap_four_reads` | 18 |
| `entry_current_head` | `ap_w_stays` | 19 |
| `top_stop_kept` | `u_dut.u_wr.am_start`, a contract | 22 |

- Three bugs with a property in a block of their own break one here too: `cq_no_wait_for_response`, `burst_over_4k` and `wr_data_before_address`.
- Ten more faults, planted by hand in copies of `cmd_dma_top`, are all found: among them a response that goes to the wrong block, a completion entry before the data has ended, and a missing connection of `clear`. Each of the 11 properties breaks for at least one fault or bug. The replay confirms every counterexample but three of one fault, where a register without a reset leaves an X.
- No error of the design was found.

What it does not show: 24 samples hold one short command and the beginning of the next one. Nine of the sixteen bugs that were tried stay hidden here, those of the statistics, the CRC and the content of an entry among them: no property speaks of these values. The simulation covers them, with the reference model.

## Step F4: cmd_dma_rd

Done on 2026-12-23. `cmd_dma_rd` is a formal target with the burst splitter, the two FIFOs and the step of the CRC inside. Its text has changed where the [table of the refused forms](#6-forms-that-kirimasim-formal-native-refuses) names it: the four outputs of the FIFOs that nobody reads have names now. The logic is the same.

The block had no property. It has 15 now:

| Section of the specification | Properties |
| --- | --- |
| 5.5 Data transfers | `ap_beats`, `ap_place`, `ap_form`, `ap_complete`, `ap_idle` |
| 5.6 CRC | `ap_crc_start`, `ap_crc_waits`, `ap_crc_bytes` |
| 6.2 Errors of data reads and data writes | `ap_stop` |
| 6.5 Error log | `ap_error`, `ap_error_addr`, `ap_error_resp` |
| None. The head of the source states it, so that RREADY can always be 1 | `ap_room`, `ap_asks`, `ap_kept` |

Four assumptions stand for the outside. `am_start`: a transfer starts when the block is idle, with 1 to 4096 bytes. `am_take`: a burst is taken only when the block asks for one, and when fewer than 4 are outstanding. `am_beat`: the memory answers the bursts in the order of their addresses, each with its beats. `am_pop`: the writes take data only when there is some. Every simulation checks them. In the check of `cmd_dma_top` they are contracts, 36 there now in place of 32, and all of them hold.

| Point | Choice | Reason |
| --- | --- | --- |
| The number of samples | 9, and not the 16 of the trial | At 9 both checkers answer every property. At 10 kirimasim-formal-native has no answer for `ap_asks` within 20 s. 9 samples hold a transfer and the next one, or the four bursts that take all the room of the FIFO |
| The number of beats of a transfer | `ap_beats` compares it alone, at the start | When the model counted the beats in a way of its own, the later properties had no answer from kirimasim-formal-native |
| The address of an error | The model keeps the addresses of up to four bursts | A sum of the beats says the same and takes longer |
| The CRC | When it begins and moves, and which bytes count. Not its value | `cmd_dma_crc_bytes` shows the step, and the simulation compares the values |

Results on macOS arm64:

- 27 assertions hold and 12 covers are reached. kirimasim-formal takes 4 s, and kirimasim-formal-native 38 s. All 15 targets take less than 3 minutes.
- Six of the assertions are contracts of the inner blocks. The case of each occurs.
- `rd_crc_after_error` and `rd_stale_data` break a property at the samples 3 and 5. Both checkers find them, and the replay confirms them. These are the two bugs that were planted in this block.
- Seventeen more faults, planted by hand in copies and tried with kirimasim-formal, are all found: among them a wrong address, a burst without room for its data, an early `idle`, a CRC that takes the bytes after the end of the source, and an error that only the last beat shows. Each of the 15 properties breaks for at least one fault or bug.
- The whole regression passes at `c171c3d` as before: 323 simulations and 114 of the 117 items, in 20 minutes. The other three are the reviews. The tests reach the six new covers. It is the snapshot `f4-1` in the sheet `progress`.
- No error of the design was found.

What it does not show: 9 samples do not see the end of a burst of 16 beats, and so no burst that waited until the writes had taken data out. The values of the data and of the CRC are not compared. The simulation covers these, with the reference model.
