# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The checks of the verification plan workbook (section 5.2 of docs/PLAN.md).

They find a block or an item that no task covers, a schedule that contradicts itself, an owner with too
much work, and versions that are not the current ones. They cannot tell whether an estimate is right or a
method is enough: a person decides that.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import date
from typing import Any, Iterable

import plan
from items import Row, split_list
from items_check import DATE, Report

IDS = {"criteria": re.compile(r"C-\d{2,}"), "risks": re.compile(r"R-\d{2,}"), "schedule": re.compile(r"T-\d{2,}")}
NEEDED = {"strategy": ("methods", "reason", "limits", "owner"), "criteria": ("criterion", "measure", "target", "source"),
          "risks": ("risk", "mitigation", "owner"), "schedule": ("task", "owner")}
TOLERANCE = 1e-6  # of a sum of person-days


@dataclass
class Task:
    row: Row
    name: str
    start: int
    end: int
    effort: float
    depends: list[str]


def check(book: plan.Plan, blocks: Iterable[str], item_ids: Iterable[str], lock: dict[str, Any], signoff: bool = False) -> Report:
    """Every check that needs the plan, the block list, the IDs of the items in scope and tools.lock.json alone."""
    report = Report(list(book.problems))
    blocks, item_ids = list(blocks), list(item_ids)
    _overview(book, report)
    for sheet in plan.REVIEWED_SHEETS:
        _rows(book, sheet, report, signoff)
    _strategy(book, blocks, report)
    _environment(book, lock, report)
    tasks = _tasks(book, report)
    _order(tasks, report)
    _covers(tasks, blocks, item_ids, report)
    _signoff_week(book, tasks, report)
    _load(book, tasks, report)
    _progress(book, report)
    for row in book.rows["drafting"]:
        for key in ("date", "assistant", "run_by"):
            if not row.get(key):
                report.error(row.at(key), "the cell is empty")
    return report


def _overview(book: plan.Plan, report: Report) -> None:
    for name in plan.OVERVIEW:
        if name != "first_week" and not book.about.get(name):
            report.error("overview", f"{name} is empty")
    first = book.about.get("first_week", "")
    if first:
        try:
            monday = date.fromisoformat(first).weekday() == 0
        except ValueError:
            report.error("overview", f"first_week is {first!r}, not a date such as 2026-12-21")
        else:
            if not monday:
                report.error("overview", f"first_week {first} is not a Monday")


def _rows(book: plan.Plan, sheet: str, report: Report, signoff: bool) -> None:
    """What every row that a person decides needs: its ID, its texts, the values of its lists and its review."""
    seen: set[str] = set()
    key = "name" if sheet == "strategy" else "id"
    columns = {column.key: column for column in plan.SHEETS[sheet]}
    open_rows = 0
    for row in book.rows[sheet]:
        name = row.get(key)
        if not name:
            report.error(row.at(key), f"{columns[key].en} is empty")
        elif sheet in IDS and not IDS[sheet].fullmatch(name):
            report.error(row.at(key), f"{name!r} is not an ID such as {IDS[sheet].pattern[0]}-01")
        elif name.casefold() in seen:
            report.error(row.at(key), f"{name} is there twice")
        seen.add(name.casefold())
        for needed in NEEDED[sheet]:
            if not row.get(needed):
                report.error(row.at(needed), f"{columns[needed].en} is empty")
        for column in columns.values():
            value = row.get(column.key)
            if column.values and value not in column.values and not (not value and column.key in NEEDED[sheet]):
                report.error(row.at(column.key), f"{value!r} is not one of {', '.join(column.values)}" if value else f"{column.en} is empty")
        if not row.get("drafted_by"):
            report.error(row.at("drafted_by"), "Drafted by is empty")
        reviewed = bool(row.get("reviewed_by") and row.get("review_date"))
        if bool(row.get("reviewed_by")) != bool(row.get("review_date")) or (row.get("status") == "reviewed" and not reviewed):
            report.error(row.at("reviewed_by"), "a review needs both Reviewed by and Review date")
        if row.get("review_date") and not DATE.fullmatch(row.get("review_date")):
            report.error(row.at("review_date"), f"{row.get('review_date')!r} is not a date such as 2026-12-19")
        if not reviewed or row.get("status") in ("draft", "changed"):
            open_rows += 1
            if signoff:
                report.error(row.at("reviewed_by"), f"{name} is not reviewed")
    rows = len(book.rows[sheet])
    if not rows:
        report.error(sheet, "the sheet has no row")
    report.summary.append(f"{sheet}: {rows} rows, {rows - open_rows} reviewed")


