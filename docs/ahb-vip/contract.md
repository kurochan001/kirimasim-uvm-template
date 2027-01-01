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

## Using the first two roles

Compile UVM, `tb/agents/ahb/ahb_if.sv` and `tb/agents/ahb/ahb_agent_pkg.sv` in that order. Add `tb/agents/ahb` to the include path and import `ahb_agent_pkg::*`. Put a separate `ahb_cfg` object in the configuration database as `cfg` for each `ahb_agent`. Set its `vif` to the corresponding interface. Connect the agent's `ap` to an analysis subscriber. Use `completed()` for a trustworthy terminal response including ERROR, and `okay()` for success. Inspect `was_reset` and `invalid` separately. A missing response remains pending. The test timeout must stop the run or reset the bus.

| Setting | Default and effect |
| --- | --- |
| `is_active` | `UVM_PASSIVE` observes. `UVM_ACTIVE` adds one subordinate per local interface and keeps the monitor. |
| `bus_view`, `checks_on` | Local view and checks enabled. All observers on the same interface must agree. Disabling checks suppresses pin assertions and the end-of-test open item diagnostic. It does not make an invalid item successful. |
| `base_addr`, `size_bytes` | Start at 0 with 1024 bytes. Configure once before build. A zero or wrapping range fails at build time. The complete transfer must fit. |
| `wait_states`, `force_error` | Zero ordinary waits and no forced error. Set before address acceptance. Changing these later cannot change a pending reply. |

The decoder and response multiplexer belong to the integration. Route misses to a default target. In the [two-port fixture](../../tests/sims/agents/tb_ahb_memory.sv), S1 receives every address from `0x400` up and rejects transfers beyond `0x7ff`. An out-of-window or forced error gives two ERROR cycles after the programmed waits. Reset discards pending work. Each responder owns a zero-filled byte memory. A successful write changes the active bytes once, before the next read of that word. An error, reset abort or unstable write data cannot update it. Inspect `agent.responder.memory.read_byte(addr)` and `write_count()` on the active side after the sampling edge. The count includes any explicit preload through `write_word`.

## Checks with the pinned tools

Run from the project root in a new output directory.

```sh
python3 tests/sims/run.py --only ahb ahb_rules ahb_memory --out work/ahb-single
```

| Test | Observed with kirimasim 0.7.4 and UVM 2020.3.2 on macOS arm64 |
| --- | --- |
| [ahb](../../tests/sims/agents/tb_ahb.sv) | 246 checks with the six traces, inactive lanes, invalid responses, a configuration conflict and an open item. The bus and both port streams matched at each edge. |
| [ahb_rules](../../tests/sims/agents/tb_ahb_rules.sv) | 118 edges in 24 parts. All 14 labels reported at the expected edges, 19 reports in total. The runner checks multiplicity as well as the label. |
| [ahb_memory](../../tests/sims/agents/tb_ahb_memory.sv) | 2000 checks. Each target passed all 12 combinations of direction, 0/1/4 waits and OKAY/ERROR, with a successful follow-up. All four direction changes occurred. The independent model matched 11 writes on S0 and 9 on S1. All 93 planned normal, error and reset observations matched. Four additional invalid writes left memory unchanged. |

In separate scratch copies, selecting the monitor by current `HSEL`, publishing twice, losing the first ERROR and ending on it failed at cycles 5, 5, 7 and 6. Writing during a wait first changed S0's count from the expected 0 to 1 at cycle 4. Writing twice gave 2 instead of 1 at cycle 5. A write on ERROR changed 2 to 3 at cycle 62. Cycle numbers start at zero and include reset. These are directed tests. They do not measure all possible transfers. The counts above are the H2 results. See [H3–H5](usage.md) for the manager, bursts, wider buses and current results. Human review of the protocol mapping remains open.
