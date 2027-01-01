# AXI4 memory and monitor contract

[日本語](contract.ja.md) · The English text is authoritative.

[V0](PLAN.md) covers memory-mapped AXI4 with one width set per build. At the baseline the address, data and ID widths are 32, 64 and 4 bits. This is a simulator contract. Every row below awaits human review against [Arm IHI 0022H](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/IHI0022H_amba_axi_protocol_spec.pdf?hash=6325311012DDADF238C35A6C0FD734E520754F82&la=en&revision=71bd7c57-2ed7-487b-bc3e-68c4ab56fa5f). Checks for X and Z and the end-of-test policy are verification choices. No claim of protocol conformance follows from the test results.

## Public interface and timing

Compile [axi4_pkg](../../tb/agents/axi4_mem/axi4_pkg.sv), [axi4_if](../../tb/agents/axi4_mem/axi4_if.sv) and [axi4_mem_agent_pkg](../../tb/agents/axi4_mem/axi4_mem_agent_pkg.sv) in order after UVM. Give each `axi4_mem_agent` an `axi4_mem_cfg` named `cfg` with its virtual interface in `vif`. The default active agent owns a sparse memory, responder and driver. Set `is_active = UVM_PASSIVE` to observe only. Set `coverage_on` per instance. Keep `checks_on` identical for observers on the same pins. At V0 the last assignment could silently win.

- When an accepted AR or AW has an X or Z in its ID or address, the monitor omits the request and the memory neither calls its responder nor sends R or B. This prevents a conversion to ID or address zero even when checks are off. An invalid AW still consumes its own W beats in order. This recovery assumes known lengths and correct LAST. Reset before continuing if the beat count is uncertain. A manager waiting for an answer needs a timeout and reset.
- For a known ID and address the [monitor](../../tb/agents/axi4_mem/axi4_mem_monitor.svh) sends the item at address acceptance on `request_ap`. Save the request fields immediately. The same object gains beats and timestamps before publication on `ap` at the final read handshake or B acceptance. Read responses are per beat. A write has one response. `worst()` returns the largest response code.
- Count rising edges with `cycle_t`. Address wait is `address_cycle - valid_cycle`. The timing group measures first R from AR and B from the last W handshake. W may precede AW, so also measure B from the later of AW and the last W. With default settings, no other pending work and both response channels ready, each first answer arrives one cycle after the complete request.
- The [responder](../../tb/agents/axi4_mem/axi4_mem_responder.svh) runs at AR or once AW and all W data have arrived. The first applicable `cfg.answer` range wins for each beat address. A write with SLVERR or DECERR stores no bytes. Read errors invert the line. These are memory model choices. Reset discards pending transactions and preserves committed bytes, even when B was still pending.
- Stall percentages, read delay, inter-beat gap, write response delay, reordering and interleaving are configurable. `ready_after_valid` and `aw_after_w` exercise dependencies. Configure the responder before acceptance. The testbench must handle its own time limit.

## Rule matrix at V0

The first 13 rows cover all 25 [interface labels](../../tb/agents/axi4_mem/axi4_if.sv). The final three describe [monitor messages](../../tb/agents/axi4_mem/axi4_mem_monitor.svh). The last two columns name examples in [the rule test](../../tests/sims/agents/tb_axi4_rules.sv) or [memory test](../../tests/sims/agents/tb_axi4_mem.sv). A reported label establishes exercise of a check, not completeness of its scenarios.

