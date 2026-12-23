# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Replay a counterexample of a formal checker in a four-state simulation with kirimasim.

The work is done by tools/replay.py of kirimasim-formal-native: it drives the block with the inputs of the
counterexample, and confirms that the same property fails at the same sample. This module adds what that tool
lacks for the blocks here (docs/notes/m6-formal.md):

* a counterexample of kirimasim-formal comes as a VCD file, which is turned into a report of the form that the tool reads;
* the registers get the start values of the counterexample, as a checker starts from any state. Memories get none;
* `show` writes what the simulation did, sample by sample, into counterexample.txt, and view.sucl, which sets up the
  waveform in Surfer.

scripts/formal.py calls it for each property that fails.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable

from toolchain import ToolError

# The period of the clock in the VCD files of kirimasim-formal. The values at 10 * n are those of sample n.
PERIOD = 10
VARIABLE = re.compile(r"\$var \w+ (\d+) (\S+) (\S+)(?: \[(\d+):(\d+)\])? \$end")
# The testbench of tools/replay.py, its clock and its instance of the block
BENCH, CLOCK, BLOCK = "kf_tb", "clock", "dut"
TABLE, VIEW, WAVES = "counterexample.txt", "view.sucl", "replay.vcd"


def read_vcd(text: str, top: str, samples: int) -> tuple[dict[str, int], list[dict[str, str]]]:
    """The width of each signal of the module, and its value in each sample."""
    head, found, body = text.partition("$enddefinitions $end")
    scope = re.search(rf"\$scope module {re.escape(top)} \$end(.*?)\$upscope \$end", head, re.DOTALL)
    if not found or scope is None:
        raise ToolError(f"the waveform has no module {top}")
    codes = {code: (name, int(width)) for width, code, name, *_ in VARIABLE.findall(scope[1])}
    widths = {name: width for name, width in codes.values() if name != "clk"}
    now: dict[str, str] = {}
    rows: list[dict[str, str]] = []
    time = 0

    def close(until: int) -> None:
        """Keep the present values for every sample before the time `until`."""
        while len(rows) < samples and len(rows) * PERIOD < until:
            rows.append(dict(now))
    for line in body.splitlines():
        if line.startswith("#"):
            time = int(line[1:])
            close(time)
        elif line[:1] in "01xz" and line[1:] in codes:
            name, _ = codes[line[1:]]
            now[name] = line[0]
        elif line.startswith("b"):
            value, _, code = line[1:].partition(" ")
            if code in codes:
                name, width = codes[code]
                now[name] = value.rjust(width, "0")
    close(time + PERIOD * samples)
    if any(set(row) < set(widths) for row in rows):
        raise ToolError("the waveform has a signal without a value")
    return widths, [{name: row[name] for name in widths} for row in rows]


def as_report(vcd: str, top: str, label: str, sample: int, inputs: set[str]) -> dict[str, Any]:
    """The counterexample in the form of a report of kirimasim-formal-native."""
    widths, rows = read_vcd(vcd, top, sample + 1)
    if not inputs - {"clk"} <= set(widths):
        raise ToolError(f"the waveform lacks {', '.join(sorted(inputs - {'clk'} - set(widths)))}")
    signals = {name: {"kind": "input" if name in inputs else "state", "width": width, "signed": False, "left": width - 1, "right": 0}
               for name, width in widths.items()}
    trace = [{name: int(value) if widths[name] == 1 else value for name, value in row.items()} for row in rows]
    return {"schema": "kirimasim-formal/1", "backend": "native", "top": top, "depth": max(sample + 1, 2), "signals": signals,
            "properties": [{"id": label, "kind": "assert", "status": "FAILED", "sample": sample, "trace": trace}]}


