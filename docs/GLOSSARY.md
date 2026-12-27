# Glossary

[日本語](GLOSSARY.ja.md) · This English text is the main version; where the two differ, this text holds.

The terms of this repository: a short definition, where it is used, and the clause of the standard when there is one. "The plan" is the [development plan](PLAN.md).

## Terms by subject

| Subject | Terms |
| --- | --- |
| Planning | [Requirement](#requirement), [Quote](#quote), [Verification item](#verification-item), [Verification plan](#verification-plan), [Priority](#priority), [Block](#block), [Assessment](#assessment), [Exclusion](#exclusion), [Sign-off](#sign-off), [Validation](#validation) |
| Testbench and UVM | [Testbench](#testbench), [UVM](#uvm), [Agent](#agent), [Passive agent](#passive-agent), [Driver](#driver), [Sequencer](#sequencer), [Sequence](#sequence), [Virtual sequence](#virtual-sequence), [Item](#item), [Monitor](#monitor), [Analysis port](#analysis-port), [Virtual interface](#virtual-interface), [Phase](#phase), [Objection](#objection), [Factory](#factory), [Skeleton](#skeleton) |
| Registers | [Register model](#register-model), [Mirror](#mirror), [Volatile](#volatile), [Adapter](#adapter), [Predictor](#predictor), [PSLVERR](#pslverr), [W1C](#w1c) |
| Checks | [Scoreboard](#scoreboard), [Reference model](#reference-model), [DPI-C](#dpi-c), [Open array](#open-array), [Checker](#checker), [bind](#bind), [SVA](#sva), [Assertion](#assertion), [Property](#property), [Sampled value](#sampled-value), [Vacuous pass](#vacuous-pass), [X](#x) |
| Stimulus | [Stimulus](#stimulus), [Directed test](#directed-test), [Constrained random](#constrained-random), [Constraint](#constraint), [Seed](#seed), [Goal](#goal) |
| Coverage | [Coverage](#coverage), [Functional coverage](#functional-coverage), [Code coverage](#code-coverage), [Covergroup](#covergroup), [Coverpoint](#coverpoint), [Bin](#bin), [Cross](#cross), [Cover property](#cover-property), [Evidence](#evidence) |
| Formal | [Formal verification](#formal-verification), [Formal target](#formal-target), [Assumption](#assumption), [Contract](#contract), [Wrapper](#wrapper), [Sample](#sample), [Bounded check](#bounded-check), [Depth](#depth), [Invariant](#invariant), [Proof](#proof), [Counterexample](#counterexample), [Witness](#witness), [Equivalence check](#equivalence-check), [Miter](#miter), [Replay](#replay), [UNR](#unr) |
| Performance | [Performance monitor](#performance-monitor), [Latency](#latency), [Throughput](#throughput), [Limit](#limit) |
| Runs | [Build](#build), [Saved SIR](#saved-sir), [Tier](#tier), [Result file](#result-file), [Verdict](#verdict), [Waveform](#waveform), [Smoke test](#smoke-test), [Regression](#regression), [Nightly regression](#nightly-regression), [Master seed](#master-seed), [Runner](#runner), [Tag](#tag), [Pinned version](#pinned-version), [Mutant](#mutant), [Entry point](#entry-point), [Exit code](#exit-code), [Not run](#not-run) |
| Buses | [APB](#apb), [Wait state](#wait-state), [AXI4](#axi4), [Handshake](#handshake), [Source and sink](#source-and-sink), [Burst](#burst), [Beat](#beat), [Strobe](#strobe), [Response](#response), [Outstanding](#outstanding), [Interleaving](#interleaving), [Back-pressure](#back-pressure) |
| The example cmd_dma | [DUT](#dut), [Queue](#queue), [Doorbell](#doorbell), [Fetch](#fetch), [Completion entry](#completion-entry), [Phase bit](#phase-bit), [Arbitration](#arbitration), [Host](#host) |

## Words that are easily mixed up

| Words | The difference |
| --- | --- |
| Verification, [validation](#validation) | Does the design do what the specification says? Does the specification say what people need? |
| [Assertion](#assertion), [assumption](#assumption), [cover property](#cover-property) | It must hold. The inputs will keep to it. It should happen at least once |
| [Functional](#functional-coverage) and [code coverage](#code-coverage) | Cases that people have named, and lines that the design has. Each is blind where the other sees |
| [Monitor](#monitor), [checker](#checker), [scoreboard](#scoreboard) | Sees what happens on one bus. Checks rules in each cycle. Compares whole commands with what they should do |
| [Bounded check](#bounded-check), [proof](#proof) | Holds up to a depth. Holds always |
| [Assumption](#assumption), [contract](#contract), [invariant](#invariant) | What a check takes as given. The assumptions of a block on its inputs. What the block itself keeps true of its state |
| [Sample](#sample), cycle | A moment at which the checkers look. The time between two of them: 2 samples have one cycle between them |
| Testbench, [wrapper](#wrapper) | Gives chosen inputs in a simulation. Allows every input that the outside could give, for a formal check |
| [Counterexample](#counterexample), [witness](#witness) | Inputs that break a property. Inputs that reach a cover |
| [Item](#item), [verification item](#verification-item) | A transaction in UVM. A row of the item table |
| [Phase](#phase), [phase bit](#phase-bit), the phases of [APB](#apb) | Steps of a UVM simulation. A bit of a completion entry. The two cycles of an access |
| [Mirror](#mirror), the value in the design | What the model believes. What the flip-flops hold |
| [Driver](#driver), driver software | A component of UVM for one bus. The program of the host, which `cmd_dma_host` plays |
| [Result file](#result-file), [verdict](#verdict) | What the simulator reports. What the script concludes from all the evidence |
| [Build](#build), run | Compiled once. Started for each test and seed |
| [Not run](#not-run), failed | Nothing was judged, because a tool is missing. It ran and found a problem. Neither is a pass |
| [Latency](#latency), [throughput](#throughput) | How long one piece of work takes. How much work is done in a time |

## Adapter

The object that turns an access of the [register model](#register-model) into an [item](#item) of an agent, and the answer back. Here it is `apb_reg_adapter` in `tb/agents/apb/`. IEEE 1800.2.

## Agent

The [UVM](#uvm) component for one bus: a [driver](#driver), a sequencer and a [monitor](#monitor), with their configuration. A passive agent has the monitor without the driver. Used in section 7.2 of the plan.

## Analysis port

The port through which a component of UVM hands an item to everyone who is connected, without knowing who that is. The [monitor](#monitor) calls `ap.write(item)`. It is one of the TLM ports (transaction level modeling). Explained in [chapter 3 of the course](learn/03-uvm-blocks.md#ports). IEEE 1800.2.

## APB

A simple bus of Arm for registers. Each transfer moves one word in two phases, setup and access, and there are no bursts. The example uses APB4, with the `apb_agent` on the other side.

## Arbitration

The choice of who comes next when several want the same thing. cmd_dma chooses among its submission [queues](#queue), in round robin or in weighted round robin ([examples](dut/overview.md#which-queue-comes-next)).

## Assertion

A statement of what must hold, which the simulator checks at each clock edge. When it fails, the run fails. Its label starts with `ap_` here. The language for it is [SVA](#sva). IEEE 1800-2023, 16.14.1.

## Assessment

What `dv.py assess` does: it gathers facts about each [block](#block) and names candidates for the methods. It decides nothing. Used in section 5.1 of the plan ([rules](strategy/assessment-rules.md)).

## Assumption

A statement of what the inputs of a block will do. A formal check takes it as given, and a simulation checks it like an assertion. One that is too strict hides bugs. Its label starts with `am_` here. IEEE 1800-2023, 16.14.2.

## AXI4

The bus of Arm for memory. It has five channels, each with its own [handshake](#handshake), and moves data in [bursts](#burst) with IDs. The example uses 64 bits of data and 32 bits of address, with the `axi4_mem_agent` on the other side.

## Back-pressure

What a receiver does that holds READY at 0: the sender has to wait. The settings `ar_stall`, `aw_stall` and `w_stall` of the memory make it, and the test `t_backpressure` uses them.

## Beat

One transfer of data within a [burst](#burst), in one [handshake](#handshake). With 64 bits of data it holds 8 bytes.

## Bin

A counter of a [covergroup](#covergroup). It counts how often a value or a combination of values was seen. `ignore_bins` takes out what cannot happen. Used in the coverage of section 7.5 of the plan. IEEE 1800-2023, 19.5.

## bind

A SystemVerilog statement that puts an instance, such as a checker, into a module without changing the source of that module. Used for the checkers of section 7.4 of the plan. IEEE 1800-2023, 23.11.

## Block

A part of the design with a row of its own in [blocks.toml](strategy/blocks.toml): its sources, its top module, its clock and its reset. The [assessment](#assessment) and the strategy of the plan have one row for each.

## Bounded check

A formal check of every behaviour up to a number of clock cycles, the depth. It says nothing about later cycles, so it is not a proof. Used in section 8 of the plan.

## Build

A testbench that is compiled once and saved, so that each run only loads it. `tb/sim.toml` lists the builds, and `work/build/` holds them. It is made again when a source, an option or a tool changes. Compare [saved SIR](#saved-sir).

## Burst

Several [beats](#beat) that follow one address. cmd_dma uses 1 to 16 beats, and a burst of AXI4 never crosses a multiple of 4096 bytes ([example](dut/overview.md#how-a-transfer-is-split)).

## Checker

A module that holds assertions and covers about a design, and is attached to it with [bind](#bind). Those of the example are in `tb/sva/`. They are ordinary modules, and not the construct `checker` of the language.

## Code coverage

A measure of which lines and branches of the design ran, and which bits changed. It does not say that the results were right. Used in section 7.5 of the plan. kirimasim writes it with `--code-coverage`.

## Completion entry

The 16 bytes that cmd_dma writes into the completion [queue](#queue) for each command: the status, the ID of the command, the CRC and the [phase bit](#phase-bit). Section 5.7 of the specification.

## Constrained random

Stimulus that a solver chooses at random among the values that the constraints allow. Used in the sequences, and in the trial `randomize`. IEEE 1800-2023, clause 18.

## Constraint

A condition that random values have to meet. `dist` gives some values more weight than others, and a `soft` constraint gives way to another one. Explained in [chapter 7 of the course](learn/07-random.md). IEEE 1800-2023, 18.5.

## Contract

The [assumptions](#assumption) of a block on its inputs: what it asks of the blocks around it, such as no push into a full FIFO. A check of the block alone takes them as given. Inside another block they are checked as assertions ([guide](guide/formal-tools.md#a-block-with-other-blocks-inside)).

## Counterexample

A sequence of inputs, found by a formal check, that makes a property fail. Used in section 8.3 of the plan.

## Cover property

A statement that counts how often a described behaviour happened. A cover that was never hit is a question: is a test missing, or can it not happen? Used in the checkers and by [UNR](#unr). IEEE 1800-2023, 16.14.3.

## Coverage

The answer to one question: what have the tests not done yet? See [functional coverage](#functional-coverage) and [code coverage](#code-coverage). It never says that the design is right. Explained in [chapter 8 of the course](learn/08-coverage.md).

## Covergroup

A description of the values and combinations that the tests should produce, with a count for each [bin](#bin). Used in section 7.5 of the plan. IEEE 1800-2023, 19.3.

## Coverpoint

One value that a [covergroup](#covergroup) watches, divided into [bins](#bin). `cp_len[4]` in a report is the fifth bin of the coverpoint `cp_len`. IEEE 1800-2023, 19.5.

## Cross

The combinations of two or more [coverpoints](#coverpoint), each with a bin of its own. Combinations that cannot happen are taken out. IEEE 1800-2023, 19.6.

## Depth

The number of clock samples that a [bounded check](#bounded-check) looks at. The result holds up to there.

## Directed test

A test whose values a person has chosen. It reaches the cases that [constrained random](#constrained-random) stimulus hits too rarely, such as one value in 4096.

## Doorbell

A register to which software writes an index, to announce new commands or free entries. Nothing can be read back from it. SQ_TAIL and CQ_HEAD in the example.

## DPI-C

The interface through which SystemVerilog calls C and C++ functions, and they call back. Used for the reference model. IEEE 1800-2023, clause 35.

## Driver

The component of UVM that turns a transaction into signals on the bus. Used in every active agent. IEEE 1800.2.

## DUT

Design under test: the design that the environment checks. The example is `cmd_dma` (section 4 of the plan).

## Entry point

The one command with which every task starts: [scripts/dv.py](../scripts/dv.py). It reads the command line and calls the script that does the work. The [guide to dv.py](guide/dv-py.md) describes it. Used in section 12 of the plan.

## Equivalence check

A formal check that two implementations give the same outputs for the same inputs. Used for the two forms of the CRC (section 8.2 of the plan).

## Evidence

What shows an item that no single test can show: an assertion that held in every run, a cover that matched, or a complete covergroup. `regress/runners/evidence.py` judges it after the simulations ([reference](manual/REFERENCE.md#evidence-for-an-item)).

## Exclusion

A coverage point that is taken out of the count because it cannot happen. It needs a sentence of the specification or a proof, and the approval of a person. That a point is hard to reach is no reason.

## Exit code

The number with which a command ends. For `dv.py`: 0 done, 1 a problem, 2 a wrong command line, 3 a part [not run](#not-run), 4 nothing to check. CI and `tools/local_ci.py` read it. The [guide to dv.py](guide/dv-py.md#exit-codes) says where each one comes from.

## Factory

The part of UVM that creates objects. A test can tell it to give another class in place of the one that was asked for. Explained in [chapter 3 of the course](learn/03-uvm-blocks.md#configuration-and-the-factory). IEEE 1800.2.

## Fetch

The read [burst](#burst) with which cmd_dma brings one command from a submission [queue](#queue). Section 5.3 of the specification.

## Formal target

A block that has the key `formal` in [blocks.toml](strategy/blocks.toml), or a pair of modules that are compared. `dv.py formal` checks all of them, or those of `--block`.

## Formal verification

Checks that look at every legal input up to a depth, or at every input at all, and not only at those that a test happens to try. Here: [bounded checks](#bounded-check) of properties, [equivalence checks](#equivalence-check) and [UNR](#unr). Used in sections 8 and 9 of the plan.

## Functional coverage

The counts of the cases that people have named, in [covergroups](#covergroup) and [cover properties](#cover-property). A case that nobody named is not in it. Used in section 7.5 of the plan.

## Goal

A case that a test names at its start and has to reach, with the class `tb_goals`. A goal that stays open fails the run with `GOAL_OPEN`. It comes from the column To cover of the item table.

## Handshake

The clock edge at which VALID and READY are both 1. Only then does the bus move something. Once VALID is 1, it stays until the handshake.

## Host

The component `cmd_dma_host`, which does what driver software does: it writes commands into memory, rings [doorbells](#doorbell) and takes [completion entries](#completion-entry).

## Interleaving

Read data of two [bursts](#burst) with different IDs, mixed beat by beat. AXI4 allows it, and the setting `interleave` of the memory makes it.

## Invariant

A statement about the state of a block that a reset makes true and that each cycle keeps true. A formal check that begins in any state that fits it needs only two samples ([guide](guide/formal-tools.md#from-any-sound-state)).

## Item

One transaction as an object of UVM, such as one read on APB. Its class is derived from `uvm_sequence_item`. Not to be mixed up with a [verification item](#verification-item). IEEE 1800.2.

## Latency

The time from a request to its result, here in cycles. For a command it runs from the [doorbell](#doorbell) to the response of the [completion entry](#completion-entry).

## Limit

The largest or the smallest value that a measurement may have. The limits of cmd_dma are in section 7.2 of its specification and in the column Measurements of the item table. They hold only under the conditions of section 7.1.

## Master seed

The one number from which a [regression](#regression) draws the [seeds](#seed) of all its jobs. With the same master seed, `dv.py regress --master-seed` repeats a whole night.

## Mirror

The value that the [register model](#register-model) believes the design holds. It changes with the accesses that the model hears of, and not when the hardware changes the register. Explained in [chapter 4 of the course](learn/04-register-model.md).

## Miter

A circuit that gives the same inputs to two implementations and compares their outputs. An [equivalence check](#equivalence-check) shows that the comparison never fails. Used in section 8.2 of the plan.

## Monitor

The component of UVM that watches the bus and reports what it saw as transactions. It drives nothing. Used in every agent. IEEE 1800.2.

## Mutant

A copy of the design with one planted bug. A test or a property that should find the bug is checked against it. Used in section 7.7 of the plan; the faulty designs of the M0 trials have the same purpose.

## Nightly regression

A [regression](#regression) that runs every night with new [seeds](#seed), to try cases that no run has tried before. Here `dv.py regress --tag nightly`.

## Not run

A part of a command or of a check that did not run, because a tool is missing. `dv.py` then ends with [exit code](#exit-code) 3, and `tools/local_ci.py` says `PART`. It is no pass: say in a report what was not run.

## Objection

The way in which a component of UVM says that the run phase must not end yet. The test raises one before its work and drops it after. Without one, the test ends at time 0. IEEE 1800.2.

## Open array

An argument of a [DPI-C](#dpi-c) function whose size is left open, such as `input byte data[]`. The C side asks for its bounds. kirimasim accepts arrays of fixed size, and from 0.7.2 dynamic arrays and queues, but no slices ([tool gaps](notes/tool-gaps.md)). IEEE 1800-2023, 35.5.6.1.

## Outstanding

Said of a [burst](#burst) that has begun and has not ended. cmd_dma has at most 4 outstanding reads and 2 outstanding writes. Section 2.3 of the specification gives the exact cycles.

## Passive agent

An [agent](#agent) that watches a bus and drives nothing. The setting is `UVM_PASSIVE`. `irq_agent` is always one.

## Performance monitor

A [monitor](#monitor) that notes when things happen, and not whether they are right. `cmd_dma_perf_monitor` writes its values into `perf.json`.

## Phase

A function or task that UVM calls in all components, in a fixed order: build, connect, run, report and others between them. Explained in [chapter 3 of the course](learn/03-uvm-blocks.md#components-and-phases). IEEE 1800.2.

## Phase bit

The bit of a [completion entry](#completion-entry) that changes its value with each round of the queue. By it software tells a new entry from one of the round before ([figure](dut/overview.md#the-queues)).

## Pinned version

The version of a tool that [tools.lock.json](../tools.lock.json) names. Results are recorded with it, and `dv.py doctor` reports a difference. Used in section 13 of the plan.

## Predictor

The component of UVM that corrects the [mirror](#mirror) from what the monitor has seen on the bus. The one of cmd_dma leaves the mirror alone after a refused access. IEEE 1800.2.

## Priority

The order of work in the item table: `1` is needed for the first regression, `2` for the sign-off, and `3` is wanted.

## Proof

A formal result that holds for every number of cycles. A [bounded check](#bounded-check) gives one only in special cases, such as a circuit without state, or a check from every state of an [invariant](#invariant) that the same check shows.

## Property

A statement about signals over clock cycles. `assert`, `assume` and `cover` say what is done with it. IEEE 1800-2023, 16.12.

## PSLVERR

The signal of the APB bus with which the completer reports that an access failed. Used by the `apb_agent` and in the trial `registers`.

## Queue

Here a ring of entries in memory, with a head and a tail. Software fills a submission queue (SQ) with commands, and the engine fills the completion queue (CQ) with results ([figure](dut/overview.md#the-queues)). The queue of SystemVerilog, `int q[$]`, is another thing.

## Quote

The exact words of the specification in a row of `requirements`. A script compares them, and so finds an invented requirement and a changed sentence. Used in the [item table](guide/vplan.md).

## Reference model

A second description of what the design does, which gives the expected results. The one of cmd_dma is written in C++ in `tb/refmodel/` and called through [DPI-C](#dpi-c). Used in section 7.4 of the plan.

## Register model

Objects of UVM that stand for the registers of the design, with their addresses, fields and expected values. Also called RAL. Used in section 7.3 of the plan. IEEE 1800.2.

## Regression

A run of many tests with many seeds, whose results are gathered in one report. Used in section 10 of the plan.

## Replay

A simulation with the inputs of a [counterexample](#counterexample) or of a [witness](#witness). It has to show in kirimasim what the formal tool said, at the same sample. Used in section 8.3 of the plan.

## Requirement

One behaviour that the specification demands, as a row of the sheet `requirements`, with a [quote](#quote). Each needs at least one [verification item](#verification-item).

## Response

The answer of AXI4 to a burst: OKAY and EXOKAY are success, SLVERR and DECERR are errors. `answer()` of the memory sets it for a range of addresses.

## Result file

The JSON file that kirimasim writes with `--result`: how the run ended, its exit code and its counts of errors. `scripts/verdict.py` reads it.

## Runner

The script that kirimasim-regress starts for each job. `regress/runners/sim.py` runs one test with one seed, and `evidence.py` judges [evidence](#evidence).

## Sample

One look of a formal checker at all signals, just before a rising edge of the clock. The first one has the number 0. The number of samples is the [depth](#depth) of the check.

## Sampled value

The value of a signal just before the clock edge. An assertion looks at these values, so a change made at an edge is seen at the next one. IEEE 1800-2023, 16.5.

## Saved SIR

The design in kirimasim's own intermediate form, saved with `--dump-sir=1` and run with `--load-sir`. It saves the time to read the sources again.

## Scoreboard

The component that compares what the design did with what it should have done. Used in section 7.4 of the plan. IEEE 1800.2.

## Seed

The number that starts the random choices. The same seed, with the same sources and tools, gives the same run. kirimasim takes it with `--seed`.

## Sequence

An object of UVM that makes [items](#item), one after the other. It says what shall happen, and not how the signals move. The sequences of cmd_dma are in `tb/seq/`. SVA has sequences too, which describe signals over time. IEEE 1800.2.

## Sequencer

The component of UVM between the [sequences](#sequence) and the [driver](#driver). It decides whose item comes next. IEEE 1800.2.

## Sign-off

The decision that the verification is finished, made by people against the criteria that the plan has fixed before. `dv.py vplan check --signoff` finds what is still open, and `dv.py signoff` writes the [record](signoff/README.md) on which a person decides.

## Skeleton

The files of an [agent](#agent) that `scripts/new_agent.py` writes for a new bus. They work as they are, for a [handshake](#handshake) with valid and ready, and the lines with `CHANGE` say what to make your own ([user manual](manual/USER_MANUAL.md#start-an-agent-for-a-new-bus)).

## Smoke test

A short test that shows whether anything works at all. `t_smoke` is the first one to run, and the tag `smoke` names seven such tests.

## Source and sink

The two sides of a [handshake](#handshake). The source sets valid and the data, and the sink sets ready. An agent of the [skeleton](#skeleton) plays either side.

## Stimulus

What the testbench does to the inputs of the design. It comes from [directed tests](#directed-test) and from [constrained random](#constrained-random) values.

## Strobe

A bit that says whether one byte of a write counts. A write of 5 bytes on a bus of 8 bytes has 5 strobes at 1. WSTRB on AXI4, PSTRB on APB. Checked by the [scoreboard](#scoreboard).

## SVA

SystemVerilog assertions: statements of what must hold over clock cycles. Used in the checkers and by the formal checks. IEEE 1800-2023, clause 16.

## Tag

A word in the item table that puts a test into a group. `dv.py regress --tag smoke` runs the tests of one group.

## Testbench

The program around the design that drives its inputs and looks at its outputs. Here: the modules of `tb/tb_top.sv` and the UVM classes of `tb/` ([figure](guide/environment.md#the-parts)).

## Throughput

The amount of work in a time, here the bytes in each busy cycle. cmd_dma can move at most 8, the width of its bus.

## Tier

The way in which kirimasim runs a design: in a virtual machine (VM), which is the default here, or as compiled C++ with `--tier=native` ([FAQ](FAQ.md#is---tiernative-faster)).

## UNR

Analysis of unreachability: it sorts the coverage points that no test hit into those that a stimulus can reach, those proven unreachable and those not decided. Used in section 9 of the plan, with kirimasim-unr.

## UVM

Universal Verification Methodology: the library of SystemVerilog classes on which the environment is built. The template uses Accellera UVM 2020.3.2. IEEE 1800.2.

## Vacuous pass

A pass of an assertion whose condition never came true, so nothing was checked. The [cover property](#cover-property) beside the assertion shows it.

## Validation

The question whether the specification says what its users need. [Verification](learn/01-verification.md#why-it-is-needed) asks another one: does the design do what the specification says?

## Verdict

Pass or fail of one run, with the reasons. `scripts/verdict.py` is the only place that decides it ([user manual](manual/USER_MANUAL.md#judge-a-run)).

## Verification item

One row of the verification item table: what is verified, for which requirements, with which method, and what decides between pass and fail. Used in section 6 of the plan ([guide](guide/vplan.md)).

## Verification plan

The workbook that says with which methods, by whom, until when, and what must be reached at the end. It stands beside the item table, which says what to verify. Used in section 5.2 of the plan.

## Virtual interface

A variable that points to an instance of a SystemVerilog interface. Through it the classes of the testbench reach the signals. Used in the configuration of each [agent](#agent). IEEE 1800-2023, 25.9.

## Virtual sequence

A [sequence](#sequence) that makes no items of its own bus. It uses the host, the register model and the settings together, and so describes a whole scenario. Every test of cmd_dma runs one.

## Volatile

Said of a register field that the hardware changes by itself, such as a status bit. Its [mirror](#mirror) is only a memory of the last access.

## W1C

Write 1 to clear. The access type of a status bit that the hardware sets. Software writes 1 to make it 0, and a 0 leaves it as it is. When the hardware sets the bit in the cycle of the write, the bit stays 1. Other types are RW, RO and WO: read and write, read only, write only.

## Wait state

A cycle in which the completer of APB holds PREADY at 0 and makes the requester wait. cmd_dma has none. The setting `max_wait_states` limits them.

## Waveform

The record of the signals over time. `--waves` writes it as `waves.fst`, in the format FST, for a viewer. `dv.py regress --wave-rerun` writes it for each failed job. VCD is an older format for the same.

## Witness

A sequence of inputs that reaches a cover. The counterpart of a [counterexample](#counterexample). Used in section 9 of the plan.

## Wrapper

A module around a [formal target](#formal-target) with a model of the outside, such as a bus master and a memory, and with properties of the ports. `formal_wrapper` in blocks.toml names it. It is for the formal checkers alone ([guide](guide/formal-tools.md#a-model-of-the-outside)).

## X

The unknown value of four-state logic. Converted to a two-state type it becomes 0, so monitors look for it first. IEEE 1800-2023, 6.3.1.
