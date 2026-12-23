# cmd_dma at a glance

[日本語](overview.ja.md) · This English text is the main version; where the two differ, this text holds.

A short way into the example design, for a reader who meets it for the first time. It explains version 1.3 of the [specification](cmd_dma_spec.docx) with figures and worked examples, and names the section behind each of them.

This page decides nothing. Where it differs from the specification, the specification holds, and no test is written from this page. The text of the Word file can also be read in [spec.txt](../../vplan/spec.txt).

## What it does

cmd_dma is a DMA engine. Software writes commands into queues in memory. The engine executes them, and reports each one in another queue.

![Blocks and interfaces of cmd_dma](../diagrams/cmd_dma_blocks.svg)

| Interface | Who drives it | For | Section |
| --- | --- | --- | --- |
| APB4, 32 bits of data | Software | The [registers](registers.md): set-up, [doorbells](../GLOSSARY.md#doorbell), status, error log, counters | 2.2, 4 |
| AXI4, 64 bits of data, 32 bits of address | The engine | Commands, data and [completion entries](../GLOSSARY.md#completion-entry) | 2.3, 5 |
| `irq`, one level signal | The engine | The news that something is complete, or that an error has come | 5.8 |

On AXI4 the ID tells what a burst is for. Reads with the ID 0 fetch commands, and those with the ID 1 read data. Writes with the ID 0 are completion entries, and those with the ID 1 write data.

| Operation | Opcode | Reads SRC | Writes DST | CRC in the entry |
| --- | --- | --- | --- | --- |
| NOP | 0x00 | No | No | 0 |
| COPY | 0x01 | Yes | Yes | CRC-32C of the data |
| FILL | 0x02 | No | Yes, with a pattern of 8 bytes | 0 |
| CRC | 0x03 | Yes | No | CRC-32C of the data |

After an error the CRC in the entry is 0 for every operation.

## The life of a command

| Step | Who | What happens | Section |
| --- | --- | --- | --- |
| 1 | Software | Writes the 32 bytes of the command at the tail of a submission queue, then the next index to the doorbell `SQ_TAIL[n]` | 5.2 |
| 2 | Engine | Chooses a queue, [fetches](../GLOSSARY.md#fetch) the command with 4 beats, and moves `SQ_HEAD[n]` | 5.3 |
| 3 | Engine | Checks the opcode, the length and the addresses. The first check that fails gives the status, and no data is touched | 5.4.3 |
| 4 | Engine | Moves the data in bursts, and computes the CRC | 5.5, 5.6 |
| 5 | Engine | Writes the completion entry of 16 bytes at `CQ_TAIL` | 5.7 |
| 6 | Engine | Raises the interrupt, at once or together with others | 5.8 |
| 7 | Software | Finds the entry by its [phase bit](../GLOSSARY.md#phase-bit), and gives it back with the doorbell `CQ_HEAD` | 5.7 |

The engine executes one command at a time, in the order of the fetches. It may fetch one more while it works. So the data of two commands never mixes, but the fetch of the next command can overlap with the data of this one.

## The queues

![A submission queue and the completion queue](../diagrams/queue_ring.svg)

Each submission queue has a head and a tail. The number of waiting commands is tail - head, plus ENTRIES when that is negative. After the last index comes 0.

There is one completion queue for all. Software finds new entries in memory by the phase bit, and needs no register access for it. Software sets all entries to 0 before it enables the engine, and the first round writes 1.

A full completion queue stops the engine, and loses nothing. The engine goes on when software writes `CQ_HEAD`.

## Which queue comes next

Two modes, chosen with `ARB.MODE`. The examples have four submission queues. Their weights are 3, 1, 2 and 1, from queue 0 to queue 3.

| Mode | Queues with commands | Queues of the fetches |
| --- | --- | --- |
| Round robin | 0, 1, 2, 3 | 0, 1, 2, 3, 0, 1, 2, 3 |
| Round robin | 0, 2 | 0, 2, 0, 2 |
| Round robin | 3 | 3, 3, 3, 3 |
| Weighted round robin | 0, 1, 2, 3 | 0, 0, 0, 1, 2, 2, 3, and again |
| Weighted round robin | 0, 2 | 0, 0, 0, 2, 2, and again |

A weight counts commands, and not bytes. A queue that runs empty during its turn loses the rest of the turn. Section 5.3 of the specification has the exact rules.

## How a transfer is split

A burst has at most 16 beats of 8 bytes, and never crosses a multiple of 4096 bytes. The figure shows a COPY of 300 bytes whose source lies shortly before such a multiple.

![A COPY of 300 bytes, split into bursts](../diagrams/burst_split.svg)

| Start | LEN | Beats of the bursts | What cuts them |
| --- | --- | --- | --- |
| 0x00010FC0 | 300 | 8, 16, 14 | The multiple of 4096, then the limit of 16 |
| 0x00020000 | 300 | 16, 16, 6 | The limit of 16 |
| 0x00010000 | 4096 | 32 bursts of 16 | The limit of 16 |
| 0x00010008 | 4096 | 31 bursts of 16, then 15 and 1 | The start is 1 beat off, so the last beat lies behind the multiple of 4096 |
| 0x00010FF8 | 1 | 1 | Nothing |

The last beat of a write has [strobes](../GLOSSARY.md#strobe) for the bytes that are left. The last beat of a read brings bytes behind the source, and the engine ignores them.

## When the interrupt comes

Software may ask for one interrupt for several completions. `INT_COALESCE` has a count and a timeout. In these examples the count is 4:

| Timeout | Completions in the cycles | `INT_STATUS.CPL` is set |
| --- | --- | --- |
| 100 | 0, 10, 20, 30 | With the fourth completion |
| 100 | 0, 10 | 100 cycles after the first one |
| 0 | 0, 10 | Not at all, until two more have come |

![When INT_STATUS.CPL is set, for a count of 4](../diagrams/irq_coalesce.svg)

The timer starts with the first completion and not with the last one. The specification gives the engine up to 2 cycles more in each case. `irq` is 1 while a bit of `INT_STATUS` and the same bit of `INT_ENABLE` are 1.

## What an error stops

An error stops as little as possible. What stops is the smallest part that can still report it:

| Error | What stops | Where software sees it | How it goes on |
| --- | --- | --- | --- |
| Refused register access | Nothing | [PSLVERR](../GLOSSARY.md#pslverr) | Correct the access |
| Invalid command | The command | Status of the completion entry | Submit a correct one |
| Error while data is read or written | The command | Status of the completion entry, error log | Submit it again |
| Error of a fetch | The queue. The command is not known, so no entry can report it | `SQ_STATUS[n].STOPPED`, error log | Disable and enable the queue. The same entry is fetched again |
| Error while a completion entry is written | The engine. The completion queue cannot report its own failure | `STATUS.HALTED`, error log | Disable, wait until it is idle, set up the queues, enable |

![How far an error reaches](../diagrams/error_reach.svg)

Section 6.1 of the specification has this table with every register.

## Where it stands in the RTL

| File | What | Section |
| --- | --- | --- |
| `rtl/cmd_dma_top.sv` | The order of a command, the sharing of the AXI channels | 5.1, 5.4, 6 |
| `rtl/cmd_dma_check.sv` | The checks of a command | 5.4.3 |
| `rtl/regs/cmd_dma_regs.sv` | The registers, generated from `cmd_dma_regs.toml` | 4 |
| `rtl/cmd_dma_arb.sv` | The choice of the queue | 5.3 |
| `rtl/cmd_dma_fetch.sv` | The fetch, the heads of the queues | 5.2, 5.3, 6.3 |
| `rtl/cmd_dma_burst.sv` | The split into bursts, used for reads and for writes | 5.5 |
| `rtl/cmd_dma_rd.sv`, `rtl/cmd_dma_wr.sv` | Reading and writing data | 5.5 |
| `rtl/cmd_dma_crc.sv` | One step of the CRC over 1 to 8 bytes | 5.6 |
| `rtl/crc/crc32c_x64.v` | The CRC of 8 bytes in one step | 5.6 |
| `rtl/cmd_dma_cq.sv` | The completion entries, the phase bit, the full queue | 5.7, 6.4 |
| `rtl/cmd_dma_irq.sv` | The count and the timeout of the interrupt | 5.8 |
| `rtl/cmd_dma_stat.sv` | The counters of the statistics | 5.9 |
| `rtl/cmd_dma_log.sv` | The error log | 6.5 |
| `rtl/common/sync_fifo.sv` | The FIFO between the parts | - |

## What the formal checks show

Every block runs in the simulation of the whole design. Most of them are [formal targets](../GLOSSARY.md#formal-target) too, where a rule has to hold for every input:

| Target | What is shown | Begins | Samples | Checkers |
| --- | --- | --- | ---: | --- |
| `cmd_dma_check` | The first check that fails gives the status, for every command | No state | 2 | Both |
| `cmd_dma_arb` | A queue with commands gets its turn, and the weights hold | Any sound state | 2 | Both |
| `cmd_dma_burst` | No burst crosses 4096 bytes or has more than 16 beats, and together they are the transfer | Any sound state | 2, covers 34 | Both |
| `cmd_dma_irq` | The interrupt comes at the count, or at the timeout, not earlier and not later | Any sound state | 2 | Both |
| `cmd_dma_stat` | The counters add what they should | Any state | 2 | Both |
| `cmd_dma_cq` | No entry overwrites one that software has not read. The tail and the phase bit go round | Reset | 16 | Both |
| `cmd_dma_log` | The error log keeps the first error, and says when another one came | Reset | 16 | Both |
| `cmd_dma_regs` | The status bits are set, cleared and kept as the specification says | Reset | 16 | kirimasim-formal |
| `sync_fifo` | The words come out in the order in which they went in | Reset | 16 | Both |
| `cmd_dma_rd` | The bursts of a read, the room for their data, the bytes that the CRC takes, and the errors, with its inner blocks | Reset | 9 | Both |
| `cmd_dma_wr` | The bursts, the strobes and the end of a write, with its inner blocks | Reset | 12 | Both |
| `cmd_dma_top` | The blocks are connected as each of them asks, and the rules of the AXI port hold | Reset | 24 | kirimasim-formal |
| `crc32c_x8`, `crc32c_x16` | The fast CRC equals the simple one, for 8 and 16 bits | No state | 2 | Both |
| `cmd_dma_crc_bytes` | One step over 1 to 8 bytes equals the same work done bit by bit | No state | 2 | Both |

`cmd_dma_fetch` is no target of its own. The check of `cmd_dma_top` has it inside. No checker shows in time that `crc32c_x64`, the CRC of 8 bytes, equals the simple one, so the simulation compares the two. The [guide to the formal checkers](../guide/formal-tools.md) says how to read a result, and the sheet `strategy` of the [plan workbook](../../vplan/cmd_dma_plan.xlsx) why each block has its methods.

## How the examples were checked

The orders of the queues, the bursts and the cycles of the interrupt come from simulations of `cmd_dma_arb`, `cmd_dma_burst` and `cmd_dma_irq` with kirimasim 0.7.0, on 2026-12-20. This was done once, by hand. The examples of the interrupt were repeated with 0.7.1 on 2026-12-23, with the same results. The other statements were compared with the text of the specification.

## Read more

- Every register with its fields: [registers](registers.md).
- How this design is verified: [description of the environment](../guide/environment.md).
- Learn verification with it: [course for beginners](../learn/README.md).
