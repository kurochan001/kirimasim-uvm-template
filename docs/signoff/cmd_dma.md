# Sign-off record of cmd_dma

[日本語](cmd_dma.ja.md) · This English text is the main version; where the two differ, this text holds.

`dv.py signoff` wrote this record from the outputs of the tools. The cells Met, Decision, By and Date are for the person who decides.

## State

1 points are open:

- dv.py vplan check --signoff: 1 × is not reviewed (STAT-04)

## What is signed off

| What | Version |
| --- | --- |
| Specification | docs/dut/cmd_dma_spec.docx, SHA-256 `e19dd71cd914b466` |
| Sources | `db035c2a8103` |
| Regression | m8-2, 2026-12-23 |
| kirimasim | 0.7.1 e7a1e0c8ec14 |
| kirimasim-regress | ee3f6afd4d00 |
| kirimasim-formal-native | 1cecfc1441c5 |
| kirimasim-formal | 5cca4536bf33 |

## Results

| Items | Count |
| --- | --- |
| pass | 114 |
| review | 3 |

323 of 323 simulations passed.

| Measure | Found |
| --- | --- |
| functional coverage | cmd_dma 97.7 % (705 of 721); cmd_dma_4sq 89.1 % (795 of 892); cmd_dma_1sq 85.7 % (590 of 688); cmd_dma_3sq 89.2 % (696 of 780); cmd_dma_default 88.0 % (635 of 721) |
| code coverage | cmd_dma: line 99.8 % (575 of 576), branch 99.7 % (434 of 435), toggle 95.9 % (11992 of 12498); cmd_dma_4sq: line 98.6 % (568 of 576), branch 97.7 % (425 of 435), toggle 93.7 % (12540 of 13374); cmd_dma_1sq: line 97.7 % (563 of 576), branch 96.7 % (421 of 435), toggle 91.7 % (11064 of 12060); cmd_dma_3sq: line 98.6 % (568 of 576), branch 97.9 % (426 of 435), toggle 93.1 % (12050 of 12936); cmd_dma_default: line 98.4 % (567 of 576), branch 97.7 % (425 of 435), toggle 92.5 % (11562 of 12498) |
| UNR | unr-2026-12-22.md: 9 of 9 rows decided |
| formal | assert: 58 bounded; cover: 70 reached; equivalence: 3 bounded |
| mutants | 40 of 40 detected |
| review | code-2026-12-23.md: 17 of 17 rows decided; rtl-2026-12-23.md: 9 of 9 rows decided |
| questions | 0 of 29 open |

| Nightly run | Sources | Master seed | Simulations | Failures |
| --- | --- | --- | --- | --- |
| night1, 2026-12-22 | `db035c2a8103` | 297073910 | 323 | 0 |
| night2, 2026-12-23 | `db035c2a8103` | 765664788 | 323 | 0 |
| night3, 2026-12-23 | `db035c2a8103` | 2260277245 | 323 | 0 |

## Completion criteria

