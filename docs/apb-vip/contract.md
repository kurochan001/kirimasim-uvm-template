# APB4 requester and monitor contract

[日本語](contract.ja.md) · The English text is authoritative.

[P0](PLAN.md) records the implementation at `71e95eb` on 2027-01-01. The clause references use [Arm IHI 0024E](https://documentation-service.arm.com/static/63fe2c1356ea36189d4e79f3) for the APB4 subset. A person still needs to check each row against the specification. Local policies and test outcomes do not certify compliance.

For the new profiles and the active completer see [using the APB agents](usage.md). The baseline below describes the default build.

## Connection and lifetime

- Supply `clk` and active-low `rst_n` to [apb_if](../../tb/agents/apb/apb_if.sv). The requester drives `psel`, `penable`, `pwrite`, `paddr[31:0]`, `pwdata[31:0]`, `pstrb[3:0]` and `pprot[2:0]`. The completer drives `pready`, `prdata[31:0]` and `pslverr`. Each strobe selects the corresponding eight bits from the low end. A local deselection allows another target's enable pulse.
- Supply [apb_cfg](../../tb/agents/apb/apb_cfg.svh) as `cfg` with a non-null `vif`. Default to active, checks and coverage enabled. A passive [agent](../../tb/agents/apb/apb_agent.svh) omits driver and sequencer. Each build writes the interface's single `checks_on` bit. Use the same setting on one interface. Set the wait limit and response policy between transfers.
- Sample one time step before each rising edge. The [driver](../../tb/agents/apb/apb_driver.svh) updates the pins after the edge. One setup precedes access. Zero idle cycles still require a fresh setup. A successful handshake after N waits has `end_cycle - setup_cycle = 1 + N` in unsigned 32-bit arithmetic. The requested idle count can differ from the monitored count. The counter runs through reset.
- The driver fills the sequence's [item](../../tb/agents/apb/apb_item.svh), calls `item_done` and publishes on `rsp_port`. The [monitor](../../tb/agents/apb/apb_monitor.svh) reconstructs the request and publishes on `agent.ap`. Treat published items as read-only. Request and result fields are two-state. Inspect flags before using data. `completed()` excludes reset, timeout and unknowns. A known error response can still complete.
- A low or unknown reset sample aborts an open transfer. A request still waiting to start is delayed. Reset on the setup edge can give the driver a reset item with equal timestamps while the monitor has no request. A later reset closes the observed item once.

## Interface rules

The [interface test](../../tests/sims/agents/tb_apb_rules.sv) passed 35 parts. The last column counts individual assertion messages in this run. A fault held over two edges may fire twice. The runner compares sets per part. These counts are evidence for this stimulus, not new thresholds. All rows have a legal example and at least one violation. Coverage here is by example, with no per-rule functional bins.

| Assertion | Section | Condition | Passing example | Failing part, abbreviated | Hits |
| --- | --- | --- | --- | --- | --- |
| `ap_psel_known` | A.1 | Always sample the select after reset | Idle with unknown payload | unknown psel | 1 |
| `ap_control_known` | A.1 | Selected address, direction, enable, strobes and protection are known | Unknown controls while idle | unknown control signal 0–4 | 9 |
| `ap_pwdata_known` | A.1 | Check only strobed write lanes | X in an unused byte | unknown byte in a lane with its strobe | 2 |
| `ap_pready_known` | A.1 | Ready known in selected access | Ready unknown in setup | unknown pready | 1 |
| `ap_pslverr_known` | 3.4, A.1 | Error known on completion | X during waits | unknown pslverr | 1 |
| `ap_prdata_known` | 3.3–3.4, A.1 | Known data for a successful read | X on error | unknown prdata | 1 |
| `ap_setup_first` | 4.1 | A new select starts with enable low | First write | no setup phase | 1 |
| `ap_setup_one_cycle` | 4.1 | Setup leads to access at the next edge | Immediate access | setup phase of two cycles / setup phase without an access phase | 2 |
| `ap_access_hold` | 3.1, 3.3, 4.1 | Hold select and enable through waits | Two waits | psel / penable falls in a wait state | 2 |
| `ap_access_ends` | 4.1 | Drop enable after completion | Consecutive transfers | penable stays high after the completion | 1 |
| `ap_control_stable` | 3.1–3.3 | Hold address, direction, strobes and protection | Read with waits | changed control signal 0–3 / paddr changes between two wait states | 5 |
| `ap_pwdata_stable` | 3.1 | Hold the entire write word, including inactive lanes | Constant X on unused lane | changed pwdata | 1 |
| `ap_read_strobes` | 3.2 | Known strobes must be zero on a read | Read after write | strobes in a read | 2 |
| `ap_reset_idle` | local | Require deselection and enable low one edge after reset | Reset during setup | psel in reset | 1 |

The write stability check compares the full word while validity uses the active lanes. Keep this distinction visible when testing changes on inactive lanes. Reset idle is template policy. An assertion switched off for a directed violation needs its own rule test.

## Monitor reports

The [self-test](../../tests/sims/agents/tb_apb.sv) caught the following expected errors per seed. Checks off suppress monitor judgements. The driver still reports its own timeout. `APB_SEEN` is an informational trace for each published item.

| ID | Trigger and action | Positive control and negative case | Reports |
| --- | --- | --- | --- |
| `APB_UNKNOWN` | X or Z on select, selected setup controls or an active byte, ready during access, error at completion or successful read data. Flag any open item. An unknown idle select has no item. | Ignore irrelevant bytes. Inject unknown requests and responses, including a register read. | 22 |
| `APB_RESPONSE` | On a known response, `APB_ERR_UNEXPECTED` (default) objects to an error and `APB_ERR_EXPECTED` to success. `APB_ERR_TO_SEQ` leaves both to the sequence. | Try matching and opposite responses for each strict mode. | 4 |
| `APB_LIMIT` | More than the configured waits (default 64). The passive monitor reports once and keeps watching. The active driver withdraws the request, briefly disables assertions and reports. | At limit 4 try four waits, five waits, then a good read. One driver and one passive report. | 2 |
| `APB_BROKEN` | An access loses select or enable before ready. Discard the partial item and reconsider this edge for setup. After a timeout publish the flagged item instead. | Normal wait followed by an early withdrawal below the limit. | 2 |
| `APB_OPEN` | Transfer still pending at check phase. No invented completion. | End after a normal response, then leave a read open in the final part. | 2 |

## Register status and coverage

The [adapter](../../tb/agents/apb/apb_reg_adapter.svh) consumes the returned driver item. It uses the low four byte enables on a write and returns all four enables on a read. The [coverage subscriber](../../tb/agents/apb/apb_coverage.svh) consumes observed items. On a flagged unknown item it skips both groups. The table assumes known values unless specified.

| Outcome | Bus and observer | Adapter | Coverage |
| --- | --- | --- | --- |
| Success | Completed, valid result | `UVM_IS_OK` | Both groups |
| Error | Completed, read data unusable | `UVM_NOT_OK` | Both groups |
| Reset or timeout | No trusted completion | `UVM_NOT_OK` | Endings only if published |
| Unknown final error or successful read data | Handshake with unknown fields | `UVM_HAS_X` takes priority | Neither |
| Ready X for one wait then known success | Driver completes, monitor marks unknown | `UVM_IS_OK` in the trial below | Neither |
| Early withdrawal below limit | Discarded by monitor | No status inferred | Neither |

## Reproduction and next checks

Run the [baseline commands](PLAN.md#baseline) on the pinned tools. Both seeds passed 1,278 checks. With a separate coverage file per seed, the traffic instance hit 45/45 transfer bins and 5/5 ending bins. The silent instance hit 0/45 and 0/5. The passive watcher had coverage disabled. The default strobe bin had 34 and 35 hits respectively, excluded from the totals.

In a scratch copy of `registers`, just before the first outside write, leave automatic prediction enabled. Set memory word 2 to `0xb1c2d3e4`, force one wait with `unknown = READY`, and read `inside_reg`. Disable interface assertions only for that injection, expect two monitor diagnostics and restore the settings. Both seeds passed 1,281 checks. The driver counted one wait and completed. Both monitors reported the unknown. The mirror changed from `0x01020304` to `0xb1c2d3e4`. The totals of `cp_write` and `cp_end` stayed at 373 and 379 samples in each run. The added gap changed idle bins.

Preserve this behavior as a compatibility case and keep the protocol diagnostic. P1 checks byte effects and phase boundaries. P2 must compare automatic and explicit prediction, including which path publishes a suspect value. An automatic mirror update alone cannot establish bus validity. Human review, narrow profiles and a reusable completer remain open.

## P1 boundary checks

At the end of elaboration, the agent now reports `APB_CHECKS` if its setting differs from the assertion switch on its interface. Give all observers of the same bus the same `checks_on` value. Use a separate interface when checks have to differ.

Run the following with a fresh directory. The [shared-bus test](../../tests/sims/agents/tb_apb_shared.sv) sends 24 requests through two peripheral ports. Each port sees all enable pulses. The test expects exactly one configuration error on a separate pair of observers.

```sh
python3 tests/sims/run.py --only apb apb_rules apb_shared regs_model reuse --out work/apb-p1
```

On 2027-01-01 both seeds passed 1,646 checks. The shared-bus test passed 99 checks and the rule test passed 40 parts. The directed transfers exercise 16 masks, eight protection values, waits up to 64 and a response across cycle counter rollover. In separate scratch copies, replying on wait six instead of seven and reversing the lane enables each triggered `SELF_TEST` in the mask test. The runner rejected both logs even though the simulator returned zero.

## P2 register prediction

Run `python3 tests/sims/run.py --only apb_ral regs_model reuse --out work/apb-p2`. The [prediction tests](../../tests/sims/agents/tb_apb_ral.svh) count field callbacks and compare each operation with the independent memory log, driver and two monitors. On 2027-01-01 each mode passed 83 checks. The cmd_dma register test passed 2,960 operations, including a high-field update preserving the low byte. The timer passed 14 directed operations, including two expected refusals.

| Case | Automatic prediction | [Explicit prediction](../../tb/agents/apb/apb_reg_predictor.svh) |
| --- | --- | --- |
| Successful transfer | One prediction | One prediction |
| Refusal, timeout, reset or unknown final data | No update | No update |
| Unknown ready before a valid response | Predicts the returned value | Retains the prior value until the next good read |
| Unknown error signal on a write | No update even though the test memory changed | Same. Readback restores agreement. |

With the pinned UVM, writing a lone field at bits 15:8 of a word initially holding `0xdeadbeef` produced strobes `0x3` and the word `0xdead5a00` for field value `0x5a`. With byte enables disabled and the original sentinel restored, writing `0x96` produced strobes `0xf` and `0x00009600`. Check the lower byte before using a field write on a real peripheral. A scratch test with both prediction paths detected two updates. Feeding the explicit predictor from the driver instead of the monitor also failed the unknown-ready check.
