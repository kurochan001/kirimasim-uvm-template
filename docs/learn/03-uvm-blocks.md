# Chapter 3: the building blocks of UVM

[日本語](03-uvm-blocks.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.

After this chapter you can name the parts of a UVM testbench, and follow one register access from the test to the wires and back.

## Why a library

A testbench could be one long program: set the address, wait for a clock edge, look at the answer. This works for the first test. For the fiftieth, the same lines stand in fifty places.

[UVM](../GLOSSARY.md#uvm) is a library of SystemVerilog classes that gives the parts fixed names and fixed places. Whoever knows the names finds the way in any UVM testbench. A part written for one design can also be used for the next.

## Components and phases

A component is a part of the testbench that stays from the beginning to the end: a driver, a monitor, an agent, the test itself. The components form a tree. The test is at the top and creates its agent, the agent creates its driver, and so on.

UVM calls the same functions of all components in a fixed order, the phases. Three are enough for the beginning:

| Phase | What happens | Uses time |
| --- | --- | --- |
| `build_phase` | Each component creates its children, from the top down | No |
| `connect_phase` | The components are connected with each other | No |
| `run_phase` | The simulation runs, in all components at the same time | Yes |

![The components of the exercise, and the phases](../diagrams/uvm_phases.svg)

The left side shows the tree of the exercise below. After the run phase come phases without time again, such as `report_phase`, in which the components say what they have counted.

A run phase ends when nobody objects any more. So a test calls `phase.raise_objection(this)` before its work, and `phase.drop_objection(this)` after it. A test that forgets the first ends at time 0, without having tested anything.

## Items and sequences

An item is one transaction: here one read or one write. It is an object that comes and goes, and no component.

A sequence makes items, one after the other. It says what shall happen, and not how the signals move. This is why a test is short:

```systemverilog
read_word(32'h000, 32'hcda0_0103);   // ID
write_word(32'h014, 32'h0000_0005);  // INT_ENABLE
read_word(32'h014, 32'h0000_0005);
```

## Driver, monitor and agent

![The way of one APB access through the agent](../diagrams/apb_access.svg)

- The [driver](../GLOSSARY.md#driver) takes an item and moves the signals. It is the only part that knows how APB looks in time.
- The sequencer stands between the sequence and the driver. It decides who comes next when several sequences want the bus.
- The [monitor](../GLOSSARY.md#monitor) looks at the signals and makes an item from them. It never asks the driver.
- The [agent](../GLOSSARY.md#agent) holds these parts together, for one bus.

## Ports

The monitor does not know who wants its items. It has a port, `ap`, and calls `ap.write(item)`. Each component that has connected itself gets the item: a scoreboard, the coverage, or nobody. These ports are called TLM ports, for transaction level modeling.

```systemverilog
agent.ap.connect(heard.analysis_export);
```

A new listener needs one such line, and no change in the monitor.

## Configuration and the factory

Two more words that you meet in every UVM testbench:

- `uvm_config_db` is a table in which one component leaves something for another, under a name. The test leaves the settings of the agent there, and the agent takes them in its `build_phase`. The module leaves the [virtual interface](../GLOSSARY.md#virtual-interface) there, because a class cannot reach the signals of a module by itself.
- The factory creates objects. `apb_agent::type_id::create("agent", this)` asks it for an agent. A test can tell the factory to give a changed class instead, and the code that asks stays as it is.

## Exercise

You follow three accesses to the registers of cmd_dma through the agent. The testbench is [tb_apb_access.sv](apb_access/tb_apb_access.sv), about 120 lines. The engine behind the registers is missing in it.

1. Read the class `t_apb_access` in the file. Find the three phases.
2. Run it:

   ```sh
   python3 tests/sims/run.py --out work/sims --only learn_apb
   ```

3. Open `work/sims/learn_apb.log` and go to the line `Running test t_apb_access`. The first access looks like this. The names of files and components are left out here:

   ```text
        0  [SEQUENCE]  asks for a read of address 00000000
    45000  [APB_DRIVE] read  addr=00000000 ... cycles=0..0
    55000  wires: psel 1 penable 0 pwrite 0 paddr 00000000 ... | pready 1 prdata 00000000 pslverr 0
    65000  wires: psel 1 penable 1 pwrite 0 paddr 00000000 ... | pready 1 prdata cda00103 pslverr 0
    65000  [APB_SEEN]  read  addr=00000000 ... rdata=cda00103 slverr=0 waits=0 idle=1 cycles=5..6
    65000  [LISTENER]  transfer 1 came: address 00000000, error 0
    65000  [SEQUENCE]  has its answer: cda00103
   ```

4. Find the six steps of the figure in these lines. One of them has no line of its own. Which?
5. Compare the value with the register ID in the [register table](../dut/registers.md).
6. Change the first address in `run_phase` from `32'h000` to `32'h028`, which the register table does not list. Before you run it, write down which lines will change. Then run it, and compare. Undo the change at the end.

What to look for:

- In step 4 the sequencer has no line. It hands the item on and reports nothing.
- The sequence asks at time 0, and the driver begins at 45000. What does it wait for? Look at `rst_n` at the end of the file.
- An access takes two clock edges. In the first `penable` is 0. This is the setup phase of APB, and the second is the access phase.
- The second access begins in the cycle after the first one. The monitor says `idle=0`.
- In step 6 the design answers with `pslverr 1`, and the monitor reports the error `APB_RESPONSE`. The test adds `WRONG_DATA`, because it expected the value of the register ID. Section 4.1 of the [specification](../dut/cmd_dma_spec.docx) says that this answer is right. The monitor reports it because nobody told the agent that an error is expected. The setting is `err_mode`, in the [description of the environment](../guide/environment.md#the-settings).

## Questions

1. Which part would you change if the bus were AXI4-Lite and not APB, and which part of the test could stay?
2. Why does the monitor not take the item from the driver? It would be shorter.
3. A test ends at time 0 without an error. What is the first thing to look at?
4. The scoreboard needs the items of the monitor. What has to change in the monitor?

## Answers

1. The agent: driver, monitor, interface and item. `read_word` and `write_word` can stay, when their sequences use the new item. That is the use of the division.
2. Then nobody would look at the wires. A driver that puts the wrong address on the bus would report the address that it meant.
3. The objection. Without `raise_objection` the run phase has nothing to wait for. This is also why a run has to count what it did: a test that did nothing has no error either.
4. Nothing. The scoreboard is connected to `ap` in a `connect_phase`.
