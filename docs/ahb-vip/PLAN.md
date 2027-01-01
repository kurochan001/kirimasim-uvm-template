# Plan for reusable AHB verification IP

[日本語](PLAN.ja.md) · This English text is the main version. Where the two differ, this text holds.

2027-01-01 · The maintainer approved the plan in `34c6c32`. Start with a single-manager AHB-Lite subset. The [template milestones](../PLAN.md#15-milestones), cmd_dma and approved workbooks stay unchanged. The first checkpoint is H0. Review the interface and expected traces before H1.

The [interface, six expected traces and H1–H2 results](contract.md) cover a passive observer and an active memory for single transfers. The rule mapping awaits human review.

See [using the AHB-Lite agents](usage.md) for the H3–H5 manager, register path, bursts, 32- and 64-bit tests and reuse examples.

## What a user should be able to do

| Device under test | VIP role | Evidence |
| --- | --- | --- |
| Processor, DMA engine or bridge issuing requests | Subordinate memory with programmable delays and faults | An independent trace and byte model agree on the data phase, response and effects of every transfer. |
| Memory, peripheral or bridge receiving requests | Manager with sequences and a register adapter | Each request returns the expected data or failure. Readback checks the affected bytes. |
| Interconnect or a bus driven at both ends | Passive monitor and assertions | No pin is driven. A change of target cannot move the previous transfer's response to the next target. |

First make the pipeline observable. Verify the subordinate against an independent source, then the manager against a separate target. Both active roles use the same public observation format. Their internal queues are private.

## Baseline

At `2f2b3c6`, [the agents](../../tb/agents) cover APB, AXI4 memory and IRQ. A search for `AHB`, `HREADYOUT` and `HTRANS` in `tb`, `tests`, `scripts`, `rtl` and the template plan found no AHB implementation or protocol tests. The [agent generator](../../scripts/new_agent.py) produces a valid/ready interface. Its transfer model cannot associate an AHB address with a later data phase.

On macOS arm64 with the [pinned tools](../../tools.lock.json), kirimasim 0.7.4 and Accellera UVM 2020.3.2, both [existing checks](../../tests/sims/sims_common.py) passed. Repeat from the repository root with a fresh directory.

```sh
python3 scripts/dv.py doctor
python3 tests/sims/run.py --only new_agent reuse --out work/ahb-baseline
```

`new_agent` exercises generated examples and `reuse` exercises the APB timer. AHB compilation, simulation, coverage and conformance are all unconfirmed. The trace below gives expected results for a future test.

## Scope and decisions

Use [Arm IHI 0033C](https://documentation-service.arm.com/static/6141bf0d674a052ae36ca811) as the proposed reference. Record the revision and applicable options for every rule. Start with §1.2 for versions, chapter 2 for signals, chapter 3 for transfers including §§3.6–3.7 on bursts and waits, chapter 4 for routing, §5.1.3 for errors and chapters 6–8 for data, reset and validity. Have a person review the mapping before claiming support.

| Decision | Recommendation | Alternative and impact |
| --- | --- | --- |
| First profile | AHB-Lite, single manager, little endian, 32-bit address and data, SINGLE, base `HPROT`, `HMASTLOCK` inactive | AHB5 options such as security, exclusive transfers and write strobes each need additional rules and tests. Legacy multi-manager arbitration, RETRY and SPLIT are outside this plan. |
| First role | H0–H2 deliver passive checks and a subordinate for testing a manager | When a peripheral is the first DUT, move the manager work after H1 and keep the independent target. |
| Configuration | One data width per build. Configure roles, addresses, waits and error policy per instance. | Mixed widths in one build need an early tool trial. Do not advertise a combination before it passes. |
| Error and timeout policy | Default test memory suppresses writes on error. The test watchdog reports a stall and requires explicit recovery. | Other device effects need a model. A time limit cannot fabricate a bus response or a successful write. |

## Work in priority order

Estimates are person-days for one implementer. They exclude review queues, tool fixes and deferred extensions. Re-estimate after H1 and the first 64-bit build. Each row is a candidate issue. Stop after each step to report evidence, omissions and the next decision.

| Step | Depends on | Deliverable | Exit check | Days |
| --- | --- | --- | --- | --- |
| H0 · Define the interface | Profile decision | Port directions and defaults for each role, transaction fields, rule matrix and hand-derived traces | Identify every accepted address, its data owner, completion and reset disposition in the trace below and its variants. | 2–3 |
| H1 · Observe the pipeline | H0 | Passive agent, phase tracker, assertions and independent pin stimulus | Match every trace edge. Detect a wrong response owner, duplicate completion and malformed error at the expected edges. | 4–6 |
| H2 · Supply a subordinate | H1 | Byte memory, address map, wait and error policies, two-target fixture with an independent manager | All 12 response cases pass for each target. A write counter catches an early or repeated update. Review the first delivery. | 5–8 |
| H3 · Drive a manager | H2 and role decision | Sequences, response delivery, register adapter and independent target | Back-to-back requests, error recovery and reset have exactly one outcome per accepted transfer. Check register status and mirror. | 4–7 |
| H4 · Add bursts and widths | H3 | Burst and byte-lane model, 32- and 64-bit builds, directed and seeded tests | Match every beat, address and enabled byte in the matrix below. Reject unsupported requests before driving. | 5–8 |
| H5 · Demonstrate reuse | H4 | Standalone examples, compatibility guide and CI | Both active roles and the passive connection work in an initialized project without cmd_dma. Two instances keep distinct state and coverage. | 3–5 |

H0–H2 total 11–17 person-days. H0–H5 total 23–37. H2 is useful for a manager DUT with single transfers. A peripheral DUT needs H3 and a burst-capable DUT needs H4.

After the H1 and H2 tests, retain 12–20 person-days for H3–H5. The observer and reference traces can be reused. The independent target, register adapter and first burst and width builds still need separate trials. Revisit H4 after the first 64-bit build.

## Acceptance tests

### H0–H1 · A change of target during a wait

Start out of reset with no transfer pending. Each row is a rising edge. A writes S0, B reads S1, C is offered then canceled and D reads A's location in S0. Each letter in the address column denotes a NONSEQ single transfer. The selected data owner supplies `HRESP`, read data and the `HREADYOUT` routed to global `HREADY`.

| Edge | Address offered | HREADY | HRESP | Data owner | Expected at this edge |
| --- | --- | --- | --- | --- | --- |
| E0 | A | 1 | OKAY | — | Accept A |
| E1 | B | 0 | OKAY | S0 | Hold A's write data. No effect yet. |
| E2 | B | 1 | OKAY | S0 | Write A once and accept B |
| E3 | C | 0 | ERROR | S1 | Start B's error. C remains unaccepted. |
| E4 | IDLE | 1 | ERROR | S1 | Finish B with an error. Cancel C. |
| E5 | D | 1 | OKAY | — | Accept D |
| E6 | IDLE | 1 | OKAY | S0 | Return A's bytes for D |

Expect A, B and D accepted, two successes, one error, one write, zero C events and no pending transfer. With reset variants, require `accepted = successful + errored + aborted by reset + pending`. Count transfers once at address acceptance and once at their own outcome. Record offered addresses separately.

- At a subordinate port accept an active transfer only out of reset with known `HSEL=1`, `HREADY=1` and `HTRANS[1]=1`. A bus monitor uses the active transfer and global ready, with a decode map for the owner. Carry the accepted control into the data phase. Retire the old transfer and accept the next one on the same edge when permitted.
- During an ordinary wait check stable write data on the active lanes and the applicable address and control rules. Exercise legal changes involving IDLE, BUSY and ERROR separately. IDLE and BUSY create no new data beat. The previous beat may finish.
- Test extra OKAY waits before ERROR, both halves of ERROR, cancellation and a legal continuation. Reject a single-cycle ERROR or a missing second half. Assert reset during a wait and during ERROR. Reuse the address after reset and check for stale data or responses.
- Inject X or Z on a required signal and separately on inactive lanes. For each rule provide a passing neighbor and one isolated violation per `PART`. Check label, count and edge since the [harness](../../tests/sims/harness.py) compares label sets. In scratch copies select the response by the current address or apply a write on every wait. Each fault must fail the intended check.

### H2–H3 · Independent endpoints

Offer C to S0. At E1 and E3 let the target without a data phase return ready and OKAY. Compare the routed response with the expected owner's pins. Observe a write counter in the memory fixture at every edge. For A the count must remain zero through E1 and increment only at E2. A later read alone could miss repeated writes of the same value.

For each target cover read and write × 0, 1 and 4 ordinary waits × OKAY and ERROR. The first ERROR cycle is separate from those waits. Require all 12 cases and a following successful transfer for each. Check unmapped addresses, distinct target data, all four changes of direction including repeated reads and writes, and isolation after reset. Compare memory after each write with a byte model driven by the planned stimulus. Check the monitor through its public analysis port.

The manager must start the next address while the previous data phase is active. Define when a sequence gets its response. Deliver a reset abort explicitly. Exercise the register adapter with automatic prediction and an explicit predictor in separate runs. Verify status, mirror and readback after success and failure. Begin with byte enables disabled. Reject a request that cannot be represented as one aligned transfer, including a sparse write. Any split requires a later policy for side effects.

### H4–H5 · Bursts and portability

| Variation | Required examples and checks |
| --- | --- |
| Width and lanes | 32-bit addresses with 32- and 64-bit data. Try every legal lane for 1, 2, 4 and, on the wider bus, 8 bytes. Derive lanes from `HADDR` and `HSIZE`. Check unchanged neighbors, swapped lanes, misalignment and an oversized transfer. |
| Burst control | SINGLE, INCR, INCR4/8/16 and WRAP4/8/16. Count only accepted beats. Check NONSEQ, SEQ, BUSY, legal termination of INCR and an illegal early end of a fixed burst. Include waits, error and reset at the first, middle and last beats. |
| 1 KiB boundary | A word INCR4 at `0x3f0` ends at `0x3fc`. Moving the start to `0x3f4` would cross `0x400` and must be detected. A word WRAP4 starting at `0x3fc` visits `0x3f0`, `0x3f4`, `0x3f8` next. Check against literal expected addresses. |
| Independent reuse | Test each active role with an independent peer before loopback. Connect a passive observer to an already driven bus. Show the same trace with the observer on and off. |

## Regression and review

Proposed locations are `tb/agents/ahb/` and `tests/sims/agents/tb_ahb*.sv`. Register `ahb` and `ahb_rules` in `tests/sims/sims_ahb.py` for [the runner](../../tests/sims/run.py). Keep fixed traces in CI. Save seeds, tools, configuration, first failing edge, address and data owners, expected and actual responses, diagnostics and replay commands. Report mandatory bins, hits, exclusions and gaps by role, width and instance. Require all specified examples and violations to pass. Record any unrun case as unconfirmed.

Follow the [full regression procedure](../../HANDOFF.md#first-work) for testbench changes and update progress. Run formal checks alone. Run `python3 tools/local_ci.py --strict` before pushing and verify reuse in a separate `dv.py init` project. Record [tool gaps](../notes/tool-gaps.md) with minimal reproducers. New dependencies, optional extensions and publication require separate decisions.

For both new plans, start with [APB P0–P2](../apb-vip/PLAN.md), then H0–H2. Continue with APB P3–P5 and H3–H5 according to the first DUT. Share the evidence format with [AXI4](../axi4-vip/PLAN.md). If an independent AHB-Lite to APB bridge becomes available, check one aligned single access end to end. Verify a single APB write despite waits, and the two-cycle AHB error when the bridge specifies this mapping for `PSLVERR`. Keep this optional trial outside the estimates.
