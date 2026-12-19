# Answers to the questions on the specification

[日本語](m1b-questions.ja.md) · This English text is the main version; where the two differ, this text holds.

2026-12-19. State: the maintainer, who is the author of the specification of cmd_dma, approved all 23 recommended answers on 2026-12-19. They are in version 1.1 of the specification, which the maintainer approved on 2026-12-20.

The [trial of the item table](m1b-trial-items.md) raised 23 questions on version 1.0 of the [specification](../dut/cmd_dma_spec.docx). The sheet `questions` of the [item table](../../vplan/cmd_dma_items.xlsx) has their full text. Q-01 to Q-18 come from the English draft, Q-19 to Q-23 from the Japanese one. No design exists yet except the register block, so each answer was still free. This note recommends one for each. The cells Answer and Answered by have held these answers since the approval.

The recommendations follow three rules: say it once and use it everywhere, prefer what a plain register design does, and leave open what no software can see.

## Answers that change the text of the specification

| ID | Question | Recommended answer | Why |
| --- | --- | --- | --- |
| Q-01 | In which cycle does the column When of section 4.3 hold? | In the access phase, with the values that CTRL.ENABLE and STATUS.BUSY have in that cycle | Section 2.2 reads registers in the access phase too. The generated register block does this already |
| Q-02 | When may RREADY and BREADY be 0? | In any cycle. The limits of section 7.2 still hold | The size of a buffer is a choice of the design. No check may depend on it |
| Q-03 | Does the cycle of the last handshake count as outstanding? | Yes. The burst is no longer outstanding in the cycle after it | STATUS.BUSY and the two limits then follow from one register that changes at that edge |
| Q-04 | RREADY and BREADY after a reset? | Not specified | As Q-02 |
| Q-05 | After a disable, which is the first cycle without a new fetch? | From the second cycle after the edge at which the change takes effect, ARVALID does not become 1 for a fetch. The same holds for SQ_CTRL[n].ENABLE, STOPPED and HALTED | The form of section 6.2. The first cycle is left for an ARVALID that was decided before the edge |
| Q-06 | The timer ends in the cycle of an enable | INT_STATUS.CPL is set, and the count is 0 | An event that happened is not lost. Setting wins, as for every W1C bit |
| Q-07 | How are the 4 cycles until ARVALID counted? | As section 7.2 counts cycles, from the first edge at which the statements are true. If ARVALID is 1 for another burst in this time, the 4 cycles start again after its handshake | One way to count in the whole document |
| Q-08 | In which cycle does the arbiter choose? | In one cycle from the one in which the statements become true to the one before ARVALID becomes 1. Which one is not specified. The choice is right for the queues that are eligible in that cycle | A test at the ports accepts each choice that one of these cycles allows. The formal check of the arbiter alone is exact |
| Q-09 | From when to when is STATUS.CQ_FULL 1? | An entry waits from the cycle in which the engine would set AWVALID for it if the queue had room. CQ_FULL is 0 from the cycle after the edge at which a write of CQ_HEAD frees an entry | The second half can be checked exactly. The first depends on the pipeline |
| Q-12 | INT_COALESCE is written while completions are pending | What the pending completions do is not specified until CTRL.ENABLE changes from 0 to 1, which drops them | Software writes it before an enable in any case. A rule for the rest would cost logic that nobody uses |
| Q-13 | Do the count and the timer go on while the engine is halted? | Yes, as after a disable | Software still learns of the completions before the error |
| Q-14 | In which cycle do STAT_CPL and STAT_BYTES add? | At the edge of the handshake that completes the command, together with CQ_TAIL | The cycle in which STAT_CLEAR loses something is then exact |
| Q-15 | Which handshake brings the error of a data read? | The one of the last beat of the burst, as in section 6.5 | One meaning of "the error of a read". An engine that stops earlier is right too |
| Q-16 | OVERFLOW after only VALID was cleared | OVERFLOW stays 1 until software clears it. The next error does not change it | No other W1C bit goes to 0 by itself |
| Q-17 | NUM_SQ outside 1 to 4 | The elaboration stops with an error | A wrong build is found before a test runs. kirimasim 0.7.0 accepts such a check: with `$error` in a generate block, the values 0 and 5 stop the elaboration and 2 runs. That the formal tools accept it is not confirmed, and is tried in M2 |
| Q-18 | A fetch ends well in the cycle of a failed completion write | The fetch counts as outstanding at the halt: SQ_HEAD[n].INDEX does not change, and the command is dropped | It follows from Q-03 |
| Q-20 | A write to an RO register with PSTRB other than 0xF | It is refused, as for every register | The generated register block does this already |
| Q-21 | A weighted turn while no queue is eligible | The arbiter chooses only when a queue is eligible. If the same queue is eligible again at the next choice, its turn goes on with what is left | The arbiter then needs no state for "nothing to choose" |
| Q-22 | When do SQ_HEAD, CQ_TAIL, STOPPED, HALTED and the error log change? | At the edge of the handshake that causes the change | With Q-14, one rule for every register. None of them is later than its bit of INT_STATUS, so software that reads them after the interrupt sees the new value |
| Q-23 | Does the way of counting of section 7.2 hold everywhere? | Yes, and an event "a signal becomes 1" is the first edge at which the 1 is sampled | A monitor sees exactly this edge |

## Answers that leave the specification as it is

| ID | Question | Recommended answer | Why |
| --- | --- | --- | --- |
| Q-10 | After how many cycles without progress may a test report a hang? | The specification sets no limit. The environment sets one of its own in M4, far above the longest wait that its memory model makes | It is a property of the environment, not a promise of the block |
| Q-11 | The timer ends in the cycle in which the count would reach INT_COALESCE.COUNT | The sentence on that cycle holds: INT_STATUS.CPL is set, the count is then 1 and the timer starts again | That sentence names this very cycle, and the general rule does not. With COUNT 1 the count is never pending, so the timer does not run |
| Q-19 | Is WDATA kept in byte lanes whose WSTRB is 0? | Yes. Section 2.3 keeps all signals of the channel, so the value is free but does not change during the wait | It is also what AXI4 asks of a source |

## What followed

Two more questions came from the [trials of M2](m2-trials.md#questions-for-the-maintainer): Q-24 on `ID.MINOR` and Q-25 on the cycle of the timer. Their answers are in version 1.1 too.

1. The answers went into both Word files as version 1.1. 16 texts and cells changed, and 8 paragraphs and 2 table rows were added. The maintainer opened and saved them on 2026-12-20, and approved version 1.1 as committed in `8bc0d16`.
2. `dv.py vplan diff --mark` marked 16 requirements and 26 items, which were read again and corrected. 7 requirements, 4 items and 2 notes are new. The sheet `questions` has the answers, with the role `maintainer`.
3. The notes of the items that avoided a case because of an open question are gone, and their checks are exact. `diff` does not find these items when their own requirements did not change, so they were found by the IDs of the questions in their notes.
