# Using the APB agents

[日本語](usage.ja.md) · The English text is authoritative.

[P3–P5](PLAN.md) extend the [original 32-bit contract](contract.md). Use the requester to test a peripheral, the completer to test a requester, or a passive observer on a bus already driven at both ends. The default remains a 32-bit APB4 requester. A person still needs to check the protocol mapping against Arm IHI 0024E.

## Choose the pins

Compile UVM and then [apb_if.sv](../../tb/agents/apb/apb_if.sv) and [apb_agent_pkg.sv](../../tb/agents/apb/apb_agent_pkg.sv). Add `tb/agents/apb` to the include path. Apply the same switch to all compilation units, one profile per build. The three pairs of incompatible switches fail at time zero with `APB_PROFILE`.

| Build switch | Address / data | Write enables | Highest aligned word | Addresses for a 32-bit register at 0x40 |
| --- | --- | --- | --- | --- |
| None | 32 / 32 | 4 | 0xfffffffc | 0x40 |
| `+define+KIRIMA_APB4_8` | 16 / 8 | 1 | 0xffff | 0x40, 0x41, 0x42, 0x43 |
| `+define+KIRIMA_APB4_16` | 16 / 16 | 2 | 0xfffe | 0x40, 0x42 |
| `+define+KIRIMA_APB3` | 32 / 32 | Whole word | 0xfffffffc | 0x40 |

In APB3 connect only address, select, enable, direction, write data, read data, ready and slave error in addition to clock and reset. Leave `pstrb` and `pprot` unconnected externally. The interface supplies all enables on writes, zero on reads and zero protection. There are no strobe or protection bins in this profile. A partial write or a nonzero protection request is rejected. The register adapter advertises no byte enables.

The interface uses the pin widths in the table. The item and single-access sequences keep 32-bit address and data fields and four strobe bits so a request can be checked before narrowing. For the selected word size use `apb_profile_pkg::APB_BYTES` for the width of a byte-addressed register map and `apb_profile_pkg::APB_FULL` for a full write. For a request that exceeds the pins, the driver reports `APB_PROFILE`, sets `rejected`, returns an unsuccessful item and never selects a peripheral. As with any packed field, do not first truncate a value when assigning it to the item. The adapter also checks the original register address and write data. A register wider than the bus requires multiple accesses. Confirm that their order and side effects suit the peripheral.

## Connect the roles

Create a separate `apb_cfg` for each `apb_agent`. Set `vif` and publish the configuration as `cfg` through `uvm_config_db`. Connect `agent.ap` to the receiver of observed items. All agents on one interface need the same `checks_on`. Configure `coverage_on` per instance. Only one active agent may drive each side.

| Role | Settings | Connection |
| --- | --- | --- |
| Requester | `UVM_ACTIVE`, `APB_REQUESTER` (defaults) | Start sequences on `agent.sequencer`. The driver drives only the request pins. |
| Completer | `UVM_ACTIVE`, `cfg.role = APB_COMPLETER` | The [completer](../../tb/agents/apb/apb_completer.svh) drives `pready`, `prdata` and `pslverr`. |
| Observer | `cfg.is_active = UVM_PASSIVE` | No driver, sequencer or completer. Connect to the combined bus or a selected port. |

For a completer choose `base_addr` and `size_bytes` before build. The default window starts at zero and spans 4096 bytes. Use aligned whole words, a nonempty size and no address wrap. A misaligned or unmapped access returns an error without an effect. By default each instance gets its own zero-filled [memory](../../tb/agents/apb/apb_memory.svh). Supply a memory through `cfg.memory` to override `peek`, `on_read` or `on_write`. Keep `peek` free of side effects. Methods take byte addresses. Access the live object through `agent.completer.memory`.

- Use `preload` to initialize a word. Select read-to-clear bits with `set_read_clear` and write-one-to-clear bits with `set_write_one_clear`. Writes replace other enabled bits. Strobes preserve disabled bytes.
- Set `wait_states`, `force_error` and `apply_on_error` before setup. Defaults are zero waits, no forced error and no effect on error. A deliberate error on a mapped access can still apply the read or write effect if explicitly enabled. Set the monitor's `err_mode` separately when testing expected errors.
- The completer samples its policy and read value at setup. It applies an effect only once, on a matching completion. A reset discards the pending access and preserves committed data. The read and write counters count applied accesses, including a successful write with no bytes enabled. Direct initialization and inspection do not increment them.

## Reproduce the tests

For concurrent APB, AHB-Lite and AXI4 transfers across a shared reset, see [the three-bus example](../axi4-vip/usage.md#verify-reuse).

The [two-peripheral example](../../tests/sims/agents/tb_apb_reuse.sv) connects one requester, two completers and an optional passive observer. Address bit 8 chooses between the two ports. Both receive the same enable. Each receives its own select. The return path uses the selected port. Only 16 bytes at 0 and 0x100 are mapped.

Run in the template or in an initialized project with a fresh output directory.

```sh
python3 tests/sims/run.py --only apb_profiles apb_memory apb_reuse --out work/apb-roles
```

The [runner](../../tests/sims/sims_apb.py) uses seed 1 with kirimasim 0.7.4 and UVM 2020.3.2. The [profile test](../../tests/sims/agents/tb_apb_profiles.sv) also passed with seed 2 on macOS arm64. The table counts only the bins of the selected profile. Default bins do not contribute. The three extra observations in each ending group are two reset aborts and a timeout. Rejected requests make no observations.

| Profile | Checks | Transfers sampled / endings sampled | Transfer bins hit / counted | Ending bins hit / counted | Rejections |
| --- | --- | --- | --- | --- | --- |
| APB4 32 | 182 | 74 / 77 | 45 / 45 | 5 / 5 | 0 |
| APB4 8 | 122 | 52 / 55 | 39 / 39 | 5 / 5 | 3 |
| APB4 16 | 122 | 52 / 55 | 41 / 41 | 5 / 5 | 3 |
| APB3 32 | 88 | 42 / 45 | 29 / 29 | 5 / 5 | 1 |

The [memory test](../../tests/sims/agents/tb_apb_memory.sv) passed 1110, 1094, 1110 and 1076 checks respectively. It drives two independent ports by hand and uses a third in loopback. In separate faulty copies an early write was first detected at cycle 47, a stale read and a response from the other port at cycle 4, a late change of error policy at cycle 9 and an ignored strobe at cycle 146.

In the default build all 36 pin samples matched with the passive observer off and on. The two peripherals recorded 6 and 2 transfers and endings. The requester and optional observer each recorded 8. The runner checks each group's sample counts and reports the first differing edge. The three tests passed in a separate project initialized without cmd_dma. Mixed profiles in one build, APB2, APB5 and other simulators remain unverified.