def replay(tool: Path, kirimasim: Path, report: Path, label: str, source: Path, out: Path) -> tuple[bool, str]:
    """Whether the property fails at the same sample in the simulation, and what the tool said."""
    data = json.loads(report.read_text(encoding="utf-8"))
    # kirimasim runs no design in which always_ff and a start value both write a memory. So the words of a memory are X until
    # the design writes them, and they are not compared. The registers are, and the property has to fail at the same sample.
    words = {name for name in data["signals"] if name.endswith("]")}
    if words:
        data["signals"] = {name: signal for name, signal in data["signals"].items() if name not in words}
        for entry in data["properties"]:
            if "trace" in entry:
                entry["trace"] = [{name: value for name, value in row.items() if name not in words} for row in entry["trace"]]
        report = out.with_name(out.name + "_registers.json")
        report.write_text(json.dumps(data), encoding="utf-8")
    states = [name for name, signal in data["signals"].items() if signal["kind"] == "state"]
    command = [sys.executable, str(tool / "tools/replay.py"), str(report), label, str(out), "--source", str(source), "--sim", str(kirimasim)]
    command += [word for name in states for word in ("--deposit", name)]
    try:
        done = subprocess.run(command, capture_output=True, text=True, errors="replace", timeout=300)
    except subprocess.TimeoutExpired:
        return False, "no answer within 300 s"
    said = (done.stdout if done.returncode == 0 else done.stderr).strip().splitlines()
    return done.returncode == 0, said[-1] if said else f"exit code {done.returncode}"


# What the simulation did ----------------------------------------------------------------------------------

@dataclass(frozen=True)
class Shown:
    """The counterexample of one property, for people."""
    label: str
    sample: int
    table: str
    place: Path                  # the directory with TABLE, VIEW and WAVES


def before_edges(vcd: str) -> tuple[list[int], dict[str, list[str]]]:
    """The time of each rising edge of the clock in ps, and the values of each signal of the block just before it."""
    head, _, body = vcd.partition("$enddefinitions $end")
    if not re.search(r"\$timescale\s+1\s*ps\s+\$end", head):
        raise ToolError("the waveform of the replay does not count in ps")
    names: dict[str, list[str]] = {}
    widths: dict[str, int] = {}
    scope: list[str] = []
    for line in head.splitlines():
        if line.startswith("$scope"):
            scope.append(line.split()[2])
        elif line.startswith("$upscope"):
            scope.pop()
        elif found := VARIABLE.match(line):
            width, code, name = int(found[1]), found[2], found[3]
            if scope[:2] == [BENCH, BLOCK] or (scope, name) == ([BENCH], CLOCK):
                names.setdefault(code, []).append(".".join([*scope[2:], name]) if len(scope) > 1 else "")
                widths[code] = width
    clock = next((code for code, called in names.items() if "" in called), None)
    if clock is None:
        raise ToolError("the waveform of the replay has no clock")
    now = {code: "x" * width for code, width in widths.items()}
    before, time, times, rows = dict(now), 0, [], []
    for line in body.splitlines():
        if line.startswith("#"):
            time, before = int(line[1:]), dict(now)
            continue
        value, code = line[1:].split() if line.startswith("b") else (line[:1], line[1:])
        if code in now and value and set(value) <= set("01xz"):
            now[code] = value.rjust(widths[code], value[0] if value[0] in "xz" else "0")
            if code == clock and value == "1" and before[clock] == "0":
                times.append(time)
                rows.append(before)
    return times, {name: [row[code] for row in rows] for code, called in names.items() for name in called if name}


def as_hex(value: str) -> str:
    """A value of the waveform in hexadecimal. A digit with an unknown bit is an x."""
    digits = [value[max(0, end - 4):end] for end in range(len(value), 0, -4)][::-1]
    text = "".join(f"{int(digit, 2):x}" if set(digit) <= {"0", "1"} else "x" for digit in digits)
    if "x" in text:
        return "x" if set(text) == {"x"} else text
    return text.lstrip("0") or "0"


def statement(design: str, label: str) -> tuple[int, str]:
    """The line and the text of the property with this label. The label may have the path of a generate block before it."""
    lines = design.splitlines()
    head = re.compile(rf"\s*{re.escape(label.rpartition('.')[2])}\s*:\s*(?:assert|cover)\b")
    for number, line in enumerate(lines):
        if head.match(line):
            rest = "\n".join(re.sub(r"//.*", "", text) for text in lines[number:number + 40])
            found = re.match(r'(?:"(?:\\.|[^"\\])*"|[^;"])*;', rest)
            return number + 1, " ".join((found[0] if found else line).split())
    return 0, ""


