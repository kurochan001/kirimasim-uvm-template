# Registers of cmd_dma

[日本語](registers.ja.md) · This English text is the main version; where the two differ, this text holds.

Generated from `rtl/regs/cmd_dma_regs.toml` by `scripts/gen_regs.py`. Do not edit. The specification has the meaning and the behaviour.

n is a number from 0. NUM_SQ is 1 to 4, 2 by default.

## Registers and fields

| Offset | Register | Field | Bits | Access | Reset | Description |
| --- | --- | --- | --- | --- | --- | --- |
| 0x000 | ID | DEVICE | 31:16 | RO | 0xCDA0 | Identifies the block. |
| 0x000 | ID | MAJOR | 15:8 | RO | 0x1 | Major version of the specification. |
| 0x000 | ID | MINOR | 7:0 | RO | 0x3 | Minor version of the specification. |
| 0x004 | CTRL | ENABLE | 0 | RW | 0x0 | 1 lets the engine fetch commands. A change from 0 to 1 empties every queue. |
| 0x008 | STATUS | BUSY | 0 | RO | 0x0 | 1 while the engine has work, as section 5.1 defines. |
| 0x008 | STATUS | CQ_FULL | 1 | RO | 0x0 | 1 while a completion waits for room in the completion queue. |
| 0x008 | STATUS | HALTED | 2 | RO | 0x0 | 1 after an error on a write to the completion queue, until CTRL.ENABLE goes from 0 to 1. |
| 0x00C | ARB | MODE | 0 | RW | 0x0 | 0 is round robin, 1 is weighted round robin. |
| 0x010 | INT_STATUS | CPL | 0 | W1C | 0x0 | Completions are ready, after coalescing. |
| 0x010 | INT_STATUS | CMD_ERR | 1 | W1C | 0x0 | A command completed with a status other than OK. |
| 0x010 | INT_STATUS | FETCH_ERR | 2 | W1C | 0x0 | A submission queue stopped on an error of a command fetch. |
| 0x010 | INT_STATUS | CQ_ERR | 3 | W1C | 0x0 | The engine halted on an error of a write to the completion queue. |
| 0x014 | INT_ENABLE | CPL | 0 | RW | 0x0 | Lets INT_STATUS.CPL raise irq. |
| 0x014 | INT_ENABLE | CMD_ERR | 1 | RW | 0x0 | Lets INT_STATUS.CMD_ERR raise irq. |
| 0x014 | INT_ENABLE | FETCH_ERR | 2 | RW | 0x0 | Lets INT_STATUS.FETCH_ERR raise irq. |
| 0x014 | INT_ENABLE | CQ_ERR | 3 | RW | 0x0 | Lets INT_STATUS.CQ_ERR raise irq. |
| 0x018 | INT_COALESCE | COUNT | 7:0 | RW | 0x1 | Number of completions that sets INT_STATUS.CPL. |
| 0x018 | INT_COALESCE | TIMEOUT | 31:16 | RW | 0x0 | Clock cycles after which a pending completion sets INT_STATUS.CPL. 0 means no timeout. |
| 0x020 | ERR_INFO | VALID | 0 | W1C | 0x0 | The error log holds an error. |
| 0x020 | ERR_INFO | OVERFLOW | 1 | W1C | 0x0 | Another error came while VALID was 1. |
| 0x020 | ERR_INFO | PLACE | 5:4 | RO | 0x0 | 0 is a command fetch, 1 a data read, 2 a data write, 3 a completion write. |
| 0x020 | ERR_INFO | RESP | 9:8 | RO | 0x0 | The AXI response: 2 is SLVERR, 3 is DECERR. |
| 0x020 | ERR_INFO | SQ | 13:12 | RO | 0x0 | Number of the submission queue of the command. |
| 0x024 | ERR_ADDR | ADDR | 31:0 | RO | 0x0 | Start address of the burst that had the error. |
| 0x030 | STAT_CPL | COUNT | 31:0 | RO | 0x0 | Completions written without an error. |
| 0x034 | STAT_BYTES | COUNT | 31:0 | RO | 0x0 | Sum of LEN of the COPY, FILL and CRC commands that completed with OK. |
| 0x038 | STAT_CYCLES | COUNT | 31:0 | RO | 0x0 | Clock cycles in which STATUS.BUSY was 1. |
| 0x03C | STAT_CLEAR | CLEAR | 0 | WO | - | Writing 1 sets the three statistics registers to 0. |
| 0x040 | CQ_BASE | ADDR | 31:4 | RW | 0x0 | Bits 31 to 4 of the address of the completion queue. |
| 0x044 | CQ_SIZE | ENTRIES | 8:0 | RW | 0x2 | Number of entries of the completion queue. |
| 0x048 | CQ_HEAD | INDEX | 7:0 | WO | - | Doorbell: the next entry that software will read. |
| 0x04C | CQ_TAIL | INDEX | 7:0 | RO | 0x0 | The next entry that the engine will write. |
| 0x100 + 0x20 × n | SQ_BASE[n] | ADDR | 31:5 | RW | 0x0 | Bits 31 to 5 of the address of the submission queue. |
| 0x104 + 0x20 × n | SQ_SIZE[n] | ENTRIES | 8:0 | RW | 0x2 | Number of entries of the submission queue. |
| 0x108 + 0x20 × n | SQ_CTRL[n] | ENABLE | 0 | RW | 0x0 | 1 lets the engine fetch commands of this queue. A change from 0 to 1 clears SQ_STATUS.STOPPED. |
| 0x10C + 0x20 × n | SQ_WEIGHT[n] | WEIGHT | 3:0 | RW | 0x1 | Commands of this queue in one turn of weighted round robin. |
| 0x110 + 0x20 × n | SQ_TAIL[n] | INDEX | 7:0 | WO | - | Doorbell: the entry after the last command that software wrote. |
| 0x114 + 0x20 × n | SQ_HEAD[n] | INDEX | 7:0 | RO | 0x0 | The entry after the last command that the engine fetched. |
| 0x118 + 0x20 × n | SQ_STATUS[n] | STOPPED | 0 | RO | 0x0 | 1 after an error of a command fetch of this queue. |

