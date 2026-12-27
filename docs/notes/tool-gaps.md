# Tool gaps

[日本語](tool-gaps.ja.md) · This English text is the main version; where the two differ, this text holds.

Checked with: kirimasim 0.7.4.

On 2026-12-22, the [Linux x86-64 release](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.1) (`e7a1e0c8ec14`) ran nine examples that failed on 0.7.0 (G8 and G10–G17). Six of the gaps found before remained in that release, and G23 was found with it.

On 2026-12-27, the [Linux x86-64 release of 0.7.4](https://github.com/kurochan001/kirimasim/releases/tag/v0.7.4) (`52b90da9e71d`) ran the examples of G4, G6, G7, G9 and G23, and G1 but for slices. Variants that have to fail did fail, at the expected edges. G3, G25 and the slices of G1 still end with exit code 2 and the diagnostic recorded below. The workarounds in the example design and its environment stay: they work with every version, and a change would need the whole regression again. New code can use the constructs directly.

G2 concerns the macOS archive. G5 belongs to a separate checker, G18 to G22 to kirimasim-unr, and G24 and G26 to G29 to the other checker. The table distinguishes the result with the [pinned tools](../../tools.lock.json) from the state of each issue. The states of the issues of kirimasim are those of 2026-12-27, the others those of 2026-12-23. The original symptoms and workarounds follow the table ([principle 6](../PLAN.md#3-principles)). Filing an issue in another repository requires the maintainer's approval.

| Gap | First seen with | Result with pinned tools | Issue |
| --- | --- | --- | --- |
| G1 Dynamic arrays and queues as open arrays of DPI-C | kirimasim 0.6.2 | Runs in 0.7.4, but for slices of an array | [kirimasim #242](https://github.com/kurochan001/kirimasim/issues/242) closed |
| G2 The macOS archive does not export the functions of `svdpi.h` | kirimasim 0.6.2, macOS arm64 archive | Fixed in 0.7.0 | [kirimasim #289](https://github.com/kurochan001/kirimasim/issues/289) closed |
| G3 Arrays of queues of unpacked structures | kirimasim 0.7.0 | Refused | [kirimasim #299](https://github.com/kurochan001/kirimasim/issues/299) open |
| G4 A variable index inside a concurrent assertion | kirimasim 0.7.0 | Runs in 0.7.4 | [kirimasim #228](https://github.com/kurochan001/kirimasim/issues/228) closed |
| G5 The time limits of the command line cannot be set | kirimasim-formal `5cca453` | Limits of 3 s and 25 s | [kirimasim-formal #6](https://github.com/kurochan001/kirimasim-formal/issues/6) open |
| G6 A function call inside a concurrent assertion | kirimasim 0.7.0 | Runs in 0.7.4 | [kirimasim #308](https://github.com/kurochan001/kirimasim/issues/308) closed |
| G7 The negation of `$past`, `$rose` or `$stable` in a concurrent assertion | kirimasim 0.7.0 | Runs in 0.7.4 | [kirimasim #309](https://github.com/kurochan001/kirimasim/issues/309) closed |
| G8 `$past` with a gating expression | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #310](https://github.com/kurochan001/kirimasim/issues/310) closed |
| G9 `$` as the index of a queue of unpacked structures | kirimasim 0.7.0 | Runs in 0.7.4 | [kirimasim #311](https://github.com/kurochan001/kirimasim/issues/311) closed |
| G10 A member of a class with the name of an inherited virtual method | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #316](https://github.com/kurochan001/kirimasim/issues/316) closed |
| G11 An array that is a member of a class as an open array of DPI-C | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #317](https://github.com/kurochan001/kirimasim/issues/317) closed |
| G12 The assignment of a whole array to a member of a class | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #318](https://github.com/kurochan001/kirimasim/issues/318) closed |
| G13 `foreach` with two indexes over a member that is an array of queues | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #319](https://github.com/kurochan001/kirimasim/issues/319) closed |
| G14 `?:` in a concurrent assertion with branch coverage | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #320](https://github.com/kurochan001/kirimasim/issues/320) closed |
| G15 `shuffle()` of a queue | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #321](https://github.com/kurochan001/kirimasim/issues/321) closed |
| G16 An assignment to some bits of a member of an unpacked structure inside a class | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #324](https://github.com/kurochan001/kirimasim/issues/324) closed |
| G17 A mailbox of unpacked structures | kirimasim 0.7.0 | Runs in 0.7.1 | [kirimasim #325](https://github.com/kurochan001/kirimasim/issues/325) closed |
| G18 A way to a cover that begins in a state without a reset | kirimasim-unr `c29566a` | `ERROR` for the point | [kirimasim-unr #3](https://github.com/kurochan001/kirimasim-unr/issues/3) open |
| G19 A way to a cover of a block with a memory | kirimasim-unr `c29566a` | `ERROR` for the point | [kirimasim-unr #4](https://github.com/kurochan001/kirimasim-unr/issues/4) open |
| G20 The fall of a register before its first reset | kirimasim-unr `c29566a` | `INCONCLUSIVE` | [kirimasim-unr #5](https://github.com/kurochan001/kirimasim-unr/issues/5) open |
| G21 A property in a generate block | kirimasim-unr `c29566a`, kirimasim-formal `5cca453` | `ERROR` for the whole block | [kirimasim-unr #2](https://github.com/kurochan001/kirimasim-unr/issues/2), [kirimasim-formal #8](https://github.com/kurochan001/kirimasim-formal/issues/8) open |
| G22 An assertion of several cycles in the block of a proved point | kirimasim-unr `c29566a` | `UNREACHABLE`, but no candidate | [kirimasim-unr #6](https://github.com/kurochan001/kirimasim-unr/issues/6) open |
| G23 A member of an unpacked structure in a concurrent assertion | kirimasim 0.7.1 | Runs in 0.7.4 | [kirimasim #345](https://github.com/kurochan001/kirimasim/issues/345) closed |
| G24 An assignment to a part of a vector in combinational logic | kirimasim-formal-native `1cecfc1` | Refused, as its README says | [kirimasim-formal-native #14](https://github.com/kurochan001/kirimasim-formal-native/issues/14) open |
| G25 A random variable, or a `default` bin, of more than 64 bits | kirimasim 0.7.1 | Refused | [kirimasim #349](https://github.com/kurochan001/kirimasim/issues/349) open |
| G26 An open output of an instance | kirimasim-formal-native `1cecfc1` | Refused, as its README says | [kirimasim-formal-native #16](https://github.com/kurochan001/kirimasim-formal-native/issues/16) open |
| G27 An output of an instance connected to several signals | kirimasim-formal-native `1cecfc1` | Refused, as its README says | [kirimasim-formal-native #17](https://github.com/kurochan001/kirimasim-formal-native/issues/17) open |
| G28 `import` inside a module, and an enumeration value of a package | kirimasim-formal-native `1cecfc1` | Refused | [kirimasim-formal-native #18](https://github.com/kurochan001/kirimasim-formal-native/issues/18) open |
| G29 The start value of a register of an enumeration type in the replay | kirimasim-formal-native `1cecfc1` | The testbench does not compile | [kirimasim-formal-native #19](https://github.com/kurochan001/kirimasim-formal-native/issues/19) open |

The issues for G1 and G4 were already open before M0 and M2 respectively. The issue for G2 was filed and closed on 2026-12-19. G3 and G5 to G17 were filed on 2026-12-20, G18 to G22 on 2026-12-22, and G23 to G29 on 2026-12-23.

Run `python3 docs/notes/m0-probes/run.py --out work/gap-dpi --only dpi_arrays` for G1 and G2, and `python3 tests/sims/run.py --out work/gaps --only gaps` for G3, G4, G6–G17, G23 and G25. Use a fresh output directory. For G2 run the first command on macOS arm64. The extra checks below used temporary variants of the examples with `--fail-on-error`.

## G1 Dynamic arrays and queues as open arrays of DPI-C

Found on 2026-12-19, in the [trials of M0](m0-probes.md#dpi-c-with-open-arrays).

- In 0.7.4 a dynamic array and a queue go in: the CRC-32C of `'{1, 2, 3}` is `f130f21e` for both, and an empty array and one of 4096 bytes give the right values too. A slice of a fixed-size array, such as `data[0:2]`, is still refused, with exit code 2 and `unsupported: DPI-C open array actual without fixed unpacked storage (not implemented yet)`. An unsized `output` takes neither, as IEEE 1800-2023, 7.7, says according to the message. Nobody has compared this with the text.
- Up to 0.7.1 a dynamic array or a queue passed to an [open array](../GLOSSARY.md#open-array) ended the run in the same way.
- Reproduction: [gap_slice.sv](m0-probes/dpi_arrays/gap_slice.sv) for the slice. The trial `dpi_arrays` checks its diagnostic, and the values of [gap_dynamic.sv](m0-probes/dpi_arrays/gap_dynamic.sv) and [gap_queue.sv](m0-probes/dpi_arrays/gap_queue.sv).
- Effect: the reference model (section 7.4 of the plan) takes data of 1 to 4096 bytes.
- Workaround for a slice, and for versions before: pass a fixed-size array of the largest size, with the length as another argument. Arrays of fixed size work in both directions. The reference model of cmd_dma takes its data this way since M2, with arrays of 4096 bytes.

## G2 The macOS archive does not export the functions of svdpi.h

Found on 2026-12-19, in the [trials of M0](m0-probes.md#dpi-c-with-open-arrays).

- In 0.7.1, the Mach-O export table of the macOS arm64 archive lists 99 names starting with `_sv`, including `_svGetArrElemPtr1`. Loading the library on macOS was not confirmed in this check.
- In 0.6.2, a DPI-C library that calls a function of `svdpi.h` does not load. The message is `cannot load DPI library` with `symbol not found in flat namespace '_svGetArrElemPtr1'`, and the exit code is 2. A library with scalar arguments alone works.
- Reproduction: on macOS with 0.6.2, `python3 docs/notes/m0-probes/run.py --out work/g2 --only dpi_arrays` with `KIRIMASIM` set to the archive's executable. `nm -gU bin/kirimasim` lists no name that starts with `_sv`.
- Cause: the `strip` command of kirimasim's release workflow (`.github/workflows/release.yml` at `v0.6.2`). An executable built here from the source of `v0.6.2` exports 55 such names. After `strip` it exports none, and after `strip -x` all 55. The Linux archive is not affected: the trial `dpi_arrays` passes with it in CI.
- Proposed in the issue: `strip -x` on macOS. An executable treated so and signed again ran a small example with an open array.
- Fixed: the archives of 0.7.0 were built with `strip -x` on macOS. The macOS archive exports the functions, and the trial `dpi_arrays` passes with it (2026-12-19).
- Workaround for 0.6.2: build kirimasim from source at `v0.6.2`. The scripts look for `include/svdpi.h` beside the directory of the executable, as in an archive, so copy the executable to `<directory>/bin/` and `svdpi.h` to `<directory>/include/`. All trials pass with such a build.

## G3 Arrays of queues of unpacked structures

Found on 2026-12-19, while the testbench of cmd_dma was written.

- What happens: a fixed-size array whose elements are queues of an unpacked structure stops the run before simulation, with exit code 2 and, in 0.7.4, `unsupported: a fixed-size array of queues of unpacked structures (not implemented yet)`. Up to 0.7.1 the message named only the structure. Each of these works: a variable of the structure, one queue of it, an array of queues of `int`, an array of queues of a packed structure, and an array of queues of class handles. Tried on 2026-12-20, and again with 0.7.4 on 2026-12-27: dynamic and associative arrays of the structure are refused inside a fixed-size array too, and so is a queue of the structure as a member of another structure. A dynamic or associative array of such queues works.
- Reproduction: [array_of_queues.sv](tool-gaps/array_of_queues.sv).
- Effect: a scoreboard often keeps one queue of expected transactions for each channel.
- Workaround: a packed structure, where every member is integral. `tests/sims/dma/tb_dma.sv` does so.

## G4 A variable index inside a concurrent assertion

Found on 2026-12-19, while the properties of the arbiter were written.

- In 0.7.4 the property runs. With `value` at `4'b1011` and an index that counts up, it failed at the two edges where the bit is 0, and at no other.
- Up to 0.7.1 a property with `value[index]`, where `index` is a signal, stopped the run before simulation, with exit code 2 and `unsupported: runtime selection in a sampled operand (not implemented yet)`. A constant index works.
- Reproduction: [sampled_index.sv](tool-gaps/sampled_index.sv).
- Effect: properties about the chosen one of several requests.
- Workaround for versions before: select the bit in an `assign` outside the property, and use that signal. Its sampled value is the same, as it changes with its inputs. `rtl/cmd_dma_arb.sv` does so.

## G5 Fixed time limits of kirimasim-formal

Found on 2026-12-20, in the [experiments with the checkers](m2-formal.md#the-second-checker).

- What happens: the command `kirimasim-formal TOP DEPTH SOURCE.sv NEW_DIR` allows 3 s for each property and 25 s in all. It has no option for other limits. A property that needs longer is `INCONCLUSIVE`, and the exit code is 4.
- Reproduction: `kirimasim-formal cmd_dma_burst 16 rtl/cmd_dma_burst.sv <new directory>`. `ap_total` is `INCONCLUSIVE`. It needs about 6 s on the machine of the experiments. The result depends on the speed of the machine. The issue has a smaller design, a product of 8 bits that needs about 12 s.
- Effect: fewer results that the two checkers can confirm for each other, and results that differ between a fast machine and a slow one.
- Workaround: the command leaves its Tcl script, `run.tcl`, in the new directory. Run `informal shell` with a copy that has other limits. Its report has another format, without the checks that the command makes, such as the list of all properties.

## G6 A function call inside a concurrent assertion

Found on 2026-12-20, while the rules of the AXI4 interface were written.

- In 0.7.4 the property runs, and `$countones` does too. With a value that counts up by one, `is_even(value)` failed at the edges with an odd value alone.
- Up to 0.7.1 a property that calls a function with signals as arguments stopped the run before simulation, with exit code 2 and `unsupported: sampled operand of this form (not implemented yet)`. Constant arguments made no difference, and `$countones` was refused too. The system functions `$stable`, `$past` and `$isunknown` worked.
- Reproduction: [function_in_property.sv](tool-gaps/function_in_property.sv).
- Effect: rules that need some arithmetic, such as a burst that must not cross a 4 KiB boundary.
- Workaround for versions before: call the function in an `assign` outside the property, and use that signal. Its sampled value is the same, as it changes with its inputs. `tb/agents/axi4_mem/axi4_if.sv` does so.

## G7 The negation of $past, $rose or $stable in a concurrent assertion

Found on 2026-12-20, in the [trial of the APB agent](m3-trials.md).

- In 0.7.4 these properties run. With a `b` that changes before each edge, `!$past(b)` and `!$rose(b)` failed at every second edge, as they should, and `!$stable(b)` at none.
- Up to 0.7.1 a property with `!$past(b)`, `!$rose(b)` or `!$stable(b)` stopped the run before simulation, with exit code 2 and `unsupported: effectful sampled operand (not implemented yet)`. The same held for `~`, `-` and the reduction operators, and for `$fell`, `$changed` and `$sampled`. `!$isunknown(b)`, comparisons and operators with two operands worked.
- Reproduction: [not_of_past.sv](tool-gaps/not_of_past.sv).
- Effect: many common properties. The message does not point at the negation, so the cause takes time to find.
- Workaround for versions before: a comparison, such as `$past(b) == 1'b0`.

## G8 $past with a gating expression

Found on 2026-12-20, in the [trial of the APB agent](m3-trials.md).

- An extra check in 0.7.1 sampled `(enable, b)` as `(1, 1)`, then `(0, 0)`. On the third edge, `$past(b, 1, enable) == 1` passed. The antecedent was covered once. Removing the gate made the same assertion fail at 25 ns (exit code 1).
- In 0.7.0, `$past(b, 1, enable)` in a property stops the run before simulation, with exit code 2 and `unsupported: $past with a gating expression (not implemented yet)`. A constant in place of `enable` makes no difference. `$past(b, 2)` and an argument for the clock work.
- Reproduction: [past_with_gate.sv](tool-gaps/past_with_gate.sv).
- Effect: properties about the last cycle in which something was enabled.
- Workaround for 0.7.0: a register outside the property that keeps the value of the last enabled cycle.

## G9 $ as the index of a queue of unpacked structures

Found on 2026-12-20, in the [trial of the APB agent](m3-trials.md).

- In 0.7.4 `log[$].number`, `log[$-1].number` and `log[$]` read the right entries, and an assignment to `log[$].number` changes the last one.
- Up to 0.7.1 `log[$].number`, where `log` is a queue of an unpacked structure, stopped the run before simulation, with exit code 2 and `unsupported: '$' in a select of a container of unpacked structures (not implemented yet)`. So did `log[$]` and `log[$-1].number`, read or written. Queues of `int` and of packed structures worked.
- Reproduction: [last_of_queue.sv](tool-gaps/last_of_queue.sv).
- Effect: testbenches that look at the newest entry of a record.
- Workaround for versions before: `log[log.size()-1].number`.

## G10 A member of a class with the name of an inherited virtual method

Found on 2026-12-20, while the scoreboard of cmd_dma was written.

- In 0.7.1, the derived class stores 3 in `dropped`. The run prints `done 3`.
- In 0.7.0, a class that declares a variable with the name of a virtual method of its base class stops the run before simulation, with exit code 3 and `internal error: SIR verifier: class !c0: concrete class leaves a virtual method abstract`. The message names neither the class nor the method. A method that is not virtual can be hidden so.
- Reproduction: [member_hides_method.sv](tool-gaps/member_hides_method.sv).
- Effect: UVM components have virtual methods with common names. A counter named `dropped` or `raised` in a component is enough.
- Workaround for 0.7.0: another name for the variable. `tb/env/cmd_dma_scoreboard.svh` has `discarded`.

## G11 An array that is a member of a class as an open array of DPI-C

Found on 2026-12-20, while the scoreboard of cmd_dma was written.

- The `gaps` check now builds [the M0 library](m0-probes/dpi_arrays/ref.cpp) and loads it with `-sv_lib`. The class passes its fixed array to `probe_fill`. All eight bytes match `47 + 3*i`, from 47 to 68. G1 still applies to dynamic arrays and queues.
- In 0.7.0, a fixed-size array that is a member of a class, passed to an [open array](../GLOSSARY.md#open-array), stops the run before simulation, with exit code 2 and the message of G1, `unsupported: DPI-C open array actual without fixed unpacked storage (not implemented yet)`. The same array as a variable of a function works.
- Reproduction: [member_array_to_dpi.sv](tool-gaps/member_array_to_dpi.sv).
- Effect: a scoreboard that keeps the data for its reference model.
- Workaround for 0.7.0: a variable of the function that calls the model. `tb/env/cmd_dma_scoreboard.svh` does so.

## G12 The assignment of a whole array to a member of a class

Found on 2026-12-20, while the scoreboard of cmd_dma was written.

- In 0.7.1 the assignment copies all eight values from 3 through 10. The test checks each byte and prints `done 3` for the first one.
- In 0.7.0, `data = from;`, where `data` is a member of a class and both are unpacked arrays of a fixed size, stops the run before simulation, with exit code 2 and `unsupported: aggregate assignment target (not implemented yet)`. The other way round, `from = data;`, the message is `unsupported: assignment of this unpacked array value (not implemented yet)`, and `data == from` is refused too. A `static` member, arrays of a module, packed arrays and queues work.
- Reproduction: [member_array_assigned.sv](tool-gaps/member_array_assigned.sv).
- Effect: classes that keep a copy of an array.
- Workaround for 0.7.0: a loop over the elements.

## G13 foreach with two indexes over a member that is an array of queues

Found on 2026-12-20, while the scoreboard of cmd_dma was written.

- In 0.7.1, the loop visits the one queued element and prints `done 3`.
- In 0.7.0, `foreach (waiting[n, k])`, where `waiting` is a member of a class and a fixed-size array of queues, stops the run before simulation, with exit code 2 and `unsupported: foreach of this fixed array representation (not implemented yet)`. The same array as a variable of a module works, and so does a member with two fixed sizes.
- Reproduction: [foreach_two_indexes.sv](tool-gaps/foreach_two_indexes.sv).
- Effect: loops over the open transactions of every channel.
- Workaround for 0.7.0: two loops, `foreach (waiting[n]) foreach (waiting[n][k])`.

## G14 ?: in a concurrent assertion with branch coverage

Found on 2026-12-20, in the first run of cmd_dma with code coverage.

- In 0.7.1, the run finished with branch coverage enabled. The true arm of the counter update ran once and the false arm nine times. The conditional operator in the property itself has no branch point, as the [release notes](https://github.com/kurochan001/kirimasim/blob/v0.7.1/CHANGELOG.md) describe.
- In 0.7.0, with `--code-coverage=branch`, a property with `?:` stops the run before simulation, with exit code 3 and `internal error: SIR verifier: process @3 tb.ap_limit bb0: syscall: concurrent property guard must be a pure integral expression`. Without branch coverage, or with lines and toggles alone, it works. `&&` in a property works with branch coverage.
- Reproduction: [conditional_in_property.sv](tool-gaps/conditional_in_property.sv), run with `--code-coverage=branch --coverage=<file>`.
- Effect: properties in the design whose limits depend on a setting.
- Workaround for 0.7.0: choose the value in an `assign` outside the property, and use that signal. `rtl/cmd_dma_arb.sv` does so.

## G15 shuffle() of a queue

Found on 2026-12-20, while the sequences of cmd_dma were written.

- An extra check in 0.7.1 read the queue after one shuffle of `0, 1, 2, 3` at each seed from 0 through 7. Each value appeared once per run. The eight runs gave six distinct orders. A separate run at seed 0 also shuffled a queue of class handles passed by `ref` to a method. The values came back in the order `1, 3, 2, 0`.
- In 0.7.0, kirimasim stops with exit code 2 and `error: unsupported: dynamic container method 'shuffle' (not implemented yet)`.
- Reproduction: [queue_shuffle.sv](tool-gaps/queue_shuffle.sv). With seed 1, the automated check shuffles a fresh queue eight times. Each value must occur once per queue and the order must change at least once.
- Effect: a sequence that puts a list of commands into a random order.
- Workaround for 0.7.0: exchange each element with one at a random place. `tb/seq/cmd_dma_base_vseq.svh` does so.

## G16 A part of a member of an unpacked structure inside a class

Found on 2026-12-20, in a check of constructs that a testbench may use.

- In 0.7.1, writing the low four bits gives `flags 59`. An extra write of 1 to bit 7 gives `flags d9`.
- In 0.7.0, a class has a property of an unpacked structure, and an assignment changes some bits of a member, such as `h.info.flags[3:0] = 4'h9`. kirimasim ends before simulation with a segmentation fault, which a shell shows as exit code 139. There is no message. One bit instead of a part does the same.
- Reproduction: [part_of_member.sv](tool-gaps/part_of_member.sv).
- Effect: none here so far. A transaction or a configuration often keeps its fields in a structure.
- Workaround for 0.7.0: assign the whole member, as in `h.info.flags = {h.info.flags[7:4], 4'h9}`. A packed structure works too, and so does a copy of the structure that is changed and written back.

## G17 A mailbox of unpacked structures

Found on 2026-12-20, in the same check.

- In 0.7.1, `put` and `get` gave `got 55 3`. A second run with `try_put` and `try_get` gave the same result.
- In 0.7.0, `put` and `get`, or `try_put` and `try_get`, on a `mailbox #(beat_t)` with an unpacked structure `beat_t` end in a segmentation fault before simulation. There is no message.
- Reproduction: [mailbox_of_structs.sv](tool-gaps/mailbox_of_structs.sv).
- Effect: none here so far. A testbench without UVM often passes its data between processes this way.
- Workaround for 0.7.0: a mailbox of a class or of a packed structure. A queue of the unpacked structure works too.

## G18 A way to a cover that begins in a state without a reset

Found on 2026-12-22, when kirimasim-unr was asked about `cmd_dma_arb` and `cmd_dma_irq`.

- What happens: the two blocks let a formal checker [begin in any sound state](../guide/formal-tools.md#from-any-sound-state). The checkers then reach a cover in the first sample. kirimasim-unr replays this way in a simulation, where the registers are X at that time. The assumption on the first sample fails, and each point gets `ERROR` with the reason `WITNESS_VIOLATES_ASSUMPTION`.
- Reproduction: `dv.py unr --block cmd_dma_irq` with the RTL before `4996afd`.
- Effect: none of the 15 covers of the two blocks could be asked. `ERROR` reads as if a tool were broken, although each program did what it should.
- Workaround: let each cover count only after a reset, and give each register a reset. All 15 covers are then `REACHABLE`. The covers of `cmd_dma_burst` are written in the same way.

## G19 A way to a cover of a block with a memory

Found on 2026-12-22, when kirimasim-unr was asked about `sync_fifo`.

- What happens: the way that kirimasim-formal finds has a value for each word of the memory. kirimasim-unr looks for `mem[0]` in the waveform of the replay, where kirimasim writes no unpacked arrays. The point gets `ERROR` with the reason `REPLAY_SIGNAL_MISSING`. With kirimasim-formal-native alone the answer is `INCONCLUSIVE` with `WITNESS_NEEDS_INITIAL_STATE`, because no reset sets the memory.
- Reproduction: `dv.py unr --block sync_fifo --out work/gap-memory`.
- Effect: neither cover of `sync_fifo` can be asked. The regression reaches both.
- Workaround: none in the plan of the tool. Reach such a point by a test.

## G20 The fall of a register before its first reset

Found on 2026-12-22, with the toggles of `cmd_dma_log`.

- What happens: a register has no value before its first reset. A checker may give it a 1 there and shows its fall at the reset. The simulator counts no toggle from X, so the replay does not count the point, and the answer is `INCONCLUSIVE` with `WITNESS_NEEDS_INITIAL_STATE`. A condition that leaves out the first edge gives `MAPPING_ERROR` with `DECISION_VIOLATED`, because the tool also proves that the condition and the step of the register are always the same.
- Reproduction: add `fall = "sq_q[{n}] && (!rst_n || (open && valid_set && !(fetch_error ? fetch_sq[{n}] : sq[{n}])))"` to the entry of `sq_q` in [toggles.toml](../../unr/cmd_dma_log/toggles.toml).
- Effect: one such point in a run also keeps every proved point of the run from becoming a candidate (`FOUR_STATE_GAP`).
- Workaround: ask for the rise alone. A register that has risen falls at the next reset.

## G21 A property in a generate block

Found on 2026-12-22, when kirimasim-unr was asked about `cmd_dma_burst`.

- What happens: `cmd_dma_burst` has a cover for each number of bursts in a loop, with names such as `bursts[2].cp`. The command `kirimasim-formal` ends with exit code 3 and `unexpected hierarchy`, although `informal` of the same build takes the block. kirimasim-formal-native takes it too, but kirimasim-unr refuses its report with `REPORT_INVALID`. So the other covers of the block get no answer either.
- Reproduction: `kirimasim-formal cmd_dma_burst 3 rtl/cmd_dma_burst.sv work/gap-generate`, with the executable in `target/release/`.
- Effect: no point of `cmd_dma_burst` can be asked. The 31 covers that the regression missed are of several cycles, which kirimasim-unr does not take in any case.
- Workaround: `dv.py unr` leaves such a block out and says so. `dv.py formal` uses `informal` and shows that all 36 covers are reached.

## G22 An assertion of several cycles in the block of a proved point

Found on 2026-12-22, with covers added to `cmd_dma_irq` for an exercise.

- What happens: for an assertion with `|=>`, kirimasim-formal makes registers of its own, such as `informal_past_0`. They are in no waveform of the block, so kirimasim-unr cannot see whether a reset sets them. It gives `UNREACHABLE` with a checked certificate, but withholds the point from the candidates with `UNINITIALIZED_STATE`.
- Reproduction: add `cp_alone: cover property (@(posedge clk) rst_n && from_reset_q && set && pending_q == 8'd0 && !cpl);` to `cmd_dma_irq` and run `dv.py unr` with the coverage of one test. Without `ap_cleared` and `ap_kept`, the two assertions with `|=>`, the same point is a candidate.
- Effect: a proved point of `cmd_dma_arb`, `cmd_dma_cq`, `cmd_dma_irq` or `cmd_dma_stat` never becomes a candidate.
- Workaround: `unr.md` says `no candidate: UNINITIALIZED_STATE`. Ask again on a copy of the block without these assertions. A proof needs the assumptions, and no assertion.

## G23 A member of an unpacked structure in a concurrent assertion

Found on 2026-12-23, with an assertion about the commands that the testbench holds in an array of structures.

- In 0.7.4 an assertion can read a member of an unpacked structure, of a variable and of an element of an array. `entries[1].valid`, which rises after the first edge, failed at that edge alone.
- Up to 0.7.1 an assertion that reads such a member, such as `entries[1].valid`, ended the run with exit code 2 and `unsupported: nonintegral sampled operand`. An element of an unpacked array with a constant index gave the same message, also when the element is one bit or a packed structure. A variable of a packed structure worked.
- Reproduction: [struct_member_in_property.sv](tool-gaps/struct_member_in_property.sv).
- Effect: a checker cannot name its own records in a property.
- Workaround for versions before: give the value to a signal of its own with `assign`, and read this signal in the property. `cmd_dma_state_checker.sv` does so.

## G24 An assignment to a part of a vector in combinational logic

Found on 2026-12-23, with the register block of a [second design](m9-second-design.md).

- What happens: an `always_comb` gives a vector a value and then assigns some of its bits, such as `q[0] = a`. kirimasim-formal-native ends with exit code 2 and `invalid or unsupported: expected a signal`. Its README names this limit: "Assign whole signals". kirimasim-formal accepts the form.
- Reproduction: [part_assignment.sv](tool-gaps/part_assignment.sv), with `kirimasim-formal-native part_assignment 2 docs/notes/tool-gaps/part_assignment.sv <new directory>`. With `q = {7'h00, a}` in place of the two assignments the answer is `BOUNDED_SAFE`.
- On `main`: at `46b8c3a`, tried on 2026-12-23 on macOS arm64, the form is still refused.
- Effect: the read data of each register block that `scripts/gen_regs.py` writes is built this way, so only one of the two checkers can look at such a block.
- Workaround: `refused_by = ["native"]` in the [block list](../strategy/blocks.toml). The answer of kirimasim-formal then stands alone, and the replay in kirimasim still checks each counterexample. The generator keeps its form, because a change would touch the RTL of every design.

## G25 A random variable, or a default bin, of more than 64 bits

Found on 2026-12-23, with an agent for a bus with 128 bits of data.

- What happens: a class with `rand bit [127:0] data` ends the run before simulation, with exit code 2 and `unsupported: rand variable wider than 64 bits (not implemented yet)`. A `default` bin of a coverpoint of this width gives a message of the same kind.
- Reproduction: [wide_random.sv](tool-gaps/wide_random.sv).
- In 0.7.4, tried on 2026-12-27 on Linux x86-64, both are still refused.
- Effect: `scripts/new_agent.py` takes no signal of more than 64 bits.
- Workaround: an array of random words of up to 64 bits, such as `rand bit [63:0] data[2]`, which the driver puts together. Tried on 2026-12-23 with 0.7.1.

## G26 An open output of an instance

Found on 2026-12-23, in the trial for [formal targets of several files](formal-files-proposal.md).

- What happens: an instance with an output that nobody connects, `.spare()`, ends with exit code 2 and `invalid or unsupported: unconnected port: spare`. Leaving the port out of the list gives the same. The README of kirimasim-formal-native names this limit. kirimasim-formal accepts the form.
- Reproduction: [open_output.sv](tool-gaps/open_output.sv), with `kirimasim-formal-native open_output 3 docs/notes/tool-gaps/open_output.sv <new directory>`.
- On `main`: at `9c8b877`, tried on 2026-12-23 on macOS arm64, the form is still refused.
- Effect: `cmd_dma_top` leaves eight outputs of its inner blocks open, so kirimasim-formal alone reads it. `cmd_dma_wr` and `cmd_dma_rd` left four each, and use the workaround now.
- Workaround: a signal with a name, which nobody reads. Or `refused_by = ["native"]` in the [block list](../strategy/blocks.toml).

## G27 An output of an instance connected to several signals

Found on 2026-12-23, in the same trial.

- What happens: `.q({high, low})` or `.q(bus[1:0])` at an output ends with exit code 2 and `invalid or unsupported: child output requires a matching whole signal`. The README names this limit. kirimasim-formal accepts both forms. The message has neither the port nor the instance.
- Reproduction: [split_output.sv](tool-gaps/split_output.sv), with `kirimasim-formal-native split_output 3 docs/notes/tool-gaps/split_output.sv <new directory>`.
- On `main`: at `9c8b877`, tried on 2026-12-23 on macOS arm64, both forms are still refused.
- Effect: `cmd_dma_wr` takes the two fields of a FIFO apart in this way, and so does `cmd_dma_top`.
- Workaround: connect one signal, and take it apart with `assign`.

## G28 import inside a module, and an enumeration value of a package

Found on 2026-12-23, in the same trial.

- What happens: `import p::*;` in the head or in the body of a module ends with exit code 2 and `invalid or unsupported: unsupported module member:`. A value of an enumeration in an expression, `p::RUN`, gives `expected an enum in the top module`. kirimasim-formal accepts both.
- Reproduction: [package_import.sv](tool-gaps/package_import.sv), with `kirimasim-formal-native package_import 3 docs/notes/tool-gaps/package_import.sv <new directory>`.
- On `main`: at `9c8b877`, tried on 2026-12-23 on macOS arm64, they are still refused.
- Effect: none on the example, whose RTL has no package. Many designs have one.
- Workaround: `p::word_t` for a type and `p::N` for a constant, or `import p::*;` outside of the modules. All three are accepted. An enumeration goes into the module that uses it.

## G29 The start value of a register of an enumeration type in the replay

Found on 2026-12-23, in the same trial.

- What happens: `tools/replay.py` of kirimasim-formal-native with `--deposit` for a register of an enumeration type writes `force dut.state_q = 2'b00;` into its testbench. The types do not fit without a cast, so kirimasim refuses the testbench, and the replay is not verified. The answer of the checker is not affected.
- Reproduction: [enum_start.sv](tool-gaps/enum_start.sv). Run `kirimasim-formal-native --details enum_start 3 docs/notes/tool-gaps/enum_start.sv <directory>`, and then `tools/replay.py <directory>/report.json ap_go <new directory> --source docs/notes/tool-gaps/enum_start.sv --sim <kirimasim> --deposit state_q`.
- On `main`: at `9c8b877`, tried on 2026-12-23 on macOS arm64, it is the same.
- Effect: `cmd_dma_top` has such a register. No target of one file has one.
- Workaround: a target with other blocks inside that begins in reset is replayed with its inputs alone. For a target of one file, use `logic` with constants in place of the enumeration.
