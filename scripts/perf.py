# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""What a performance monitor measured in one run.

A testbench that gets +PERF_FILE=<file> may write a file of the schema kirimasim-uvm-template.perf/1: named values,
and the edges of clk at which each unit of work, a command or a packet, reached the stages that the file names. docs/manual/REFERENCE.md describes it.

sim.py hands the values on to kirimasim-regress as measurements.json. The limits stand in the item table, in the
column Measurements, and kirimasim-regress compares them. Nothing here knows a limit.
"""

from __future__ import annotations

import json
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from toolchain import ToolError

SCHEMA = "kirimasim-uvm-template.perf/1"
MEASUREMENTS_SCHEMA = "kirimasim-regress.measurements/1"
PERF_FILE, MEASUREMENTS_FILE = "perf.json", "measurements.json"
DECIMAL = re.compile(r"[0-9]+(\.[0-9]+)?")


@dataclass(frozen=True)
class Value:
    name: str
    unit: str
    value: str          # a decimal number, as the testbench wrote it


@dataclass(frozen=True)
class Performance:
    values: list[Value]
    stages: list[str]   # in their order. The first one is the start
    commands: list[dict[str, int]]


def read(path: Path) -> Performance:
    """The file of one run. Anything that does not have its form is an error, never a value that is left out."""
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        raise ToolError(f"{path.name} cannot be read: {error}") from error
    if not isinstance(data, dict) or data.get("schema") != SCHEMA:
        raise ToolError(f"{path.name}: the schema is not {SCHEMA}")
    values, stages, commands = data.get("values"), data.get("stages", []), data.get("commands", [])
    if not isinstance(values, list) or not values or not isinstance(commands, list):
        raise ToolError(f"{path.name}: it needs the lists values and commands, and at least one value")
    found = [_value(path, entry) for entry in values]
    names = [value.name for value in found]
    if len(set(names)) != len(names):
        raise ToolError(f"{path.name}: {next(name for name in names if names.count(name) > 1)} is there twice")
    if not isinstance(stages, list) or not all(isinstance(stage, str) and stage for stage in stages) or len(set(stages)) != len(stages):
        raise ToolError(f"{path.name}: stages is a list of different names")
    if commands and len(stages) < 2:
        raise ToolError(f"{path.name}: commands need the names of at least two stages")
    for entry in commands:
        if not isinstance(entry, dict) or any(type(number) is not int for number in entry.values()) or not set(stages) <= entry.keys():
            raise ToolError(f"{path.name}: a command needs whole numbers for {', '.join(stages)}")
    return Performance(found, stages, commands)


def _value(path: Path, entry: Any) -> Value:
    if not isinstance(entry, dict) or entry.keys() != {"name", "unit", "value"} or not all(isinstance(text, str) and text for text in entry.values()):
        raise ToolError(f"{path.name}: a value has a name, a unit and a value, each a text: {entry}")
    if not DECIMAL.fullmatch(entry["value"]):
        raise ToolError(f"{path.name}: {entry['name']} is {entry['value']}, not a decimal number")
    return Value(**entry)


def hand_over(out: Path) -> Performance | None:
    """Write measurements.json for kirimasim-regress. None when the testbench of the run measures nothing."""
    if not (out / PERF_FILE).is_file():
        return None
    found = read(out / PERF_FILE)
    data = {"schema": MEASUREMENTS_SCHEMA, "values": [{"name": value.name, "unit": value.unit, "value": value.value} for value in found.values]}
    (out / MEASUREMENTS_FILE).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    return found


def describe(found: Performance, most: int = 20) -> list[str]:
    """The values, and the stages of the first commands in cycles."""
    lines = [f"{value.name:<16} {value.value:>12} {value.unit}" for value in found.values]
    if found.commands:
        start, *stages = found.stages
        widths = [max(len(stage), 6) for stage in stages]
        lines += ["", f"The cycles of each command, from {start}:", "command" + "".join(f"  {stage:>{width}}" for stage, width in zip(stages, widths))]
        for number, entry in enumerate(found.commands[:most]):
            cells = [str(entry[stage] - entry[start]) if entry[stage] else "-" for stage in stages]
            lines.append(f"{number:>7}" + "".join(f"  {cell:>{width}}" for cell, width in zip(cells, widths)))
    if len(found.commands) > most:
        lines.append(f"{len(found.commands) - most} more in the file")
    return lines
