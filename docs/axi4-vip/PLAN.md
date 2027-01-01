# Plan for reusable AXI4 verification IP

[日本語](PLAN.ja.md) · This English text is the main version. Where the two differ, this text holds.

2027-01-01 · The plan covers memory-mapped AXI4. It leaves the [template milestones](../PLAN.md#15-milestones), the cmd_dma specification and all approved verification items unchanged. V0 starts with the recommended memory subordinate and passive observer, one width set per build. See the [V0–V3 contract and results](contract.md) and [V4–V5 manager and reuse guide](usage.md).

## What a user should be able to do

| Device under test | What the user connects | Evidence of success |
| --- | --- | --- |
| Manager such as a DMA controller | An active memory subordinate | Reads return the expected bytes. Stalls, delays and error responses repeat with the same inputs. |
| Subordinate such as a memory controller | An active manager with sequences from V4 | Requests come from the VIP. An independent checker compares the responses and memory effects. |
| A bus already driven at both ends | A passive monitor and protocol checks | No pin is driven by the monitor. Each completed burst has one record with the right ID, beats and timing. |

First deliver the memory subordinate and passive monitor on several bus widths. Then add the manager. This lets projects that already have a manager use the first delivery while the stimulus API is being reviewed. Keep the three roles in this repository until a second design demonstrates what can be shared.

At the baseline [axi4_mem_agent](../../tb/agents/axi4_mem/axi4_mem_agent.svh) could respond or just observe. The original testbench manager remains an independent peer for the memory agent. V4 adds a separate reusable manager. [axi4_pkg](../../tb/agents/axi4_mem/axi4_pkg.sv) fixes one set of widths for a simulation. Keep the memory responder callable on the accepting clock edge so a zero-delay request can still get a response on the next cycle.

## Baseline and two findings

Checked at `e7a39e1` on macOS arm64 with kirimasim 0.7.4, Accellera UVM 2020.3.2 and kirimasim-regress 0.1.0. See [pinned versions](../../tools.lock.json). The first two commands reproduce the ordinary self-tests from the repository root. Choose a fresh output directory.

```sh
python3 scripts/dv.py doctor
python3 tests/sims/run.py --only axi4_mem axi4_rules --out work/axi4-baseline
```

| Evidence | Result | What it establishes |
| --- | --- | --- |
| [Memory test](../../tests/sims/agents/tb_axi4_mem.sv) | Passed seeds 1 and 2, 23 parts each, 49,566 and 51,006 checks | Active and passive observations, a byte-wise reference, random FIXED and WRAP traffic, 256-beat INCR reads and writes, stalls, interleaving, reset and timing across the 32-bit counter boundary already exist. |
| [Rule test](../../tests/sims/agents/tb_axi4_rules.sv) | Passed 52 parts. All 25 assertion labels in [axi4_if](../../tb/agents/axi4_mem/axi4_if.sv) exercised | The harness checks the reported set of labels per part. This does not establish which transfer triggered a label. |
| Separate coverage probe of the two memory runs | Each seed hit 29/31 bins in `cg_burst` and 20/20 in `cg_time` | Both missed write × EXOKAY and write × DECERR. These are raw bin counts for the whole self-test, including response injection. |
| Earlier `full-16` run at `3a0adb6`, build `cmd_dma` | AXI-01 to AXI-10 passed. `cg_axi` reached 102/102, the shared `cg_burst` 26/31 | The [example](../../vplan/spec.txt) issues INCR bursts of 1 to 16 beats. FIXED, WRAP and longer bursts belong in the VIP tests. |

1. In `ar_4k`, the legal start `0x1801` and the crossing start `0x1808` share one expected `ap_ar_4k` label. [wrong_parts](../../tests/sims/harness.py) accepted both the original log and an in-memory copy with that diagnostic duplicated. This is a blind spot in the test. No false alarm by the interface was demonstrated.
2. For the coverage probe, repeat the arguments of [agent](../../tests/sims/sims_common.py) for `axi4_mem` with `--coverage=<separate file>` per seed. Count rows with `hits >= at_least` among [counted bins](../../scripts/cov_report.py) by instance. A separate call to `cg_burst.sample` with write set, one EXOKAY and two DECERR samples identified `x_resp[5]` and `x_resp[7]` respectively. These artificial samples only map indices. Never merge them with test evidence. The ordinary runner does not save these files today.

## Scope and decisions

Use [Arm IHI 0022H](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/IHI0022H_amba_axi_protocol_spec.pdf?hash=6325311012DDADF238C35A6C0FD734E520754F82&la=en&revision=71bd7c57-2ed7-487b-bc3e-68c4ab56fa5f) as the proposed reference for AXI4. Map clock, reset, channel dependencies and bursts to A3, attributes to A4, IDs and ordering to A5–A6, and exclusive transfers to A7.2. Record the edition and clause, applicability, checker, legal example, violation, coverage and review state for each rule. A person must still compare the assertions with the specification as recorded in [the handoff](../../HANDOFF.md#open-questions-for-the-maintainer). The draft does not certify compliance.

| Decision for the maintainer | Recommendation | Other choice and consequence |
| --- | --- | --- |
| First delivery | V0–V3, memory subordinate and passive monitor | Develop the manager at the same time. This adds a second source of ordering and timing errors before the observer is qualified. |
| Width selection | One width set per build, preserving the default package and current ports | Multiple width sets in one simulation require a separate feasibility test for virtual interfaces, types and the UVM factory. |
| Optional signals | Defer exclusives, QoS, REGION and USER until a concrete user needs them | Select an extension now and budget its interface, model and checker together. EXOKAY injection alone cannot verify exclusives. |

AXI4-Lite, AXI4-Stream, ACE, AXI5, low-power signaling and a separate distribution have no delivery date in this plan. Start with the existing pinned tools and no added dependency. Preserve the existing response-injection behavior for cmd_dma. Keep the example's outstanding limits, burst limits and performance checks in its environment.

## Work in priority order

Effort is an initial estimate in person-days for one implementer, excluding review queues, simulator repairs and optional extensions. Re-estimate after V0 and the width trial. Each row can become an issue after review. Stop at each exit, report commands, outcomes, omissions and unresolved questions, and obtain the decision for the next step.

| Step | Depends on | Deliverable | Exit check | Effort |
| --- | --- | --- | --- | --- |
| V0 · Define the supported subset | Scope decision | Rule matrix, existing API and timing contract, repeatable per-seed VIP coverage | Map all 25 labels and every monitor diagnostic. Reproduce the two findings. Mark uncovered or unreviewed rules explicitly. | 1–2 |
| V1 · Make boundary failures visible | V0 | Separate legal and illegal parts, directed bursts and a response matrix | Pass the cases below. Inject one boundary mistake and one lane mistake in scratch copies. Each fails the intended check. | 3–5 |
| V2 · Check concurrent traffic and recovery | V1 | Independent per-ID accounting, reset and stall scenarios, configurable response policy tests | No loss, duplicate, stale response or detached data beat after drain or reset. Reproduce a failing seed from its saved configuration. | 4–6 |
| V3 · Run on other widths | V2 | Build profiles, width-aware test manager, byte reference and memory tests | All three profiles below pass. An invalid width fails before traffic. Demonstrate reuse in a clean project without cmd_dma. Review the first delivery here. | 4–7 |
| V4 · Drive a subordinate DUT | V3 and API decision | Separate active manager, sequencer, sequences and driver. Retain the reactive memory responder. | Pass both a loopback and an independent small subordinate. Detect a wrong byte and a wrong response ID in the latter. | 6–10 |
| V5 · Qualify all three roles | V4 | Two example connections, passive hookup, compatibility notes, CI matrix and limits | A fresh project runs both roles from documented commands. Every mandatory case has evidence, every exclusion a reason and owner. Review release readiness. | 2–4 |

V0–V3 total 12–20 person-days. V0–V5 total 20–34 person-days. Deliver V1 even if a wider interface or manager is deferred.

## Acceptance tests

### V1 · Address, data and responses

- Give each boundary example its own `PART`. For 256 beats of 8 bytes, accept `0x1801` through the last byte at `0x1fff`. Reject `0x1808` on both AR and AW. Mutating the checker to reject both must now fail the legal case. Keep each violation isolated and check the intended label.
- For both reads and writes, run FIXED at 1 and 16 beats, INCR at 1, 16, 17, 255 and 256, and WRAP at 2, 4, 8 and 16 from each wrap offset. Reject FIXED at 17, WRAP at 3 and a misaligned WRAP. Vary transfer size, first-byte offset and write strobes. Include zero and sparse strobes, untouched bytes and out-of-lane strobes.
- Extend the independent byte walk in the test. Never derive expected addresses or lanes from [the agent helpers](../../tb/agents/axi4_mem/axi4_pkg.sv). For example, a four-beat WRAP starting at `0x1018` with eight bytes per beat visits `0x1018`, `0x1000`, `0x1008`, `0x1010`.
- Require six normal response combinations, read and write each with OKAY, SLVERR and DECERR. Start with a write-only DECERR range. Check one B response, an unchanged memory image under the [current responder policy](../../tb/agents/axi4_mem/axi4_mem_responder.svh), and an unaffected neighboring write. Verify each R beat for a mixed response burst. A burst's worst response loses that detail.
- Keep deliberate EXOKAY injection in a separate diagnostic test. Preserve the raw totals and report the normal matrix separately. Do not fill an exclusive-access goal by injecting a response on a bus without AxLOCK.

### V2 · Ordering and observation

- Drive AW first, W first and both together. Pair write data in address order. Track read bursts and B responses by ID, with at least two requests on the same ID and two different IDs. Check same-ID order in each direction. Exercise reordering across IDs and interleaved R beats with distinct data. Do not assume a total order across reads and writes.
- Use an independent memory model or a known sequence of responses to distinguish transactions with the same ID. A passive checker cannot tell that two identical responses were swapped. Record this limit in the rule matrix.
- Stall each channel independently, including the last beat. Try an early B, an unknown RID, an extra beat and early or missing LAST. Reset during each of a partial write, a stalled R and a pending B. Reuse the ID immediately after reset. Check the first new transaction and the absence of old responses. Test memory retention separately from queue cleanup.
- Compare the active monitor, passive observer and independent reference at completion. Snapshot request fields at `request_ap` because the [monitor](../../tb/agents/axi4_mem/axi4_mem_monitor.svh) continues to fill the item. Test conflicting `checks_on` settings on a shared interface. Define one owner or report a configuration error. Measure B latency from the later of address and last-data handshakes as well as the current last-data metric.
- On failure retain seed, profile, channel, ID, beat, cycle, first diagnostic and replay command. Use fixed cases for CI and saved random seeds for exploration. A timeout alone does not establish a protocol violation.

### V3–V5 · Widths and portability

| Profile | Address / data / ID bits | Distinguishing test |
| --- | --- | --- |
| Existing | 32 / 64 / 4 | Preserve the cmd_dma hookup, default response timing and existing tests. |
| Small | 32 / 32 / 1 | Exercise both IDs, all four byte lanes and partial writes. |
| Wide | 64 / 128 / 8 | Separate two addresses with identical low 32 bits, use ID 255 and the top byte lane. |

Audit literal widths, casts, byte indices, page keys and arrays sized by `2**ID_W`. Measure memory and build time before expanding that range. Run two same-width interfaces concurrently with distinct configurations and data. No event or setting may leak across instances. Keep manager sequences independent of memory driver state. An independent endpoint must catch a mistake shared by both sides of a loopback.

For V4 start with single reads, writes and readback, followed by outstanding bursts and response back-pressure. Specify when a sequence gets control back, how it obtains each response and how reset cancels pending work. Keep malformed traffic in deliberate fault tests. Use the public monitor ports for checking instead of the driver's queues.

## Regression and review

For each step keep the commands, tool revisions, profile, seeds, expected diagnostics and results. Report VIP and DUT coverage separately. Every supported mandatory case must pass. A missing run stays unconfirmed. A tool limitation needs a minimal reproducer and a [gap record](../notes/tool-gaps.md). Changes to existing expectations require separate review and commits.

Run the agent and rule tests on each change. For changes to the environment, follow the [full regression procedure](../../HANDOFF.md#first-work), then update progress. Run formal checks without competing workloads. Before a push run `python3 tools/local_ci.py --strict`. Validate reuse with the existing `init` check and a separate copy created with `dv.py init`. Keep the new agent and tests independent of the example. Record the chosen profiles and exclusions in the project guide before claiming support.

Optional signals, a new dependency and publication each require a separate decision.
