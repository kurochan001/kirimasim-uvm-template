# Description of the environment

[日本語](environment.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.0, UVM 2020.3.2.

What the verification environment is made of, and how a check works from one end to the other. This is the first version. The agents, the register model and the reference model exist. The scoreboard, the sequences and the tests of the whole design come with M4, and M7 completes this text.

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
| [Scoreboard](../GLOSSARY.md#scoreboard) | `tb/env/` | Compares what the design did with what the model says | M4 |
| Sequences and tests | `tb/seq/`, `tb/tests/` | Submit commands as software does | M4, M5 |
| Coverage of the commands, performance monitor | `tb/env/` | Count which cases have happened, and measure times | M5 |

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
| `max_wait_states` | APB | One more wait state is an error |
| `err_mode` | APB | An error response is an error, is expected, or is left to the sequence |
| `ar_stall`, `aw_stall`, `w_stall` | AXI4 | Percent of the cycles in which READY is 0 |
| `r_delay_min` to `b_delay_max` | AXI4 | Ranges of cycles before data and responses |
| `reorder`, `interleave` | AXI4 | Answers of different IDs in another order, and read beats of two bursts mixed |
| `ready_after_valid`, `aw_after_w` | AXI4 | READY waits for VALID, and the write address for the data |
| `answer(from, to, resp)` | AXI4 | The response for a range of addresses, such as SLVERR |

With its first values the memory answers as fast as AXI4 allows with registered outputs. Section 7.1 of the [specification](../dut/cmd_dma_spec.docx) measures the performance with such a memory.

## Where an error shows

| Message | Comes from | Meaning |
| --- | --- | --- |
| `ap_...` | An assertion of an interface or of the design | A rule was broken in this cycle |
| `APB_UNKNOWN`, `AXI4_UNKNOWN`, `IRQ_UNKNOWN` | A monitor | [X](../GLOSSARY.md#x) or Z where a value is needed |
| `APB_RESPONSE` | The monitor for APB | An error response that nobody expected, or none where one was expected |
| `APB_LIMIT`, `APB_BROKEN`, `APB_OPEN` | The driver or the monitor for APB | Too many wait states, a transfer that was dropped, a transfer that is open at the end |
| `AXI4_STRAY`, `AXI4_OPEN` | The monitor for AXI4 | Data or a response without a request, a burst that is open at the end |
| `CFG` | An agent | A setting or the interface is missing |

Each agent also prints every transfer it has seen at the verbosity `UVM_HIGH`, with the ID `APB_SEEN`, `AXI4_SEEN` or `IRQ_SEEN`.

## How the agents are tested

An agent that overlooks an error makes every later test worthless. So each agent is tested without a design:

- The self-test plays the other side of the bus. It keeps its own record and compares it with the monitor. It also provokes every message of the table above except `CFG`, and counts it.
- The rule test breaks each assertion of the interface at least once, and shows that legal traffic breaks none.
- Faults were planted in the agents, one at a time, 57 in all. The tests find each of them. This was done once, by hand.
- A session that had not seen the assertions wrote 139 ways to break the rules. All of them are reported now ([record](../notes/m3-trials.md)).

Not confirmed: the rules come from knowledge of the protocols. Nobody has compared them with the text of the specifications of Arm yet.

The [user manual](../manual/USER_MANUAL.md#simulate-the-parts) has the command that runs these tests.

## What the agents leave out

- AXI4: exclusive accesses, QoS, regions, user signals and the signals for low power. The widths are fixed in `axi4_pkg.sv`: 4 bits of ID, 32 of address, 64 of data.
- APB: PWAKEUP and the other signals of APB5. One interface holds one completer.
- The assertions have no limit for how long the other side may take. A limit belongs to a design, and not to the protocol. The driver for APB has one as a setting.

## Read more

- Follow one access step by step: [chapter 3 of the course](../learn/03-uvm-blocks.md).
- Build an agent for another bus: [step 8 of the guide](building.md#step-8-the-agents).