def _strategy(book: plan.Plan, blocks: list[str], report: Report) -> None:
    present = {row.get("name") for row in book.rows["strategy"]}
    for block in blocks:
        if block not in present:
            report.error("strategy", f"the block {block} of blocks.toml has no row")
    followed = 0
    for row in book.rows["strategy"]:
        methods = split_list(row.get("methods"))
        if not methods:
            continue  # named above
        for method in methods:
            if method not in plan.METHODS:
                report.error(row.at("methods"), f"{method!r} is not one of {', '.join(plan.METHODS)}")
        drafted = [candidate.partition(" (")[0] for candidate in split_list(row.get("candidates"))]
        left = [method for method in drafted if method not in methods]
        added = [method for method in methods if method not in drafted]
        followed += not left and not added
        if row.get("name") in blocks and (left or added):  # For a person to look at. It is no fault.
            parts = [f"not followed: {', '.join(left)}"] if left else []
            parts += [f"no candidate: {', '.join(added)}"] if added else []
            report.summary.append(f"{row.at('methods')}: {row.get('name')} differs from the assessment: {'; '.join(parts)}")
    report.summary.append(f"strategy: {followed} of {len(book.rows['strategy'])} rows have exactly the methods of the assessment")


def _environment(book: plan.Plan, lock: dict[str, Any], report: Report) -> None:
    present = {row.get("name"): row for row in book.rows["environment"]}
    for wanted in plan.tool_rows(lock):
        row = present.pop(wanted["name"], None)
        if row is None:
            report.error("environment", f"{wanted['name']} of tools.lock.json has no row. Run dv.py vplan sources")
        elif row.get("version") != wanted["version"]:
            report.error(row.at("version"), f"{wanted['name']} is {row.get('version') or 'empty'}, and tools.lock.json has {wanted['version']}. Run dv.py vplan sources")
    for name, row in present.items():
        report.error(row.at("name"), f"tools.lock.json has no {name}")


def _tasks(book: plan.Plan, report: Report) -> list[Task]:
    """The tasks whose weeks and effort can be read."""
    tasks = []
    for row in book.rows["schedule"]:
        start, end = plan.week_number(row.get("start")), plan.week_number(row.get("end"))
        effort = plan.number_of(row.get("effort"))
        for key, value in (("start", start), ("end", end)):
            if value is None:
                report.error(row.at(key), f"{row.get(key)!r} is not the number of a week")
            elif value > plan.WEEKS:
                report.error(row.at(key), f"the sheet has {plan.WEEKS} weeks")
        if effort is None:
            report.error(row.at("effort"), f"{row.get('effort')!r} is not a number of person-days")
        elif effort and not row.get("basis"):
            report.error(row.at("basis"), "an estimate needs its basis")
        if row.get("owner") and row.get("owner") not in book.days:
            report.error(row.at("owner"), f"the sheet team has no {row.get('owner')}")
        if start is None or end is None or effort is None:
            continue
        if end < start:
            report.error(row.at("end"), f"{row.get('id')} ends in W{end}, before it starts in W{start}")
            continue
        if not effort and start != end:
            report.error(row.at("effort"), f"{row.get('id')} has the effort 0, so it is a milestone: one week alone")
        tasks.append(Task(row, row.get("id"), start, end, effort, split_list(row.get("depends"))))
    return tasks


