# Tool gaps

[日本語](tool-gaps.ja.md) · This English text is the main version; where the two differ, this text holds.

What the template needs and the tools of the kirimasim series do not do yet (principle 6 of the [plan](../PLAN.md#3-principles)). Each gap has a small reproduction, its effect and the way around it. A gap becomes an issue of another repository only when the maintainer says so.

| Gap | Tool | State | Issue |
| --- | --- | --- | --- |
| G1 Dynamic arrays and queues as open arrays of DPI-C | kirimasim 0.6.2 | Open | [kirimasim #242](https://github.com/kurochan001/kirimasim/issues/242), open before M0 |
| G2 The macOS archive does not export the functions of `svdpi.h` | kirimasim 0.6.2, macOS arm64 archive | Open | [kirimasim #289](https://github.com/kurochan001/kirimasim/issues/289), filed on 2026-12-19 |

## G1 Dynamic arrays and queues as open arrays of DPI-C

Found on 2026-12-19, in the [trials of M0](m0-probes.md#dpi-c-with-open-arrays).

- What happens: a dynamic array or a queue passed to an [open array](../GLOSSARY.md#open-array) ends the run before simulation, with exit code 2 and `unsupported: DPI-C open array actual without fixed unpacked storage (not implemented yet)`. A slice of a fixed-size array is refused with the same message. kirimasim's reference manual names fixed-size arrays alone as supported.
- Reproduction: [gap_dynamic.sv](m0-probes/dpi_arrays/gap_dynamic.sv) and [gap_queue.sv](m0-probes/dpi_arrays/gap_queue.sv). The trial `dpi_arrays` checks that both are still refused, so a release that accepts them makes it fail and this record is updated.
- Effect: the reference model (section 7.4 of the plan) takes data of 1 to 4096 bytes.
- Workaround: pass a fixed-size array of the largest size, with the length as another argument. Arrays of fixed size work in both directions. This is a proposal for M2 and has not been tried with the reference model.

## G2 The macOS archive does not export the functions of svdpi.h

Found on 2026-12-19, in the [trials of M0](m0-probes.md#dpi-c-with-open-arrays).

- What happens: a DPI-C library that calls a function of `svdpi.h` does not load. The message is `cannot load DPI library` with `symbol not found in flat namespace '_svGetArrElemPtr1'`, and the exit code is 2. A library with scalar arguments alone works.
- Reproduction: on macOS, `python3 docs/notes/m0-probes/run.py --out work/g2 --only dpi_arrays` with `KIRIMASIM` set to the archive's executable. `nm -gU bin/kirimasim` lists no name that starts with `_sv`.
- Cause: the `strip` command of kirimasim's release workflow (`.github/workflows/release.yml` at `v0.6.2`). An executable built here from the source of `v0.6.2` exports 55 such names. After `strip` it exports none, and after `strip -x` all 55. The executable of the Linux archive lists these functions in its dynamic symbol table; it was not run here. The workflow at `v0.7.0` has the same `strip`; its archives were not there yet on 2026-12-19 and were not checked.
- Proposed in the issue: `strip -x` on macOS. An executable treated so and signed again ran a small example with an open array.
- Effect: on macOS the release archive cannot run the open arrays that the reference model needs. From M2, work on macOS needs the workaround.
- Workaround: build kirimasim from source at `v0.6.2`. The scripts look for `include/svdpi.h` beside the directory of the executable, as in an archive, so copy the executable to `<directory>/bin/` and `svdpi.h` to `<directory>/include/`. All trials pass with such a build.
