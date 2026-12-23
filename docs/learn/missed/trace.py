# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Print the inputs of a replayed counterexample sample by sample, with the property that breaks. For step 10 of the tutorial.

    python3 docs/learn/missed/trace.py <directory of the replay> <signal> [<signal> ...]
"""

import argparse
import re
from pathlib import Path

VARIABLE = re.compile(r"\$var \w+ \d+ (\S+) (\S+)")
FAILED = re.compile(r"(\S+):(\d+): error: Assertion failed \[\S+ @ (\d+)ps\]")


def samples(vcd: str, names: list[str]) -> list[tuple[int, dict[str, str]]]:
    """The time of each rising edge of the clock of `dut`, and the values just before it."""
    head, _, body = vcd.partition("$enddefinitions $end")
    codes, scope = {}, []
    for line in head.splitlines():
        if line.startswith("$scope"):
            scope.append(line.split()[2])
        elif line.startswith("$upscope"):
            scope.pop()
        elif scope[-1:] == ["dut"] and (found := VARIABLE.match(line)):
            codes[found[1]] = found[2]
    missing = {"clk", *names} - set(codes.values())
    if missing:
        raise ValueError(f"dut has no signal {', '.join(sorted(missing))}")
    now, before, rows, time = {}, {}, [], 0
    for line in body.splitlines():
        if line.startswith("#"):
            time, before = int(line[1:]), dict(now)
        elif line[:1] in tuple("01xzb") and line[1:]:
            value, code = line[1:].split() if line[0] == "b" else (line[0], line[1:])
            if code in codes:
                now[codes[code]] = value
                if codes[code] == "clk" and value == "1" and before.get("clk") == "0":
                    rows.append((time, before))
    return rows


def shown(value: str) -> str:
    return value if len(value) == 1 or not set(value) <= {"0", "1"} else f"{int(value, 2):x}"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("replay", type=Path, help="a directory with replay.vcd or trace.vcd, sim.log and the design")
    parser.add_argument("signals", nargs="+", help="signals of the design, in the order of the columns")
    options = parser.parse_args()
    try:
        # kirimasim-formal-tests names the waveform of a replay trace.vcd, and the template names it replay.vcd
        wave = next((path for name in ("replay.vcd", "trace.vcd") if (path := options.replay / name).is_file()), options.replay / "replay.vcd")
        rows = samples(wave.read_text(encoding="utf-8"), options.signals)
        broken: dict[int, list[str]] = {}
        for file, line, time in FAILED.findall((options.replay / "sim.log").read_text(encoding="utf-8")):
            text = (options.replay / Path(file).name).read_text(encoding="utf-8").splitlines()[int(line) - 1]
            broken.setdefault(int(time), []).append(text.split(":")[0].strip())
    except (OSError, ValueError) as error:
        parser.error(str(error))
    print("  ".join(["sample", "   ns", *options.signals, "breaks"]))
    for number, (time, values) in enumerate(rows):
        cells = [shown(values.get(name, "x")).rjust(len(name)) for name in options.signals]
        print("  ".join([f"{number:6}", f"{time // 1000:5}", *cells, ", ".join(broken.get(time, ["-"]))]))


if __name__ == "__main__":
    main()
