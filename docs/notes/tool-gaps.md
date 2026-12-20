# Tool gaps

[日本語](tool-gaps.ja.md) · This English text is the main version; where the two differ, this text holds.

What the template needs and the tools of the kirimasim series do not do yet (principle 6 of the [plan](../PLAN.md#3-principles)). Each gap has a small reproduction, its effect and the way around it. A gap becomes an issue of another repository only when the maintainer says so.

| Gap | Tool | State | Issue |
| --- | --- | --- | --- |
| G1 Dynamic arrays and queues as open arrays of DPI-C | kirimasim 0.6.2 and 0.7.0 | Open | [kirimasim #242](https://github.com/kurochan001/kirimasim/issues/242), open before M0 |
| G2 The macOS archive does not export the functions of `svdpi.h` | kirimasim 0.6.2, macOS arm64 archive | Fixed in the archive of 0.7.0 | [kirimasim #289](https://github.com/kurochan001/kirimasim/issues/289), filed and closed on 2026-12-19 |
| G3 Arrays of queues of unpacked structures | kirimasim 0.7.0 | Open | [kirimasim #299](https://github.com/kurochan001/kirimasim/issues/299), filed on 2026-12-20 |
| G4 A variable index inside a concurrent assertion | kirimasim 0.7.0 | Open | [kirimasim #228](https://github.com/kurochan001/kirimasim/issues/228), open before M2 |
| G5 The time limits of the command line cannot be set | kirimasim-formal `5cca453` | Open | [kirimasim-formal #6](https://github.com/kurochan001/kirimasim-formal/issues/6), filed on 2026-12-20 |
| G6 A function call inside a concurrent assertion | kirimasim 0.7.0 | Open | [kirimasim #308](https://github.com/kurochan001/kirimasim/issues/308), filed on 2026-12-20 |
| G7 The negation of `$past`, `$rose` or `$stable` in a concurrent assertion | kirimasim 0.7.0 | Open | [kirimasim #309](https://github.com/kurochan001/kirimasim/issues/309), filed on 2026-12-20 |
| G8 `$past` with a gating expression | kirimasim 0.7.0 | Open | [kirimasim #310](https://github.com/kurochan001/kirimasim/issues/310), filed on 2026-12-20 |
| G9 `$` as the index of a queue of unpacked structures | kirimasim 0.7.0 | Open | [kirimasim #311](https://github.com/kurochan001/kirimasim/issues/311), filed on 2026-12-20 |
| G10 A member of a class with the name of an inherited virtual method | kirimasim 0.7.0 | Open | [kirimasim #316](https://github.com/kurochan001/kirimasim/issues/316), filed on 2026-12-20 |
| G11 An array that is a member of a class as an open array of DPI-C | kirimasim 0.7.0 | Open | [kirimasim #317](https://github.com/kurochan001/kirimasim/issues/317), filed on 2026-12-20 |
| G12 The assignment of a whole array to a member of a class | kirimasim 0.7.0 | Open | [kirimasim #318](https://github.com/kurochan001/kirimasim/issues/318), filed on 2026-12-20 |
| G13 `foreach` with two indexes over a member that is an array of queues | kirimasim 0.7.0 | Open | [kirimasim #319](https://github.com/kurochan001/kirimasim/issues/319), filed on 2026-12-20 |
| G14 `?:` in a concurrent assertion with branch coverage | kirimasim 0.7.0 | Open | [kirimasim #320](https://github.com/kurochan001/kirimasim/issues/320), filed on 2026-12-20 |
| G15 `shuffle()` of a queue | kirimasim 0.7.0 | Open | [kirimasim #321](https://github.com/kurochan001/kirimasim/issues/321), filed on 2026-12-20 |
| G16 An assignment to some bits of a member of an unpacked structure inside a class | kirimasim 0.7.0 | Open | [kirimasim #324](https://github.com/kurochan001/kirimasim/issues/324), filed on 2026-12-20 |
| G17 A mailbox of unpacked structures | kirimasim 0.7.0 | Open | [kirimasim #325](https://github.com/kurochan001/kirimasim/issues/325), filed on 2026-12-20 |

## G1 Dynamic arrays and queues as open arrays of DPI-C

Found on 2026-12-19, in the [trials of M0](m0-probes.md#dpi-c-with-open-arrays).

- What happens: a dynamic array or a queue passed to an [open array](../GLOSSARY.md#open-array) ends the run before simulation, with exit code 2 and `unsupported: DPI-C open array actual without fixed unpacked storage (not implemented yet)`. A slice of a fixed-size array is refused with the same message. kirimasim's reference manual names fixed-size arrays alone as supported.
- Reproduction: [gap_dynamic.sv](m0-probes/dpi_arrays/gap_dynamic.sv) and [gap_queue.sv](m0-probes/dpi_arrays/gap_queue.sv). The trial `dpi_arrays` checks that both are still refused, so a release that accepts them makes it fail and this record is updated.
- Effect: the reference model (section 7.4 of the plan) takes data of 1 to 4096 bytes.
- Workaround: pass a fixed-size array of the largest size, with the length as another argument. Arrays of fixed size work in both directions. The reference model of cmd_dma takes its data this way since M2, with arrays of 4096 bytes.

## G2 The macOS archive does not export the functions of svdpi.h

Found on 2026-12-19, in the [trials of M0](m0-probes.md#dpi-c-with-open-arrays).

- What happens: a DPI-C library that calls a function of `svdpi.h` does not load. The message is `cannot load DPI library` with `symbol not found in flat namespace '_svGetArrElemPtr1'`, and the exit code is 2. A library with scalar arguments alone works.
- Reproduction: on macOS, `python3 docs/notes/m0-probes/run.py --out work/g2 --only dpi_arrays` with `KIRIMASIM` set to the archive's executable. `nm -gU bin/kirimasim` lists no name that starts with `_sv`.
- Cause: the `strip` command of kirimasim's release workflow (`.github/workflows/release.yml` at `v0.6.2`). An executable built here from the source of `v0.6.2` exports 55 such names. After `strip` it exports none, and after `strip -x` all 55. The Linux archive is not affected: the trial `dpi_arrays` passes with it in CI.
- Proposed in the issue: `strip -x` on macOS. An executable treated so and signed again ran a small example with an open array.
- Fixed: the archives of 0.7.0 were built with `strip -x` on macOS. The macOS archive exports the functions, and the trial `dpi_arrays` passes with it (2026-12-19).
- Workaround for 0.6.2: build kirimasim from source at `v0.6.2`. The scripts look for `include/svdpi.h` beside the directory of the executable, as in an archive, so copy the executable to `<directory>/bin/` and `svdpi.h` to `<directory>/include/`. All trials pass with such a build.

## G3 Arrays of queues of unpacked structures

Found on 2026-12-19, while the testbench of cmd_dma was written.

- What happens: a fixed-size array whose elements are queues of an unpacked structure stops the run before simulation, with exit code 2 and `unsupported: type 'struct{...}' (not implemented yet)`. The message names only the structure. Each of these works: a variable of the structure, one queue of it, an array of queues of `int`, an array of queues of a packed structure, and an array of queues of class handles. Tried again on 2026-12-20: dynamic and associative arrays of the structure are refused inside a fixed-size array too, and so is a queue of the structure as a member of another structure. A dynamic or associative array of such queues works.
- Reproduction: [array_of_queues.sv](tool-gaps/array_of_queues.sv).
- Effect: a scoreboard often keeps one queue of expected transactions for each channel.
- Workaround: a packed structure, where every member is integral. `tests/sims/dma/tb_dma.sv` does so.

## G4 A variable index inside a concurrent assertion

Found on 2026-12-19, while the properties of the arbiter were written.

- What happens: a property with `value[index]`, where `index` is a signal, stops the run before simulation, with exit code 2 and `unsupported: runtime selection in a sampled operand (not implemented yet)`. A constant index works.
- Reproduction: [sampled_index.sv](tool-gaps/sampled_index.sv).
- Effect: properties about the chosen one of several requests.
- Workaround: select the bit in an `assign` outside the property, and use that signal. Its sampled value is the same, as it changes with its inputs. `rtl/cmd_dma_arb.sv` does so.

The simulation `gaps` of `tests/sims/run.py` checks that G3, G4 and G6 to G15 are still refused, so a release that accepts one makes it fail, and this record is updated. For G16 and G17 it checks that kirimasim gives neither the right value nor a message.

## G5 Fixed time limits of kirimasim-formal

Found on 2026-12-20, in the [experiments with the checkers](m2-formal.md#the-second-checker).

- What happens: the command `kirimasim-formal TOP DEPTH SOURCE.sv NEW_DIR` allows 3 s for each property and 25 s in all. It has no option for other limits. A property that needs longer is `INCONCLUSIVE`, and the exit code is 4.
- Reproduction: `kirimasim-formal cmd_dma_burst 16 rtl/cmd_dma_burst.sv <new directory>`. `ap_total` is `INCONCLUSIVE`. It needs about 6 s on the machine of the experiments. The result depends on the speed of the machine. The issue has a smaller design, a product of 8 bits that needs about 12 s.
- Effect: fewer results that the two checkers can confirm for each other, and results that differ between a fast machine and a slow one.
- Workaround: the command leaves its Tcl script, `run.tcl`, in the new directory. Run `informal shell` with a copy that has other limits. Its report has another format, without the checks that the command makes, such as the list of all properties.

## G6 A function call inside a concurrent assertion

Found on 2026-12-20, while the rules of the AXI4 interface were written.

- What happens: a property that calls a function with signals as arguments stops the run before simulation, with exit code 2 and `unsupported: sampled operand of this form (not implemented yet)`. Constant arguments make no difference, and `$countones` is refused too. The system functions `$stable`, `$past` and `$isunknown` work.
- Reproduction: [function_in_property.sv](tool-gaps/function_in_property.sv).
- Effect: rules that need some arithmetic, such as a burst that must not cross a 4 KiB boundary.
- Workaround: call the function in an `assign` outside the property, and use that signal. Its sampled value is the same, as it changes with its inputs. `tb/agents/axi4_mem/axi4_if.sv` does so.

## G7 The negation of $past, $rose or $stable in a concurrent assertion

Found on 2026-12-20, in the [trial of the APB agent](m3-trials.md).

- What happens: a property with `!$past(b)`, `!$rose(b)` or `!$stable(b)` stops the run before simulation, with exit code 2 and `unsupported: effectful sampled operand (not implemented yet)`. The same holds for `~`, `-` and the reduction operators, and for `$fell`, `$changed` and `$sampled`. `!$isunknown(b)`, comparisons and operators with two operands work.
- Reproduction: [not_of_past.sv](tool-gaps/not_of_past.sv).
- Effect: many common properties. The message does not point at the negation, so the cause takes time to find.
- Workaround: a comparison, such as `$past(b) == 1'b0`.

## G8 $past with a gating expression

Found on 2026-12-20, in the [trial of the APB agent](m3-trials.md).

- What happens: `$past(b, 1, enable)` in a property stops the run before simulation, with exit code 2 and `unsupported: $past with a gating expression (not implemented yet)`. A constant in place of `enable` makes no difference. `$past(b, 2)` and an argument for the clock work.
- Reproduction: [past_with_gate.sv](tool-gaps/past_with_gate.sv).
- Effect: properties about the last cycle in which something was enabled.
- Workaround: a register outside the property that keeps the value of the last enabled cycle.

## G9 $ as the index of a queue of unpacked structures

Found on 2026-12-20, in the [trial of the APB agent](m3-trials.md).

- What happens: `log[$].number`, where `log` is a queue of an unpacked structure, stops the run before simulation, with exit code 2 and `unsupported: '$' in a select of a container of unpacked structures (not implemented yet)`. So do `log[$]` and `log[$-1].number`, read or written. Queues of `int` and of packed structures work.
- Reproduction: [last_of_queue.sv](tool-gaps/last_of_queue.sv).
- Effect: testbenches that look at the newest entry of a record.
- Workaround: `log[log.size()-1].number`.

## G10 A member of a class with the name of an inherited virtual method

Found on 2026-12-20, while the scoreboard of cmd_dma was written.

- What happens: a class that declares a variable with the name of a virtual method of its base class stops the run before simulation, with exit code 3 and `internal error: SIR verifier: class !c0: concrete class leaves a virtual method abstract`. The message names neither the class nor the method. A method that is not virtual can be hidden so.
- Reproduction: [member_hides_method.sv](tool-gaps/member_hides_method.sv).
- Effect: UVM components have virtual methods with common names. A counter named `dropped` or `raised` in a component is enough.
- Workaround: another name for the variable. `tb/env/cmd_dma_scoreboard.svh` has `discarded`.

## G11 An array that is a member of a class as an open array of DPI-C

Found on 2026-12-20, while the scoreboard of cmd_dma was written.

- What happens: a fixed-size array that is a member of a class, passed to an [open array](../GLOSSARY.md#open-array), stops the run before simulation, with exit code 2 and the message of G1, `unsupported: DPI-C open array actual without fixed unpacked storage (not implemented yet)`. The same array as a variable of a function works.
- Reproduction: [member_array_to_dpi.sv](tool-gaps/member_array_to_dpi.sv).
- Effect: a scoreboard that keeps the data for its reference model.
- Workaround: a variable of the function that calls the model. `tb/env/cmd_dma_scoreboard.svh` does so.

## G12 The assignment of a whole array to a member of a class

Found on 2026-12-20, while the scoreboard of cmd_dma was written.

- What happens: `data = from;`, where `data` is a member of a class and both are unpacked arrays of a fixed size, stops the run before simulation, with exit code 2 and `unsupported: aggregate assignment target (not implemented yet)`. The other way round, `from = data;`, the message is `unsupported: assignment of this unpacked array value (not implemented yet)`, and `data == from` is refused too. A `static` member, arrays of a module, packed arrays and queues work.
- Reproduction: [member_array_assigned.sv](tool-gaps/member_array_assigned.sv).
- Effect: classes that keep a copy of an array.
- Workaround: a loop over the elements.

## G13 foreach with two indexes over a member that is an array of queues

Found on 2026-12-20, while the scoreboard of cmd_dma was written.

- What happens: `foreach (waiting[n, k])`, where `waiting` is a member of a class and a fixed-size array of queues, stops the run before simulation, with exit code 2 and `unsupported: foreach of this fixed array representation (not implemented yet)`. The same array as a variable of a module works, and so does a member with two fixed sizes.
- Reproduction: [foreach_two_indexes.sv](tool-gaps/foreach_two_indexes.sv).
- Effect: loops over the open transactions of every channel.
- Workaround: two loops, `foreach (waiting[n]) foreach (waiting[n][k])`.

## G14 ?: in a concurrent assertion with branch coverage

Found on 2026-12-20, in the first run of cmd_dma with code coverage.

- What happens: with `--code-coverage=branch`, a property with `?:` stops the run before simulation, with exit code 3 and `internal error: SIR verifier: process @3 tb.ap_limit bb0: syscall: concurrent property guard must be a pure integral expression`. Without branch coverage, or with lines and toggles alone, it works. `&&` in a property works with branch coverage.
- Reproduction: [conditional_in_property.sv](tool-gaps/conditional_in_property.sv), run with `--code-coverage=branch --coverage=<file>`.
- Effect: properties in the design whose limits depend on a setting.
- Workaround: choose the value in an `assign` outside the property, and use that signal. `rtl/cmd_dma_arb.sv` does so.

## G15 shuffle() of a queue

Found on 2026-12-20, while the sequences of cmd_dma were written.

- What happens: kirimasim stops with exit code 2 and `error: unsupported: dynamic container method 'shuffle' (not implemented yet)`.
- Reproduction: [queue_shuffle.sv](tool-gaps/queue_shuffle.sv).
- Effect: a sequence that puts a list of commands into a random order.
- Workaround: exchange each element with one at a random place. `tb/seq/cmd_dma_base_vseq.svh` does so.

## G16 A part of a member of an unpacked structure inside a class

Found on 2026-12-20, in a check of constructs that a testbench may use.

- What happens: a class has a property of an unpacked structure, and an assignment changes some bits of a member, such as `h.info.flags[3:0] = 4'h9`. kirimasim ends before simulation with a segmentation fault, which a shell shows as exit code 139. There is no message. One bit instead of a part does the same.
- Reproduction: [part_of_member.sv](tool-gaps/part_of_member.sv).
- Effect: none here so far. A transaction or a configuration often keeps its fields in a structure.
- Workaround: assign the whole member, as in `h.info.flags = {h.info.flags[7:4], 4'h9}`. A packed structure works too, and so does a copy of the structure that is changed and written back.

## G17 A mailbox of unpacked structures

Found on 2026-12-20, in the same check.

- What happens: `put` and `get`, or `try_put` and `try_get`, on a `mailbox #(beat_t)` with an unpacked structure `beat_t` end in a segmentation fault before simulation. There is no message.
- Reproduction: [mailbox_of_structs.sv](tool-gaps/mailbox_of_structs.sv).
- Effect: none here so far. A testbench without UVM often passes its data between processes this way.
- Workaround: a mailbox of a class or of a packed structure. A queue of the unpacked structure works too.
