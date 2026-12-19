# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The TOML copies of the item table and of the plan, for `dv.py vplan export` and `dv.py vplan restore`.

The workbook is the master. Its copy lets git show what changed, and a script read it with tomllib alone.
Each row of a sheet is a table of that name, in the order of the sheet. A key is the English heading in
small letters, such as depends_on, whatever the language of the workbook. An empty cell has no key.
"""

from __future__ import annotations

import json
import re
import shutil
import tempfile
import tomllib
from pathlib import Path
from typing import Any

import items
import plan
from items import Book, Column
from toolchain import ToolError

SCHEMA = "kirimasim-uvm-template.sheets/1"
KINDS: dict[str, tuple[type[Book], Any]] = {"items": (Book, items.new_workbook), "plan": (plan.Plan, plan.new_workbook)}
DAYS = "days"  # the person-days beside the sheet team, which are in no column of the layout


def copy_path(book: Book) -> Path:
    """kirimasim-regress writes <item table>.toml with fewer columns, so the copy of every sheet has another name."""
    return book.path.with_suffix(".toml" if isinstance(book, plan.Plan) else ".sheets.toml")


def key_of(column: Column) -> str:
    return re.sub(r"[^a-z0-9]+", "_", column.en.lower()).strip("_")


def as_toml(book: Book, source: str) -> str:
    """Every row of every sheet but the guide, which the template has."""
    kind = "plan" if isinstance(book, plan.Plan) else "items"
    out = [f"# Exported from {source} by dv.py vplan export. Do not edit:", "# edit the workbook and run dv.py vplan export again.", "",
           f"schema = {_string(SCHEMA)}", f"kind = {_string(kind)}", f"headings = {_string('ja' if book.japanese else 'en')}"]
    for title, columns in _sheets(book):
        for row in book.rows[title]:
            out += ["", f"[[{title}]]"]
            out += [f"{key_of(column)} = {_value(book, row, column.key)}" for column in columns if row.get(column.key)]
            days = book.days.get(row.get("owner")) if title == "team" and isinstance(book, plan.Plan) else None
            if days:
                out.append(f"{DAYS} = {{ " + ", ".join(f"W{week} = {_number(value)}" for week, value in sorted(days.items())) + " }")
    return "\n".join(out) + "\n"


def left_out(book: Book) -> list[str]:
    """What the workbook has and its copy has not."""
    return [f"the sheet {name}" for name in book.workbook.sheetnames if name not in book.layout] + book.unread


def load(path: Path) -> dict[str, Any]:
    """A copy, with the form that restore() needs."""
    try:
        data = tomllib.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, tomllib.TOMLDecodeError) as error:
        raise ToolError(f"{path.name} cannot be read: {error}") from error
    if data.get("schema") != SCHEMA or data.get("kind") not in KINDS or data.get("headings") not in ("en", "ja"):
        raise ToolError(f"{path.name} is not a copy that dv.py vplan export writes of every sheet")
    layout = KINDS[data["kind"]][0].layout
    for title, rows in data.items():
        if title in ("schema", "kind", "headings"):
            continue
        if title not in layout or title == "guide" or not isinstance(rows, list) or not all(isinstance(row, dict) for row in rows):
            raise ToolError(f"{path.name}: {title} is not a sheet of the workbook")
        known = {key_of(column) for column in layout[title]}
        for number, row in enumerate(rows, 1):
            for key, value in row.items():
                if key == DAYS and title == "team" and isinstance(value, dict) and all(map(_is_number, value.values())):
                    continue
                if key not in known or not (isinstance(value, str) or _is_number(value)):
                    raise ToolError(f"{path.name}: {title}, row {number}: {key} is not a cell of this sheet")
    return data


def restore(copy: Path, out: Path) -> int:
    """Write a new workbook with the rows of a copy, in the look of the template. Gives the number of rows."""
    if out.exists():
        raise ToolError(f"{out} exists already")
    if out.suffix != ".xlsx":
        raise ToolError(f"{out.name} needs the ending .xlsx")
    data = load(copy)
    kind, new_workbook = KINDS[data["kind"]]
    with tempfile.TemporaryDirectory() as directory:
        path = Path(directory) / out.name
        new_workbook(data["headings"] == "ja", "").save(path)
        book, count = kind(path), 0
        for title, columns in _sheets(book):
            book.empty(title)
            for row in data.get(title, []):
                book.add(title, {column.key: row[key_of(column)] for column in columns if key_of(column) in row})
                if DAYS in row:
                    book.put_days(book.rows[title][-1].number, row[DAYS])
                count += 1
        book.save()
        if _as_text(tomllib.loads(as_toml(kind(path), ""))) != _as_text(data):
            raise ToolError(f"the workbook written from {copy.name} does not give the same copy")
        shutil.copyfile(path, out)
    return count


def _sheets(book: Book) -> list[tuple[str, tuple[Column, ...]]]:
    return [(title, columns) for title, columns in book.layout.items() if title != "guide"]


def _is_number(value: Any) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def _as_text(data: Any) -> Any:
    """The values as a cell shows them: the template writes a priority as a number, also where the copy has a text."""
    if isinstance(data, dict):
        return {key: _as_text(value) for key, value in data.items()}
    return [_as_text(value) for value in data] if isinstance(data, list) else items._text(data)


def _value(book: Book, row: items.Row, key: str) -> str:
    raw = book.workbook[row.sheet].cell(row.number, book.columns[row.sheet][key]).value
    if _is_number(raw):
        return _number(raw)
    return _string(row.get(key))


def _number(value: float) -> str:
    return repr(int(value) if isinstance(value, float) and value.is_integer() else value)


def _string(text: str) -> str:
    """A basic string of TOML. A text of several lines stays on several lines, so that git shows the one that changed."""
    if "\n" not in text:
        return _escaped(text)
    lines = [_escaped(line)[1:-1].replace('\\"', '"').replace('"""', '""\\"') for line in text.split("\n")]
    if lines[-1].endswith('"'):
        lines[-1] = lines[-1][:-1] + '\\"'
    return '"""\n' + "\n".join(lines) + '"""'


def _escaped(text: str) -> str:
    return json.dumps(text, ensure_ascii=False).replace("\x7f", "\\u007f")