def _order(tasks: list[Task], report: Report) -> None:
    by_name = {task.name: task for task in tasks}
    for task in tasks:
        for name in task.depends:
            before = by_name.get(name)
            if before is None:
                report.error(task.row.at("depends"), f"there is no task {name}")
            elif task.start < before.end:
                report.error(task.row.at("start"), f"{task.name} starts in W{task.start}, and {name}, on which it depends, ends in W{before.end}")
    # What is left when the tasks without an open dependency are taken away again and again stands in a cycle or behind one.
    left = {task.name: {name for name in task.depends if name in by_name} for task in tasks}
    while True:
        free = [name for name, needs in left.items() if not needs & left.keys()]
        if not free:
            break
        for name in free:
            del left[name]
    if left:
        report.error("schedule", f"dependencies form a cycle among {', '.join(left)}")


def _covers(tasks: list[Task], blocks: list[str], item_ids: list[str], report: Report) -> None:
    covered: set[str] = set()
    for task in tasks:
        for name in split_list(task.row.get("covers")):
            if name.endswith("-*"):
                fitting = {item for item in item_ids if item.startswith(name[:-1])}
            else:
                fitting = {known for known in (*blocks, *item_ids) if known == name}
            if not fitting:
                report.error(task.row.at("covers"), f"{name} is no block, no item and no area of items")
            covered |= fitting
    for kind, names in (("block", blocks), ("item", item_ids)):
        left = [name for name in names if name not in covered]
        for name in left if tasks else []:  # An empty schedule is one error, named above.
            report.error("schedule", f"no task covers the {kind} {name}")
        report.summary.append(f"schedule: {len(names) - len(left)} of {len(names)} {kind}s covered")


def _signoff_week(book: plan.Plan, tasks: list[Task], report: Report) -> None:
    text = book.about.get("signoff_week", "")
    if not text:
        return
    week = plan.week_number(text)
    if week is None:
        report.error("overview", f"signoff_week is {text!r}, not the number of a week")
        return
    for task in tasks:
        if task.end > week:
            report.error(task.row.at("end"), f"{task.name} ends in W{task.end}, after the sign-off in W{week}")
    if not any(not task.effort and task.end == week for task in tasks):
        report.error("schedule", f"no milestone stands in W{week}, the week of the sign-off")


def _load(book: plan.Plan, tasks: list[Task], report: Report) -> None:
    """The effort of a task spreads evenly over its weeks. The sum of an owner is compared with the sheet team."""
    load: dict[tuple[str, int], dict[str, float]] = {}
    for task in tasks:
        for week in range(task.start, task.end + 1):
            if task.effort:
                load.setdefault((task.row.get("owner"), week), {})[task.name] = task.effort / (task.end - task.start + 1)
    for (owner, week), parts in sorted(load.items()):
        if owner not in book.days:
            continue  # named above
        days = book.days[owner].get(week, 0.0)
        if sum(parts.values()) > days + TOLERANCE:
            report.warning("schedule", f"{owner} has {sum(parts.values()):.1f} person-days of work in W{week} and {days:g} to give: {', '.join(parts)}")
    effort = sum(task.effort for task in tasks)
    given = sum(sum(days.values()) for days in book.days.values())
    report.summary.append(f"schedule: {len(tasks)} tasks, {effort:g} person-days of work, {given:g} in the sheet team")


def _progress(book: plan.Plan, report: Report) -> None:
    """The snapshots are written by a script, and a person may correct them. An empty cell was not measured."""
    for row in book.rows["progress"]:
        if not DATE.fullmatch(row.get("date")):
            report.error(row.at("date"), f"{row.get('date')!r} is not a date such as 2026-12-19")
        counts = {key: row.get(key) for key in ("planned", "tested", "passed", "questions", "failures") if row.get(key)}
        for key, text in counts.items():
            if not (text.isascii() and text.isdigit()):
                report.error(row.at(key), f"{text!r} is not a count")
                break
        else:
            for key in ("tested", "passed"):
                if key in counts and "planned" in counts and int(counts[key]) > int(counts["planned"]):
                    report.error(row.at(key), f"{counts[key]} is more than the {counts['planned']} items planned")