def choose(values: dict[str, list[str]], text: str, inputs: Iterable[str], states: Iterable[str]) -> list[tuple[str, list[str]]]:
    """The signals for the table in three groups: those that the property names, the other inputs, and the others.

    The others are the registers. In a report of kirimasim-formal they are all signals that are no input. A signal outside
    the property that never changes is left out when there is more than one sample, and one that is 0 when there is one."""
    named = re.sub(r'@\s*\([^)]*\)|"(?:\\.|[^"\\])*"', " ", text.partition(":")[2])
    first = list(dict.fromkeys(name for name in re.findall(r"(?<![\w$'.])[A-Za-z_]\w*", named) if name in values))
    groups = [("property", first)]
    for title, names in (("inputs", inputs), ("others", states)):
        groups.append((title, [name for name in names if name in values and name not in first
                               and (len(set(values[name])) > 1 or len(values[name]) == 1 and set(values[name][0]) != {"0"})]))
    return [(title, names) for title, names in groups if names]


def show(report: Path, label: str, place: Path) -> Shown:
    """Write TABLE and VIEW into the directory of a replay that confirmed the counterexample."""
    data = json.loads(report.read_text(encoding="utf-8"))
    sample = next(entry["sample"] for entry in data["properties"] if entry["id"] == label)
    times, values = before_edges((place / WAVES).read_text(encoding="utf-8"))
    if len(times) <= sample:
        raise ToolError(f"the waveform of the replay ends before sample {sample}")
    times, values = times[:sample + 1], {name: row[:sample + 1] for name, row in values.items()}
    kinds = {kind: [name for name, signal in data["signals"].items() if signal["kind"] == kind] for kind in ("input", "state")}
    line, text = statement((place / "design.sv").read_text(encoding="utf-8"), label)
    groups = choose(values, text, kinds["input"], kinds["state"])
    rows = [("sample", [str(number) for number in range(sample + 1)]), ("ns", [f"{time / 1000:g}" for time in times])]
    for title, names in groups:
        rows += [(title, []), *((f"  {name}", [as_hex(value) for value in values[name]]) for name in names)]
    left = max(len(name) for name, _ in rows)
    widths = [max(len(cells[number]) for _, cells in rows if cells) for number in range(sample + 1)]
    lines = [f"{label} breaks at sample {sample}: rising edge {sample + 1} of the clock, at {times[-1] / 1000:g} ns.",
             "Values are hexadecimal, read just before the edge."]
    if text:
        lines.append(f"design.sv:{line}: {text}")
    lines += ["", *("  ".join([name.ljust(left), *(cell.rjust(width) for cell, width in zip(cells, widths))]).rstrip() for name, cells in rows)]
    used = {name for _, names in groups for name in names}
    still = [f"{name} {as_hex(values[name][0])}" for name in [*kinds["input"], *kinds["state"]] if name in values and name not in used]
    unseen = [name for name in kinds["state"] if name not in values]
    table = "\n".join(lines)
    (place / TABLE).write_text("\n".join([table, *(["", "The same in every sample: " + ", ".join(still)] if still else []),
                                          *(["", "Not in the waveform: " + ", ".join(unseen)] if unseen else [])]) + "\n", encoding="utf-8")
    view = [f"# {label} breaks at sample {sample}. The cursor stands 1 ns before that edge. In this directory:", f"#   surfer -c {VIEW} ./{WAVES}",
            f"variable_add {BENCH}.{CLOCK}"]
    for title, names in groups:
        view += [f"divider_add {title}", *(f"variable_add {BENCH}.{BLOCK}.{name}" for name in names)]
    (place / VIEW).write_text("\n".join([*view, "zoom_fit", f"cursor_set {times[-1] - 1000}"]) + "\n", encoding="utf-8")
    return Shown(label, sample, table, place)
