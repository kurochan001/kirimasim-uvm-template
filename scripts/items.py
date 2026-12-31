# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The verification item table in Excel (section 6 of docs/PLAN.md): its layout, reading and writing.

The sheets plan, builds, defaults and about are those that kirimasim-regress reads. It finds a column
by its heading, so the columns of this template stand among them. The other sheets are ours alone.
items_check.py has the checks.

A workbook comes from outside, often from an AI assistant, so it is data that is not trusted: a
formula is refused, and every cell is read as text.
"""

from __future__ import annotations

import datetime
import re
import zipfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Callable, Iterator, Sequence

import gen_regs
import project
from toolchain import NotRun, ToolError

LARGEST_PART = 64 * 1024 * 1024
LAST_LISTED_ROW = 2000  # The lists of allowed values reach this row, so that new rows have them.
KINDS = ("function", "register", "interface", "error", "reset", "performance", "configuration")
METHODS = ("simulation", "assertion", "covergroup", "formal property", "equivalence", "UNR", "review")
PRIORITIES = ("1", "2", "3")
STATUSES = ("draft", "reviewed", "changed", "out of scope")
GENERATOR = "dv.py vplan registers"
NUMBERS = ("priority", "effort", "start", "end")  # Excel sorts a number kept as text after all numbers, and marks its cell.


@dataclass(frozen=True)
class Column:
    key: str
    en: str
    ja: str
    width: int
    values: tuple[str, ...] = ()


_DRAFTED = Column("drafted_by", "Drafted by", "下書き", 18)
_REVIEWED = Column("reviewed_by", "Reviewed by", "レビュー", 13)
_DATE = Column("review_date", "Review date", "レビュー日", 12)
_STATUS = Column("status", "Status", "状態", 12, STATUSES)
_NOTES = Column("notes", "Notes", "備考", 24)
_SECTION = Column("section", "Section", "節", 22)
_PAIRS = (Column("field", "Field", "フィールド", 24), Column("value", "Value", "値", 72))

SHEETS: dict[str, tuple[Column, ...]] = {
    "guide": (Column("sheet", "Sheet", "シート", 14), Column("column", "Column", "列", 20), Column("what", "What to write", "書くこと", 90)),
    "requirements": (Column("id", "Req ID", "要求 ID", 16), _SECTION, Column("quote", "Quote", "引用", 58),
                     Column("statement", "Statement", "要求", 44), Column("kind", "Kind", "種類", 13, KINDS),
                     _STATUS, _DRAFTED, _REVIEWED, _DATE, _NOTES),
    "plan": (Column("id", "ID", "ID", 12), Column("title", "Title", "項目", 30), Column("priority", "Priority", "優先度", 8, PRIORITIES),
             Column("refs", "Refs", "参照", 20), Column("method", "Method", "手段", 15, METHODS),
             Column("scenario", "Scenario", "シナリオ", 46), Column("check", "Check", "確認内容", 46),
             Column("cover", "To cover", "網羅すること", 34), _STATUS, _DRAFTED, _REVIEWED, _DATE, _NOTES,
             Column("test", "Test", "テスト", 20), Column("build", "Build", "ビルド", 12), Column("script", "Script", "スクリプト", 16),
             Column("args", "Args", "引数", 24), Column("seeds", "Seeds", "種", 8), Column("timeout", "Timeout", "時間の上限", 10),
             Column("tags", "Tags", "タグ", 14), Column("goals", "Coverage goals", "カバレッジの目標", 24),
             Column("skip", "Skip", "スキップ", 18), Column("known_issue", "Known issue", "既知の問題", 18),
             Column("measurements", "Measurements", "測定値", 40), Column("formal", "Formal", "フォーマル", 26),
             Column("functional_coverage", "Functional coverage", "機能カバレッジ", 26),
             Column("experiment", "Experiment evidence", "実験の証跡", 26)),
    "spec_notes": (_SECTION, Column("paragraph", "Paragraph", "段落", 50), Column("reason", "Reason", "理由", 46), _DRAFTED, _REVIEWED),
    "questions": (Column("id", "ID", "ID", 8), _SECTION, Column("question", "Question", "質問", 60),
                  Column("raised_by", "Raised by", "質問者", 18), Column("answer", "Answer", "回答", 50),
                  Column("answered_by", "Answered by", "回答者", 14)),
    "drafting": (Column("date", "Date", "日付", 12), Column("assistant", "Assistant", "アシスタント", 16),
                 Column("model", "Model and version", "モデルと版", 24), Column("sections", "Sections", "対象の節", 20),
                 Column("prompt", "Prompt version", "プロンプトの版", 16), Column("run_by", "Run by", "実行者", 14)),
    "builds": (Column("name", "Name", "名前", 14), Column("simulator", "Simulator", "シミュレータ", 14), Column("files", "Files", "ファイル", 40),
               Column("top", "Top", "トップ", 14), Column("options", "Options", "オプション", 40)),
    "defaults": _PAIRS,
    "about": _PAIRS,
}
ITEM_KEYS = ("title", "priority", "refs", "method", "scenario", "check", "cover", "status", "drafted_by", "reviewed_by", "review_date", "notes")
TEST_KEYS = ("test", "build", "script", "args", "seeds", "timeout", "tags", "goals", "skip", "known_issue", "measurements", "formal", "functional_coverage", "experiment")
# Columns that came after the first version of the layout. A table without them is still right.
LATER_KEYS = ("measurements", "formal", "functional_coverage", "experiment")
# The columns of the sheet plan that kirimasim-regress does not know: it names each of them in a warning.
OWN_PLAN_KEYS = ("method", "scenario", "check", "cover", "status", "drafted_by", "reviewed_by", "review_date")

# sheet, key of the column or a text of its own, English, Japanese
GUIDE: tuple[tuple[str, str, str, str], ...] = (
    ("requirements", "id", "RQ-<area>-<number>, such as RQ-ARB-01. A number is never changed and never used again. RQ-REG- is kept for the rows that dv.py vplan registers writes",
     "RQ-<分野>-<番号>。例：RQ-ARB-01。番号は変えず、使い回さない。RQ-REG- は dv.py vplan registers が書く行に使う"),
    ("requirements", "section", "The number and the heading of the section of the quote, such as 5.3 Arbitration",
     "引用した節の番号と見出し。例：5.3 調停"),
    ("requirements", "quote", "The exact text of the specification, without a change. One passage on each line of the cell. A table row is one line, with its cells joined by |",
     "仕様書の文を、変えずにそのまま。セルの 1 行に 1 か所。表の行は 1 行に書き、セルを | でつなぐ"),
    ("requirements", "statement", "What must hold, in one sentence that a test can check", "成り立つべきことを、テストで確かめられる 1 文で"),
    ("requirements", "kind", "One of: " + ", ".join(KINDS), "次のどれか：" + "、".join(KINDS)),
    ("requirements", "status", "One of: " + ", ".join(STATUSES) + ". A draft writes draft. Out of scope needs a reason in Notes",
     "次のどれか：" + "、".join(STATUSES) + "。下書きでは draft。out of scope には、備考に理由を書く"),
    ("requirements", "drafted_by", "Who drafted the row: the assistant with its model, or the role of a person", "行を下書きした者。アシスタントとモデル、または人の役割"),
    ("requirements", "reviewed_by", "Empty in a draft. The role of the person who approved the row", "下書きでは空。行を承認した人の役割"),
    ("requirements", "review_date", "Empty in a draft. Text such as 2026-12-19", "下書きでは空。2026-12-19 のような文字列"),
    ("plan", "id", "<area>-<number>, such as ARB-01. REG- is kept for the rows that dv.py vplan registers writes. A row with an empty ID is one more test of the item above it",
     "<分野>-<番号>。例：ARB-01。REG- は dv.py vplan registers が書く行に使う。ID が空の行は、上の項目のもう 1 つのテスト"),
    ("plan", "title", "What is verified, in a few words", "何を検証するかを短く"),
    ("plan", "priority", "1: the first regression needs it: the basic case of each function, about a quarter of the items. 2: needed for the sign-off. 3: wanted",
     "1：最初の回帰に必要。各機能の基本の場合だけで、全体の 4 分の 1 ほど。2：サインオフに必要。3：できれば"),
    ("plan", "refs", "The Req IDs that the item verifies, separated by ;", "項目が検証する要求 ID を ; で区切る"),
    ("plan", "method", "One of: " + ", ".join(METHODS) + ". One item has one method. Write two items for two methods",
     "次のどれか：" + "、".join(METHODS) + "。1 つの項目に 1 つの手段。2 つの手段には、項目を 2 つ書く"),
    ("plan", "scenario", "What the stimulus and the environment do", "刺激と環境がすること"),
    ("plan", "check", "What decides between pass and fail", "合格と不合格を分けること"),
    ("plan", "cover", "What must have happened for a pass to count", "合格を数えるために、起きていなければならないこと"),
    ("plan", "status", "As in requirements", "requirements と同じ"),
    ("plan", "test", "This column and those to its right stay empty in a draft. They are filled when the test exists", "この列から右は、下書きでは空。テストができたら書く"),
    ("plan", "measurements", 'The limits of the values that the test measures, as JSON: {"manifest": "measurements.json", "rules": [{"name": "latency", "unit": "cycles", "max": "40"}]}. Each number is a text',
     'テストが測る値の限界を JSON で。{"manifest": "measurements.json", "rules": [{"name": "latency", "unit": "cycles", "max": "40"}]}。数は文字列で書く'),
    ("plan", "formal", 'For the runner formal.py: {"manifest": "formal.json"}. The report then lists each property with its status and its depth',
     'ランナー formal.py のとき：{"manifest": "formal.json"}。レポートに、プロパティごとの状態と深さが並ぶ'),
    ("plan", "functional_coverage", "For sim.py enter coverage-cases.json. The tests of the item contribute to its goals on each build.",
     "sim.py では coverage-cases.json と書く。項目ごとに、そのテストが目標に達したかをビルド別に判定する。"),
    ("plan", "goals", 'On the first row of the item, give the required groups or cover statements as JSON, for example [{"group":"tb.cg","percent":100}]',
     '項目の先頭行に、必要なカバーグループや cover 文を JSON で書く。例 [{"group":"tb.cg","percent":100}]'),
    ("plan", "experiment", "For sim.py enter experiment.json. The comparison uses the build inputs and the simulator version.",
     "sim.py では experiment.json と書く。回帰の比較でビルドの入力とシミュレータの版を使う。"),
    ("spec_notes", "section", "The section of a text that states no requirement. 0 for the text before the first heading", "要求を述べていない文の節。最初の見出しより前の文では 0"),
    ("spec_notes", "paragraph", "The start of the paragraph, exact. For a table row, its first cells, joined by |. Empty for the whole section and the sections below it",
     "段落の書き出しを、そのまま。表の行では、初めのほうのセルを | でつなぐ。空なら、節の全体とその下の節"),
    ("spec_notes", "reason", "Why the text states no requirement: an explanation, a figure, stated again in another section", "要求を述べていない理由。説明、図、ほかの節でも述べている、など"),
    ("questions", "id", "Q-01, Q-02 and so on", "Q-01、Q-02 のように"),
    ("questions", "section", "The number and the heading of the section that the question is about. Name others in the question", "質問に関わる節の番号と見出し。ほかの節は質問の文に書く"),
    ("questions", "question", "What the specification leaves open. Do not assume the answer in a requirement or an item", "仕様書が決めていないこと。要求や項目の中で答えを仮定しない"),
    ("questions", "raised_by", "As Drafted by in requirements", "requirements の「下書き」と同じ"),
    ("questions", "answer", "From the authors of the specification", "仕様書の作成者が書く"),
    ("drafting", "date", "One row for each session that drafted rows", "下書きをした回ごとに 1 行"),
    ("drafting", "sections", "The sections that the session drafted, such as 1 to 10", "その回に下書きした節。例：1 から 10"),
    ("builds", "name", "One row for each build of the design and its environment. Empty in a draft", "設計と環境のビルドごとに 1 行。下書きでは空"),
    ("defaults", "field", "What every test takes unless its row says otherwise. The runners of regress/runners need out_arg, seed_arg, junit and wave_arg as they are. Change timeout as you like", "行に書かれていないとき、すべてのテストが使う値。regress/runners のランナーには out_arg、seed_arg、junit、wave_arg がこのまま要る。timeout は変えてよい"),
    ("about", "field", "name, source.spec, source.spec_sha256 and source.registers. The commands fill them", "name、source.spec、source.spec_sha256、source.registers。コマンドが書く"),
)


@dataclass
class Row:
    """A row of a sheet: its cells as text, by the key of the column."""
    sheet: str
    number: int
    values: dict[str, str]
    letters: dict[str, str] = field(default_factory=dict)

    def get(self, key: str) -> str:
        return self.values.get(key, "")

    def at(self, key: str = "") -> str:
        letter = self.letters.get(key) or next(iter(self.letters.values()), "A")
        return f"{self.sheet}!{letter}{self.number}"


@dataclass
class Item:
    """An item of the sheet plan, with the rows of its tests."""
    row: Row
    tests: list[Row] = field(default_factory=list)


def split_list(text: str) -> list[str]:
    return [part.strip() for part in text.replace("\n", ";").split(";") if part.strip()]


def load_openpyxl() -> Any:
    """The package that reads and writes the workbooks, or the command that installs it."""
    try:
        import openpyxl
    except ImportError as error:
        raise NotRun("the workbooks need openpyxl: python3 -m pip install --require-hashes -r requirements.txt") from error
    return openpyxl


def _text(value: Any) -> str:
    if value is None:
        return ""
    if isinstance(value, datetime.datetime):
        return value.date().isoformat() if value.time() == datetime.time() else value.isoformat(sep=" ")
    if isinstance(value, datetime.date):
        return value.isoformat()
    if isinstance(value, float) and value.is_integer():
        value = int(value)
    return str(value).replace("\r\n", "\n").replace("\r", "\n").strip()


# Reading --------------------------------------------------------------------------------------------------

class Book:
    """A workbook of the layout above. `problems` has what is wrong with its form: (level, place, message).
    plan.py has another layout on the same code."""

    layout = SHEETS
    pairs = "about"  # the sheet of fields and values
    marker = ("requirements", "section")  # the column whose heading tells the language

    def __init__(self, path: Path) -> None:
        openpyxl = load_openpyxl()
        self.path = path
        if not path.is_file():
            raise ToolError(f"there is no workbook {path}")
        try:
            with zipfile.ZipFile(path) as package:
                if any(part.file_size > LARGEST_PART for part in package.infolist()):
                    raise ToolError(f"{path.name} has a part of more than {LARGEST_PART} bytes")
            self.workbook = openpyxl.load_workbook(path)
        except ToolError:
            raise
        except Exception as error:  # openpyxl raises many kinds of errors for a damaged file
            raise ToolError(f"{path.name} cannot be read as a workbook: {error}") from error
        self.problems: list[tuple[str, str, str]] = []
        self.unread: list[str] = []  # the columns and cells whose content no row has
        self.columns: dict[str, dict[str, int]] = {}
        self.rows: dict[str, list[Row]] = {name: self._sheet(name) for name in self.layout}
        sheet, key = self.marker
        place = self.columns.get(sheet, {}).get(key)
        self.japanese = place is not None and self.workbook[sheet].cell(1, place).value == next(
            column.ja for column in self.layout[sheet] if column.key == key)

    def beside(self, sheet: str, heading: str) -> bool:
        """Whether a column that is not in the layout belongs there. Nobody reads its cells."""
        return False

    def _sheet(self, name: str) -> list[Row]:
        if name not in self.workbook:
            if name != "guide":
                self.problems.append(("error", name, "the workbook has no such sheet"))
            return []
        sheet, places = self.workbook[name], {}
        for cell in sheet[1]:
            heading = " ".join(_text(cell.value).split())
            found = [column.key for column in self.layout[name] if heading.casefold() in (column.en.casefold(), column.ja.casefold())]
            if found and found[0] in places:
                self.problems.append(("error", f"{name}!{cell.coordinate}", f"the column {heading} is there twice"))
            elif found:
                places[found[0]] = cell.column
            elif heading and not self.beside(name, heading):
                self.problems.append(("warning", f"{name}!{cell.coordinate}", f"the column {heading} is not one of the template"))
                self.unread.append(f"{name}!{cell.coordinate}, the column {heading}")
        self.columns[name] = places
        for column in self.layout[name]:
            if column.key not in places and column.key not in LATER_KEYS:
                self.problems.append(("error", name, f"the sheet has no column {column.en}"))
        rows = []
        for cells in sheet.iter_rows(min_row=2):
            by_column = {cell.column: cell for cell in cells}
            row = Row(name, cells[0].row, {}, {})
            for key, number in places.items():
                cell = by_column.get(number)
                if cell is None:
                    continue
                row.letters[key] = cell.column_letter
                if cell.data_type == "f":
                    self.problems.append(("error", f"{name}!{cell.coordinate}", "a formula. Write its value"))
                    self.unread.append(f"{name}!{cell.coordinate}, a formula")
                    continue
                text = _text(cell.value)
                if text:
                    row.values[key] = text
            if row.values:
                rows.append(row)
        ends = [int("".join(filter(str.isdigit, table.ref.split(":")[-1]))) for table in sheet.tables.values()]
        if rows and (not ends or rows[-1].number > max(ends)):
            self.problems.append(("warning", name, "rows stand outside the Excel table of the sheet" if ends else "the sheet has lost its Excel table"))
        return rows

    @property
    def about(self) -> dict[str, str]:
        return {row.get("field"): row.get("value") for row in self.rows[self.pairs] if row.get("field")}

    def items(self) -> tuple[list[Item], list[tuple[str, str]]]:
        """The items with their tests, and the places and messages of rows that fit no item."""
        found: list[Item] = []
        problems = []
        for row in self.rows["plan"]:
            if row.get("id"):
                found.append(Item(row))
            elif not found:
                problems.append((row.at("id"), "the first row needs an ID"))
                continue
            else:
                for key in ITEM_KEYS:
                    if row.get(key) not in ("", found[-1].row.get(key)):
                        problems.append((row.at(key), f"the row goes on with {found[-1].row.get('id')}, whose first row has another value"))
            if row.get("test"):
                found[-1].tests.append(row)
        return found, problems

    # Writing: the sheet keeps its look, and its Excel table grows with the rows.

    def put(self, sheet: str, number: int, values: dict[str, Any]) -> None:
        for key, value in values.items():
            if key not in self.columns.get(sheet, {}):
                raise ToolError(f"{self.path.name}: the sheet {sheet} has no column for {key}")
            _put(self.workbook[sheet].cell(number, self.columns[sheet][key]), _number(value) if key in NUMBERS else value)
        _fit_table(self.workbook[sheet], number)

    def add(self, sheet: str, values: dict[str, Any]) -> None:
        rows = self.rows[sheet]
        number = rows[-1].number + 1 if rows else 2
        self.put(sheet, number, values)
        rows.append(Row(sheet, number, {key: _text(value) for key, value in values.items() if _text(value)}))

    def empty(self, sheet: str) -> None:
        """Take out every row of a sheet."""
        for row in self.rows[sheet]:
            for place in self.columns[sheet].values():
                self.workbook[sheet].cell(row.number, place).value = None
        self.rows[sheet] = []

    def set_about(self, name: str, value: str) -> bool:
        for row in self.rows[self.pairs]:
            if row.get("field") == name:
                if row.get("value") == value:
                    return False
                self.put(self.pairs, row.number, {"value": value})
                row.values["value"] = value
                return True
        self.add(self.pairs, {"field": name, "value": value})
        return True

    def save(self) -> None:
        partial = self.path.with_name(self.path.name + ".partial")
        self.workbook.save(partial)
        partial.replace(self.path)


def _number(value: Any) -> Any:
    """A text that is a plain number as that number, and everything else as it is."""
    if isinstance(value, str) and re.fullmatch(r"[0-9]+([.][0-9]+)?", value):
        return float(value) if "." in value else int(value)
    return value


def _put(cell: Any, value: Any) -> None:
    from openpyxl.styles import Alignment
    cell.value = value
    if isinstance(value, str):
        cell.data_type = "s"  # also when the text starts with "="
    cell.alignment = Alignment(wrap_text=True, vertical="top")


def _fit_table(sheet: Any, last: int) -> None:
    for table in sheet.tables.values():
        first, _, end = table.ref.partition(":")
        letters, digits = end.rstrip("0123456789"), end.lstrip("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        if last > int(digits):
            table.ref = f"{first}:{letters}{last}"
            if table.autoFilter is not None:
                table.autoFilter.ref = table.ref


# The empty workbook -----------------------------------------------------------------------------------------

# What the runners of regress/runners/ need. Without out_arg and seed_arg kirimasim-regress gives them no directory and no seed.
# Without wave_arg the second run of a failed job (dv.py regress --wave-rerun) is the same as the first, and leaves no waveform.
DEFAULTS = (("timeout", "25m"), ("out_arg", "--out"), ("junit", "junit.xml"), ("seed_arg", "--seed={seed}"), ("wave_arg", "--waves"),
            ("error_exit_codes", "3; 4"))


def new_workbook(japanese: bool, name: str, about: dict[str, str] | None = None) -> Any:
    fields = [("name", name), *{"source.spec": "", "source.spec_sha256": "", "source.registers": "", **(about or {})}.items()]
    return empty_workbook(SHEETS, GUIDE, {"about": fields, "defaults": DEFAULTS}, japanese, ("requirements", "plan"))


def empty_workbook(layout: dict[str, tuple[Column, ...]], guide: Sequence[tuple[str, str, str, str]],
                   rows: dict[str, Sequence[Sequence[Any]]], japanese: bool, wide: Sequence[str]) -> Any:
    """A workbook of a layout with its guide and the given rows. In a `wide` sheet the first two columns stay in view."""
    openpyxl = load_openpyxl()
    from openpyxl.utils import get_column_letter
    from openpyxl.worksheet.datavalidation import DataValidation
    from openpyxl.worksheet.table import Table, TableStyleInfo
    workbook = openpyxl.Workbook()
    workbook.remove(workbook.active)
    workbook.properties.creator = project.load().authors
    headings = {(sheet, column.key): column.ja if japanese else column.en for sheet, columns in layout.items() for column in columns}
    filled = {"guide": [(sheet, headings.get((sheet, key), key), ja if japanese else en) for sheet, key, en, ja in guide], **rows}
    for title, columns in layout.items():
        sheet = workbook.create_sheet(title)
        for number, row in enumerate([[headings[title, column.key] for column in columns], *filled.get(title, [])], 1):
            for place, value in enumerate(row, 1):
                _put(sheet.cell(number, place), value or None)
        last = max(sheet.max_row, 2)
        table = Table(displayName=f"t_{title}", ref=f"A1:{get_column_letter(len(columns))}{last}")
        table.tableStyleInfo = TableStyleInfo(name="TableStyleLight9", showRowStripes=True)
        sheet.add_table(table)
        sheet.freeze_panes = "C2" if title in wide else "A2"
        for place, column in enumerate(columns, 1):
            letter = get_column_letter(place)
            sheet.column_dimensions[letter].width = column.width
            if column.values:
                listed = DataValidation(type="list", formula1='"' + ",".join(column.values) + '"', allow_blank=True, showErrorMessage=True)
                listed.error = "Choose a value of the list"
                sheet.add_data_validation(listed)
                listed.add(f"{letter}2:{letter}{LAST_LISTED_ROW}")
    return workbook


def content(workbook: Any) -> dict[str, Any]:
    """What a person sees in a workbook, to compare two of them: a file differs at each save."""
    found = {}
    for sheet in workbook.worksheets:
        found[sheet.title] = {
            "cells": {cell.coordinate: _text(cell.value) for row in sheet.iter_rows() for cell in row if _text(cell.value)},
            "tables": {table.displayName: table.ref for table in sheet.tables.values()},
            "lists": sorted((str(listed.sqref), listed.formula1) for listed in sheet.data_validations.dataValidation),
            "widths": {letter: size.width for letter, size in sheet.column_dimensions.items()}, "panes": sheet.freeze_panes}
    return found


def template_differs(path: Path, workbook: Any, seen: Callable[[Any], dict[str, Any]] = content) -> list[str]:
    """Where a committed template is not what new_workbook() gives. `seen` says what to compare."""
    if not path.is_file():
        return [f"there is no file {path.name}"]
    old, new = seen(load_openpyxl().load_workbook(path)), seen(workbook)
    lines = [] if list(old) == list(new) else [f"the sheets are {', '.join(old)}"]
    for title in new:
        for part, value in new[title].items():
            if title in old and old[title][part] != value:
                cells = sorted(key for key in {*value, *old[title][part]} if value.get(key) != old[title][part].get(key)) if part == "cells" else []
                lines.append(f"{title}: the {part} differ {' '.join(cells[:5])}".rstrip())
    return lines


# The rows from the register description ------------------------------------------------------------------------

REGISTER_ITEMS: tuple[tuple[str, str, dict[str, tuple[str, str]]], ...] = (
    ("REG-RESET", "registers", {
        "title": ("Reset value of every field", "すべてのフィールドのリセット値"),
        "scenario": ("Read every register after a reset, and again after a reset that follows writes.", "リセットの後に全レジスタを読む。書き込みの後にもう一度リセットし、また読む。"),
        "check": ("Each field reads its reset value, and each reserved bit reads 0.", "各フィールドはリセット値を、予約ビットは 0 を返す。"),
        "cover": ("Every register is read after both resets.", "両方のリセットの後に、全レジスタを読んだこと。")}),
    ("REG-ACCESS", "registers", {
        "title": ("Access type of every field", "すべてのフィールドのアクセスの種類"),
        "scenario": ("Write and read every register with both values of each bit, within its limits.", "制限の範囲で、各ビットの両方の値を全レジスタに書き、読む。"),
        "check": ("The values read and the PSLVERR of each access are those of the register model.", "読んだ値と各アクセスの PSLVERR が、レジスタモデルと一致する。"),
        "cover": ("Each writable bit is written with 0 and with 1. Each W1C bit is cleared while it is 1.", "書ける各ビットに 0 と 1 を書いたこと。各 W1C ビットを、1 の間にクリアしたこと。")}),
    ("REG-LIMITS", "limits", {
        "title": ("Limits on writes", "書き込みの制限"),
        "scenario": ("Write the first and the last legal value and the values just outside them, in and out of the time in which a write is accepted.",
                     "許される最初と最後の値と、そのすぐ外の値を、書ける時とそうでない時に書く。"),
        "check": ("A legal write changes the field. Any other ends with PSLVERR and changes nothing.", "許される書き込みはフィールドを変える。ほかは PSLVERR で終わり、何も変えない。"),
        "cover": ("Each limit is met from both sides.", "各制限の両側の値を使ったこと。")}),
    ("REG-REFUSED", "registers", {
        "title": ("Refused accesses", "拒否されるアクセス"),
        "scenario": ("Read and write offsets without a register, and write with each PSTRB other than 0xF.", "レジスタのないオフセットを読み書きする。0xF 以外の各 PSTRB で書く。"),
        "check": ("The access ends with PSLVERR, a read returns 0, and no register changes.", "アクセスは PSLVERR で終わり、読み出しは 0 を返し、どのレジスタも変わらない。"),
        "cover": ("Offsets between the registers, after the last one, and of a copy of a register that is left out.", "レジスタの間、最後のレジスタの後、使わない組のレジスタのオフセット。")}),
)


# The parts of these texts for a description that has a condition or a register with several copies, and what stands there without
ONLY_WITH: dict[str, tuple[tuple[str, str], ...]] = {
    "conditions": ((", in and out of the time in which a write is accepted.", "."), ("を、書ける時とそうでない時に書く。", "を書く。")),
    "copies": ((", after the last one, and of a copy of a register that is left out.", " and after the last one."), ("、最後のレジスタの後、使わない組のレジスタの", "と、最後のレジスタの後の")),
}


def _fitting(text: str, block: gen_regs.Block) -> str:
    """The text without what the registers of this block do not have."""
    there = {"conditions": bool(block.conditions), "copies": any(register.count for register in block.registers)}
    for part, pairs in ONLY_WITH.items():
        for old, new in pairs if not there[part] else ():
            text = text.replace(old, new)
    return text


def register_tables(spec: dict[str, Any]) -> tuple[bool, dict[str, list[dict[str, Any]]]]:
    """Whether the tables have Japanese headings, and the rows of the register table and of the limits."""
    for japanese, heads in ((False, gen_regs.HEADS), (True, gen_regs.HEADS_JA)):
        found = {name: [item for item in spec["items"] if item["kind"] == "row" and tuple(item.get("header", ())) == head]
                 for name, head in heads.items()}
        if found["registers"]:
            return japanese, found
    raise ToolError("the specification has no table with the headings " + " | ".join(gen_regs.HEADS["registers"]))


def register_rows(block: gen_regs.Block, spec: dict[str, Any]) -> tuple[list[dict[str, str]], list[dict[str, str]]]:
    """The requirements and the items that the register description gives."""
    japanese, tables = register_tables(spec)
    titles = {section["number"]: f"{section['number']} {section['title']}" for section in spec["sections"]}

    def where(table: str) -> str:
        return titles[tables[table][0]["section"]]

    by_register: dict[str, list[str]] = {}
    for row in gen_regs.register_rows(block, japanese):
        by_register.setdefault(row[1], []).append(" | ".join(row))
    requirements = []
    for register, quotes in by_register.items():
        statement = (f"{register} は、この行のとおりのオフセット、フィールド、アクセスの種類、リセット値を持つ。" if japanese else
                     f"{register} has the offset, the fields, the access types and the reset values of these rows.")
        requirements.append({"id": f"RQ-REG-{register.removesuffix('[n]')}", "section": where("registers"), "quote": "\n".join(quotes),
                             "statement": statement, "kind": "register"})
    registers = [row["id"] for row in requirements]
    limits = [" | ".join(row) for row in gen_regs.limit_rows(block, japanese)] if tables["limits"] else []
    if limits:
        statement = ("この範囲と時以外の書き込みは、PSLVERR で終わり、何も変えない。" if japanese else
                     "A write outside these values and times ends with PSLVERR and changes nothing.")
        requirements.append({"id": "RQ-REG-LIMITS", "section": where("limits"), "quote": "\n".join(limits), "statement": statement, "kind": "register"})
    refs = {"registers": registers, "limits": ["RQ-REG-LIMITS"] if limits else []}
    items = [{"id": name, "refs": "; ".join(refs[table]), "method": "simulation", **{key: _fitting(text[japanese], block) for key, text in texts.items()}}
             for name, table, texts in REGISTER_ITEMS if refs[table]]
    return requirements, items


def is_generated(sheet: str, name: str) -> bool:
    return name.startswith({"requirements": "RQ-REG-", "plan": "REG-"}[sheet])


def register_changes(book: Book, block: gen_regs.Block, spec: dict[str, Any]) -> Iterator[tuple[str, dict[str, str], Row | None, dict[str, str]]]:
    """For each generated row: its sheet, its values, the row of the workbook, and the values that differ in it."""
    for sheet, wanted in zip(("requirements", "plan"), register_rows(block, spec)):
        present = {row.get("id"): row for row in book.rows[sheet] if row.get("id")}
        for values in wanted:
            row = present.get(values["id"])
            if row is not None and "refs" in values:  # References that a person added stay.
                kept = [name for name in split_list(row.get("refs")) if not is_generated("requirements", name)]
                values = {**values, "refs": "; ".join([*split_list(values["refs"]), *kept])}
            yield sheet, values, row, {} if row is None else {key: value for key, value in values.items() if row.get(key) != value}


def write_registers(book: Book, block: gen_regs.Block, spec: dict[str, Any]) -> list[str]:
    """Add or correct the generated rows, and say what was done."""
    done = []
    for sheet, values, row, differing in list(register_changes(book, block, spec)):
        if row is None:
            first = {"priority": 1} if sheet == "plan" else {}
            book.add(sheet, {**values, **first, "status": "draft", "drafted_by": GENERATOR})
            done.append(f"added {values['id']}")
        elif differing:
            status = {"status": "changed"} if row.get("status") == "reviewed" else {}
            book.put(sheet, row.number, {**differing, **status})
            row.values.update({**differing, **status})
            done.append(f"corrected {values['id']}: {', '.join(differing)}")
    return done


# Finding the workbook ------------------------------------------------------------------------------------------

def workbooks(directory: Path, pattern: str) -> list[Path]:
    """The workbooks that match, without the files ~$... that Excel keeps beside an open workbook."""
    return sorted(path for path in directory.glob(pattern) if not path.name.startswith("~$"))


def advice(count: int) -> str:
    """Two workbooks are often the example and the first one of a copy of the template."""
    return ". In a copy of the template, run dv.py init first: it takes the example away" if count > 1 and project.load().is_template else ""


def find_workbook(directory: Path) -> Path:
    """The item table of a repository: the one file vplan/*_items.xlsx."""
    found = workbooks(directory, "*_items.xlsx")
    if len(found) != 1:
        raise ToolError(f"{directory.name}/ has {len(found)} files *_items.xlsx. Name the item table with --workbook{advice(len(found))}")
    return found[0]
