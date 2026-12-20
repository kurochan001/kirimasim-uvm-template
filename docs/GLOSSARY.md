# Glossary

[日本語](GLOSSARY.ja.md) · This English text is the main version; where the two differ, this text holds.

The terms of this repository: a short definition, where it is used, and the clause of the standard when there is one. "The plan" is the [development plan](PLAN.md).

## Agent

The [UVM](#uvm) component for one bus: a [driver](#driver), a sequencer and a [monitor](#monitor), with their configuration. A passive agent has the monitor without the driver. Used in section 7.2 of the plan.

## Bin

A counter of a [covergroup](#covergroup). It counts how often a value or a combination of values was seen. `ignore_bins` takes out what cannot happen. Used in the coverage of section 7.5 of the plan. IEEE 1800-2023, 19.5.

## bind

A SystemVerilog statement that puts an instance, such as a checker, into a module without changing the source of that module. Used for the checkers of section 7.4 of the plan. IEEE 1800-2023, 23.11.

## Bounded check

A formal check of every behaviour up to a number of clock cycles, the depth. It says nothing about later cycles, so it is not a proof. Used in section 8 of the plan.

## Code coverage

A measure of which lines and branches of the design ran, and which bits changed. It does not say that the results were right. Used in section 7.5 of the plan. kirimasim writes it with `--code-coverage`.

## Constrained random

Stimulus that a solver chooses at random among the values that the constraints allow. Used in the sequences, and in the trial `randomize`. IEEE 1800-2023, clause 18.

## Counterexample

A sequence of inputs, found by a formal check, that makes a property fail. Used in section 8.3 of the plan.

## Cover property

A statement that counts how often a described behaviour happened. A cover that was never hit is a question: is a test missing, or can it not happen? Used in the checkers and by [UNR](#unr). IEEE 1800-2023, 16.14.3.

## Covergroup

A description of the values and combinations that the tests should produce, with a count for each [bin](#bin). Used in section 7.5 of the plan. IEEE 1800-2023, 19.3.

## DPI-C

The interface through which SystemVerilog calls C and C++ functions, and they call back. Used for the reference model. IEEE 1800-2023, clause 35.

## Driver

The component of UVM that turns a transaction into signals on the bus. Used in every active agent. IEEE 1800.2.

## DUT

Design under test: the design that the environment checks. The example is `cmd_dma` (section 4 of the plan).

## Equivalence check

A formal check that two implementations give the same outputs for the same inputs. Used for the two forms of the CRC (section 8.2 of the plan).

## Monitor

The component of UVM that watches the bus and reports what it saw as transactions. It drives nothing. Used in every agent. IEEE 1800.2.

## Mutant

A copy of the design with one planted bug. A test or a property that should find the bug is checked against it. Used in section 7.7 of the plan; the faulty designs of the M0 trials have the same purpose.

## Open array

An argument of a [DPI-C](#dpi-c) function whose size is left open, such as `input byte data[]`. The C side asks for its bounds. kirimasim 0.7.0 accepts arrays of fixed size only ([tool gaps](notes/tool-gaps.md)). IEEE 1800-2023, 35.5.6.1.

## PSLVERR

The signal of the APB bus with which the completer reports that an access failed. Used by the `apb_agent` and in the trial `registers`.

## Reference model

A second description of what the design does, which gives the expected results. The one of cmd_dma is written in C++ in `tb/refmodel/` and called through [DPI-C](#dpi-c). Used in section 7.4 of the plan.

## Register model

Objects of UVM that stand for the registers of the design, with their addresses, fields and expected values. Also called RAL. Used in section 7.3 of the plan. IEEE 1800.2.

## Regression

A run of many tests with many seeds, whose results are gathered in one report. Used in section 10 of the plan.

## Result file

The JSON file that kirimasim writes with `--result`: how the run ended, its exit code and its counts of errors. `scripts/verdict.py` reads it.

## Saved SIR

The design in kirimasim's own intermediate form, saved with `--dump-sir=1` and run with `--load-sir`. It saves the time to read the sources again.

## Scoreboard

The component that compares what the design did with what it should have done. Used in section 7.4 of the plan. IEEE 1800.2.

## Seed

The number that starts the random choices. The same seed, with the same sources and tools, gives the same run. kirimasim takes it with `--seed`.

## Strobe

A bit that says whether one byte of a write counts. A write of 5 bytes on a bus of 8 bytes has 5 strobes at 1. WSTRB on AXI4, PSTRB on APB. Checked by the [scoreboard](#scoreboard).

## SVA

SystemVerilog assertions: statements of what must hold over clock cycles. Used in the checkers and by the formal checks. IEEE 1800-2023, clause 16.

## UNR

Analysis of unreachability: it sorts the coverage points that no test hit into those that a stimulus can reach, those proven unreachable and those not decided. Used in section 9 of the plan, with kirimasim-unr.

## UVM

Universal Verification Methodology: the library of SystemVerilog classes on which the environment is built. The template uses Accellera UVM 2020.3.2. IEEE 1800.2.

## Verdict

Pass or fail of one run, with the reasons. `scripts/verdict.py` is the only place that decides it ([user manual](manual/USER_MANUAL.md#judge-a-run)).

## Verification item

One row of the verification item table: what is verified, for which requirements, with which method, and what decides between pass and fail. Used in section 6 of the plan ([guide](guide/vplan.md)).

## Virtual interface

A variable that points to an instance of a SystemVerilog interface. Through it the classes of the testbench reach the signals. Used in the configuration of each [agent](#agent). IEEE 1800-2023, 25.9.

## Witness

A sequence of inputs that reaches a cover. The counterpart of a [counterexample](#counterexample). Used in section 9 of the plan.

## X

The unknown value of four-state logic. Converted to a two-state type it becomes 0, so monitors look for it first. IEEE 1800-2023, 6.3.1.
