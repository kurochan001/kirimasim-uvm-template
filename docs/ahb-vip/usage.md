# Using the AHB-Lite agents

[日本語](usage.ja.md) · The English text is authoritative.

[H3–H5](PLAN.md) extend the [single-transfer interface](contract.md). Use one manager, 32-bit byte addresses, little-endian data, four protection bits and no locked transfers. The default agent is passive. The tests below cover this subset. Human review against [Arm IHI 0033C](https://documentation-service.arm.com/static/6141bf0d674a052ae36ca811) is still open.

## Connect a device

Compile UVM, [ahb_if.sv](../../tb/agents/ahb/ahb_if.sv) and [ahb_agent_pkg.sv](../../tb/agents/ahb/ahb_agent_pkg.sv) in that order with `tb/agents/ahb` on the include path. Import `ahb_agent_pkg::*`. Choose one data width for the whole build. The default is 32 bits. Apply `+define+KIRIMA_AHB64` throughout for 64 bits. The first 64-bit trial succeeded on the pinned tools without a width-specific workaround. Mixed widths in one build remain untested.

Give each `ahb_agent` a separate `ahb_cfg` in the UVM configuration database under `cfg`, with `vif` set to its port. All agents on the same interface must agree on `checks_on`, `bus_view` and `bursts`. Only one agent may drive each side. Supply clock, reset, decode and return routing externally.

| Device | Agent settings | Connection and example |
| --- | --- | --- |
| Manager | `is_active = UVM_ACTIVE`, `role = AHB_SUBORDINATE`, `bus_view = 0` | A separate interface per target. Supply the combined ready at each port. Select the return pins using the previously accepted target. See the [two memories](../../tests/sims/agents/tb_ahb_memory.sv). |
| Subordinate | `is_active = UVM_ACTIVE`, `role = AHB_MANAGER`, `bus_view = 1` | A combined interface with `hsel = 1`, `hreadyout = hready` and the routed response and data. See the [independent target](../../tests/sims/agents/tb_ahb_manager.sv). |
| Already driven bus | `is_active = UVM_PASSIVE` | Use `bus_view = 1` on the combined bus, 0 on a local port. Connect `agent.ap` to a subscriber. See the [three observers](../../tests/sims/agents/tb_ahb.sv). |

The memory captures `wait_states` and `force_error` at acceptance. Configure `base_addr` and `size_bytes` for the full window. An ERROR adds two cycles after ordinary waits. Only successful writes update memory, once per beat. Reset drops pending work and preserves committed bytes. Keep the [address and data phases](contract.md) separate even during BUSY.

## Drive and observe

Start an `ahb_transfer_seq` on `manager.sequencer`. Call `add(addr, write, data, size)` for each SINGLE. The default is a word read. Size encodes the base-2 logarithm of the byte count. Align the address to that count. Put write data in the physical lanes starting at `addr % ahb_profile_pkg::AHB_BYTES`. For example, at address 2 use size 1 and data `32'hbeef_0000` to write the bytes EF and BE.

- The driver calls `item_done` at address acceptance. It returns a separate response with the request ID on completion or reset. The sequence collects `responses` in request order. A stalled transfer holds up the next address. An optional `max_stall_cycles` reports `AHB_STALL` once when exceeded, including a stalled ERROR cycle. Zero disables the watchdog. Supply a test timeout and recovery.
- Check `accepted`, `was_reset` and `invalid` before using data. A reset can abort both a pending transfer and the address still being offered. Only the former has `accepted = 1` and appears on `ap`. The sequence counts the unissued suffix in `canceled`. A rejected individual request returns an invalid response and reports `AHB_REQUEST`.
- For registers, set the map's sequencer and an `ahb_reg_adapter`. Choose automatic prediction or disable it and connect `manager.ap` to `ahb_reg_predictor.bus_in` with the same map and adapter. The [register example](../../tests/sims/agents/tb_ahb_ral.svh) checks the mirror, readback and prediction count. Byte enables are relative to the access. The adapter supports one aligned beat and rejects sparse writes. A failed operation returns `UVM_NOT_OK` and leaves the mirror unchanged.

## Enable bursts

Set `bursts = 1` on both ends and any observer. In the [width example](../../tests/sims/agents/tb_ahb_width.sv), `add_burst(first, burst, size, write, beats)` returns false without appending on invalid length, size, alignment or boundary. Use the three HBURST bits. Supply 1 beat for SINGLE, a positive count for INCR, and exactly 4, 8 or 16 for the corresponding incrementing or wrapping bursts. Fill `requests[i].data` and optionally `requests[i].busy_before` on subsequent SEQ beats. A BUSY cycle consumes no beat. The sequence validates the entire burst list before issuing, locks the sequencer to prevent interleaving and continues after ERROR. A bad burst list reports `AHB_REQUEST` with all requests canceled and no response. Raw items lack the list check.

| Additional check | Where applied | Example for review against §§3.6–3.7 and 5.1.3 |
| --- | --- | --- |
| `ap_burst_next` | Selected BUSY and SEQ on ready | Continue with the expected address and unchanged size, burst, direction and protection. |
| `ap_burst_end` | Combined bus | An early IDLE breaks a fixed burst. Check cancellation on completion of ERROR separately. |
| `ap_boundary` | Selected port | A word INCR4 fits from 0x3f0 and crosses 1 KiB from 0x3f4. A WRAP4 from 0x3fc returns to 0x3f0. |
| `ap_busy_hold` | Combined bus | A fixed burst BUSY under ordinary wait can advance to SEQ while preserving address and control. |

## Reproduce and inspect

For concurrent APB, AHB-Lite and AXI4 transfers across a shared reset, see [the three-bus example](../axi4-vip/usage.md#verify-reuse).

Run in the template or an initialized project. Use a fresh output directory.

```sh
python3 tests/sims/run.py --only ahb ahb_rules ahb_memory ahb_manager ahb_ral ahb_width --out work/ahb-roles
```

The [runner](../../tests/sims/sims_ahb.py) uses kirimasim 0.7.4 and UVM 2020.3.2. Results on macOS arm64 use seed 1 for UVM and also seed 2 for `ahb_width` at each width. The pin rule test has no random stimulus.

| Test | Expected result per run |
| --- | --- |
| `ahb`, `ahb_rules` | 246 observer checks. At each width 28 intended violations of 18 rules on the expected edges in 186 cycles. |
| `ahb_manager` | 319 checks including seven consecutive addresses, 12 response cases per target, two reset scenarios, one watchdog report and six pre-issue rejections. |
| `ahb_ral` | Each prediction mode passes 59 checks on 32-bit pins (11 transfers, 4 writes committed) and 69 on 64-bit pins (13 transfers, 5 writes committed). Two errors and a reset give three `PREDICT_NOK` warnings with automatic prediction and none with the explicit predictor. |
| `ahb_memory` | 2205 checks without the extra observer and 2206 with it. All 273 edges match. Each target commits 11 writes. S0, S1 and the extra observer see 52, 51 and 52 valid observations. Four invalid writes are excluded. All 23 transfer bins hit per instance. |
| `ahb_width` 32 | 8721 checks, 1342 accepted, 627 writes. Both instances hit all 23 transfer and 10 burst bins. |
| `ahb_width` 64 | 9617 checks, 1482 accepted, 697 writes. Both instances hit all 26 transfer and 10 burst bins. |

By default `coverage_on` counts each accepted, valid observation including reset aborts. Inspect the coverage JSON beside each memory and width log for direction, size, ordinary waits, outcome, direction × size and direction × outcome. Burst profiles also count kind and NONSEQ/SEQ. Width tests include one expected `AHB_REQUEST` for a malformed burst. The wider test checks direct adapter packing on every lane. The 64-bit register block also uses the independent target. It exercises all eight bytes in one operation and writes an upper word at 0x6c, a halfword at 0x5e and a byte at 0x67. Check neighboring bytes after each write and change the target contents before each readback. Other simulators and mixed widths remain unconfirmed.

In scratch tests, wrong write ownership, counting ERROR as an ordinary wait, allowing sparse writes and double prediction failed at cycles 12, 21, 186 and 8. Incorrect wrapping, swapped lanes, a missing 1 KiB check and omitted BUSY first failed at cycles 60, 9, 45 and 52 in the 32-bit test. In both prediction modes, truncating a 64-bit register write to 32 bits failed at cycle 8. Truncating the readback failed at cycle 30. These directed faults do not establish protocol conformance.