| Clause | Labels | Scope | Passing example | Injected fault examples |
| --- | --- | --- | --- | --- |
| A3.1 | `ap_reset` | After an edge in reset, check all five VALID outputs low on the next edge. | `short_reset` | `reset` |
| A3.2 | `ap_valid_known`, `ap_ready_known` | Require known handshakes, including idle cycles. | `legal` | `valid_known ready_known` |
| A3.2 | `ap_aw_hold`, `ap_ar_hold` | Hold address and attributes through the handshake. | `short_reset` | `aw_changes ar_drops` |
| A3.2 | `ap_w_hold`, `ap_r_hold`, `ap_b_hold` | Hold each offered payload and VALID under back-pressure. Reset releases the obligation. | `short_reset` | `w_changes r_changes b_drops` |
| A2, A3.2, A4 | `ap_aw_known`, `ap_ar_known` | When valid, require known ID, address, shape, cache and protection. | `legal` | `aw_known ar_known` |
| A3.2, A3.4 | `ap_w_known` | Check WLAST, strobes and enabled bytes. Ignore unstrobed data. | `legal` | `w_strobe_known w_data_known` |
| A3.2, A3.4, A5 | `ap_b_known`, `ap_r_known`, `ap_r_data_known` | Require known response, ID, RLAST and selected read lanes. The data check also runs on error. | `legal` | `b_known r_known r_data_known` |
| A3.4 | `ap_aw_shape`, `ap_ar_shape` | Reject reserved type, oversized beat, long FIXED and invalid WRAP length or alignment. | `legal` | `aw_fixed_17 ar_wrap_3 ar_wrap_unaligned` |
| A3.4 | `ap_aw_4k`, `ap_ar_4k` | Check INCR from the aligned first beat, including unaligned starts. | `legal` | `aw_4k ar_4k` |
| A4.3 | `ap_aw_cache`, `ap_ar_cache` | When bit 1 is clear, require bits 3 and 2 clear. Other attribute semantics are untested. | `cache_legal` | `aw_cache ar_cache` |
| A3.3, A5–A6 | `ap_b_wanted`, `ap_r_wanted` | At VALID require an older complete write or open read of that ID, even if READY is low. | `legal` | `b_with_last_data r_with_address` |
| A3.4, A5 | `ap_w_last`, `ap_r_last` | Match LAST to the expected beat. Pair W with AW in order. Track R per ID. | `legal` | `w_last_before_address r_last_early` |
| A3.4 | `ap_w_lanes` | Allow only a subset of the addressed byte lanes, including no strobes. | `legal` | `w_lane_narrow w_lane_unaligned` |
| A2, A3.2 | `AXI4_UNKNOWN` | Check handshake payloads before conversion to two-state values. | `at once` | `unknown 0–5`, `t_axi4_routing` |
| A3.3, A5 | `AXI4_STRAY` | Reject an accepted R or B without a matching request ready for it. | `in order` | `stray data / stray response` |
| Test | `AXI4_OPEN` | At check phase report an unfinished address or data awaiting an address. | `hold` | `open` |

The checker cannot distinguish swapped identical responses with the same ID. It needs independent data or response expectations to detect a semantic swap. Neither a timeout nor a missed coverage bin proves a protocol error. Exclusives (§A7.2), QoS, REGION and USER remain outside the profile. EXOKAY is diagnostic injection only.

## V0 baseline and V1 changes

Use the [runner](../../tests/sims/sims_axi4.py) in a fresh directory. At V0 the source under test matches `4d1f2d6`. The runner retains a separate JSON file and text summary for each seed.

```sh
python3 tests/sims/run.py --only axi4_mem axi4_rules --out work/axi4-v0
```

On macOS arm64 with kirimasim 0.7.4 and UVM 2020.3.2, seeds 1 and 2 passed 49,566 and 51,006 checks in 23 parts each. Per seed the two monitors produced 12 expected unknown, four stray and two open reports. Only the active agent collected coverage. Each seed hit 29/31 counted burst bins and 20/20 timing bins. The missing bins were `x_resp[5]` and `x_resp[7]`, write EXOKAY and write DECERR. The totals include injected responses and are separate from DUT coverage.

The 52 rule parts reported 48 violations, including two reset reports. Duplicating the single `ap_ar_4k` line in memory left the original set comparison passing. Its part included both 0x1801 and 0x1808. This reproduced a blind spot in the test. There was no observed false alarm on the legal address. V1 separates the cases and checks the counts. Neither finding requires a tool change. Keep the estimates for V1–V3 until the width trial.

## V1 checks

Run the command above on the current tree with `axi4_matrix` added after `axi4_rules`. Keep the output from each run separate. [The directed cases](../../tests/sims/agents/tb_axi4_matrix.svh) use seed 1. The same 25 labels now have 58 rule parts and 52 expected reports. Both address channels have separate parts for legal 0x1801 and crossing 0x1808 starts. In scratch copies, rejecting an end exactly at the boundary failed both legal parts. Dropping the lowest addressed lane failed the legal W case.

| File stem | Checks | Burst, timing bins hit | Scope |
| --- | --- | --- | --- |
| `axi4_mem_1`, `axi4_mem_2` | 49,566 and 51,006 | 27/31, 20/20 each | Random and directed traffic including negative monitor tests. No EXOKAY injection. The write DECERR case runs in the matrix. |
| `axi4_matrix` | 88,312 | 28/31, 8/20 | 217 write/read pairs and a response matrix. All six normal direction × response bins hit. No delay sweep here. |
| `axi4_injection` | 5 | 14/31, 8/20 | Only the diagnostic for read and write EXOKAY and a mixed read. No exclusive access coverage credit. |

The matrix covers both FIXED lengths and all five INCR lengths from the [plan](PLAN.md), each WRAP offset at all four lengths and all four sizes from one to eight bytes. It checks zero and sparse strobes, written flags and neighboring bytes with a separate byte walk. The write-only DECERR range intersects the middle of a three-beat write. Expect one B, no modified byte and a good neighboring write. Check every R response in the sequence OKAY, SLVERR, DECERR, OKAY. The three unhit burst bins here are the EXOKAY response and its two direction crosses. Neither the random nor the directed test can replace the other. The timing sweep belongs to the random test.

