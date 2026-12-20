# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Replay a counterexample of a formal checker in a four-state simulation with kirimasim.

The work is done by tools/replay.py of kirimasim-formal-native: it drives the block with the inputs of the
counterexample, and confirms that the same property fails at the same sample. This module adds what that tool
lacks for the blocks here (docs/notes/m6-formal.md):

* a counterexample of kirimasim-formal comes as a VCD file, which is turned into a report of the form that the tool reads;
* the registers get the start values of the counterexample, as a checker starts from any state. Memories get none.

scripts/formal.py calls it for each property that fails.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from pathlib import Path
from typing import Any

from toolchain import ToolError

# The period of the clock in the VCD files of kirimasim-formal. The values at 10 * n are those of sample n.
PERIOD = 10
VARIABLE = re.compile(r"\$var \w+ (\d+) (\S+) (\S+)(?: \[(\d+):(\d+)\])? \$end")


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
