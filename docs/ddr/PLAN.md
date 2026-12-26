# Plan of a DDR memory controller project

[日本語](PLAN.ja.md) · This English text is the main version; where the two differ, this text holds.

Written 2026-12-26, at the maintainer's request. Version 1. State: a proposal. Nothing of it has begun, and the [questions](#questions-for-the-maintainer) wait for an answer.

The example of this template has one clock, registers, queues and a memory that only answers. A DDR memory controller asks for more. Its device has a state of its own, many limits of time and a start-up that software drives, and its data moves on both edges of a strobe. This plan takes such a controller as the next design to verify. It says what to build, what to check and in which order, what the kirimasim series can do for it today, and what is missing.

The plan stands beside the [development plan](../PLAN.md) and changes none of its milestones. Its steps are called D0 to D10.

## What the project is to show

| Work in practice | What the project shows |
| --- | --- |
| Verifying a memory controller with UVM | A bench from the AXI4 port to the pins of the DRAM, with a check of the state and of the limits at every command |
| Bringing a foreign verification IP into a bench | A slot for the DRAM model and the protocol checker. It is filled with our own parts first and with another model later, and each step of the exchange is written down |
| Writing the driver of the memory subsystem for the chip top | One C driver that starts and tests the memory. It runs through DPI-C in the bench of the block, and on a small CPU at the chip top |
| Scenarios, and verification driven by coverage | An item table, covergroups on pairs of commands at their limits, and the way from a missed bin to a new test |
| Finding the cause of a failure | The last commands of each bank, the command behind each byte of data, and planted bugs to practise on |

## What a trial has shown

