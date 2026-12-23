# Chapter 9: measuring performance

[日本語](09-performance.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.1, UVM 2020.3.2.
After this chapter you can read what the [performance monitor](../GLOSSARY.md#performance-monitor) measured, and explain a throughput that misses its limit.

## Right, and too slow

A [scoreboard](../GLOSSARY.md#scoreboard) asks whether the data is right. It does not ask when the data came. A design can pass every such check and still be useless, because it takes twice the time.

Chapter 7 of the specification therefore has three limits. They count in cycles of the clock:

| Item | From | To | Limit |
| --- | --- | --- | --- |
| PERF-01, one NOP | The write of SQ_TAIL takes effect | The response of the completion entry | 40 |
| PERF-02, one COPY of 4096 bytes | The first address of a data read | The last response of a data write | 640 |
| PERF-03, 64 COPY of 512 bytes | The address of the first fetch | The response of the last completion entry | 7168 |

The figure shows between which events each value is measured, and what the example needs. The open dots are other events, to compare:

![Between which events the three limits are measured](../diagrams/perf_limits.svg)

Two words are easily mixed up. [Latency](../GLOSSARY.md#latency) is the time from a request to its result. [Throughput](../GLOSSARY.md#throughput) is the amount of work in a time. A long pipeline can have a bad latency and a good throughput.

## A number needs its conditions

The same design is slow with a slow memory. So section 7.1 says which memory the limits are for: it takes every address at once, and answers in the next cycle. A value that was measured under other conditions says nothing about the limit.

The monitor looks at these conditions in each cycle of the measurement. When one is broken, the test fails with `PERF_CONDITIONS`, whatever the value is.

## Who judges the limit

The test only measures. The limit stands in the [item table](../guide/vplan.md), in the column Measurements, and kirimasim-regress compares the two. So a person who reviews the table sees the limit, and nobody has to look for it in the code.

This has a consequence for you: `dv.py sim` knows no limit, and says `pass` for a design that is too slow.

## Exercise

Use a copy of the repository, or undo the changes at the end. Do not read the first lines of the patch before step 5. Its name gives a part of the answer away, so ask the numbers for the evidence.

1. Measure the good design:

   ```sh
   python3 scripts/dv.py sim --test t_perf_copy --out work/perf/good
   python3 scripts/dv.py perf work/perf/good
   ```

2. Plant a bug, and measure again:

   ```sh
   git apply mutants/wr_half_rate.patch
   python3 scripts/dv.py sim --test t_perf_copy --waves --out work/perf/slow
   python3 scripts/dv.py perf work/perf/slow
   ```

3. Compare the two outputs. How many beats does the COPY move, and how many cycles does each beat take?
4. Which of these can be the cause: late addresses, a slow memory, the read side, the write side? Look for the value that rules each of them out. Then open `work/perf/slow/waves.fst`, and look at `m_axi_wvalid`.
5. Read the first lines of the patch, and let the regression judge the design:

   ```sh
   python3 scripts/dv.py regress --tag perf --out work/regress/slow
   ```

6. Undo the bug with `git apply -R mutants/wr_half_rate.patch`.

## A solution

| Value | Good design | With the bug |
| --- | --- | --- |
| `copy_4096` | 515 cycles | 1026 cycles |
| `throughput` | 7.7429 bytes/cycle | 3.9385 bytes/cycle |
| `read_use` | 0.9754 beats/cycle | 0.4962 beats/cycle |
| `write_use` | 0.9716 beats/cycle | 0.4942 beats/cycle |
| `most_reads`, `most_writes` | 4 and 2 bursts | 4 and 2 bursts |

4096 bytes are 512 beats of 8 bytes. The good design needs 515 cycles for them, so it loses almost none. With the bug each beat takes two cycles.

- Late addresses are not the cause. The bursts still overlap: up to 4 reads and 2 writes are [outstanding](../GLOSSARY.md#outstanding).
- The memory is not the cause. The test passed, so the conditions held in each cycle.
- The read side is at half its rate too, but it only follows. A read is asked for when the FIFO has room, and the FIFO empties at the rate of the writes.
- That leaves the write side. In the waveform `m_axi_wvalid` is 1 in every other cycle, while `m_axi_wready` is always 1.

![Write data in the good design and with the bug](../diagrams/write_rate.svg)

The upper two parts are drawn from the middle of a burst. The bars are the measured values.

The data is right, so the scoreboard and the assertions of the bus have nothing to report. `dv.py sim` says `pass`, and the regression fails with `copy_4096: 1026 cycles is outside its limits`. PERF-03 fails too, with 9025 of 7168 cycles.

## Questions

1. Why does the performance test not use the random delays of the other tests?
2. The limit is 640, and the design needs 515. Why is the limit not 515?
3. A change halves the length of the bursts, and `copy_4096` stays the same. How can that be?
4. The monitor compares STAT_CYCLES with a count of its own. Why does it not simply use the value of the register?

## Answers

1. The value would depend on the seed. Nobody could say whether a change of the design or a change of the seed moved it.
2. The limit says what the user of the design needs. The design may become a little slower for a good reason, such as a higher clock. A limit at the measured value would fail then, and would teach people to raise it.
3. The addresses go out ahead of the data, so the next burst waits already when one ends. The bus is full in both cases. This was measured with the bug `burst_short`. The scoreboard rejects that bug all the same, because the specification fixes the bursts. With a memory that takes long for each address it would be different.
4. The register is a part of the design. A wrong counter would confirm itself.
