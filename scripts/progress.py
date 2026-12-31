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

import cov_report
import plan
from toolchain import ToolError

REGRESSION = "kirimasim-regress.regression/1"
COVERAGE = "kirimasim.coverage/1"
SUMMARY = cov_report.SCHEMA
FAILED = ("fail", "known failure", "error", "timeout")
MOST_ROWS = 20000


@dataclass
class Regression:
    day: date
    partial: bool
    items: dict[str, str]
    failed_tests: int
    unselected: frozenset[str] = frozenset()     # the tests of the plan that it was not asked to run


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
    tests = {str(test): str(result) for _, test, result in workbook["tests"].iter_rows(max_col=3, values_only=True) if test is not None}
    end, partial = workbook["summary"]["A1"].value, workbook["summary"]["A2"].value
    if not items or not isinstance(end, str):
        raise ToolError("the report of kirimasim-regress has no item or no date")
    return Regression(date.fromisoformat(end[:10]), bool(partial), items, sum(result in FAILED for result in tests.values()),
                      frozenset(test for test, result in tests.items() if result == "not selected"))


def combine(parts: list[Regression]) -> Regression:
    """One regression out of several that ran different tests of the same plan.

    An item fails when it fails in one of them. It passes when it passes in one and fails in none: a test that a
    regression did not select says nothing about its item.
    """
    items: dict[str, str] = {}
    for part in parts:
        for item, result in part.items.items():
            before = items.get(item, "not selected")
            if before in ("not selected", "not run") or result in FAILED:
                items[item] = result
    left = frozenset.intersection(*(part.unselected for part in parts))
    return Regression(max(part.day for part in parts), bool(left), items, sum(part.failed_tests for part in parts), left)


def read_coverage(path: Path) -> dict[str, str]:
    """The cells Functional coverage and Code coverage of a coverage file of kirimasim.

    Functional: the bins that reached their threshold, of all contributing bins. Code: the points with a count, of all
    points, for each kind. What the file does not hold is absent.
    """
    data = _read(path)
    if data["schema"] == SUMMARY:
        return _from_summary(data)
    found = {}
    bins = list(cov_report.counted_bins(data))
    if bins:
        found["functional"] = _share(sum(point["hits"] >= point["at_least"] for point in bins), len(bins))
    if "code" in data:
        points = data["code"]["points"]
        kinds = {kind: [point["count"] > 0 for point in points if point["kind"] == kind] for kind in data["code"]["kinds"]}
        found["code"] = "; ".join(f"{kind} {_share(sum(hits), len(hits))}" for kind, hits in kinds.items() if hits)
    return {key: text for key, text in found.items() if text}


def _from_summary(data: dict[str, Any]) -> dict[str, str]:
    """The first build of tb/sim.toml with runs, and of its code the design alone, without the checkers."""
    if not data["builds"]:
        return {}
    build = next(iter(data["builds"].values()))
    bins = [(group["hit"], group["bins"]) for group in build["groups"].values()]
    found = {"functional": _share(sum(hit for hit, _ in bins), sum(whole for _, whole in bins))} if bins else {}
    code = build["code"]["design"]
    return found | ({"code": "; ".join(f"{kind} {_share(*count)}" for kind, count in code.items())} if code else {})


def _share(part: int, whole: int) -> str:
    """Rounded down, so that 100.0 % means every one."""
    return f"{part * 1000 // whole / 10:.1f} %"


def _read(path: Path) -> dict[str, Any]:
    """Either the summary of scripts/cov_report.py or a coverage file of kirimasim."""
    try:
        return _json(path, SUMMARY)
    except ToolError:
        return _json(path, COVERAGE)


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
