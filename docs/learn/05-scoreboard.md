# Chapter 5: the scoreboard and the reference model

[日本語](05-scoreboard.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.
After this chapter you can go from an error in the log to the line of the design that causes it.

## Who knows the right answer

The log of chapter 2 had the line `SCOREBOARD`. The [scoreboard](../GLOSSARY.md#scoreboard) compares what the design did with what it should have done. So something has to know what it should have done.

That is the [reference model](../GLOSSARY.md#reference-model), a piece of C++ in `tb/refmodel/`. It gets a command and the bytes of its source, and gives the status, the bytes of the destination and the CRC. It knows no clock and no bus. SystemVerilog calls it through [DPI-C](../GLOSSARY.md#dpi-c).

Somebody who has not seen the RTL wrote the model from the specification. If one person writes both, a misreading goes into both, and the comparison finds nothing.

The model cannot know the order in which the engine takes the commands of two queues, or when an entry is written. The scoreboard learns the order from the bus, and checks it against the rules. The [description of the environment](../guide/environment.md#from-a-command-to-its-check) shows the whole way.

Each part knows only what it needs, and this makes the comparison worth something:

| Part | It knows | It does not know |
| --- | --- | --- |
| Reference model | What a command has to do, from the specification | The clock, the bus, the order of the queues, the code of the design |
| Scoreboard | The commands that were given, and what the monitors saw on the buses | Why the design did something. It reads no signal inside it for a verdict |
| Test | What it asked for | Whether the data and the entries were right. It leaves this to the scoreboard |
| Design | Everything that it does | What was expected of it |

## Exercise

You plant a bug and look for its cause, as if you did not know it. Use a copy of the repository, or undo the patch at the end.

1. Plant the bug. Do not open the patch:

   ```sh
   git apply mutants/entry_current_head.patch
   ```

2. Run `t_smoke` with the default seed of 1. It passes even with the bug. Keep this in mind for question 1.

   ```sh
   python3 scripts/dv.py sim --test t_smoke
   ```

3. Run `t_reset` with waveforms.

   ```sh
   python3 scripts/dv.py sim --test t_reset --waves
   ```

   The test fails. Look in `work/sim/t_reset-1/run.log` for the first of three `SCB_ENTRY` errors. The timestamp is in picoseconds, so 575000 means 575 ns.

   ```text
   UVM_ERROR tb/env/cmd_dma_scoreboard.svh(...) @ 575000: uvm_test_top.env.scoreboard [SCB_ENTRY] word 2 of the completion entry is 00000002 instead of 00000001: SQ 0 CID 0x7043 opcode 1 LEN 24 SRC 30000000 DST b4002000 (cycle 58)
   ```

4. Find out what word 2 of a completion entry holds: section 5.7 of the [specification](../dut/cmd_dma_spec.docx), or `vplan/spec.txt`. Which field is wrong? What does its description say?
5. Open `work/sim/t_reset-1/waves.fst` in a [viewer that reads FST](../FAQ.md#with-what-do-i-open-wavesfst). Go to 575 ns, and look at these signals below `tb_top.u_dut`: `sq_head`, `sq_head_after`, `state_q`, `m_axi_awvalid`, `m_axi_awid`, `m_axi_wvalid` and `m_axi_wdata`. Go back in time from the error. `sq_head` holds the heads of both queues, and its lower 8 bits are queue 0. At which time does queue 0 become 2, and what has happened on the bus before?
6. Say in one sentence what the design does wrong. Then find the line in `rtl/cmd_dma_top.sv`.
7. Undo the patch and rerun `t_reset` with the same seed. Write the result to a different directory to keep the failing log and waveform.

   ```sh
   git apply -R mutants/entry_current_head.patch
   python3 scripts/dv.py sim --test t_reset --out work/clean_reset
   ```

   The test passes. Both logs show `expected 18 completed 18`. The number of completions was right even when the contents were wrong. Only the first run has `SCB_ENTRY` errors.

Compare the log and the waveform with the specification.

- Byte 0 of word 2 is SQ_HEAD: "The index after the entry of this command in its submission queue". The first command stands at index 0, so 1 is right.
- At 405 ns the first fetch ends, and `sq_head` becomes 1. The engine fetches ahead: at 465 ns the second fetch ends, and `sq_head` becomes 2. The entry of the first command is written at 555 ns, with the 2.
- The design puts the present head of the queue into the entry, and not the index behind the command. `sq_head_after` holds the right value, and is 1 at that time.

![What the waveform of the exercise shows](../diagrams/head_timeline.svg)

The figure is drawn from the times above. It leaves out the other signals.

## Reading backwards

The steps are the same for most failures:

1. Take the first error in time.
2. Translate the message into a sentence of the specification.
3. Go back from the wrong value to the place where it came from. Two or three steps are often enough.
4. Say the cause in words before you look for the line. Whoever begins with the code finds something odd, and not always the bug.
5. After the fix, run the same test with the same seed.

## Questions

1. Why does `t_smoke` pass with the bug?
2. The scoreboard says `SCB_ENTRY`. Could the scoreboard be wrong, and not the design? How would you find out?
3. A test compares the destination in memory with the source, without a model. Which operations can it not check in this way?
4. The order of two queues differs from run to run. Would it be good to let the model decide it?

## Answers

1. It gives one command. No second fetch moves the head before the entry is written, so both values are 1. A test with one command cannot find a bug that needs two.
2. Yes. Compare both with the specification, which is the only judge. In M4 the first failing runs showed two assertions that were too strict, and the design was right ([record](../notes/m2-formal.md#properties-changed-in-m4)).
3. FILL, whose data comes from the command, and CRC, which writes no data. A COPY with the wrong status would pass too.
4. No. The specification leaves the moment of a fetch open, within limits. A model that decides it would fail designs that are right. The scoreboard takes the order that it sees, and checks the rules that the specification gives.
