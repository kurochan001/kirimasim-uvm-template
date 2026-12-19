# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""One row of the sheet progress from a saved regression and a merged coverage file (section 5.2 of docs/PLAN.md).

The verdict of each item is that of kirimasim-regress: its command `report` checks the saved files and
writes the verdicts into a workbook of this module. A value that nothing measured stays empty.
"""

from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import date
from pathlib import Path
from typing import Any, Iterable

import plan
from toolchain import ToolError

REGRESSION = "kirimasim-regress.regression/1"
COVERAGE = "kirimasim.coverage/1"
FAILED = ("fail", "known failure", "error", "timeout")
MOST_ROWS = 20000


@dataclass
class Regression:
    day: date
    partial: bool
    items: dict[str, str]
    failed_tests: int


def write_request(directory: Path) -> tuple[Path, Path]:
    """An empty workbook and the map that tells kirimasim-regress where to write its verdicts."""
    from openpyxl import Workbook
    workbook = Workbook()
    workbook.active.title = "items"
    workbook.create_sheet("tests")
    workbook.create_sheet("summary")
    template, mapping = directory / "template.xlsx", directory / "map.toml"
    workbook.save(template)
    mapping.write_text(f'''schema = "kirimasim-regress.report-map/1"
[tables.items]
sheet = "items"
start = "A1"
max_rows = {MOST_ROWS}
columns = {{ item = "A", result = "B" }}
[tables.tests]
sheet = "tests"
start = "A1"
max_rows = {MOST_ROWS}
columns = {{ item = "A", test = "B", result = "C" }}
[summary]
end = {{ sheet = "summary", cell = "A1" }}
partial = {{ sheet = "summary", cell = "A2" }}
''', encoding="utf-8")
    return template, mapping


def read_regression(directory: Path, report: Path) -> Regression:
    """What kirimasim-regress wrote into the workbook of write_request, for a regression that finished."""
    from openpyxl import load_workbook
    if _json(directory / "regression.json", REGRESSION).get("finished") is not True:
        raise ToolError(f"{directory.name}: the regression did not finish")
    workbook = load_workbook(report, data_only=True)
    items = {str(item): str(result) for item, result in workbook["items"].iter_rows(max_col=2, values_only=True) if item is not None}
    results = [result for _, test, result in workbook["tests"].iter_rows(max_col=3, values_only=True) if test is not None]
    end, partial = workbook["summary"]["A1"].value, workbook["summary"]["A2"].value
    if not items or not isinstance(end, str):
        raise ToolError("the report of kirimasim-regress has no item or no date")
    return Regression(date.fromisoformat(end[:10]), bool(partial), items, sum(result in FAILED for result in results))


def read_coverage(path: Path) -> dict[str, str]:
    """The cells Functional coverage and Code coverage of a coverage file of kirimasim.

    Functional: the bins that reached their threshold, of all bins. Code: the points with a count, of all
    points, for each kind. What the file does not hold is absent.
    """
    data = _json(path, COVERAGE)
    found = {}
    bins = data["points"]
    if bins:
        found["functional"] = _share(sum(point["hits"] >= point["at_least"] for point in bins), len(bins))
    if "code" in data:
        points = data["code"]["points"]
        kinds = {kind: [point["count"] > 0 for point in points if point["kind"] == kind] for kind in data["code"]["kinds"]}
        found["code"] = "; ".join(f"{kind} {_share(sum(hits), len(hits))}" for kind, hits in kinds.items() if hits)
    return {key: text for key, text in found.items() if text}


def _share(part: int, whole: int) -> str:
    """Rounded down, so that 100.0 % means every one."""
    return f"{part * 1000 // whole / 10:.1f} %"


def _json(path: Path, schema: str) -> dict[str, Any]:
    if not path.is_file():
        raise ToolError(f"there is no {path}")
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except ValueError as error:
        raise ToolError(f"{path.name}: {error}") from error
    if not isinstance(data, dict) or data.get("schema") != schema:
        raise ToolError(f"{path.name}: the schema is not {schema}")
    return data


def snapshot(book: plan.Plan, run: str, regression: Regression, items: Iterable[tuple[str, bool]], open_questions: int,
             coverage: dict[str, str], week: int | None = None) -> tuple[dict[str, Any], list[str]]:
    """The row for a regression, and remarks for the person. `items` has each item in scope and whether it names a test."""
    name = f"{run} (partial)" if regression.partial else run
    if any(row.get("run") in (run, f"{run} (partial)") for row in book.rows["progress"]):
        raise ToolError(f"{book.path.name}: the sheet progress has the run {run} already")
    tested = dict(items)
    first = book.about.get("first_week", "")
    if week is None and first:
        try:
            week = (regression.day - date.fromisoformat(first)).days // 7 + 1
        except ValueError as error:
            raise ToolError(f"{book.path.name}: first_week is {first!r}, not a date") from error
    row = {"date": regression.day.isoformat(), "week": week if week and week > 0 else None, "run": name, "planned": len(tested), "tested": sum(tested.values()),
           "passed": sum(regression.items.get(item) == "pass" for item in tested), "questions": open_questions,
           "failures": regression.failed_tests, **coverage}
    remarks = [f"{item} is in the regression and not in the item table, or out of scope" for item in regression.items if item not in tested]
    remarks += [f"no {what}: the cell stays empty" for key, what in (("week", "week"), ("functional", "functional coverage"), ("code", "code coverage")) if not row.get(key)]
    return row, remarks
