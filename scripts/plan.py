# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The verification plan and its schedule in Excel (section 5.2 of docs/PLAN.md): the layout and the empty workbook.

items.py reads and writes the workbook, as it does the item table. plan_check.py has the checks.

In the sheets schedule and team the weeks W1, W2 and so on stand to the right of the Excel table. In
schedule they hold no value: conditional formatting draws a bar from the start week and the end week. In
team they hold person-days. The dates beside the schedule are formulas, which no script reads: a script
gets no value from them until Excel has saved the file. The chart of the sheet progress ends at the last
snapshot, because empty rows would take up its width. Plan.save sees to it.
"""

from __future__ import annotations

import re
from pathlib import Path
from typing import Any

import items
from items import Column
from toolchain import ToolError

WEEKS = 52
LAST_BAR_ROW = 400  # The bars and the dates reach this row.
METHODS = ("simulation", "assertion", "covergroup", "formal property", "equivalence", "UNR", "review")
MEASURES = ("regression", "functional coverage", "code coverage", "UNR", "formal", "mutants", "review", "questions", "manual")
LEVELS = ("low", "medium", "high")
RISK_STATES = ("open", "accepted", "closed")
TASK_STATES = ("planned", "in progress", "late", "done")
COLOURS = {"done": "A6A6A6", "late": "E06666", "in progress": "3D85C6", "planned": "9FC5E8"}
DATES = (("Start date", "開始日"), ("End date", "終了日"))
CHART = ("Items planned, with a test and passed", "項目の数：計画、テストあり、合格")

_REVIEW = (items._DRAFTED, items._REVIEWED, items._DATE)
_OWNER = Column("owner", "Owner", "担当", 22)

SHEETS: dict[str, tuple[Column, ...]] = {
    "guide": items.SHEETS["guide"],
    "overview": items.SHEETS["about"],
    "strategy": (Column("name", "Block or feature", "ブロックまたは機能", 24), Column("methods", "Methods", "手段", 26),
                 Column("candidates", "Candidates", "候補", 26), Column("open", "Open facts", "足りない事実", 26),
                 Column("reason", "Reason", "理由", 56), Column("limits", "Limits", "限界", 46), _OWNER, items._STATUS, *_REVIEW),
    "criteria": (Column("id", "ID", "ID", 8), Column("criterion", "Criterion", "基準", 50), Column("measure", "Measure", "測るもの", 20, MEASURES),
                 Column("target", "Target", "目標", 18), Column("source", "Source", "出所", 34), items._STATUS, *_REVIEW),
    "risks": (Column("id", "ID", "ID", 8), Column("risk", "Risk", "リスク", 46), Column("impact", "Impact", "影響", 10, LEVELS),
              Column("likelihood", "Likelihood", "起こりやすさ", 12, LEVELS), Column("mitigation", "Mitigation", "対策", 50), _OWNER,
              Column("status", "Status", "状態", 12, RISK_STATES), *_REVIEW),
    "environment": (Column("name", "Name", "名前", 26), Column("version", "Version", "版", 46), Column("role", "Role", "役割", 44)),
    "team": (Column("owner", "Owner", "担当", 26), items._NOTES),
    "schedule": (Column("id", "ID", "ID", 8), Column("task", "Task", "作業", 40), Column("covers", "Covers", "対象", 26),
                 Column("depends", "Depends on", "先に終わる作業", 14), Column("effort", "Effort", "工数", 8),
                 Column("basis", "Basis", "見積もりの根拠", 34), _OWNER, Column("start", "Start week", "開始週", 8),
                 Column("end", "End week", "終了週", 8), Column("status", "Status", "状態", 12, TASK_STATES), *_REVIEW),
    "progress": (Column("date", "Date", "日付", 12), Column("week", "Week", "週", 8), Column("run", "Run", "実行", 26),
                 Column("planned", "Items planned", "計画した項目", 12), Column("tested", "Items with a test", "テストのある項目", 12),
                 Column("passed", "Items passed", "合格した項目", 12), Column("functional", "Functional coverage", "機能カバレッジ", 12),
                 Column("code", "Code coverage", "コードカバレッジ", 12), Column("questions", "Open questions", "未回答の質問", 12),
                 Column("failures", "Open failures", "未解決の失敗", 12)),
    "drafting": items.SHEETS["drafting"],
}
REVIEWED_SHEETS = ("strategy", "criteria", "risks", "schedule")
# The fields of the sheet overview. The first three sources are written by dv.py vplan sources.
OVERVIEW = ("name", "version", "source.spec", "source.spec_sha256", "source.items", "source.items_sha256",
            "scope.in", "scope.out", "first_week", "signoff_week")

# sheet, key of the column or a text of its own, English, Japanese
GUIDE: tuple[tuple[str, str, str, str], ...] = (
    ("overview", "field", "name: the design. version: the version of this plan, such as 0.1. source.*: the specification and the item table, written by dv.py vplan sources. scope.in and scope.out: what is verified and what is not, with the reason. first_week: the Monday of W1, such as 2026-12-21, or empty. signoff_week: the number of a week",
     "name：設計の名前。version：この計画の版。例：0.1。source.*：仕様書と検証項目表。dv.py vplan sources が書く。scope.in と scope.out：検証するものと、しないもの、その理由。first_week：W1 の月曜日。例：2026-12-21。空でもよい。signoff_week：週の番号"),
    ("strategy", "name", "The name of a block in docs/strategy/blocks.toml, each once, or a feature in words",
     "docs/strategy/blocks.toml のブロックの名前を 1 回ずつ。または、機能を言葉で"),
    ("strategy", "methods", "One or more of: " + ", ".join(METHODS) + ". Separated by ;", "次の 1 つ以上を ; で区切る：" + "、".join(METHODS)),
    ("strategy", "candidates", "What dv.py assess drafted, with the rule. dv.py vplan assess writes it", "dv.py assess の下書き。規則の名前が付く。dv.py vplan assess が書く"),
    ("strategy", "open", "The facts that the assessment lacked. dv.py vplan assess writes it", "評価に足りなかった事実。dv.py vplan assess が書く"),
    ("strategy", "reason", "Why these methods, and why a candidate was not followed", "これらの手段を選んだ理由と、採らなかった候補があればその理由"),
    ("strategy", "limits", "What the methods do not show, such as the depth of a bounded check", "これらの手段では分からないこと。例：深さを限った検査の深さ"),
    ("strategy", "status", "One of: " + ", ".join(items.STATUSES) + ". A draft writes draft", "次のどれか：" + "、".join(items.STATUSES) + "。下書きでは draft"),
    ("strategy", "reviewed_by", "Empty in a draft, as Review date, on every sheet. The role of the person who approved the row", "下書きでは、レビュー日とともに、どのシートでも空。行を承認した人の役割"),
    ("criteria", "id", "C-01, C-02 and so on", "C-01、C-02 のように"),
    ("criteria", "measure", "One of: " + ", ".join(MEASURES) + ". manual when no tool reports it. An equivalence counts as formal", "次のどれか：" + "、".join(MEASURES) + "。ツールが報告しないときは manual。等価性検証は formal に入れる"),
    ("criteria", "target", "A number with its unit, or a word, such as 100 % or 0 open", "単位の付いた数、または言葉。例：100 %、0 open"),
    ("criteria", "source", "The file or the command that gives the measure", "測った値を出すファイルまたはコマンド"),
    ("risks", "id", "R-01, R-02 and so on", "R-01、R-02 のように"),
    ("risks", "impact", "One of: " + ", ".join(LEVELS) + ". The same for Likelihood", "次のどれか：" + "、".join(LEVELS) + "。起こりやすさも同じ"),
    ("risks", "status", "One of: " + ", ".join(RISK_STATES), "次のどれか：" + "、".join(RISK_STATES)),
    ("environment", "name", "The tools of tools.lock.json. dv.py vplan sources writes the rows", "tools.lock.json のツール。行は dv.py vplan sources が書く"),
    ("team", "owner", "A role, such as verification engineer 1. Write the person-days of each week under W1, W2 and so on. An empty week is 0",
     "役割。例：検証担当 1。W1、W2 などの下に、その週の人日を書く。空の週は 0"),
    ("schedule", "id", "T-01, T-02 and so on. A number is never used again", "T-01、T-02 のように。番号は使い回さない"),
    ("schedule", "covers", "Blocks, items or areas of items such as ARB-*, separated by ;. Empty for a task that covers none",
     "ブロック、検証項目、または ARB-* のような項目の分野を ; で区切る。対象のない作業では空"),
    ("schedule", "depends", "The IDs of the tasks that end first, separated by ;. A task may start in the week in which they end",
     "先に終わる作業の ID を ; で区切る。それらが終わる週から始めてよい"),
    ("schedule", "effort", "Person-days. 0 for a milestone, whose start week and end week are the same", "人日。マイルストーンは 0 で、開始週と終了週が同じ"),
    ("schedule", "basis", "Where the effort comes from: figures of the team, a similar task, or an estimate and what it assumes. Estimates of one kind of task use one rate",
     "工数の出所。チームの実績、似た作業、または見積もりとその前提。同じ種類の作業は、同じ率で見積もる"),
    ("schedule", "owner", "One of the sheet team", "シート team の 1 人"),
    ("schedule", "start", "The number of a week, 1 for W1. The bars and the dates follow", "週の番号。W1 なら 1。棒と日付はこれに従う"),
    ("schedule", "status", "One of: " + ", ".join(TASK_STATES) + ". It gives the bar its colour. A person sets late", "次のどれか：" + "、".join(TASK_STATES) + "。棒の色が決まる。late は人が書く"),
    ("progress", "date", "One row for each snapshot. dv.py vplan progress writes it. An empty cell was not measured, and is not 0",
     "記録ごとに 1 行。dv.py vplan progress が書く。空のセルは測っていない値で、0 ではない"),
    ("drafting", "date", "One row for each session that drafted rows. Sections: the sheets that it filled", "下書きをした回ごとに 1 行。節には、埋めたシートを書く"),
)


class Plan(items.Book):
    """The plan workbook. The weeks of the sheet team are in `days`."""

    layout = SHEETS
    pairs = "overview"
    marker = ("strategy", "reason")

    def __init__(self, path: Path) -> None:
        super().__init__(path)
        self.days = self._days()

    def beside(self, sheet: str, heading: str) -> bool:
        return (sheet in ("schedule", "team") and week_number(heading, "W") is not None
                or sheet == "schedule" and heading in [name for pair in DATES for name in pair])

    def save(self) -> None:
        if "progress" in self.workbook:
            rows = self.rows["progress"]
            _end_charts(self.workbook["progress"], rows[-1].number if rows else 2)
        super().save()

    def put_days(self, number: int, days: dict[str, float]) -> None:
        """Write the person-days of a row of the sheet team under the headings W1, W2 and so on."""
        sheet = self.workbook["team"]
        places = {items._text(cell.value): cell.column for cell in sheet[1]}
        for week, value in days.items():
            if week_number(week, "W") is None or week not in places:
                raise ToolError(f"{self.path.name}: the sheet team has no week {week}")
            sheet.cell(number, places[week]).value = value

    def _days(self) -> dict[str, dict[int, float]]:
        """The person-days of each owner in each week."""
        if "team" not in self.workbook:
            return {}
        sheet = self.workbook["team"]
        weeks = {cell.column: number for cell in sheet[1] if (number := week_number(items._text(cell.value), "W")) is not None}
        found: dict[str, dict[int, float]] = {}
        for row in self.rows["team"]:
            days = found.setdefault(row.get("owner"), {})
            for column, number in weeks.items():
                cell = sheet.cell(row.number, column)
                if cell.value is None:
                    continue
                value = number_of(items._text(cell.value)) if cell.data_type != "f" else None
                if value is None or not 0 <= value <= 7:
                    self.problems.append(("error", f"team!{cell.coordinate}", f"{items._text(cell.value)!r} is not a number of days from 0 to 7"))
                else:
                    days[number] = value
        return found


def _end_charts(sheet: Any, last: int) -> None:
    """Let each chart that reads this sheet from row 2 end at the row `last`."""
    for chart in sheet._charts:
        for series in chart.series:
            for source in (series.val, series.cat):
                for name, cache in (("numRef", "numCache"), ("strRef", "strCache")):
                    reference = getattr(source, name, None)
                    found = re.fullmatch(rf"('?{sheet.title}'?!\$([A-Z]+)\$2)(?::\$\2\$\d+)?", reference.f) if reference else None
                    if found:
                        reference.f = f"{found[1]}:${found[2]}${last}"
                        setattr(reference, cache, None)  # the values that Excel kept of the old range


def number_of(text: str) -> float | None:
    """The plain decimal number of a cell, or None."""
    whole, _, part = text.partition(".")
    if not whole.isascii() or not whole.isdigit() or len(whole) > 6 or (part and not (part.isascii() and part.isdigit())):
        return None
    return float(text)


def week_number(text: str, head: str = "") -> int | None:
    """The week that a cell names: 3 in the schedule, W3 in a heading."""
    digits = text.removeprefix(head)
    if (head and digits == text) or not (digits.isascii() and digits.isdigit()) or len(digits) > 4 or int(digits) == 0:
        return None
    return int(digits)


def new_workbook(japanese: bool, name: str) -> Any:
    from openpyxl.chart import LineChart, Reference
    from openpyxl.formatting.rule import FormulaRule
    from openpyxl.styles import Alignment, PatternFill
    from openpyxl.utils import get_column_letter
    fields = [(field, name if field == "name" else "") for field in OVERVIEW]
    workbook = items.empty_workbook(SHEETS, GUIDE, {"overview": fields}, japanese, ("strategy", "schedule"))

    def letter(sheet: str, key: str) -> str:
        return get_column_letter([column.key for column in SHEETS[sheet]].index(key) + 1)

    schedule = workbook["schedule"]
    first_date = len(SHEETS["schedule"]) + 2  # one empty column between the table and what is beside it
    monday = f"overview!$B${OVERVIEW.index('first_week') + 2}"
    for place, (names, key, day) in enumerate(zip(DATES, ("start", "end"), (0, 4)), first_date):
        column = get_column_letter(place)
        items._put(schedule.cell(1, place), names[japanese])
        schedule.column_dimensions[column].width = 12
        for row in range(2, LAST_BAR_ROW + 1):
            week = f"${letter('schedule', key)}{row}"
            cell = schedule.cell(row, place, f'=IF(OR({monday}="",{week}=""),"",{monday}+7*({week}-1)+{day})')
            cell.number_format = "yyyy-mm-dd"
    for title, first in (("schedule", first_date + len(DATES)), ("team", len(SHEETS["team"]) + 2)):
        for week in range(1, WEEKS + 1):
            cell = workbook[title].cell(1, first + week - 1, f"W{week}")
            cell.alignment = Alignment(horizontal="center", vertical="top")
            workbook[title].column_dimensions[get_column_letter(first + week - 1)].width = 4.5
        if title == "schedule":
            area = f"{get_column_letter(first)}2:{get_column_letter(first + WEEKS - 1)}{LAST_BAR_ROW}"
            here = f"COLUMN()-{first - 1}"
            for state, colour in COLOURS.items():
                inside = f'AND(${letter(title, "start")}2<>"",${letter(title, "start")}2<={here},${letter(title, "end")}2>={here},${letter(title, "status")}2="{state}")'
                fill = PatternFill(start_color=colour, end_color=colour, fill_type="solid")
                schedule.conditional_formatting.add(area, FormulaRule(formula=[inside], fill=fill, stopIfTrue=True))
    progress = workbook["progress"]
    chart = LineChart()
    chart.title, chart.height, chart.width = CHART[japanese], 9, 20
    chart.x_axis.delete = chart.y_axis.delete = False  # openpyxl leaves it out, and Excel then hides the axes
    places = [column.key for column in SHEETS["progress"]]
    first, last = places.index("planned") + 1, places.index("passed") + 1
    chart.add_data(Reference(progress, min_col=first, max_col=last, min_row=1, max_row=2), titles_from_data=True)
    chart.set_categories(Reference(progress, min_col=1, min_row=2, max_row=2))
    progress.add_chart(chart, f"{get_column_letter(len(places) + 2)}2")
    _end_charts(progress, 2)
    return workbook


def content(workbook: Any) -> dict[str, Any]:
    """As items.content, with the bars and the charts."""
    found = items.content(workbook)
    for sheet in workbook.worksheets:
        found[sheet.title]["bars"] = sorted((str(area.sqref), rule.formula[0], rule.dxf.fill.start_color.rgb[-6:])
                                            for area in sheet.conditional_formatting for rule in area.rules)
        found[sheet.title]["charts"] = [[series.val.numRef.f for series in chart.series] for chart in sheet._charts]
    return found


# What a script writes into the plan ---------------------------------------------------------------------------

def tool_rows(lock: dict[str, Any]) -> list[dict[str, str]]:
    """The rows of the sheet environment, from the tools of tools.lock.json."""
    return [{"name": name, "version": entry.get("version") or entry.get("commit", ""), "role": entry.get("role", "")}
            for name, entry in lock.items()]


def write_tools(book: Plan, lock: dict[str, Any]) -> list[str]:
    present = {row.get("name"): row for row in book.rows["environment"]}
    done = []
    for values in tool_rows(lock):
        row = present.get(values["name"])
        if row is None:
            book.add("environment", values)
            done.append(f"environment: added {values['name']}")
        else:
            differing = {key: value for key, value in values.items() if row.get(key) != value}
            if differing:
                book.put("environment", row.number, differing)
                row.values.update(differing)
                done.append(f"environment: corrected {values['name']}")
    return done


def candidates(block: dict[str, Any]) -> tuple[str, str]:
    """The cells Candidates and Open facts of a block of assess.json."""
    listed = [f"{candidate['method'].replace('_', ' ')} ({candidate['rule']})" for candidate in block["candidates"]]
    return "; ".join(listed), "; ".join(block["open"])


def write_candidates(book: Plan, assessment: dict[str, Any]) -> list[str]:
    """Copy the draft of dv.py assess into the two columns that belong to it, and add a row for a block without one."""
    present = {row.get("name"): row for row in book.rows["strategy"]}
    done = []
    for block in assessment["blocks"]:
        listed, missing = candidates(block)
        row = present.get(block["name"])
        if row is None:
            book.add("strategy", {"name": block["name"], "candidates": listed, "open": missing})
            done.append(f"strategy: added {block['name']}")
        elif (row.get("candidates"), row.get("open")) != (listed, missing):
            book.put("strategy", row.number, {"candidates": listed, "open": missing})
            row.values.update(candidates=listed, open=missing)
            done.append(f"strategy: corrected {block['name']}")
    return done


def find_workbook(directory: Path) -> Path | None:
    """The plan of a repository: the one file vplan/*_plan.xlsx, or None when there is none."""
    found = items.workbooks(directory, "*_plan.xlsx")
    if len(found) > 1:
        raise ToolError(f"{directory.name}/ has {len(found)} files *_plan.xlsx. Name the plan with --plan{items.advice(len(found))}")
    return found[0] if found else None
