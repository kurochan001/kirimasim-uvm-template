# Plan for reusable APB verification IP

[日本語](PLAN.ja.md) · This English text is the main version. Where the two differ, this text holds.

2027-01-01 · The maintainer approved the plan in `34c6c32`. Begin with APB4. The [template milestones](../PLAN.md#15-milestones), cmd_dma, the approved workbooks and existing expectations stay unchanged. The first checkpoint is P0. Review the rule matrix and the treatment of unknown values before P1.

P0 recorded the [interface rules, monitor reports and register outcomes](contract.md) on 2027-01-01. The register trial below was subsequently run with automatic prediction. The human specification review remains open.

See [using the APB agents](usage.md) for P3–P5, the supported pin profiles, the completer and the two-peripheral example.

## What a user should be able to do

| Device under test | VIP role | Evidence |
| --- | --- | --- |
| Register bank or peripheral | Requester, sequences and UVM register adapter | The bus trace, returned status, byte updates and register mirror agree with an independent model. |
| Processor or bridge issuing APB accesses | Configurable completer | Each selected access sees the programmed wait and response. Readback shows the specified side effects. |
| A bus driven at both ends | Passive monitor and assertions | The VIP never drives a pin. Each observed access is attributed to the selected peripheral and has a recorded outcome. |

First qualify the existing requester, monitor and register path. Next add widths and a reusable completer. Use the [AXI4 plan](../axi4-vip/PLAN.md) and [AHB plan](../ahb-vip/PLAN.md) for the same evidence format. A simple APB transfer has its own setup and access phases. Keep its checker independent of those buses.

## Baseline

At `2f2b3c6` on macOS arm64, the following ran with kirimasim 0.7.4 and Accellera UVM 2020.3.2 from [tools.lock.json](../../tools.lock.json). Run from the repository root with a fresh output directory.

```sh
python3 scripts/dv.py doctor
python3 tests/sims/run.py --only apb apb_rules reuse regs_model --out work/apb-baseline
```

| Existing evidence | Observed result | Limit |
| --- | --- | --- |
| [Agent self-test](../../tests/sims/agents/tb_apb.sv) | Seeds 1 and 2 each passed 11 parts and 1,278 checks. These include consecutive transfers, waits, reset, errors, unknowns and register access. | Its memory is a test fixture. The [agent](../../tb/agents/apb/apb_agent.svh) drives only requests when active. |
| [Rule test](../../tests/sims/agents/tb_apb_rules.sv) | 35 parts passed. All 14 assertion labels in [apb_if](../../tb/agents/apb/apb_if.sv) have a negative case. | The harness compares label sets per part. A repeated label can hide an extra diagnostic. |
| [Timer](../../tests/reuse/tb_timer.sv) | The reuse test passed with a second design, its register model and a waveform. | Its adapter disables byte enables. Test other masks separately. |
| [Register model](../../tests/sims/sims_cmd_dma.py) | `regs_model` passed separately. | The special wait with unknown readiness below still needs a register access test. |
| Coverage probe, per seed | The traffic instance hit 45/45 counted `transfers` bins and 5/5 `endings` bins. The second instance had 0/45 and 0/5. | The test also instantiates an unchecked agent on a separate interface. The passive watcher of the main bus has coverage off. Preserve the instance distinction. |

For the probe, repeat the arguments of [agent](../../tests/sims/sims_common.py) with `--coverage=<separate file>` per seed. Count [included bins](../../scripts/cov_report.py) with `hits >= at_least` per instance. The default strobe bin received 34 and 35 hits. It contributes nothing to the denominator. The [coverage model](../../tb/agents/apb/apb_coverage.svh) groups several masks there, so full bin coverage alone cannot show that each mask worked.

### First decision about data quality

In a scratch copy of `unknown_responses`, inspect the driver item and the last observed item after `PREADY` is X for one wait and the transfer then succeeds. In both seeds the driver recorded one wait, `has_unknown=0` and `completed()=1`. The monitor recorded `has_unknown=1` and `completed()=0`. The self-test expects this difference. A register operation in this particular case has yet to be checked.

The [driver](../../tb/agents/apb/apb_driver.svh) counts the unknown cycle as a wait. The [monitor](../../tb/agents/apb/apb_monitor.svh) retains the unknown flag. Coverage skips both groups for a flagged item. Check the diagnostic and the skipped sample explicitly, even when the register operation returns success. Document three facts separately for each case. Did the bus complete, was the response trustworthy, and may the register mirror be updated? First record the current behavior in a test. A change to the driver, register status or existing expectation needs its own decision.

## Scope and decisions

Use [Arm IHI 0024E](https://documentation-service.arm.com/static/63fe2c1356ea36189d4e79f3) as the proposed reference. Map revisions to §1.1, pins to §2.1, transfers, strobes, errors and protection to §§3.1–3.5, phases to §4.1 and signal validity to Appendix A. Track applicability per revision. The human comparison with the specification remains open in the [handoff](../../HANDOFF.md#open-questions-for-the-maintainer).

| Decision | Recommendation | Alternative and impact |
| --- | --- | --- |
| First delivery | P0–P2 on the existing 32-bit APB4 interface | Starting with a new completer leaves ambiguities in monitor and register results on both sides. |
| Compatibility | Keep the current APB4 API. Add APB3 through explicit pin mapping in P3. | APB2 needs a separate fixed-response profile. Review APB5 wake-up, user, protection and parity extensions individually when requested. |
| Timeouts | Treat the wait limit as test policy. Preserve the current diagnostic recovery by default. | A strict requester can wait for completion or reset under an external watchdog. Decide before adding this mode. |
| Error effects | A new memory fixture defaults to no write on error. Allow an explicitly configured effect. | A peripheral may change state even on error. Its model must define this behavior. |

## Work in priority order

Estimates are person-days for one implementer. They exclude review queues, tool fixes and deferred extensions. Re-estimate after P0 and the first narrow build. Each row is a candidate issue. Stop after each step to report evidence, omissions and decisions for the next step.

| Step | Depends on | Deliverable | Exit check | Days |
| --- | --- | --- | --- | --- |
| P0 · Define the supported subset | Scope decision | Rule matrix, port and transaction contract, monitor and register outcome table | Map all 14 labels and all monitor diagnostics. Reproduce the readiness case and separate coverage by instance. | 1–2 |
| P1 · Check phases and data | P0 | Directed boundary cases, independent byte reference and negative tests | The cases below pass. A premature completion and a swapped byte lane each fail their intended check in scratch copies. | 2–4 |
| P2 · Qualify register access | P1 | Adapter, mirror and recovery tests on cmd_dma and the timer | Match each operation to its bus result. No silent update or double prediction. Review the first delivery. | 3–5 |
| P3 · Vary widths and pin sets | P2 | Width-aware items, sequences, monitoring, coverage and adapter | All profiles below pass. Unsupported pin combinations fail at setup. Existing designs keep their default behavior. | 3–5 |
| P4 · Provide a completer | P3 and role decision | Independent responder, address rules, memory or register callbacks, configurable delays and faults | Pass with a hand-written requester and in loopback. Catch a stale read and an early write side effect. | 4–7 |
| P5 · Demonstrate reuse | P4 | Two-peripheral example, passive connection, compatibility guide and CI | A fresh project runs both active roles and the observer. No state or coverage leaks between instances. | 2–3 |

P0–P2 total 6–11 person-days. P0–P5 total 15–26. A project that needs only register access can stop after P2.

## Acceptance tests

### P0–P1 · Rule mapping, phase boundaries and byte effects

- In P0 record each rule's clause, applicable pins, checker, passing case, violation, coverage and review state. Identify local policy such as idle during reset. The current timeout path reports `APB_LIMIT`, drops the request and briefly disables assertions. Count this as deliberate recovery from a protocol violation. Check that assertions resume on the next transfer.
- Record each setup once. Complete on a selected access edge with `PREADY=1`. Compare address, direction, protection, valid write bytes and strobes from setup through waits. Count waits of 0, 1, 2, 7, 8 and the configured limit. At limit 4, distinguish 4 from 5 and check the next legal transfer.
- Test all four read/write transitions with no idle cycle, a following idle cycle, and a change of peripheral. An unselected peripheral can see another peripheral's `PENABLE`. Require no local transaction or false alarm. Check conflicting `checks_on` settings on the same interface.
- Exercise all 16 four-bit masks on a byte-addressable test memory. Compare each byte with a shadow updated from the request, including zero and sparse masks. Read strobes must be zero. Sweep all eight protection encodings. Keep cmd_dma restrictions in the DUT tests.
- Assert reset in idle, setup, first access and after a wait. Inject an X or Z separately on a meaningful signal and on an unused lane. Distinguish unknown read data on success from invalid data accompanying an error. Put each legal neighbor and each violation in its own `PART`.
- Exercise a transfer across the 32-bit cycle counter rollover in a short fixture. Compare elapsed time, ordering and exported timestamps. Review any wider public fields for compatibility before changing them.

### P2 · Register outcomes

| Case | What to check |
| --- | --- |
| Successful read or write | `UVM_IS_OK`, correct data and byte enables, exactly one intended mirror update |
| Error, reset or timeout with known values | Check `UVM_NOT_OK` for an item passed to the [adapter](../../tb/agents/apb/apb_reg_adapter.svh). Compare physical effects separately. |
| Unknown response marked on the item | `UVM_HAS_X`. Preserve the diagnostic and prevent untrusted data from becoming a successful prediction. |
| X on ready, followed by a known response | Record driver, monitor, adapter and mirror separately. Obtain a policy decision before changing the current expectation. |

Run once with automatic prediction and once with an explicit predictor. Test fields above bit 7 and adjacent sentinel bytes with byte enables on and off. Capture the strobes actually sent by UVM. Use readback to check the peripheral independently of the mirror.

### P3–P5 · Profiles and integration

| Profile | Address / data bits | Distinguishing checks |
| --- | --- | --- |
| Existing APB4 | 32 / 32 | Current hookups, `PPROT`, four strobes and all existing sequences |
| Narrow APB4 | 16 / 8 and 16 / 16 | One or two lanes, highest mapped address, truncation detection and register-map stride |
| APB3 | 32 / 32 | No external strobe or protection pins. Drive a full write internally and zero strobes on reads. Reject an unrepresentable partial request. |

The completer samples setup once, holds one pending access and applies the configured effect once on completion. Test read-to-clear, write-one-to-clear, unmapped addresses and error injection independent of waits. With two peripherals, route the response from the selected one only. Test a wrong select, a response from the other peripheral and isolation after reset. The passive observer must never drive the bus.

## Regression and review

Repeat the baseline on changes, including `regs_model` for the register model. Keep fixed cases in CI and save seeds for exploratory tests. Require every mandatory positive and negative case per supported profile. Report transfer and ending coverage per instance, with excluded bins, missing evidence and tool limitations visible. Record the command, tool versions, phase, address, strobe, wait count, first diagnostic and replay inputs for a failure.

Follow the [full regression procedure](../../HANDOFF.md#first-work) for testbench changes and update progress. Run formal checks alone. Before pushing, run `python3 tools/local_ci.py --strict`. Verify reuse in a separate `dv.py init` project. Use [tool gap records](../notes/tool-gaps.md) for minimal reproducers. Keep expectation changes in separate reviewed commits. New dependencies, optional protocol extensions and publication require a later decision.
