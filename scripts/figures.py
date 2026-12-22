# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Compare the figures of a report with the files that they come from (section 2.1 of docs/PLAN.md).

An assistant or a person writes the report, in Markdown or in Word, and beside it a list of its figures in TOML:

    schema = "kirimasim-uvm-template.figures/1"

    [[figure]]
    text = "114 of 117 items pass"           # the words of the report around the figure
    value = "114"                            # the figure as it stands there
    source = "regression"                    # the name of a file, given with --source
    at = "count(items, pass)"                # the place in it

    [[plain]]
    text = "the limits of section 7.2"       # a number that is no result, for a person to read
    why = "a section of the specification"

A place is a path such as `simulations.runs`, `progress[-1].items_passed` or `coverage.cmd_dma.line[0]`. `schedule[T-49]`
is the entry of a list with this `id`. `count(path)` is the length of a list or a table, `count(path, value)` the entries with this value, and `share(path)` the percentage
of a pair of points reached and all points, cut off after one decimal as in coverage.md. Every number of the report has
to stand in one of the two lists. Code, and numbers inside a name such as C-01 or cmd_dma_4sq, are left out. A date may
stand in the first list, and is given to a person to read when it does not.
"""

from __future__ import annotations

import json
import re
import tomllib
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import cov_report
import vplan
from toolchain import ToolError

SCHEMA = "kirimasim-uvm-template.figures/1"
NUMBER = re.compile(r"(?<![A-Za-z0-9_.,#/-])\d+(?:[.,]\d+)*(?![A-Za-z0-9_/]|-[A-Za-z0-9]|[.,]\d)")     # Japanese may follow without a space
DATE = re.compile(r"\b\d{4}-\d{2}-\d{2}\b|\d{4} ?年 ?\d{1,2} ?月 ?\d{1,2} ?日")
CODE = re.compile(r"(`+)(?!`).*?(?<!`)\1(?!`)")
STEP = re.compile(r"\.?([^.\[\]]+)|\[(-?\d+)\]|\[([^\[\]]+)\]")
CALL = re.compile(r"(count|share)\((.*)\)")


@dataclass(frozen=True)
class Result:
    problems: list[str]
    checked: int           # figures that are those of their source
    plain: list[str]       # numbers that are no result, for a person


def read_report(path: Path) -> list[str]:
    """The texts of a report, a paragraph, a row or a line each."""
    if not path.is_file():
        raise ToolError(f"there is no report {path}")
    if path.suffix == ".docx":
        report = vplan.extract(path.resolve())
        return [*(section.title for section in report.sections), *(item.text for item in report.items)]
    lines, fenced = [], False
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.lstrip().startswith("```"):
            fenced = not fenced
        elif not fenced and not re.match(r"^\|(\s*:?-+:?\s*\|)+\s*$", line):
            lines.append(line)
    return lines


def read_source(path: Path) -> Any:
    try:
        text = path.read_text(encoding="utf-8")
        return tomllib.loads(text) if path.suffix == ".toml" else json.loads(text)
    except (OSError, ValueError) as error:
        raise ToolError(f"{path.name}: {error}") from error


def look_up(data: Any, at: str) -> str:
    """The value at a place, as a text."""
    if call := CALL.fullmatch(at.strip()):
        path, _, wanted = call[2].partition(",")
        value = _follow(data, path.strip())
        if call[1] == "share":
            if not (isinstance(value, list) and len(value) == 2 and all(isinstance(part, int) for part in value)):
                raise ToolError(f"{path} is no pair of points reached and all points")
            return cov_report.share(*value).split(" (")[0]
        if not isinstance(value, (list, dict)):
            raise ToolError(f"{path} is neither a list nor a table")
        entries = list(value.values()) if isinstance(value, dict) else value
        return str(sum(str(entry) == wanted.strip() for entry in entries) if wanted else len(entries))
    value = _follow(data, at.strip())
    if isinstance(value, (list, dict)):
        raise ToolError(f"{at} is a list or a table. Name one value of it")
    return str(value)


def _follow(data: Any, path: str) -> Any:
    place = 0
    for step in STEP.finditer(path):
        if step.start() != place:
            break
        place = step.end()
        try:
            if step[3] is not None:
                data = next(entry for entry in data if entry["id"] == step[3])
            else:
                data = data[int(step[2])] if step[2] is not None else data[step[1]]
        except (KeyError, IndexError, TypeError, StopIteration) as error:
            raise ToolError(f"there is no {path}") from error
    if place != len(path) or not path:
        raise ToolError(f"{path!r} is no path")
    return data


def _same(value: str, found: str) -> bool:
    """A figure is the whole value of the source, or a whole word of it, as 0.7.1 in `0.7.1 e7a1e0c8ec14`."""
    plain = value.replace(" ", "").replace(",", "").rstrip("%")
    return any(plain == word.rstrip("%;,") for word in [found.replace(" ", ""), *found.split()])


def check(lines: list[str], listed: dict[str, Any], sources: dict[str, Any]) -> Result:
    if listed.get("schema") != SCHEMA:
        raise ToolError(f"the schema of the figures is {listed.get('schema')!r}, not {SCHEMA!r}")
    text = "\n".join(lines)
    problems, checked = [], 0
    dates = {(match.start(), match.end()) for match in DATE.finditer(text)}
    numbers = {(match.start(), match.end()) for match in NUMBER.finditer(CODE.sub(lambda code: "`" * len(code[0]), DATE.sub(lambda date: "x" * len(date[0]), text)))}
    covered: set[tuple[int, int]] = set()

    def places(around: str, part: str) -> set[tuple[int, int]]:
        """Where `part` stands in the report inside the words `around`."""
        return {(begin + inner.start(), begin + inner.end()) for begin in [match.start() for match in re.finditer(re.escape(around), text)]
                for inner in re.finditer(rf"(?<![\d.,]){re.escape(part)}(?![\d]|[.,]\d)", around)}

    for entry in listed.get("figure", []):
        around, value, source, at = (str(entry.get(key, "")) for key in ("text", "value", "source", "at"))
        name = f"{value!r} in {around!r}"
        digits = DATE.search(value) or NUMBER.search(value)
        found = places(around, digits[0]) if around and digits else set()
        if not found:
            problems.append(f"{name}: the report has no such figure")
        elif source not in sources:
            problems.append(f"{name}: there is no source {source!r}")
        else:
            covered |= found
            try:
                wanted = look_up(sources[source], at)
            except ToolError as error:
                problems.append(f"{name}: {source}: {error}")
                continue
            if _same(value, wanted):
                checked += 1
            else:
                problems.append(f"{name}: {source}, {at} is {wanted}")
    plain = []
    for entry in listed.get("plain", []):
        around, why = str(entry.get("text", "")), str(entry.get("why", ""))
        found = {place for match in NUMBER.finditer(around) for place in places(around, match[0])}
        if not found:
            problems.append(f"{around!r}: the report has no such text with a number")
        elif not why:
            problems.append(f"{around!r}: why is this no result?")
        else:
            covered |= found
            plain.append(f"{around} ({why})")
    for begin, end in sorted(numbers - covered):
        line = text[text.rfind("\n", 0, begin) + 1:(text + "\n").find("\n", end)]
        problems.append(f"{text[begin:end]!r} in {line.strip()[:120]!r} is in neither list")
    plain += [f"{text[begin:end]} (a date that is not compared)" for begin, end in sorted(dates - covered)]
    return Result(problems, checked, list(dict.fromkeys(plain)))