A trial ran on 2026-12-26 with scripts outside this repository, to see whether the tools carry such a bench. It used kirimasim 0.7.3 on Linux x86-64 with 2 virtual CPUs, and UVM 2020.3.1 from its public repository. The design was a DDR3 controller that [LiteDRAM](https://github.com/enjoy-digital/litedram) generated at `04a7bba`: 8 banks, an AXI4 port of 128 bits, and LiteDRAM's own simulation model of the PHY and the DRAM.

| Question | Result |
| --- | --- |
| Does a UVM bench run, with an agent that drives AXI4, a monitor of the DRAM commands, a scoreboard and covergroups? | Yes. Three seeds with 240 write bursts and 240 read bursts each read back what was written, 29 to 33 kB per seed, without a broken limit |
| Does it find bugs? | Two were planted in the RTL, and every one of the three seeds found both. A read or write that comes too early after ACT breaks tRCD. A comparison that takes any open row for the right one gives wrong data |
| How long does a run take? | About 21 s of user time for the 480 bursts, about half of it in `randomize()` |
| Do the pins work? | Yes, in small models: DQ and DQS in both directions, data on both edges, and X when two sides drive different values |
| What do the pins cost? | Little. 16 DQ lines with their strobes took 3.6 s for a million clocks of the DRAM. A seed of the trial has about 40,000 |
| Do assertions on the commands work? | Those that count clocks do: tRCD, tRRD, tFAW, the read latency. The [others](#what-the-tools-lack) need two clocks or nanoseconds |
| Can a C driver wait for the bus? | Yes. A C function called tasks of SystemVerilog that take clocks, for each register access |
| Does the RTL of LiteDRAM run as it is? | No. Some combinational blocks write a default and then the value, and read each other. In an event-driven simulator they never settle, and kirimasim stops with `kirima-comb-not-converged`. The trial used a copy in which a script writes each output once, at the end of its block |

## Scope

The first version has:

- a subset of DDR4: bank groups, bursts of 8, one rank, refresh of all banks. The limits stand in a table, so another speed or density is another table;
- one AXI4 port for the data, an APB port for the registers, and an interrupt;
- 64 bits of AXI4 data, as the agents of the template have, and 16 bits of DQ. A burst of the DRAM then holds two beats, and reads and writes together can fill the DRAM. One device with 16 DQ has two bank groups, and two devices with 8 DQ have four. The specification chooses one of the two;
- one clock and a synchronous reset in the RTL. The DRAM runs four times as fast. Its clock exists in the models alone;
- a model of the PHY without training.

Later, each with a proposal of its own: a second port with quality of service, ECC, self-refresh and power-down, the training of the PHY, several ranks, DDR5 and LPDDR.

Not at all: commercial or encrypted verification IP, a real PHY with its delays, signal integrity, netlists with delays, and power intent. The project does not claim to conform to a standard of JEDEC or to DFI.

Section 19 of the [development plan](../PLAN.md#19-out-of-scope) keeps software, whole chips and foreign verification IP out of the template. This stays so. It is the first reason for a repository of its own.

## The design

`ddr_mc` is a small controller of our own, written from its specification.

| Block | Role | Formal target |
| --- | --- | --- |
| `mc_axi` | Splits the AXI4 bursts, keeps the data of writes, and returns the data of reads in the order of each ID | No. Its assertions run in simulation |
| `mc_map` | Turns an address into bank group, bank, row and column. A register chooses among several maps | Yes: two addresses never meet in one place |
| `mc_queue` | Holds the requests that wait, and finds those to the same address | Yes: none is lost, and none overtakes another one to the same address |
| `mc_sched` | Chooses the next command: open rows first, up to an age limit, with reads and writes in groups | Yes: no request waits beyond the age limit |
| `mc_bank` | The state of a bank and its own limits: tRCD, tRAS, tRP, tRC, tWR, tRTP | Yes: no command comes before its limit |
| `mc_limits` | The limits between banks: tRRD, tFAW, tCCD, tWTR, read to write | Yes, the same |
| `mc_refresh` | Counts the refreshes that are due, and asks for them in time | Yes: never more are due than the device allows |
| `mc_init` | A command port for software. The start-up is a row of register writes, until the controller takes over | No |
| `mc_regs` | The registers on APB: limits, latencies, control, status, interrupts, counters. Generated by `scripts/gen_regs.py` | Yes, as in cmd_dma |
| `mc_dfi` | Places the commands and the data in the four phases of a clock | No |

Limits that are not a multiple of four clocks matter most here. A command then has to move to another phase, and an error of one phase is an error of one DRAM clock.

## The bench

![The bench of the DDR controller, from the C driver to the pins](../diagrams/ddr_bench.svg)

| Part | New or kept | What it does |
| --- | --- | --- |
| `apb`, `irq`, `clk_rst_if` | Kept | Registers, interrupt, clock and reset |
| `axi4_mgr` | New, meant for the template | Drives the AXI4 port: several IDs, bursts under way, gaps, back-pressure. The existing `axi4_mem` only plays the memory. The rules of the channels stand in `axi4_if`, which both share |
| `dfi_mon` | New | Reads the commands of the four phases, and gives each one with its time in DRAM clocks |
| `ddr_rules` | New | Checks the state of the banks and all limits. One stands between the controller and the PHY, where an error arises. One stands at the pins, where an error of the connection shows |
| `ddr_phy` | New, a model | Turns the four phases into CK, DQS and DQ, and back |
| `ddr_dram` | New, a model | Sits at the pins and obeys its own mode registers, so that a wrong latency gives wrong data. It keeps its content in pages |
| Scoreboard | New | Compares each byte that is read with the last one written. It also finds the command behind each beat, and compares its bank, row and column with the map of the specification |
| Performance monitor | New, after that of cmd_dma | Bytes per clock, latency, the share of accesses to open rows, clocks lost to refresh and to the change of direction |
| C driver | New | Starts the memory and tests it |

The RTL, the model of the DRAM and `ddr_rules` are written from the specification by three sessions that do not see each other's work. The session of the trial has seen the RTL that LiteDRAM generates, so it does not write the RTL.

## What has to be checked

A first sketch. The item table of D1 is the master.

| Group | What it asks | How a test gets there | Judged by |
| --- | --- | --- | --- |
| Start-up | No command before reset and clock enable have had their time. Every mode register is written, in the right order. No traffic before the end | The C driver, and drivers that leave a step out or change the order | `ddr_rules`, the model of the DRAM |
| Mode | The latencies of the controller are those of the mode registers | Every legal setting, one start-up each | Wrong data from the model |
| State | ACT only for a closed bank, READ and WRITE only for the open row, refresh only with all banks closed | Few rows and many banks | `ddr_rules` |
| Limits | Each limit is reached and never broken, inside a bank group and between groups | Pairs of commands with weights, limits of several speeds | `ddr_rules`, cover on the distance |
| Refresh | The mean interval holds under full load. Postponed refreshes are made up for | Traffic without a gap over many intervals | `ddr_rules`, a counter |
| Map | Every address has a place of its own, for each map | Addresses that differ in one bit | Formal check, scoreboard |
| Data | Every byte read is the last one written. Masked bytes stay | Bursts that start and end anywhere, sparse strobes, a new row in the middle of a burst | Scoreboard |
| Order | Reads and writes to one address keep their order. The answers of one ID keep theirs | Few addresses, several IDs, both directions at once | Scoreboard, assertions |
| Fairness | A request to a closed row is served while others hit an open one | One stream against many | Age limit, formal check |
| Performance | Bytes per clock for sequential, random and mixed traffic. The worst latency around a refresh | One test for each pattern | Limits of the item table |
| Registers | Reset values, access rights, what may change while the controller works | The register tests of the template | Register model |
| Reset | A reset in the middle of a burst, then a new start | A reset in each state of a bank | All of the above |

### Coverage

- Pairs of commands, crossed with same bank, same group or other group, and with the distance: at the limit, one clock above, far.
- Accesses by the state of the bank: right row open, closed, wrong row open.
- Refresh, crossed with what waits at that time.
- Changes of direction, with an empty and with a full queue.
- AXI4 bursts by length, first and last beat, strobes, and rows touched.
- Each map, each latency and each table of limits.

### Planted bugs

| Bug | What has to find it |
| --- | --- |
| READ one DRAM clock too early after ACT | `ddr_rules`, tRCD |
| The fifth ACT inside tFAW | `ddr_rules`, tFAW |
| The short distance between two columns used inside one bank group | `ddr_rules`, tCCD |
| PRECHARGE before the write has recovered | `ddr_rules`, tWR |
| A refresh is lost when it falls on the end of a write | The counter of refreshes |
| The read latency differs from the mode register by one | Scoreboard: wrong data |
| The mask of the last beat is ignored | Scoreboard |
| The comparison with the open row leaves its top bit out | Scoreboard |
| Two address bits are swapped in the map | Only the comparison of the place. Writes and reads use the same wrong map, so the data looks right |
| A read overtakes a write to the same address | Scoreboard |
| A closed row waits as long as others hit | Age limit |
| The start-up forgets a mode register | The model of the DRAM |

## A foreign verification IP

A bought model cannot run here: principle 1 of the development plan admits open-source tools alone, and kirimasim skips encrypted code. The work around such a model can still be shown, by an exchange. The slot fixes what the bench expects:

| Point | What the slot fixes |
| --- | --- |
| Pins | One interface with the pins of the DRAM. Nothing of the IP reaches into the design |
| Settings | One object with the type of the device, its widths and its limits. The registers of the controller are written from the same table |
| Observation | The commands that the IP has seen, in the item of the bench |
| Reports | Errors go through UVM, so that `scripts/verdict.py` counts them |
| End of a test | A question to the IP whether something is still open |

The steps, each of which leaves a record:

1. Note the version, the licence, the simulators and the UVM version that it names, and its switches.
2. Compile it alone. Let its model and its monitor talk to each other, without the design.
3. Compare its limits with the table of the specification, one by one.
4. Connect the pins, start the memory, and run one write and one read.
5. Break each rule once that it says it checks, and see that it reports the right one. A checker that was never seen to fail proves nothing.
6. Run it beside our own checker, and explain every difference.
7. Say which items rest on it, and what it does not check.

D7 does this with a second open model. Which one is open: the simulation model of LiteDRAM is one candidate, and nobody has looked for others yet. A known first obstacle is the version of UVM. Some public verification IP uses parts that UVM 2020.3 no longer has (section 19 of the development plan).

## One driver for the block and the chip

![One C driver, in the bench of the block and at the chip top](../diagrams/ddr_driver.svg)

- The driver knows three functions: read a register, write a register, wait. Everything else is plain C.
- In the bench of the block, these three are tasks of SystemVerilog behind DPI-C. Each access is an APB transfer, and the register model follows it.
- At the chip top, a small CPU runs the same source from a ROM, and the three functions are loads, stores and a timer.
- Both runs write the list of their register accesses. The lists are compared, so a driver that takes another way at the chip top shows at once.
- The chip top adds what the block cannot show: the order of the resets, the address of the block in the chip, the order of the bytes as the CPU sees it, and code that runs from the DRAM after its start.
- A driver that leaves a step out is a test too. The bench has to report it, at both levels.

## Steps

| Step | Content | Needs |
| --- | --- | --- |
| D0 | The answers to the questions. The repository, made with `dv.py create`. This plan moves there. Small trials: the pins with a real pattern of commands, the storage in pages, assertions with two clocks | The maintainer's go |
| D1 | The specification in Word in both languages, the register description, the item table and the plan workbook | D0 |
| D2 | The RTL with properties in its small blocks, the simulations of the blocks, the formal targets | D1 |
| D3 | The agent `axi4_mgr` with tests of its own | D0 |
| D4 | The models `ddr_phy` and `ddr_dram` and the checker `ddr_rules`, each with tests of its own | D1 |
| D5 | The environment: scoreboard, register model, the C driver through DPI-C, the first directed tests | D2, D3, D4 |
| D6 | Random traffic, coverage, planted bugs, performance, the nightly regression | D5 |
| D7 | The slot: another model of the DRAM in the place of our own, and a guide to the steps | D6 |
| D8 | The chip top: a CPU, a ROM, the bus, and the same driver | D5 |
| D9 | LiteDRAM as a second design in the same bench | D6 |
| D10 | A sign-off record, and the proposals of what goes back to the template | D6 to D9 |

D2, D3 and D4 do not wait for each other. D7, D8 and D9 do not either, so the maintainer can choose their order or leave one out.

### What each step has to show

| Step | Acceptance |
| --- | --- |
| D0 | Every question has an answer. The trials and their figures are in a record |
| D1 | `dv.py vplan check` has no error, and the maintainer has approved the specification and the items |
| D2 | The formal targets pass, and a planted bug breaks each of them |
| D3 | Rules of AXI4 broken on purpose are reported, and planted faults of the agent are found, as in M3 of the template |
| D4 | For each limit there are two directed streams. At the limit the checker is silent. One clock below it reports this limit and no other. The model gives wrong data when the latency is wrong |
| D5 | The C driver starts the memory. Written data is read back, also under refresh, with all checkers at work |
| D6 | The items with the priority 1 pass. Every missed bin has a test or a reason. Every planted bug is found. Three nightly runs in a row pass |
| D7 | The same tests pass with the other model, and every difference between the two checkers has a reason |
| D8 | The memory test on the CPU passes. The list of register accesses is that of the block. A driver that leaves a step out is reported |
| D9 | Only the files change that `docs/ADAPTING.md` names. Any other change is an error of the bench, and is recorded |
| D10 | The maintainer has read the record and decided about each proposal |

## What the tools lack

| Gap | What it means here | Way around | Report |
| --- | --- | --- | --- |
| Queues and associative arrays fill in a time that grows with the square of their size | 400,000 words in a model of the memory take about 50 s to write | Pages: an associative array of arrays | [kirimasim #396](https://github.com/kurochan001/kirimasim/issues/396) |
| A random variable as the index of an array in a constraint | `row == open_row[bank]` is refused, the natural way to aim at an open row | `foreach` with an implication, and `solve ... before` for the weights | [kirimasim #397](https://github.com/kurochan001/kirimasim/issues/397) |
| `randomize()` takes about 20 ms for an AXI4 item without its data | Half of the time of a run | Data and strobes from `$urandom`, few related fields in the constraints | [kirimasim #398](https://github.com/kurochan001/kirimasim/issues/398), with a trial that needs about a third of the time |
| Random variables of more than 64 bits | Wide data has to be split | 64-bit words. The chosen width needs nothing | [G25](../notes/tool-gaps.md) |
| Assertions with two clocks | CK to DQS cannot be asserted in 0.7.3. `main` at `96d6a45` runs a small example | Procedural code in `ddr_rules` | - |
| `realtime` in a variable of an assertion | Limits in nanoseconds cannot be asserted, on `main` either | The same | Not filed |
| Encrypted code | It is skipped with a warning | None. Out of scope | - |

New gaps are recorded as principle 6 asks, with a small example each.

## The time of the runs

An estimate, not a measurement. With 44 ms per burst as in the trial, 100 tests with 3 seeds and 1,000 bursts each need 13,200 s on one CPU, or about half an hour with 8 runs at a time. The nightly regression of the template took 50 minutes on a machine of GitHub. The model of the PHY and that of the DRAM come on top, and D0 measures them.

## Rules of this plan

- The rules of [AGENTS.md](../../AGENTS.md) and [CONTRIBUTING.md](../../CONTRIBUTING.md) hold here too. A step ends with a report, and the next one begins with the maintainer's go.
- The numbers of the DRAM come from a public data sheet, named with its revision. Its text, tables and figures are not copied. Standards are cited by clause, and only after somebody has read the clause.
- The source of other controllers is not read while ours is written. LiteDRAM comes in at D9, as generated RTL.
- A dependency is approved just before its first use, with its version and licence from the official source.
- The project names no workplace and no person, and holds nothing of a real product.

## Questions for the maintainer

| # | Question | Recommended | Other ways | Reason |
| ---: | --- | --- | --- | --- |
| 1 | Where does the project live? | In a repository of its own, made with `dv.py create`, for example `kirimasim-uvm-ddr` | In this repository, as a second example | The template keeps its scope, and gets its first real project |
| 2 | Which design? | A small controller of our own, from a specification | LiteDRAM from the start | The method begins with a specification, and people can read the RTL in which bugs are planted. LiteDRAM comes at D9 and shows whether the bench fits another design |
| 3 | Which device? | A subset of DDR4 | DDR3, DDR5, LPDDR | With bank groups, a limit between two banks depends on whether they share a group, which makes the order of the commands worth checking. DDR5 and LPDDR add training and modes, and little that is new to the method |
| 4 | Where does the controller end? | At an interface in the manner of DFI, with models of the PHY and of the DRAM behind it | At this interface, without pins | The pins are where a foreign model connects, and they cost little |
| 5 | Who starts the memory? | Software, through a command port | A sequencer in the hardware | One driver serves the block and the chip, and a missing step becomes a test |
| 6 | Which simulator? | The first release after 0.7.3 | 0.7.1, as the template has today | Assertions with two clocks. D0 to D2 can start with 0.7.1 |
| 7 | Which steps first? | D0 and D1 now. D2 to D10 with a go for each | All after version 0.1.0 of the template | D0 and D1 change nothing in the template |
| 8 | Which dependencies? | Decide at the step: a second model at D7, a CPU such as [Ibex](https://github.com/lowRISC/ibex) with a RISC-V compiler at D8, LiteDRAM with LiteX and Migen at D9 | Approve all now | Versions and licences change until then |

## What may come back to the template

Each of these is a proposal of its own, at D10 or before: the agent `axi4_mgr`, a common way to call a C driver through DPI-C, the guide to the slot, and corrections of anything that did not fit a design of this size.

## Not confirmed

| What | How to check it |
| --- | --- |
| The text of the standards of JEDEC and of the DFI specification. Nobody has read them for this plan. What it says about DDR4 is general knowledge | Read the clauses in D1, before the specification names a number. DFI is given out under a [licence](https://consortiuminfo.org/list/dfi-ddr-phy-interface/), so its terms come first. Its newest version, 6.0, is for [DDR5 and other newer memories](https://community.cadence.com/cadence_blogs_8/b/fv/posts/dfi-6-0-key-highlights-of-the-latest-dfi-specification), so DDR4 needs an earlier one |
| Which public data sheet to use, and its terms | Choose it in D1 |
| Other open models of a DRAM for D7, with their quality and licence | Look for them before D7 |
| The licence of Ibex and of a RISC-V compiler, and the effort of building them | At D8, from their official sources |
| The speed with the models of the PHY and the DRAM, and with a long memory test on a CPU | D0 and D8 |
| Everything on macOS. The trial ran on Linux alone | Repeat it in D0 |
| UVM 2020.3.2, the version of the template. The trial used 2020.3.1, because the site of Accellera could not be reached from there | Repeat it in D0 |
| Whether kirimasim-formal and kirimasim-unr take the blocks. Other designs needed other ways of writing | D2, with each block as it is written |
