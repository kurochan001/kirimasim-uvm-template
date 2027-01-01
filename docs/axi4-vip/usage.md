# Connect an AXI4 manager, memory or observer

[日本語](usage.ja.md) · The English text is authoritative.

Use the [memory-mapped subset](contract.md) with one width set per build. The default is 32 address, 64 data and 4 ID bits. The [plan](PLAN.md) records the limits. Human review of the rule mapping is still open.

## Choose a connection

| Device under test | Components to create | Example |
| --- | --- | --- |
| Manager | `axi4_mem_agent` with an active `axi4_mem_cfg` | [Two managers connected to independent memories](../../tests/sims/agents/tb_axi4_width.sv) |
| Subordinate | `axi4_manager` and a passive `axi4_mem_agent` for checking | [Manager test](../../tests/sims/agents/tb_axi4_manager.sv) built with `+define+KIRIMA_TEST_TARGET`, using a [handwritten target](../../tests/sims/agents/tb_axi4_target.svh) |
| Both ends already connected | `axi4_mem_agent` with `is_active = UVM_PASSIVE` | The same test with `+AXI4_OBSERVER`. Compare the pins with and without the observer. |
| No device yet | `axi4_manager` connected to an active `axi4_mem_agent` | The same test without the target switch |

Compile UVM, `tb/agents/axi4_mem/axi4_pkg.sv` and `tb/agents/axi4_mem/axi4_if.sv` in order. Add [axi4_manager_pkg.sv](../../tb/agents/axi4_manager/axi4_manager_pkg.sv) for a manager and [axi4_mem_agent_pkg.sv](../../tb/agents/axi4_mem/axi4_mem_agent_pkg.sv) for a memory or observer. Include each package's directory. Both packages import `axi4_pkg`. The manager does not use the memory package. The test that uses both packages also needs `tests/sims/agents` on its include path.

Create an `axi4_if` with clock and active-low reset. Provide both externally. Give each agent its own configuration named `cfg` with the same virtual interface in `vif`. Use `uvm_config_db #(axi4_manager_cfg)` for the manager and `uvm_config_db #(axi4_mem_cfg)` for a memory or passive observer. Keep `checks_on` the same. The interface allows one active driver per side. Never connect another driver to an output already driven by the device. Sample `peer.monitor.request_ap` and `peer.monitor.ap` as described in the [contract](contract.md).

## Submit requests

Create an `axi4_manager_seq`. The short calls are `add_read(addr, id, size)` and `add_write(addr, data, id, size)`. ID defaults to zero and size to a full bus word. Size is the base-2 logarithm of bytes per beat. Put data in physical lanes. For a partial write change `seq.requests[$].strb[0]` to a subset of the enabled lanes. Zero is allowed.

For multiple beats use `add_burst(write, addr, id, count, size, kind)`. Pass the actual count, for example 4 for WRAP4. Fill `seq.requests[$].data[i]` and optionally `strb[i]` before starting. The helpers return false without appending on an invalid shape. The driver checks the final list of lanes, beat count, cache bits and shape of each request. A rejected item reports `AXI4_REQUEST` and returns an invalid response without a pin transfer.

- Start with `seq.start(manager.sequencer)`. The [driver](../../tb/agents/axi4_manager/axi4_manager_driver.svh) copies each accepted item and calls `item_done` when queued. The default `max_outstanding` is 8, counting requests waiting for pins as well as those awaiting responses. It must be positive. The test uses 4. AW and W advance independently. Read and write responses are matched by direction, ID and order within that ID.
- The sequence returns after it collects all separate responses by UVM transaction ID. Read `seq.responses[i]` in request order. Use separate sequences when readback depends on a write. No total order between reads and writes is assumed. A completed error has `completed()` true and `okay()` false. Check `resp` per R beat or once for B. Only the addressed read bytes have meaning.
- Set `pause_r` or `pause_b` before an edge to lower the corresponding READY for the next cycle. A stray response reports `AXI4_RESPONSE` and leaves unmatched requests pending. Provide a test timeout or reset if no real answer follows. Each item already queued in the driver gets one reset response with `was_reset` set. Inspect `address_accepted` and `transferred` to see how far it got. Items still waiting in the sequencer can issue after reset.
- For response policy, delays, arbitration among IDs and coverage see the [memory contract](contract.md). The managers and observers never need access to the responder's internal queues.

## Verify reuse

To connect all three agents in one UVM test, run `python3 tests/sims/run.py --only vip_together --out work/three-buses`. The [example](../../tests/sims/agents/tb_vip_together.sv) writes distinct values at 0x80 on independent APB, AHB-Lite and AXI4 buses. After a shared reset, each bus must read its own value. The test repeats with the bits inverted. The [runner](../../tests/sims/sims_vip.py) checks the full data, order and coverage counts of each instance across all 24 combinations of the four APB, two AHB-Lite and three AXI4 profiles. Each build uses one width per protocol. No bridge is involved.

Run from the template or from a fresh project initialized by `dv.py init`. Use a new output directory. The [runner](../../tests/sims/sims_axi4.py) records the command, seed, result and log. The memory and reuse runs also write coverage files.

```sh
python3 tests/sims/run.py --only axi4_mem axi4_rules axi4_matrix axi4_order axi4_width axi4_manager axi4_reuse --out work/axi4-roles
```

On macOS arm64 with kirimasim 0.7.4 and UVM 2020.3.2 the manager drove the independent target at seed 1 and the memory at seeds 1 and 2. Each ordinary run completed 21 requests, aborted four on reset and rejected one bad strobe before driving. Both peers saw partial and suppressed writes, errors, stalls, narrow accesses, FIXED, WRAP and a 256-beat unaligned INCR. The independent target permits one outstanding request per direction.

| Address / data / ID | Checks per run | Maximum accepted and pending, target / memory |
| --- | --- | --- |
| 32 / 32 / 1 | 2475 | 2 / 4 |
| 32 / 64 / 4 | 3639 | 2 / 4 |
| 64 / 128 / 8 | 5967 | 2 / 4 |

The two deliberate faults use the default width and the independent target. `+BAD_BYTE` changes the first returned byte at 0x100 from 09 to 08. Expect one `AXI4_DATA`. With `+BAD_ID` the extra beat with ID 1 must give one each of `ap_r_wanted`, `AXI4_STRAY` and `AXI4_RESPONSE` at cycle 10. The real ID 0 beat must still complete. A timeout fails both tests.

The reuse runs compare all five channels for every sampled edge with an additional observer off and on. At seed 1 and the default width, 1005 edges matched on the target, 1016 on the memory. Each observer counted 21 completions, hitting 25/31 burst bins. Timing hits were 17/20 on the target and 16/20 on the memory. These runs check isolation. Use the [separate response and timing tests](contract.md) for the rest of the matrix.

The template maintainers own the open specification review and any decision to publish. Mixed widths, AXI4-Lite, AXI4-Stream, optional pins and exclusive accesses remain outside this delivery. A project adding such behavior needs a device contract and independent cases. Other simulators and hardware targets remain unconfirmed.
