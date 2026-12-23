# Chapter 4: the register model

[日本語](04-register-model.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.
After this chapter you can say what the mirror of a register is, when it is wrong, and why this is no error.

## Why a model

A test could write `32'h014` to switch on an interrupt. Three months later nobody knows what `32'h014` was. And when the address changes, every test changes.

The register model is a set of classes with one object for each register. A test writes `model.INT_ENABLE.write(status, 5)`. The model knows the address, the fields and their kinds. Here `scripts/gen_regs.py` writes it from the [register description](../../rtl/regs/cmd_dma_regs.toml), together with the RTL and the [table](../dut/registers.md), so the three cannot drift apart.

The model knows no bus. An adapter turns its accesses into items of the [agent](../GLOSSARY.md#agent).

## Three values

For each register there are three values. Mixing them up is the usual mistake:

| Value | Where | Changes when |
| --- | --- | --- |
| Design | In the flip-flops of the design | Software writes it, or the hardware changes it |
| Mirror | In the model: what the model believes that the design holds | An access goes through the model |
| Wanted | In the model: what a test wants the design to hold. UVM calls it the desired value | A test calls `set`, or an access goes through the model |

![The three values of one register, and what changes them](../diagrams/register_values.svg)

`set` moves no signal. `update` writes the registers whose wanted value differs from the mirror.

## Exercise

The testbench [tb_mirror.sv](registers/tb_mirror.sv) holds the generated registers, the model, and no engine. The test plays the engine: it reports an error of a command without using the bus.

1. Read `run_phase` of `t_mirror`. It has six steps, and `show` prints the three values after each. Write down the values that you expect.
2. Run it, and look at the lines with `MIRROR`:

   ```sh
   python3 tests/sims/run.py --out work/sims --only learn_mirror
   ```

   `work/sims/learn_mirror.log` has them. The names of files and components are left out here:

   ```text
   65000  [MIRROR] 1 write 5                          INT_ENABLE wanted 5  mirror 5  design 5
   65000  [MIRROR] 2 set 3                            INT_ENABLE wanted 3  mirror 5  design 5
   85000  [MIRROR] 3 update                           INT_ENABLE wanted 3  mirror 3  design 3
   115000 [MIRROR] 4 the engine reports an error      INT_STATUS wanted 0  mirror 0  design 2
   135000 [MIRROR] 5 read gives 2                     INT_STATUS wanted 2  mirror 2  design 2
   155000 [MIRROR] 6 write 2                          INT_STATUS wanted 0  mirror 0  design 0
   ```

3. Step 2 takes no time. Why?
4. In step 4 the mirror is wrong. Look at the warnings of UVM between the lines. What do they say about the fields of INT_STATUS?
5. In step 6 the test writes 2, and the mirror becomes 0. Look up the access type of the field in the [table](../dut/registers.md), and what [W1C](../GLOSSARY.md#w1c) means. What would the mirror be for a field of the type RW?
6. Change the value of step 6 to 1, and write down the three values before you run it. The run compares the lines with those above, so it ends with `FAIL learn_mirror` this time. That is as it should be. Undo the change at the end.

What you should see:

- Step 3: `set` changes a value in the model alone. Nothing goes over the bus.
- Step 5: the field is W1C. The 1 that is written clears the bit, and the model knows this. The mirror of an RW field would be 2, the value written.
- Step 6: all three values are 2. The 1 goes to another bit, and a 0 leaves a W1C bit as it is.

## What this means for a test

- The mirror of a register that only software writes can be trusted, as long as each access goes through the model.
- The mirror of a register that the hardware changes is a memory of the last access. Such a field is called volatile. To check it, read the register, and compare with a value that comes from somewhere else.
- In this environment the [scoreboard](../GLOSSARY.md#scoreboard) keeps what the status registers should hold. The test compares them at its end, with `check_registers`.

## Questions

1. A test writes a register through the agent directly, without the model. What is wrong afterwards?
2. UVM brings a sequence that reads every register after a reset and compares it with the model. Which mistake can it not find, when the model and the RTL come from one description?
3. Why does the environment set `supports_byte_enable` of the adapter to 0?

## Answers

1. The mirror, when nobody tells the model. The environment of cmd_dma connects the [monitor](../GLOSSARY.md#monitor) to a predictor, which corrects the mirror from what it sees on the bus (`tb/env/cmd_dma_env.svh`). The testbench of this chapter has none. It uses `set_auto_predict`, so only accesses through the model count.
2. A wrong value in the description. The model and the RTL then agree. So the item table quotes the register table of the specification, and `dv.py vplan check` compares the description with it.
3. The registers of cmd_dma take whole words only, and refuse a write with a part of the strobes. With 1, UVM would write a single field with the strobes of its byte, and the design would be right to refuse it.