## V2 ordering and recovery

Run `python3 tests/sims/run.py --only axi4_order --out work/axi4-order`. The [ordering fixture](../../tests/sims/agents/tb_axi4_order.svh) uses the handwritten manager. Active and passive monitors must agree with its request and completion records. Call `request_snapshot()` in a subscriber of `request_ap` to save a separate item containing address fields and request times. Call `answer_cycles()` on a completed item to measure first R from AR or B from the later of AW and last W. The original timing bins keep their last-W reference.

- Seeds 1 and 2 each passed 586 checks across seven phases. They include AW first, W first, simultaneous acceptance, two reads and two writes outstanding on ID 0, ID 1 completing ahead, interleaved R beats, all five channels stalled and both last beats stalled. An error on the second write and distinct data per read address distinguish same-ID requests. A scratch fault letting another write of a held ID pass gave two early responses instead of one. Using only the W timestamp gave six cycles instead of one. Returning a live handle from the snapshot exposed late data.
- Three resets interrupt a partial write, a held R and a held B. ID 0 is reused on both channels after reset. The partial write leaves the old bytes. The completed write survives the loss of its B. No pre-reset work remains in the monitor queues.
- Seed 1 also checks two passive observers, 16 checks in all. Mismatched `checks_on` settings give one `AXI4_CONFIG` at the end of elaboration. The test then aligns the settings and isolates monitor diagnostics. With ID 0 outstanding, it supplies an X RID and a Z BID. Both monitors must report `AXI4_UNKNOWN` for each and keep the requests open until known responses arrive. With the previous monitor and seed 1, both runs produced four false completions across the observers. The failing inputs are in `t_axi4_conflict`, with the first unknown on R at 55 ns and the second on B at 65 ns. Run the same command to check the fix and retain the log and result file.
- At seed 1, `t_axi4_routing` runs 61 checks with the pin assertions enabled. It drives X on ARID, Z on one ARADDR bit, Z on AWID with two earlier W beats and X on one AWADDR bit before W. Each bad request must give one pin diagnostic and two `AXI4_UNKNOWN` reports. Before the fix, the first bad request at 45 ns caused a spurious read response. By 110 ns all bytes at 0x00–0x07 and 0x40–0x4f had been marked written. The next good transfer tripped `ap_w_lanes`. The fixed test leaves all those bytes untouched and sees only the following ID 0 write and read at 0x84.

## V3 build profiles

Select one width set for the build when compiling [axi4_pkg.sv](../../tb/agents/axi4_mem/axi4_pkg.sv). The [interface](../../tb/agents/axi4_mem/axi4_if.sv) rejects unsupported values at time zero with `AXI4_PROFILE`. The default needs no switch. Use the default for cmd_dma and the original random, rule, matrix and ordering fixtures. Other widths in a single simulation remain unconfirmed.

Run `python3 tests/sims/run.py --only axi4_width --out work/axi4-width`. The [two-port fixture](../../tests/sims/agents/tb_axi4_width.sv) checks data on the pins and on the public completion ports at seed 1. Each source and its byte model are independent of the other port. Only the second memory adds delays and refuses a write at 0x7000.

| Build switch | Address / data / ID | Checks | First / second transfers | Parse and elaborate, peak RSS |
| --- | --- | --- | --- | --- |
| `+define+KIRIMA_AXI4_DATA_W=32` | 32 / 32 / 1 | 3023 | 23 / 24 | 0.20 s, 119.5 MiB |
| None | 32 / 64 / 4 | 3119 | 31 / 32 | 0.22 s, 119.5 MiB |
| `+define+KIRIMA_AXI4_DATA_W=128` | 64 / 128 / 8 | 3311 | 47 / 48 | 0.20 s, 119.6 MiB |

These are single observations with `kirimasim parse` on the V3 trial sources on macOS arm64. Use the same top, includes, UVM and SystemVerilog sources as the width run. Measure elapsed time and the child process peak resident set separately for each invocation. No performance threshold follows from these numbers. The ID queues have 2, 16 or 256 entries per direction. Recheck those costs before increasing the range. The 48-bit negative case must report exactly the expected fatal error before the first clock.

All three profiles exercise ID zero and the maximum ID, each byte lane, sparse and zero strobes, a long unaligned INCR, FIXED and WRAP. On 128-bit data, ID 255, byte lane 15 and distinct values at 0x100 and 0x100000100 check the upper bits. Port one hits 22/31 burst bins and port two hits 24/31. Each hits 8/20 timing bins. The fixture checks isolation, lengths and delays. It does not sweep stalls or the full error matrix. Keep V1 and V2 in the default suite. Full protocol coverage on the other widths and support on other simulators remain unconfirmed.
