# Description of the environment

[日本語](environment.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.

The environment is that of the example `cmd_dma`. In a project made from the template, only the parts in `tb/agents/` and `tb/common/` are there, and the rest is yours to write.

What the verification environment is made of, how a check works from one end to the other, and what the coverage, the formal checks and UNR add.

## The parts

![Parts of the verification environment](../diagrams/environment.svg)

The lower part consists of modules: the design and the interfaces with the signals. The upper part consists of objects of [UVM](../GLOSSARY.md#uvm) classes, which are built when the simulation starts. An object reaches the signals through a [virtual interface](../GLOSSARY.md#virtual-interface).

| Part | Where | What it does | State |
| --- | --- | --- | --- |
| `apb_agent` | `tb/agents/apb/` | Plays the software that reads and writes registers | Tested |
| `axi4_mem_agent` | `tb/agents/axi4_mem/` | Plays the host memory, with delays and errors as the test asks | Tested |
| `irq_agent` | `tb/agents/irq/` | Reports each edge of the interrupt | Tested |
| [Register model](../GLOSSARY.md#register-model) | `tb/ral/` | Gives each register a name, and keeps the expected value | Generated, tested |
| [Reference model](../GLOSSARY.md#reference-model) | `tb/refmodel/` | Computes in C++ what a command has to do | Tested |
| Host | `tb/env/cmd_dma_host.svh` | Does what driver software does: writes commands into memory, rings doorbells, takes completion entries | Used by every test |
| [Scoreboard](../GLOSSARY.md#scoreboard) | `tb/env/` | Compares what the design did with what the specification asks | Tested |
| Coverage of the commands | `tb/env/` | Counts which cases have happened | Used by every test |
| Sequences and tests | `tb/seq/`, `tb/tests/` | Say what the software does, one sequence for each test | 91 tests |
| Checkers | `tb/sva/` | Assertions on the pins of the design, attached with `bind` | Used by every test |
| Model of the outside | `tb/formal/` | A bus master and a memory around the design, for the [formal checkers](formal-tools.md#a-model-of-the-outside) alone | Used by no test |
| `clk_rst_if`, `tb_util_pkg` | `tb/common/` | Clock and reset, register accesses with a look at their status, the goals of a test | Used by the second design too |
| [Performance monitor](../GLOSSARY.md#performance-monitor) | `tb/env/` | Measures times and amounts, and compares the statistics registers with its own count | Used by every test |

## An agent

Each bus has one [agent](../GLOSSARY.md#agent). The figure shows the one for APB, with the way of one access.

![The way of one APB access through the agent](../diagrams/apb_access.svg)

1. A sequence makes an item: write or read, address, data.
2. The sequencer hands the items to the driver, one after the other.
3. The [driver](../GLOSSARY.md#driver) turns the item into signals, and waits for the answer of the design.
4. The signals are in the interface. Its assertions check the rules of the bus at every clock edge, whoever drives it.
5. The [monitor](../GLOSSARY.md#monitor) sees the signals alone, and builds an item of its own from them.
6. It sends this item to every component that has subscribed to its port `ap`.

The monitor does not ask the driver what it meant to do. A driver with an error would otherwise confirm itself.

Not every agent has all the parts:

| Agent | Driver | Sequencer | Why |
| --- | --- | --- | --- |
| `apb_agent` | Yes | Yes | The test decides what comes next |
| `axi4_mem_agent` | Yes | No | The design decides what comes next. The driver answers in the cycle after the request, from the memory and the settings |
| `irq_agent` | No | No | The design drives the only signal |

An agent with the setting `UVM_PASSIVE` has a monitor and coverage alone. It watches a bus that another design drives.

## The settings

Each agent has an object with its settings. The environment fills it in and hands it over through `uvm_config_db`, under the name `cfg`.

| Setting | Agent | Meaning |
| --- | --- | --- |
| `vif` | All | The interface |
| `is_active` | APB, AXI4 | Drive the bus, or watch it alone |
| `checks_on` | All | 0 turns off the assertions of the interface and the checks of the monitor |
| `coverage_on` | All | 0 leaves out the coverage |
| `role` | APB | An active agent is a requester by default. Select `APB_COMPLETER` to [respond as a peripheral](../apb-vip/usage.md). |
| `max_wait_states` | APB | One more wait state is an error |
| `err_mode` | APB | An error response is an error, is expected, or is left to the sequence |
| `ar_stall`, `aw_stall`, `w_stall` | AXI4 | Percent of the cycles in which READY is 0 |
| `r_delay_min` to `b_delay_max` | AXI4 | Ranges of cycles before data and responses |
| `reorder`, `interleave` | AXI4 | Answers of different IDs in another order, and read beats of two bursts mixed |
| `ready_after_valid`, `aw_after_w` | AXI4 | READY waits for VALID, and the write address for the data |
| `answer(from, to, resp)` | AXI4 | The response for a range of addresses, such as SLVERR |

With its first values the memory answers as fast as AXI4 allows with registered outputs. Section 7.1 of the [specification](../dut/cmd_dma_spec.docx) measures the performance with such a memory.

The AXI4 delays count extra clock cycles. With READY high and no competing burst, a delay of 0 allows the first R transfer one clock after AR and the B transfer one clock after both AW and the last W have arrived. A delay of 4 makes each distance five clocks. For later R beats, the gap counts from the previous transfer.

The AXI4 agent uses `axi4_pkg::cycle_t` (64 bits, unsigned) for the interface counter, response deadlines and monitor timestamps. Keep that width in subscribers to `axi4_mem_item`. For example, a request accepted at `0xffff_fffe` with a delay of 4 can complete at `0x1_0000_0003`. Run `python3 tests/sims/run.py --out work/axi4 --only axi4_mem` to check this boundary. The test sets the counter while the bus is idle. It also checks a later read beat and queued responses stalled across the boundary. Both seeds (1 and 2) passed this test on kirimasim 0.7.4 with UVM 2020.3.2.

## From a command to its check

The figure goes down with the time. The numbers are those of the list below it.

![From a command to its check, in the order of time](../diagrams/command_check.svg)

1. A sequence makes a command, with fields that it chooses or that the solver chooses, and calls `submit()` of the host.
2. The host writes the source data and the command into the memory of the agent. It sends the same command to the scoreboard.
3. The sequence calls `ring()`. The host writes SQ_TAIL through the register model.
4. The design fetches the command, moves the data and writes the completion entry. The monitors report each burst.
5. The scoreboard finds the command by the address of the fetch, asks the C++ model for the results, and works out which bursts have to come.
6. It compares each burst with them: address, length, data and [strobes](../GLOSSARY.md#strobe). At the completion entry nothing may be missing.
7. The host takes the entry from memory, as software that polls the phase bit, and writes CQ_HEAD.

The dashed arrows are the signals that the monitors watch. A monitor knows nothing of its listeners. `connect_phase` of `tb/env/cmd_dma_env.svh` joins them:

| Port | Carries | Who listens |
| --- | --- | --- |
| `host.submitted` | Each command, before its doorbell | The scoreboard |
| `apb.ap` | Each register access on the bus | The scoreboard, the [predictor](../GLOSSARY.md#predictor) of the register model, the coverage and the performance monitor |
| `axi.monitor.request_ap` | The address of a burst, at its handshake | The scoreboard and the performance monitor |
| `axi.monitor.ap` | A whole burst, at its end | The scoreboard, coverage and the performance monitor |
| `irq.monitor.ap` | Each edge of the interrupt | The coverage |
| `scoreboard.completed` | Each completed command | Coverage and the performance monitor |

The scoreboard never looks into the memory. A wrong write of the design would be in there, and would become an expectation. For the same reason it follows the bursts and not the memory at the end: a stray write that a later command repairs would leave no trace there.

### What the scoreboard knows

| State | Changes with | Used for |
| --- | --- | --- |
| The queue registers, the enables, the weights | Each write on APB that is not refused | Which fetch is allowed, and where the entries are |
| Commands that are submitted, held and completed | `submit()`, the end of a fetch, the response of a completion entry | Order, missing and extra commands |
| The bytes that commands may read | `submit()`, and each completed command | The source data for the model |
| The bursts that are still to come | The start of a command, each burst | Stray, missing and wrong bursts |
| Expected INT_STATUS, error log and statistics | The same events | The tests compare the registers with them when the engine is idle |

Two kinds of data have no expectation, because the specification leaves them open. They are the destination of a COPY that overlaps its own source, and the destination of a command that ends with a read error.

### The memory

The memory of `axi4_mem_agent` is an object of the class `axi4_memory`. It takes any address, and keeps only what was written.

| Function | What it does |
| --- | --- |
| `read`, `write` | One byte |
| `read_word`, `write_word` | 32 bits |
| `read_line`, `write_line` | 8 bytes, the write with strobes. The fast way for data |
| `written`, `marks` | Whether a byte, or which bytes of a line, have been written |
| `untouched` | The value of a byte that nobody has written. A class of your own can change it |
| `forget`, `clear` | Take back one byte, or everything |

## The tests

Each test builds the same environment and runs one sequence. So the coverage of all runs of one build can be added. `tb/sim.toml` lists the tests, and the [item table](vplan.md) says which item each one shows.

| Subject | Tests |
| --- | --- |
| Commands and data | `t_smoke`, `t_commands`, `t_copy_rand`, `t_bad_cmd`, `t_4k_boundary`, `t_strobe`, `t_split_fast`, `t_crc_check`, `t_byte_order`, `t_unused_fields`, `t_cid`, `t_fill`, `t_check_order`, `t_order`, `t_chain`, `t_overlap`, `t_crc_rand` |
| Queues | `t_sq_wrap`, `t_sq_wrap_4sq`, `t_multi_sq`, `t_cq_wrap`, `t_cq_full`, `t_arb_rr`, `t_arb_wrr`, `t_arb_sets`, `t_sq_full`, `t_sq_reuse`, `t_sq_off`, `t_queues`, `t_cq_delay`, `t_cq_edge`, `t_fetch_form`, `t_fetch_waits`, `t_arb_turns`, `t_turn_ends`, `t_arb_race` |
| Registers, reset, enable | `t_reg_reset`, `t_reg_access`, `t_reg_refused`, `t_reg_limits`, `t_reset`, `t_reset_hit`, `t_enable`, `t_disable`, `t_stats`, `t_reserved`, `t_refused_actions`, `t_whole_write`, `t_apb_timing`, `t_reset_work`, `t_enable_pending`, `t_enable_keeps` |
| Interrupt | `t_irq_sources`, `t_irq_coalesce`, `t_irq_timeout`, `t_irq_mix`, `t_irq_stopped`, `t_irq_set` |
| Errors | `t_err_read`, `t_err_write`, `t_err_fetch`, `t_err_entry`, `t_err_late`, `t_err_halt`, `t_axi_error`, `t_axi_resp`, `t_err_open`, `t_err_burst`, `t_err_enable`, `t_err_held`, `t_err_recover`, `t_err_restart`, `t_log_full`, `t_log_keep` |
| Two events in one cycle or close to each other | `t_w1c_race`, `t_read_order`, `t_enable_busy`, `t_err_both`, `t_log_clear`, `t_log_race`, `t_timer_enable`, `t_irq_race` |
| Delays on the bus | `t_backpressure`, `t_axi_ids`, `t_w_first` |
| Statistics and performance | `t_stat_cycles`, `t_stat_clear`, `t_stat_wrap`, `t_perf_nop`, `t_perf_copy`, `t_perf_stream` |

A test passes only when all of this holds:

- The run ends by itself, without an error or a fatal message, and without a failed assertion.
- The scoreboard has completed every command that it expects, with none extra, missing or twice.
- Every register access ended as the test expects.
- Every goal was reached. A test names its goals at the start, such as "a fetch was outstanding at the disable". Without them a test could pass although its case never came.

`scripts/verdict.py` reads this from the log and from the result file. The [reference](../manual/REFERENCE.md#lines-of-a-log) has the lines.

## The builds

A build is the testbench with one value of NUM_SQ. The first one, `cmd_dma`, runs nearly every test. The others show that the design works with the other values:

| Build | NUM_SQ | What runs there |
| --- | --- | --- |
| `cmd_dma` | 2 | Every test, unless `tb/sim.toml` names another build for it |
| `cmd_dma_4sq` | 4 | The tests that need more than two queues, and the first tests |
| `cmd_dma_1sq`, `cmd_dma_3sq` | 1, 3 | The first tests |
| `cmd_dma_default` | None given | The first tests. The design takes its default, 2 |
| `cmd_dma_0sq`, `cmd_dma_5sq` | 0, 5 | Nothing: the build has to stop with the message that `fails` names |

The first tests are those of the items with the priority 1. The item PAR-01 lists them. A sequence therefore asks `cfg.num_sq` for the number of queues, and does not take a second queue for granted.

## The checkers on the pins

| Module | Checks |
| --- | --- |
| `cmd_dma_port_checker` | The form and the number of the bursts, stable signals, outputs in reset, `irq` against the registers |
| `cmd_dma_access_checker` | Which register accesses are refused, and when the error log changes |
| `cmd_dma_state_checker` | STATUS.BUSY, the start of a fetch and of an entry, the end of a command after an error, and the edge at which a register changes |
| `cmd_dma_port_widths` | The width of each port, once at the start |

`cmd_dma_bind.sv` attaches them to `cmd_dma_top`, so the RTL does not change. The rules of `cmd_dma_access_checker` are written from the specification and not from the register description. An error in the description would otherwise be in the design and in the check. `cmd_dma_state_checker` follows the state of the engine from the ports alone, for the same reason. It also has the covergroups that ask about single cycles, such as which queues were eligible at a choice of the arbiter.

The file also attaches `cmd_dma_stat_setter`, which checks nothing. The test `t_stat_wrap` puts values into the three counters of the statistics with it, because no test can count up to their upper bits. The module leaves the properties of `cmd_dma_stat` out for this one step, which breaks them on purpose. The test gives the same values to the scoreboard and the performance monitor, and the module gives them to `cmd_dma_state_checker`, since each of the three keeps counts of its own.

Each rule has [cover](../GLOSSARY.md#cover-property) statements beside it. They show that the case has happened at all. The runner `regress/runners/evidence.py` judges an item by them, after the simulations.

## The performance monitor

`cmd_dma_perf_monitor` watches the same buses as the scoreboard, and drives nothing. It has three tasks.

It compares the statistics. It counts completions, bytes and busy cycles by itself, from the pins and from the state of the scoreboard. Each read of STAT_CPL, STAT_BYTES and STAT_CYCLES has to give its count at the edge of this read. Every test ends with a read of the three.

It measures. The run writes `perf.json` ([format](../manual/REFERENCE.md#measured-values)):

| Value | Meaning |
| --- | --- |
| `commands`, `bytes`, `busy` | Completed commands, their bytes, the cycles in which the engine was busy |
| `throughput` | Bytes in each busy cycle. The bus can move 8 |
| `read_use`, `write_use` | Data beats in each busy cycle, the fetches and the completion entries included |
| `most_reads`, `most_writes` | The largest number of [outstanding](../GLOSSARY.md#outstanding) bursts |
| `latency_mean`, `latency_max` | From the doorbell to the response of the completion entry |
| `notice_mean`, `notice_max` | From this response to the first edge that sees `irq` at 1. It shows what the coalescing costs. The values are there when the interrupt for completions was enabled |

It watches the conditions. The limits of section 7.2 of the specification hold for one memory and one setting. A performance test calls `watch_conditions()` before the measurement and `judge_conditions()` after it. In between, the monitor looks in each cycle for a READY at 0, a late read beat, a late response, an error, a second queue in use and a full completion queue.

The limits themselves are not in the testbench. A test hands its value over with `measure()`, and the [item table](vplan.md#limits-of-measured-values) has the limit.

## What has been tried

A check finds a bug only in a case that happens. This table says who shows which cases have happened, or can happen at all:

| Question | Who answers | Where |
| --- | --- | --- |
| Which cases of the specification have the tests produced? | The covergroups of `cmd_dma_coverage`, of `cmd_dma_state_checker` and of the agents. Each is sampled when the scoreboard or a monitor has seen the event end, so a case without a check does not count | `tb/env/cmd_dma_coverage.svh`, `tb/sva/`, `tb/agents/` |
| Which rare situations inside a block have occurred? | The `cover property` statements next to the assertions | `rtl/`, `tb/sva/`, the interfaces of the agents |
| Which lines, branches and signals of the design have been used? | The simulator, with `--cov` | `rtl/` |
| Does an assertion of a small block hold in every order of events? | Both formal checkers, with `dv.py formal` | The properties in `rtl/`, the list in `docs/strategy/blocks.toml` |
| No test has reached a point. Can any input reach it? | kirimasim-unr, with `dv.py unr` | The same properties, and `unr/` for the registers |

The three kinds of coverage come out of the same run. `dv.py cov-report` adds the runs that passed and lists what no build reached. A run that failed counts for nothing.

The last two rows use no part of the environment. The checkers read one block with its assertions, assumptions and covers. The simulation of the whole design checks the same assumptions as assertions. So the environment shows, as far as its tests go, that the design keeps what the formal checks take for granted.

The [guide to the formal checkers](formal-tools.md) and the [guide to missed points](unr.md) have the commands.

## Where an error shows

The [user manual](../manual/USER_MANUAL.md#when-a-run-fails) shows where to begin. This table has every message of the testbench.

| Message | Comes from | Meaning |
| --- | --- | --- |
| `ap_...` | An assertion of an interface or of the design | A rule was broken in this cycle |
| `APB_UNKNOWN`, `AXI4_UNKNOWN`, `IRQ_UNKNOWN` | A monitor | [X](../GLOSSARY.md#x) or Z where a value is needed |
| `AHB_ADAPTER` | The register adapter | The response must be an `ahb_item`. |
| `AHB_REQUEST` | The AHB manager | The item cannot be represented on the selected pins. The manager returns an invalid response without driving the address. |
| `AHB_STALL` | The AHB manager | The data phase exceeded the configured test limit. The manager keeps waiting for a response or reset. |
| `AHB_CONFIG` | The AHB agent at the end of elaboration | All agents sharing one `ahb_if` must agree on `checks_on`, `bus_view` and `bursts`. |
| `AHB_OPEN` | The AHB monitor in the check phase | The test ended before a data phase completed or reset aborted it. |
| `APB_PROFILE` | The APB interface or driver | Choose one pin profile per build. An unrepresentable request returns a rejected item without starting a transfer. |
| `APB_CHECKS` | The APB agent at the end of elaboration | Its `checks_on` setting differs from the assertion switch on the interface. Give all agents sharing one `apb_if` the same setting. |
| `APB_RESPONSE` | The monitor for APB | An error response that nobody expected, or none where one was expected |
| `APB_ADAPTER`, `APB_RANDOMIZE` | The adapter and the sequence for APB | An item of another agent, no values that fit the constraints |
| `APB_LIMIT`, `APB_BROKEN`, `APB_OPEN` | The driver or the monitor for APB | Too many wait states, a transfer that was dropped, a transfer that is open at the end |
| `AXI4_CONFIG` | AXI4 agents | Check the virtual interface, one driver per side, positive manager limit and common `checks_on` setting. |
| `AXI4_STRAY` | The AXI4 monitor | Accepted data or a response without a matching request. |
| `AXI4_OPEN` | The AXI4 monitor or manager | A request or unmatched data is still pending at the end. |
| `AXI4_REQUEST` | The AXI4 manager | An invalid request was rejected before driving the pins. |
| `AXI4_RESPONSE` | The AXI4 manager | Check the response ID, payload, beat count and completion order. |
| `CFG` | An agent | A setting or the interface is missing |
| `SCB_FETCH`, `SCB_COMMAND`, `SCB_DOORBELL` | The scoreboard | A fetch that is not allowed, another command in memory than the test wrote, a doorbell without its commands |
| `SCB_DATA`, `SCB_STROBE`, `SCB_BURST`, `SCB_STRAY` | The scoreboard | Wrong data, wrong strobes, a burst at another place or of another length, a burst that no command needs |
| `SCB_ENTRY`, `SCB_EARLY`, `SCB_CQ_FULL` | The scoreboard | A wrong completion entry, one before the end of the data, one into a full queue |
| `SCB_EXTRA`, `SCB_DUPLICATE`, `SCB_MISSING`, `SCB_DROPPED` | The scoreboard | An entry of no command, a second one of a command, a command without one, a command that a reset or an error dropped in a test that expects none |
| `SCB_AFTER_ERROR`, `SCB_SOURCE` | The scoreboard | A new burst after an error, a source that the test did not describe |
| `REG_STATUS`, `REG_VALUE` | `tb_reg_ops` | An access that ended in another way than expected, a wrong value |
| `GOAL_OPEN`, `GOAL_UNKNOWN` | `tb_goals` | A case that did not happen, a goal that the test did not name |
| `PERF_STAT` | The performance monitor | A statistics register has another value than the monitor counted, or the test read none |
| `PERF_CONDITIONS`, `PERF_FILE` | The performance monitor | The measurement broke a condition of section 7.1, the file could not be written |
| `EXPECT` | A test | A value that the test read or counted is another than it expected. The message names both |
| `STATUS`, `MEMORY` | A test | Another status of a command, a wrong byte in memory |
| `REFUSED` | A test | An access that the design has to refuse with PSLVERR ended in another way, or changed a register |
| `ARB_ORDER`, `ARB_RACE`, `AXI_ID`, `W1C_IRQ` | A test | A fetch from the wrong queue, a fetch that no order of two events allows, a wrong ID on AXI, an interrupt at the wrong edge |
| `COUNT`, `SETTER` | A test | The test cannot read or set a signal inside the design. Its path in the test is out of date |
| `HANG`, `RANDOMIZE` | The host and the sequences | Nothing comes any more, and the test stops. The solver found no values |

Each agent also prints every transfer it has seen at the verbosity `UVM_HIGH`, with the ID `APB_SEEN`, `AXI4_SEEN` or `IRQ_SEEN`.

## How the agents are tested

The standalone [AHB-Lite monitor](../ahb-vip/contract.md) checks a combined bus and two subordinate ports. Its self-test expects one open data phase and one configuration conflict. It is independent of cmd_dma.

An agent that overlooks an error makes every later test worthless. So each agent is tested without a design:

- The self-test plays the other side of the bus. It keeps its own record and compares it with the monitor. It also provokes every message of the table above except `CFG`, and counts it.
- The rule test breaks each assertion of the interface at least once, and shows that legal traffic breaks none.
- Faults were planted in the agents, one at a time, 57 in all. The tests find each of them. This was done once, by hand.
- A session that had not seen the assertions wrote 139 ways to break the rules. All of them are reported now ([record](../notes/m3-trials.md)).

Not confirmed: the rules come from knowledge of the protocols. Nobody has compared them with the text of the specifications of Arm yet.

The [user manual](../manual/USER_MANUAL.md#simulate-the-parts) has the command that runs these tests.

## How the scoreboard is tested

`tests/sims/scoreboard/tb_scoreboard.sv` plays the engine to the scoreboard, without the design. It makes one fault at a time, such as one wrong bit, two entries in the wrong order or a stray write that a later command repairs. Each part has to lead to its message and to no other. Every message of the scoreboard has a part.

The 40 planted bugs of `mutants/` show the same for the whole environment. On 2026-12-20 there were 38, and the functional tests found 36 of them with one seed. `wr_half_rate` only makes the design slow, and a limit finds it ([record](../notes/m5-performance.md#the-regression)). `irq_lost_completion` cannot be told from a correct design at the pins, and a property finds it ([record](../notes/m4-environment.md#the-planted-bugs-against-the-tests-alone)).

## What the agents leave out

- AXI4: exclusive accesses, QoS, regions, user signals and the signals for low power. The widths are fixed in `axi4_pkg.sv`: 4 bits of ID, 32 of address, 64 of data.
- APB: PWAKEUP and the other signals of APB5. One interface holds one completer.
- The assertions have no limit for how long the other side may take. A limit belongs to a design, and not to the protocol. The driver for APB has one as a setting.

## Read more

- The design itself, with figures and examples: [cmd_dma at a glance](../dut/overview.md).
- Follow one access step by step: [chapter 3 of the course](../learn/03-uvm-blocks.md).
- Build an agent for another bus: [step 8 of the guide](building.md#step-8-the-agents).