## Limits on writes

A write outside these limits completes with PSLVERR and changes nothing.

| Field | Values | When |
| --- | --- | --- |
| CTRL.ENABLE | Any | A change from 0 to 1: while CTRL.ENABLE and STATUS.BUSY are 0 |
| ARB.MODE | Any | While CTRL.ENABLE and STATUS.BUSY are 0 |
| INT_COALESCE.COUNT | 1 to 255 | While CTRL.ENABLE and STATUS.BUSY are 0 |
| INT_COALESCE.TIMEOUT | Any | While CTRL.ENABLE and STATUS.BUSY are 0 |
| CQ_BASE.ADDR | Any | While CTRL.ENABLE and STATUS.BUSY are 0 |
| CQ_SIZE.ENTRIES | 2 to 256 | While CTRL.ENABLE and STATUS.BUSY are 0 |
| CQ_HEAD.INDEX | 0 to CQ_SIZE.ENTRIES - 1 | While CTRL.ENABLE or STATUS.BUSY is 1 |
| SQ_BASE[n].ADDR | Any | While CTRL.ENABLE and STATUS.BUSY are 0 |
| SQ_SIZE[n].ENTRIES | 2 to 256 | While CTRL.ENABLE and STATUS.BUSY are 0 |
| SQ_WEIGHT[n].WEIGHT | 1 to 15 | While CTRL.ENABLE and STATUS.BUSY are 0 |
| SQ_TAIL[n].INDEX | 0 to SQ_SIZE[n].ENTRIES - 1 | While CTRL.ENABLE is 1 |