| ID | Criterion | Target | Found | Met | By | Date |
| --- | --- | --- | --- | --- | --- | --- |
| C-01 | Each of the 106 items with the method simulation, assertion or covergroup passes in the final regression: 81, 17 and 8 | 106 items passed | 114 of 117 items pass; 0 failures; 3 nightly runs in a row without a failure | | | |
| C-02 | The final regression runs on the version of the RTL that is signed off, in the five legal builds of NUM_SQ (1, 2, 3, 4 and no value), without a failure | 0 failures | 114 of 117 items pass; 0 failures; 3 nightly runs in a row without a failure | | | |
| C-03 | Regressions with new seeds on an unchanged RTL find no new failure. This shows that the rate of failures has gone down, and proves nothing | 3 runs in a row with 0 failures | 114 of 117 items pass; 0 failures; 3 nightly runs in a row without a failure | | | |
| C-04 | Every failure that a regression or a checker found has a known cause and is corrected, and the test passes again | 0 open | 114 of 117 items pass; 0 failures; 3 nightly runs in a row without a failure | | | |
| C-05 | The three limits of section 7.2 hold with the conditions of section 7.1: 40, 640 and 7168 cycles (PERF-01 to PERF-03) | 3 of 3 limits met | PERF-01 pass; PERF-02 pass; PERF-03 pass | | | |
| C-06 | Every bin of the 25 covergroups is hit in the build with two queues, or is excluded with a reason that a person has reviewed | 100 % | cmd_dma 97.7 % (705 of 721); cmd_dma_4sq 89.1 % (795 of 892); cmd_dma_1sq 85.7 % (590 of 688); cmd_dma_3sq 89.2 % (696 of 780); cmd_dma_default 88.0 % (635 of 721) | | | |
| C-07 | What the column To cover of the item table asks for has happened in at least one passing run of each item with the method simulation or assertion | 98 of 98 items | cmd_dma 97.7 % (705 of 721); cmd_dma_4sq 89.1 % (795 of 892); cmd_dma_1sq 85.7 % (590 of 688); cmd_dma_3sq 89.2 % (696 of 780); cmd_dma_default 88.0 % (635 of 721) | | | |
| C-08 | Line, branch and toggle coverage of the blocks that cmd_dma_top contains, in the build with two queues, after the exclusions that a person has reviewed | 100 % | cmd_dma: line 99.8 % (575 of 576), branch 99.7 % (434 of 435), toggle 95.9 % (11992 of 12498); cmd_dma_4sq: line 98.6 % (568 of 576), branch 97.7 % (425 of 435), toggle 93.7 % (12540 of 13374); cmd_dma_1sq: line 97.7 % (563 of 576), branch 96.7 % (421 of 435), toggle 91.7 % (11064 of 12060); cmd_dma_3sq: line 98.6 % (568 of 576), branch 97.9 % (426 of 435), toggle 93.1 % (12050 of 12936); cmd_dma_default: line 98.4 % (567 of 576), branch 97.7 % (425 of 435), toggle 92.5 % (11562 of 12498) | | | |
| C-09 | Each missed cover property of the nine formal targets is hit, shown as not reachable, or accepted by a person with a reason. An answer "not known" of the tool leaves the point open | 0 open points | unr-2026-12-22.md: 9 of 9 rows decided | | | |
| C-10 | No property of ACC-02, ARB-04, CMD-09, DATA-04, INT-08, LOG-06, STAT-04, cmd_dma_cq and sync_fifo fails, and each cover of these targets is reached | 0 failures | ACC-02 pass; ARB-04 pass; CMD-09 pass; DATA-04 pass; INT-08 pass; LOG-06 pass; STAT-04 pass; assert: 58 bounded; cover: 70 reached; equivalence: 3 bounded | | | |
| C-11 | For each of these properties the report gives the depth of the result and the checkers that gave it, and a person has accepted the reason why the depth is enough. Both checkers give bounded results, which are no proof | 0 open properties | assert: 58 bounded; cover: 70 reached; equivalence: 3 bounded | | | |
| C-12 | CRC-03, by a checker: the two forms of the CRC are equal for every input at 16 bits of data, the widest of 8, 16, 32 and 64 that both complete, and the step of the design equals the step bit by bit on single bits, for each number of bytes | 2 of 2 checkers | CRC-03 pass; assert: 58 bounded; cover: 70 reached; equivalence: 3 bounded | | | |
| C-13 | Each planted bug of mutants/ makes the check fail that its patch names. This shows that the checks can fail, not that they find every error | 0 missed | 40 of 40 detected | | | |
| C-14 | The three reviews of the RTL, PORT-02, CLK-01 and PAR-02, are done, and repeated for the files that changed after them | 3 of 3 items passed | PORT-02 review; CLK-01 review; PAR-02 review; code-2026-12-23.md: 17 of 17 rows decided; rtl-2026-12-23.md: 9 of 9 rows decided | | | |
| C-15 | Every row of the sheets strategy, criteria, risks and schedule is approved by a person | 0 rows without a review | code-2026-12-23.md: 17 of 17 rows decided; rtl-2026-12-23.md: 9 of 9 rows decided | | | |
| C-16 | No question on the specification is open in the item table | 0 open | 0 of 29 open | | | |
| C-17 | No risk with the impact high is open in the sheet risks: each is closed, or accepted by the maintainer. No tool reports this | 0 open | No tool reports it | | | |
| C-18 | CRC-03, at the 64 bits of the design: for each number of bytes from 1 to 8 the logic gives the result of the bitwise description on zero and on each of the 96 input bits alone. As the logic is XOR alone, this covers all inputs | 8 of 8 numbers of bytes | CRC-03 pass | | | |

## Known failures

None.

## Requirements

A requirement passes when each of its items passes. `review` stands for an item that a person decides.

