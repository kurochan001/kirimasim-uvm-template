# AHB-Lite interface and expected traces

[日本語](contract.ja.md) · The English text is authoritative.

[H0](PLAN.md) selects the first profile for [Arm IHI 0033C](https://documentation-service.arm.com/static/6141bf0d674a052ae36ca811). This is a design and a set of hand-derived test vectors. H1 checks the observer. H2 adds a subordinate. A person still needs to review the rules against the specification.

## Connection

Use one `ahb_if` per subordinate port. At a manager port tie `hsel` high and copy global `hready` to the observer's `hreadyout`. There `hresp` and `hrdata` are the multiplexed values. Provide an external address decoder when target identity matters. A per-port observer cannot verify every output of a response multiplexer by itself. Set `bus_view` only on the observer of the combined bus. Check that a stalled NONSEQ address is held there. At a local port the ERROR that permits a cancellation may come from another subordinate, invisible on this port's `hresp`.

| Signals in the first profile | Source | Fixture defaults and meaning |
| --- | --- | --- |
| `clk`, `rst_n` | Testbench | HCLK and active-low HRESETn. Sample just before rising edges. For the fixture assert reset for at least two edges and release after an edge. |
| `hsel`, `hready` | Interconnect | Address selection for this port and readiness of the data phase on the bus. With no owner return ready, OKAY and zero read data. |
| `haddr[31:0]`, `htrans[1:0]`, `hwrite` | Manager | Byte address, IDLE (0) or NONSEQ (2), read (0) or write (1). Start idle at address zero. |
| `hsize[2:0]`, `hburst[2:0]`, `hprot[3:0]`, `hmastlock` | Manager | Initially size 2, SINGLE (0), protection 3, lock low. Support aligned 1-, 2- and 4-byte transfers. Preserve all four protection bits. |
| `hwdata[31:0]` | Manager | Data for the previous accepted write. Drive zero when unused in the fixture. |
| `hreadyout`, `hresp`, `hrdata[31:0]` | Subordinate | Initially ready, OKAY (0), data zero. A selected data phase can wait or end in ERROR (1). The unselected response must never complete another port's access. |

H1 defaults to passive and drives no protocol signal. A single active subordinate in H2 may drive only the last row. Select a port at configuration time. Keep state, coverage and pending transfers per instance. Do not require any part of cmd_dma. AHB5 features and legacy arbitration are outside this profile. BUSY and SEQ name burst transfers and never start an independent SINGLE.

## Transaction and sampling

A monitor publishes a fresh observation on its analysis port once per terminal outcome. Capture address, direction, transfer type, size, burst, protection, lock and a 64-bit acceptance cycle. Retain four-state values until checking validity. Add a lane mask, data, wait count, response, end cycle, reset and invalid flags. Compare the active bytes only. For little-endian words use mask `0001` shifted by the byte offset for a byte, `0011` shifted by 0 or 2 for a halfword and `1111` for a word. The mask is internal. Check the size and alignment before indexing memory.

Process every sample in this order.

1. On reset abort any outstanding item once, discard partial errors and stall state, and ignore the address. An unknown reset is diagnosed and treated conservatively. Start a fresh observation after release.
2. Process the saved data owner. Count `hready=0, hresp=0` as an ordinary wait. Record `0,1` as the first ERROR cycle. Require `1,1` on the next edge to complete that error. A normal completion is `1,0`. Validate the selected side's local ready against global ready. Use the old address and direction to sample data. An invalid or canceled transfer cannot count as a successful read or write. For an unknown global ready value, flag the pending item and keep it open. Do not accept an address until readiness is known.
3. Only a known high `hready` permits a new address. At a subordinate port require selection and an active transfer. In this subset accept NONSEQ SINGLE. No matching address leaves no new pending owner. A wait keeps the old owner. A newly offered address can remain unaccepted through multiple edges.
4. Account for each accepted address as one success, error, reset abort, invalid outcome or pending item. For well-formed traffic the invalid count is zero. An ordinary completion after N waits takes N+1 edges after acceptance. ERROR takes N+2. Report an open item at the end of a test.

## Rule matrix

These are test obligations. The chapter numbers are for review. A profile restriction must be distinguishable from an illegal protocol transfer.

| Reference | Observation | Legal example | Fault to detect |
| --- | --- | --- | --- |
| §§7.1.2, 8.2 | Reset and required signals | IDLE and local ready through reset, normal restart | Active request or low local ready in reset, unknown control |
| §§3.1–3.4, 8.2 | Address acceptance and size | Address held through two waits, aligned lanes | Misaligned halfword or size above the bus width |
| §§3.6–3.8 | Held address and control | IDLE changes to NONSEQ during a wait. Cancel after first ERROR. | Change a held NONSEQ address or direction on an ordinary wait |
| Chapter 4 | Response ownership | At E1 and E3 select by the saved data owner | Route by the current address instead |
| §5.1 | Wait and completion | Extra OKAY waits before ERROR | Publish twice or count the first ERROR as an ordinary wait |
| §5.1.3 | ERROR sequence | Both halves with cancellation or continuation | One-cycle ERROR, prolonged first half or missing second half |
| Chapters 6 and 8 | Lane validity and data | Stable active write bytes. Ignore unused lanes and failed read data. | Change active write data during a stall or return unknown successful read data |
| Local profile | Scope and accounting | Locked transfers disabled, SINGLE, no residual item | Unsupported burst or lock treated as supported, independent IDLE or BUSY event |

## Directed traces

Use S0 for `0x0000–0x03ff` and S1 for `0x0400–0x07ff`. A writes `0x89abcdef` at `0x20`. B reads `0x404`. C reads `0x24`. D reads `0x20`. All are words. Initialize S0 at C to `0x13579bdf`. Use a distinct value for S1. For the [seven-edge trace](PLAN.md), S0 owns E1 and E2, S1 owns E3 and E4, and S0 owns E6. The expected records follow.

| Request | Accepted | Outcome | End | Ordinary waits | Data |
| --- | --- | --- | --- | --- | --- |
| A | E0 | Success | E2 | 1 | Write `0x89abcdef` once at E2 |
| B | E2 | ERROR | E4 | 0 | Ignore response data |
| D | E5 | Success | E6 | 0 | Read `0x89abcdef` |

Start each variant from the original trace. A reset variant starts with cleared memory, and reset aborts pending work while preserving completed writes in the test memory.

| Change | Required observations |
| --- | --- |
| Keep C at E4, accept D at E5 | B still ends at E4. C is accepted at E4 and returns `0x13579bdf` at E5. D finishes at E6. Four accepted, three successes, one error. |
| Add two ordinary waits before E3 | Hold C through the waits. B ends at E6 with two ordinary waits. C is canceled. D runs at E7–E8. |
| Reset at E2 instead of completing A | A aborts at E2 after one wait. No B or C. Drive IDLE during reset. D at E5–E6 reads zero. No write. |
| Reset at E4 instead of finishing ERROR | A committed at E2. Abort B at E4. No C or stale ERROR. Issue D at E6 and complete at E7 with A's data. |
| Offer IDLE at E1, change to B at E2 while adding a wait | A ends at E3 after two waits. Accept B at E3. Shift the rest by one edge. No IDLE event. |

For a negative case change one value in a scratch copy. Record the first wrong edge, expected and observed owners, label and number of reports. Compare the trace with an independent list of values. Keep the literal vectors independent of the implementation's transition function.