| Requirement | Section | Items | Result |
| --- | --- | --- | --- |
| RQ-REG-ID | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-CTRL | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-STATUS | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-ARB | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-INT_STATUS | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-INT_ENABLE | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-INT_COALESCE | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-ERR_INFO | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-ERR_ADDR | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-STAT_CPL | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-STAT_BYTES | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-STAT_CYCLES | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-STAT_CLEAR | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-CQ_BASE | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-CQ_SIZE | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-CQ_HEAD | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-CQ_TAIL | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-SQ_BASE | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-SQ_SIZE | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-SQ_CTRL | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-SQ_WEIGHT | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-SQ_TAIL | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-SQ_HEAD | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-SQ_STATUS | 4.2 Register table | REG-RESET pass, REG-ACCESS pass, REG-REFUSED pass | pass |
| RQ-REG-LIMITS | 4.3 Limits on writes | REG-LIMITS pass | pass |
| RQ-CMD-01 | 1.1 Purpose | CMD-01 pass, CMD-10 pass | pass |
| RQ-CMD-02 | 1.4 Terms | CMD-02 pass | pass |
| RQ-PORT-01 | 2.1 Ports | PORT-01 pass, PORT-02 review | review |
| RQ-PORT-02 | 2.1 Ports | PORT-01 pass, PORT-02 review | review |
| RQ-PORT-03 | 2.1 Ports | PORT-01 pass, PORT-02 review | review |
| RQ-PORT-04 | 2.1 Ports | PORT-01 pass, PORT-02 review | review |
| RQ-PORT-05 | 2.1 Ports | PORT-02 review | review |
| RQ-APB-01 | 2.2 APB4 | APB-01 pass, APB-02 pass | pass |
| RQ-APB-02 | 2.2 APB4 | APB-02 pass | pass |
| RQ-APB-03 | 2.2 APB4 | APB-02 pass | pass |
| RQ-APB-04 | 2.2 APB4 | APB-01 pass, ACC-05 pass | pass |
| RQ-APB-05 | 2.2 APB4 | APB-01 pass | pass |
| RQ-AXI-01 | 2.3 AXI4 | AXI-01 pass | pass |
| RQ-AXI-02 | 2.3 AXI4 | AXI-02 pass | pass |
| RQ-AXI-03 | 2.3 AXI4 | AXI-03 pass, AXI-10 pass | pass |
| RQ-AXI-04 | 2.3 AXI4 | AXI-04 pass, AXI-05 pass | pass |
| RQ-AXI-05 | 2.3 AXI4 | AXI-06 pass, DATA-01 pass, DATA-04 pass | pass |
| RQ-AXI-06 | 2.3 AXI4 | AXI-07 pass, AXI-10 pass | pass |
| RQ-AXI-07 | 2.3 AXI4 | AXI-07 pass, AXI-10 pass | pass |
| RQ-AXI-08 | 2.3 AXI4 | AXI-08 pass, AXI-10 pass | pass |
| RQ-AXI-09 | 2.3 AXI4 | AXI-09 pass, ERR-14 pass | pass |
| RQ-CLK-01 | 3 Clocks and reset | CLK-01 review | review |
| RQ-RST-01 | 3 Clocks and reset | RST-01 pass, RST-03 pass | pass |
| RQ-RST-02 | 3 Clocks and reset | RST-02 pass | pass |
| RQ-RST-03 | 3 Clocks and reset | RST-01 pass, RST-02 pass, RST-03 pass | pass |
| RQ-RST-04 | 3 Clocks and reset | REG-RESET pass, RST-01 pass, RST-02 pass | pass |
| RQ-ACC-01 | 4.1 Access rules | REG-ACCESS pass | pass |
| RQ-ACC-02 | 4.1 Access rules | REG-ACCESS pass | pass |
| RQ-ACC-03 | 4.1 Access rules | REG-ACCESS pass, ACC-01 pass, ACC-02 pass | pass |
| RQ-ACC-04 | 4.1 Access rules | REG-ACCESS pass | pass |
| RQ-ACC-05 | 4.1 Access rules | ACC-01 pass, ACC-02 pass, LOG-04 pass | pass |
| RQ-ACC-06 | 4.1 Access rules | REG-RESET pass, REG-ACCESS pass, ACC-03 pass | pass |
| RQ-ACC-07 | 4.1 Access rules | REG-REFUSED pass, ACC-05 pass, ACC-06 pass, PAR-01 pass | pass |
| RQ-ACC-08 | 4.1 Access rules | REG-REFUSED pass, ACC-05 pass, ACC-06 pass | pass |
| RQ-ACC-09 | 4.1 Access rules | REG-LIMITS pass, ACC-04 pass, ACC-06 pass | pass |
| RQ-ACC-10 | 4.1 Access rules | REG-LIMITS pass, REG-REFUSED pass, ACC-04 pass, ACC-05 pass | pass |
| RQ-ACC-11 | 4.3 Limits on writes | REG-LIMITS pass, ACC-04 pass, ACC-06 pass | pass |
| RQ-EN-01 | 5.1 Enable, disable and busy | EN-01 pass, ERR-13 pass | pass |
| RQ-EN-02 | 5.1 Enable, disable and busy | EN-01 pass, ERR-13 pass | pass |
| RQ-EN-03 | 5.1 Enable, disable and busy | EN-02 pass, INT-10 pass | pass |
| RQ-EN-04 | 5.1 Enable, disable and busy | EN-01 pass, ERR-13 pass | pass |
| RQ-EN-05 | 5.1 Enable, disable and busy | ARB-04 pass | pass |
| RQ-EN-06 | 5.1 Enable, disable and busy | EN-03 pass, INT-10 pass | pass |
| RQ-EN-07 | 5.1 Enable, disable and busy | EN-04 pass, EN-06 pass, ARB-05 pass, ERR-07 pass | pass |
| RQ-EN-08 | 5.1 Enable, disable and busy | EN-04 pass, EN-05 pass, EN-06 pass | pass |
| RQ-SQ-01 | 5.2 Submission queues | SQ-01 pass, SQ-05 pass | pass |
| RQ-SQ-02 | 5.2 Submission queues | SQ-01 pass, SQ-05 pass, CQ-02 pass, CQ-05 pass | pass |
| RQ-SQ-03 | 5.2 Submission queues | SQ-01 pass, SQ-02 pass | pass |
| RQ-SQ-04 | 5.2 Submission queues | EN-01 pass, SQ-02 pass, SQ-05 pass | pass |
| RQ-SQ-05 | 5.2 Submission queues | SQ-01 pass, SQ-03 pass, ACC-07 pass | pass |
| RQ-SQ-06 | 5.2 Submission queues | SQ-04 pass, ARB-05 pass, ERR-07 pass | pass |
| RQ-SQ-07 | 5.2 Submission queues | SQ-04 pass | pass |
| RQ-SQ-08 | 5.2 Submission queues | SQ-04 pass, ERR-08 pass | pass |
| RQ-ARB-01 | 5.3 Arbitration | SQ-04 pass, ARB-01 pass, ARB-03 pass, ARB-04 pass, ARB-05 pass, ARB-08 pass | pass |
| RQ-ARB-02 | 5.3 Arbitration | ARB-05 pass, ARB-06 pass | pass |
| RQ-ARB-03 | 5.3 Arbitration | ARB-06 pass | pass |
| RQ-ARB-04 | 5.3 Arbitration | ARB-01 pass, ARB-04 pass, ARB-07 pass | pass |
| RQ-ARB-05 | 5.3 Arbitration | ARB-01 pass, ARB-04 pass, ARB-08 pass, ARB-09 pass | pass |
| RQ-ARB-06 | 5.3 Arbitration | ARB-02 pass, ARB-03 pass, ARB-04 pass, ARB-08 pass, ARB-09 pass | pass |
| RQ-ARB-07 | 5.3 Arbitration | ARB-02 pass, ARB-03 pass, ARB-04 pass | pass |
| RQ-CMD-03 | 5.4.1 Format | CMD-01 pass, CMD-02 pass, CMD-12 pass | pass |
| RQ-CMD-04 | 5.4.1 Format | CMD-03 pass | pass |
| RQ-CMD-05 | 5.4.1 Format | CMD-04 pass | pass |
| RQ-CMD-06 | 5.4.2 Operations | CMD-01 pass, CMD-12 pass | pass |
| RQ-CMD-07 | 5.4.2 Operations | CMD-01 pass, CMD-05 pass, CMD-12 pass | pass |
| RQ-CMD-08 | 5.4.2 Operations | CMD-01 pass, CMD-06 pass, CMD-12 pass | pass |
| RQ-CMD-09 | 5.4.2 Operations | CMD-01 pass, CMD-05 pass, CMD-12 pass | pass |
| RQ-CMD-10 | 5.4.3 Checks | CMD-08 pass, CMD-09 pass | pass |
| RQ-CMD-11 | 5.4.3 Checks | CMD-07 pass, CMD-08 pass, CMD-09 pass | pass |
| RQ-CMD-12 | 5.4.3 Checks | CMD-07 pass, CMD-08 pass, CMD-09 pass | pass |
| RQ-CMD-13 | 5.4.3 Checks | CMD-07 pass, CMD-08 pass, CMD-09 pass | pass |
| RQ-CMD-14 | 5.4.3 Checks | CMD-07 pass, CMD-08 pass, CMD-09 pass | pass |
| RQ-CMD-15 | 5.4.3 Checks | CMD-03 pass, CMD-09 pass | pass |
| RQ-CMD-16 | 5.4.4 Order of execution | CMD-10 pass | pass |
| RQ-CMD-17 | 5.4.4 Order of execution | CMD-11 pass | pass |
| RQ-DATA-01 | 5.5 Data transfers | DATA-01 pass, DATA-04 pass, DATA-06 pass | pass |
| RQ-DATA-02 | 5.5 Data transfers | CMD-05 pass, DATA-01 pass, DATA-04 pass, DATA-06 pass | pass |
| RQ-DATA-03 | 5.5 Data transfers | DATA-02 pass | pass |
| RQ-DATA-04 | 5.5 Data transfers | DATA-02 pass, DATA-03 pass, DATA-06 pass | pass |
| RQ-DATA-05 | 5.5 Data transfers | DATA-02 pass, DATA-03 pass, DATA-05 pass | pass |
| RQ-DATA-06 | 5.5 Data transfers | DATA-05 pass | pass |
| RQ-CRC-01 | 5.6 CRC | CRC-01 pass, CRC-02 pass, CRC-03 pass | pass |
| RQ-CRC-02 | 5.6 CRC | CRC-01 pass | pass |
| RQ-CQ-01 | 5.7 Completion queue | SQ-05 pass, CQ-02 pass | pass |
| RQ-CQ-02 | 5.7 Completion queue | CRC-02 pass, CQ-01 pass, ERR-01 pass | pass |
| RQ-CQ-03 | 5.7 Completion queue | CMD-04 pass, CQ-01 pass | pass |
| RQ-CQ-04 | 5.7 Completion queue | CQ-01 pass | pass |
| RQ-CQ-05 | 5.7 Completion queue | CQ-02 pass | pass |
| RQ-CQ-06 | 5.7 Completion queue | CMD-07 pass, CMD-12 pass, CQ-01 pass | pass |
| RQ-CQ-07 | 5.7 Completion queue | CQ-02 pass | pass |
| RQ-CQ-08 | 5.7 Completion queue | CQ-03 pass | pass |
| RQ-CQ-09 | 5.7 Completion queue | CQ-02 pass, CQ-04 pass, ERR-10 pass, ACC-07 pass | pass |
| RQ-CQ-10 | 5.7 Completion queue | CQ-05 pass, CQ-06 pass | pass |
| RQ-CQ-11 | 5.7 Completion queue | EN-04 pass, CQ-05 pass, CQ-06 pass, CQ-07 pass | pass |
| RQ-CQ-12 | 5.7 Completion queue | CQ-05 pass, CQ-06 pass, CQ-07 pass | pass |
| RQ-INT-01 | 5.8 Interrupt | INT-01 pass, INT-09 pass | pass |
| RQ-INT-02 | 5.8 Interrupt | INT-02 pass | pass |
| RQ-INT-03 | 5.8 Interrupt | INT-02 pass, INT-09 pass | pass |
| RQ-INT-04 | 5.8 Interrupt | INT-02 pass, INT-09 pass | pass |
| RQ-INT-05 | 5.8 Interrupt | INT-02 pass, INT-09 pass | pass |
| RQ-INT-06 | 5.8 Interrupt | INT-03 pass | pass |
| RQ-INT-07 | 5.8 Interrupt | INT-04 pass, INT-08 pass | pass |
| RQ-INT-08 | 5.8 Interrupt | INT-02 pass, INT-04 pass, INT-08 pass, INT-09 pass | pass |
| RQ-INT-09 | 5.8 Interrupt | INT-05 pass, INT-06 pass, INT-08 pass, INT-09 pass | pass |
| RQ-INT-10 | 5.8 Interrupt | INT-06 pass, INT-08 pass | pass |
| RQ-INT-11 | 5.8 Interrupt | INT-04 pass, INT-08 pass | pass |
| RQ-INT-12 | 5.8 Interrupt | INT-07 pass | pass |
| RQ-STAT-01 | 5.9 Statistics | STAT-01 pass | pass |
| RQ-STAT-02 | 5.9 Statistics | STAT-01 pass | pass |
| RQ-STAT-03 | 5.9 Statistics | STAT-02 pass | pass |
| RQ-STAT-04 | 5.9 Statistics | STAT-04 pass | pass |
| RQ-STAT-05 | 5.9 Statistics | STAT-03 pass | pass |
| RQ-ERR-01 | 6.1 Summary | ERR-01 pass, ERR-02 pass, ERR-04 pass, ERR-06 pass, ERR-10 pass | pass |
| RQ-ERR-02 | 6.2 Errors of data reads and data writes | ERR-04 pass, ERR-14 pass | pass |
| RQ-ERR-03 | 6.2 Errors of data reads and data writes | ERR-05 pass | pass |
| RQ-ERR-04 | 6.2 Errors of data reads and data writes | ERR-01 pass, ERR-02 pass, ERR-03 pass, ERR-14 pass | pass |
| RQ-ERR-05 | 6.2 Errors of data reads and data writes | ERR-01 pass, ERR-02 pass | pass |
| RQ-ERR-06 | 6.2 Errors of data reads and data writes | ERR-01 pass, ERR-02 pass | pass |
| RQ-ERR-07 | 6.3 Errors of fetches | ERR-06 pass, ERR-07 pass, ERR-14 pass | pass |
| RQ-ERR-08 | 6.3 Errors of fetches | ERR-06 pass, ERR-07 pass, ERR-08 pass | pass |
| RQ-ERR-09 | 6.3 Errors of fetches | ERR-08 pass | pass |
| RQ-ERR-10 | 6.3 Errors of fetches | ERR-09 pass | pass |
| RQ-ERR-11 | 6.4 Errors of completion writes | ERR-10 pass, ERR-14 pass | pass |
| RQ-ERR-12 | 6.4 Errors of completion writes | ERR-10 pass | pass |
| RQ-ERR-13 | 6.4 Errors of completion writes | ERR-11 pass | pass |
| RQ-ERR-14 | 6.4 Errors of completion writes | ERR-12 pass | pass |
| RQ-ERR-15 | 6.4 Errors of completion writes | ERR-10 pass, ERR-13 pass | pass |
| RQ-LOG-01 | 6.5 Error log | LOG-01 pass | pass |
| RQ-LOG-02 | 6.5 Error log | LOG-01 pass, LOG-03 pass, LOG-06 pass | pass |
| RQ-LOG-03 | 6.5 Error log | LOG-02 pass, LOG-05 pass, LOG-06 pass | pass |
| RQ-LOG-04 | 6.5 Error log | LOG-04 pass, LOG-05 pass, LOG-06 pass | pass |
| RQ-LOG-05 | 6.5 Error log | LOG-05 pass, LOG-06 pass | pass |
| RQ-LOG-06 | 6.5 Error log | LOG-03 pass, LOG-06 pass | pass |
| RQ-PERF-01 | 7.1 Conditions | PERF-01 pass, PERF-02 pass, PERF-03 pass | pass |
| RQ-PERF-02 | 7.2 Limits | PERF-01 pass | pass |
| RQ-PERF-03 | 7.2 Limits | PERF-02 pass | pass |
| RQ-PERF-04 | 7.2 Limits | PERF-03 pass | pass |
| RQ-PAR-01 | 8 Parameters | PAR-01 pass | pass |
| RQ-PAR-02 | 8 Parameters | PAR-02 review | review |
| RQ-ACC-12 | 4.1 Access rules | STAT-03 pass, ACC-07 pass | pass |
| RQ-ACC-13 | 4.3 Limits on writes | ACC-04 pass | pass |
| RQ-ARB-08 | 5.3 Arbitration | EN-04 pass, SQ-04 pass, ARB-05 pass, ARB-09 pass | pass |
| RQ-ARB-09 | 5.3 Arbitration | ARB-09 pass | pass |
| RQ-ARB-10 | 5.3 Arbitration | ARB-03 pass, ARB-04 pass | pass |
| RQ-INT-13 | 5.8 Interrupt | INT-08 pass, INT-10 pass | pass |
| RQ-PAR-03 | 8 Parameters | PAR-03 pass | pass |
| RQ-INT-14 | 5.8 Interrupt | INT-06 pass | pass |

165 pass, 7 review.

## Decision

| Decision | Conditions | By | Date |
| --- | --- | --- | --- |
| | | | |
