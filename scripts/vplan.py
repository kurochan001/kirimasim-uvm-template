# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The text of a specification in Word, for the verification plan (section 6 of docs/PLAN.md).

extract() reads a .docx file with the standard library and gives each paragraph and each table row
with its section, its number and a hash of its text. `dv.py vplan extract` writes them to
vplan/spec.json, which the checks read, and vplan/spec.txt, in which git shows what changed.

A Word file comes from outside, so it is data that is not trusted: a file with a DTD, with parts of
an unexpected size or with tracked changes is refused, and what the extraction leaves out is counted.
"""

from __future__ import annotations

import hashlib
import json
import re
import zipfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterator
from xml.etree import ElementTree

SCHEMA = "kirimasim-uvm-template.spec/1"
LARGEST_PART = 64 * 1024 * 1024
# The names of the transitional form, and those of the strict form of ISO/IEC 29500.
STRICT = {"http://purl.oclc.org/ooxml/wordprocessingml/main": "http://schemas.openxmlformats.org/wordprocessingml/2006/main",
          "http://purl.oclc.org/ooxml/officeDocument/math": "http://schemas.openxmlformats.org/officeDocument/2006/math",
          "http://purl.oclc.org/ooxml/officeDocument/relationships": "http://schemas.openxmlformats.org/officeDocument/2006/relationships"}
W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
M = "{http://schemas.openxmlformats.org/officeDocument/2006/math}"
MC = "{http://schemas.openxmlformats.org/markup-compatibility/2006}"
TRACKED = ("ins", "del", "moveFrom", "moveTo", "cellIns", "cellDel", "cellMerge", "numberingChange",
           "rPrChange", "pPrChange", "tblPrChange", "tblGridChange", "trPrChange", "tcPrChange", "tblPrExChange", "sectPrChange")
TYPED_NUMBER = re.compile(r"^((?:\d+|[A-Z])(?:\.\d+)*)[.)]?\s+(\S.*)$")


class SpecError(Exception):
    """The file is not a specification that can be extracted."""


@dataclass
class Item:
    """A paragraph, or a row of a table. The cells of a row follow the columns of its table."""
    id: str
    kind: str  # paragraph, list, caption, footnote, title or row
    section: str  # the number of the section, or "" before the first heading
    text: str
    table: int | None = None
    header: list[str] | None = None
    cells: list[str] | None = None

    @property
    def sha256(self) -> str:
        return hashlib.sha256(self.text.encode("utf-8")).hexdigest()


@dataclass
class Section:
    number: str
    title: str
    level: int
    path: list[str]


@dataclass
class Specification:
    sections: list[Section] = field(default_factory=list)
    items: list[Item] = field(default_factory=list)
    left_out: dict[str, int] = field(default_factory=dict)  # what the text does not hold, with counts
    comments: list[str] = field(default_factory=list)

    def leave_out(self, what: str, count: int = 1) -> None:
        if count:
            self.left_out[what] = self.left_out.get(what, 0) + count


# Reading the package ---------------------------------------------------------------------------------

def _parse(data: bytes, name: str) -> ElementTree.Element:
    if b"<!DOCTYPE" in data[:4096] or b"<!ENTITY" in data:
        raise SpecError(f"{name} has a DTD, which a Word file never has")
    try:
        root = ElementTree.fromstring(data)
    except ElementTree.ParseError as error:
        raise SpecError(f"{name} is not well-formed XML: {error}") from error
    for element in root.iter():
        if isinstance(element.tag, str) and element.tag[1:].partition("}")[0] in STRICT:
            space, _, local = element.tag[1:].partition("}")
            element.tag = f"{{{STRICT[space]}}}{local}"
        for key in [key for key in element.attrib if key[1:].partition("}")[0] in STRICT]:
            space, _, local = key[1:].partition("}")
            element.set(f"{{{STRICT[space]}}}{local}", element.attrib.pop(key))
    return root


class Package:
    def __init__(self, path: Path) -> None:
        if not path.is_file():
            raise SpecError(f"there is no file {path.name}")
        try:
            self.archive = zipfile.ZipFile(path)
        except zipfile.BadZipFile as error:
            raise SpecError(f"{path.name} is not a .docx file. A .doc file, or a file with a password, has to be saved "
                            "as .docx without a password first") from error
        self.names = set(self.archive.namelist())
        if "word/document.xml" not in self.names:
            raise SpecError(f"{path.name} has no word/document.xml, so it is not a Word document")

    def part(self, name: str) -> ElementTree.Element | None:
        if name not in self.names:
            return None
        if self.archive.getinfo(name).file_size > LARGEST_PART:
            raise SpecError(f"{name} is larger than {LARGEST_PART // 1024 // 1024} MiB")
        return _parse(self.archive.read(name), name)


def _value(element: ElementTree.Element | None, name: str) -> str | None:
    """The w:val of a child, for example the style of paragraph properties."""
    child = element.find(W + name) if element is not None else None
    return child.get(W + "val") if child is not None else None


def _on(element: ElementTree.Element | None, name: str) -> bool:
    child = element.find(W + name) if element is not None else None
    return child is not None and child.get(W + "val") not in ("0", "false", "off")


# Styles and numbers -----------------------------------------------------------------------------------

class Styles:
    """The name, the outline level and the numbering of each paragraph style, with what it inherits."""

    def __init__(self, root: ElementTree.Element | None) -> None:
        self.styles: dict[str, ElementTree.Element] = {}
        self.default = ""
        for style in root.iter(W + "style") if root is not None else ():
            if style.get(W + "type") == "paragraph":
                name = style.get(W + "styleId", "")
                self.styles[name] = style
                if style.get(W + "default") in ("1", "true", "on"):
                    self.default = name

    def chain(self, name: str | None) -> Iterator[ElementTree.Element]:
        seen = set()
        name = name or self.default
        while name in self.styles and name not in seen:
            seen.add(name)
            yield self.styles[name]
            name = _value(self.styles[name], "basedOn") or ""

    def names(self, name: str | None) -> list[str]:
        return [(_value(style, "name") or "").lower() for style in self.chain(name)]

    def inherited(self, name: str | None, key: str) -> str | None:
        for style in self.chain(name):
            value = _value(style.find(W + "pPr"), key)
            if value is not None:
                return value
        return None

    def numbering(self, name: str | None) -> tuple[str | None, int | None]:
        """The list and the level that the style gives. A level may come without a list."""
        number = level = None
        for style in self.chain(name):
            entry = style.find(f"{W}pPr/{W}numPr")
            if entry is not None:
                number = number if number is not None else _value(entry, "numId")
                level = level if level is not None else _integer(_value(entry, "ilvl"))
        return number, level


def _integer(text: str | None) -> int | None:
    return int(text) if text is not None and re.fullmatch(r"-?\d+", text) else None


def _roman(number: int) -> str:
    out = ""
    for value, sign in ((1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"), (50, "L"), (40, "XL"),
                        (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")):
        out += sign * (number // value)
        number %= value
    return out


def _format(number: int, form: str) -> str:
    if form in ("upperLetter", "lowerLetter") and number > 0:
        letter = chr(ord("A") + (number - 1) % 26) * ((number - 1) // 26 + 1)
        return letter if form == "upperLetter" else letter.lower()
    if form in ("upperRoman", "lowerRoman"):
        return _roman(number) if form == "upperRoman" else _roman(number).lower()
    if form == "decimalZero":
        return f"{number:02d}"
    return "" if form in ("none", "bullet") else str(number)


class Numbering:
    """Counts the numbered paragraphs as Word does, to know the numbers that the file does not hold."""

    def __init__(self, root: ElementTree.Element | None) -> None:
        self.levels: dict[str, dict[int, ElementTree.Element]] = {}
        self.lists: dict[str, str] = {}
        self.restarts: dict[tuple[str, int], int] = {}
        self.counters: dict[str, dict[int, int]] = {}
        if root is None:
            return
        links = {}
        for abstract in root.iter(W + "abstractNum"):
            name = abstract.get(W + "abstractNumId", "")
            self.levels[name] = {int(level.get(W + "ilvl", "0")): level for level in abstract.findall(W + "lvl")}
            if _value(abstract, "styleLink"):
                links[_value(abstract, "styleLink")] = name
        for abstract in root.iter(W + "abstractNum"):
            target = links.get(_value(abstract, "numStyleLink"))
            if target:
                self.levels[abstract.get(W + "abstractNumId", "")] = self.levels[target]
        for entry in root.iter(W + "num"):
            number = entry.get(W + "numId", "")
            self.lists[number] = _value(entry, "abstractNumId") or ""
            for override in entry.findall(W + "lvlOverride"):
                start = _integer(_value(override, "startOverride"))
                if start is not None:
                    self.restarts[number, int(override.get(W + "ilvl", "0"))] = start

    def level_of_style(self, number: str, style: str | None) -> int | None:
        for index, level in self.levels.get(self.lists.get(number, ""), {}).items():
            if style and _value(level, "pStyle") == style:
                return index
        return None

    def _start(self, levels: dict[int, ElementTree.Element], level: int) -> int:
        return _integer(_value(levels[level], "start") if level in levels else None) or 0

    def advance(self, number: str, level: int) -> str:
        """Count one paragraph and return its number, such as "5.2". A bullet gives ""."""
        abstract = self.lists.get(number, "")
        levels = self.levels.get(abstract, {})
        if level not in levels:
            return ""
        counters = self.counters.setdefault(abstract, {})
        restart = self.restarts.pop((number, level), None)
        if restart is not None:
            counters[level] = restart
        else:
            counters[level] = counters[level] + 1 if level in counters else self._start(levels, level)
        for deeper in [key for key in counters if key > level]:
            # w:lvlRestart of 0 keeps a level counting through.
            if _value(levels.get(deeper), "lvlRestart") != "0":
                del counters[deeper]
        legal = _on(levels[level], "isLgl")

        def place(found: re.Match[str]) -> str:
            index = int(found[1]) - 1
            form = _value(levels.get(index), "numFmt") or "decimal"
            return _format(counters.get(index, self._start(levels, index)), "decimal" if legal and index < level else form)

        if _value(levels[level], "numFmt") == "bullet":
            return ""
        return re.sub(r"%(\d)", place, _value(levels[level], "lvlText") or "").strip().rstrip(".").strip()


# The text ---------------------------------------------------------------------------------------------

def _clean(text: str) -> str:
    """One line, with single spaces. Hyphens that Word may hide are gone."""
    return re.sub(r"\s+", " ", text.replace("\u00ad", "").replace("\u200b", "")).strip()


class Extractor:
    def __init__(self, package: Package) -> None:
        self.package = package
        self.styles = Styles(package.part("word/styles.xml"))
        self.numbering = Numbering(package.part("word/numbering.xml"))
        self.spec = Specification()
        self.path: list[tuple[int, str, str]] = []  # the open headings: level, number, title
        self.counts: dict[str, int] = {}
        self.tables = 0
        self.field_depth: list[str] = []  # the open fields: "code" or "result"
        self.contents_depth = 0  # more than 0 inside a field that makes a table of contents
        self.code: list[str] = []
        notes = package.part("word/footnotes.xml")
        self.notes = {note.get(W + "id"): note for note in notes.iter(W + "footnote")} if notes is not None else {}

    # Runs

    def _text(self, element: ElementTree.Element, notes: list[str]) -> str:
        out = []
        for child in element:
            tag = child.tag
            if tag == W + "r":
                out.append(self._run(child, notes))
            elif tag in (W + "hyperlink", W + "smartTag", W + "fldSimple", W + "sdt", W + "sdtContent", W + "customXml", W + "dir", W + "bdo"):
                out.append(self._text(child, notes))
            elif tag == MC + "AlternateContent":
                choice = child.find(MC + "Choice")
                if choice is not None:
                    out.append(self._text(choice, notes))
            elif tag in (M + "oMath", M + "oMathPara"):
                self.spec.leave_out("equations")
        return "".join(out)

    def _run(self, run: ElementTree.Element, notes: list[str]) -> str:
        hidden = _on(run.find(W + "rPr"), "vanish")
        out = []
        for child in run:
            tag = child.tag
            if tag == W + "fldChar":
                self._field(child.get(W + "fldCharType"))
            elif tag == W + "instrText":
                self.code.append(child.text or "")
            elif "code" in self.field_depth:
                continue
            elif tag == W + "t":
                out.append(child.text or "")
            elif tag in (W + "tab", W + "br", W + "cr", W + "ptab"):
                out.append(" ")
            elif tag == W + "noBreakHyphen":
                out.append("-")
            elif tag == W + "sym":
                out.append(f"[symbol {child.get(W + 'char', '?')}]")
                self.spec.leave_out("characters of a symbol font")
            elif tag == W + "ruby":
                base = child.find(W + "rubyBase")
                out += [self._run(inner, notes) for inner in base] if base is not None else []
            elif tag == W + "footnoteReference":
                notes.append(child.get(W + "id", ""))
            elif tag == W + "endnoteReference":
                self.spec.leave_out("endnotes")
            elif tag in (W + "drawing", W + "pict", W + "object", MC + "AlternateContent"):
                self._drawing(child)
        if hidden and "".join(out).strip():
            self.spec.leave_out("runs of hidden text")
            return ""
        return "".join(out)

    def _field(self, kind: str | None) -> None:
        if kind == "begin":
            self.field_depth.append("code")
            self.code = []
        elif kind == "separate" and self.field_depth:
            self.field_depth[-1] = "result"
            if "".join(self.code).strip().upper().startswith("TOC"):
                self.contents_depth = len(self.field_depth)
        elif kind == "end" and self.field_depth:
            if self.contents_depth == len(self.field_depth):
                self.contents_depth = 0
            self.field_depth.pop()

    def _drawing(self, element: ElementTree.Element) -> None:
        if element.tag == MC + "AlternateContent":
            choice = element.find(MC + "Choice")
            element = choice if choice is not None else element
        boxes = [_clean("".join(part.text or "" for part in box.iter(W + "t"))) for box in element.iter(W + "txbxContent")]
        self.spec.leave_out("text boxes", sum(1 for text in boxes if text))
        if not boxes:
            self.spec.leave_out("figures")

    # Paragraphs and tables

    def _section(self) -> str:
        return self.path[-1][1] if self.path else ""

    def _add(self, kind: str, text: str, **more: Any) -> None:
        section = self._section()
        self.counts[section] = self.counts.get(section, 0) + 1
        self.spec.items.append(Item(f"{section or '0'}#{self.counts[section]}", kind, section, text, **more))

    def _heading(self, level: int, number: str, text: str) -> None:
        typed = TYPED_NUMBER.match(text) if not number else None
        if typed:
            number, text = typed[1], typed[2]
        while self.path and self.path[-1][0] >= level:
            self.path.pop()
        if not number:
            # A heading without a number gets one that no numbered heading has, so that rows can name it.
            parent = self._section()
            siblings = sum(1 for section in self.spec.sections if section.number.rpartition("~")[0] == parent and "~" in section.number)
            number = f"{parent}~{siblings + 1}"
        if any(section.number == number for section in self.spec.sections):
            raise SpecError(f"two headings have the number {number}: the second is \"{text}\"")
        self.path.append((level, number, text))
        self.spec.sections.append(Section(number, text, level, [f"{item[1]} {item[2]}" for item in self.path]))

    def paragraph(self, element: ElementTree.Element) -> None:
        properties = element.find(W + "pPr")
        style = _value(properties, "pStyle")
        names = self.styles.names(style)
        in_contents = self.contents_depth > 0
        notes: list[str] = []
        text = _clean(self._text(element, notes))
        in_contents = in_contents or self.contents_depth > 0
        number, level = self._number(properties, style)
        label = self.numbering.advance(number, level or 0) if number not in (None, "0") else ""
        outline = _integer(_value(properties, "outlineLvl"))
        if outline is None:
            outline = _integer(self.styles.inherited(style, "outlineLvl"))
        if not text or in_contents or any(name.startswith("toc ") or name == "toc heading" for name in names[:1]):
            return
        if "guidance" in names:
            self.spec.leave_out("paragraphs of guidance")
            return
        if names[:1] == ["title"]:
            self._add("title", text)
        elif outline is not None and 0 <= outline <= 8:
            self._heading(outline + 1, label, text)
        else:
            self._add("caption" if "caption" in names else "list" if number not in (None, "0") else "paragraph", text)
        for name in notes:
            note = self.notes.get(name)
            if note is not None:
                content = _clean(" ".join(self._text(part, []) for part in note.iter(W + "p")))
                if content:
                    self._add("footnote", content)

    def _number(self, properties: ElementTree.Element | None, style: str | None) -> tuple[str | None, int | None]:
        """The list of a paragraph and its level there. The paragraph goes before its style."""
        inherited, level = self.styles.numbering(style)
        own = properties.find(W + "numPr") if properties is not None else None
        number = _value(own, "numId") or inherited
        own_level = _integer(_value(own, "ilvl"))
        if own_level is not None:
            return number, own_level
        if number and level is None:
            level = self.numbering.level_of_style(number, style)
        return number, level

    def _cell(self, cell: ElementTree.Element, notes: list[str]) -> str:
        parts = []
        for element in _blocks(cell):
            if element.tag == W + "p":
                if "guidance" not in self.styles.names(_value(element.find(W + "pPr"), "pStyle")):
                    parts.append(self._text(element, notes))
            else:
                for row in element.iter(W + "tr"):
                    parts += [self._cell(inner, notes) for inner in row.findall(W + "tc")]
        return _clean(" ".join(parts))

    def table(self, element: ElementTree.Element) -> None:
        self.tables += 1
        rows: list[tuple[bool, list[str], list[str]]] = []
        above: dict[int, str] = {}  # the text of a cell that is merged downward, by its first column
        for row in _rows(element):
            notes: list[str] = []
            cells, column = [], 0
            skipped = _integer(_value(row.find(W + "trPr"), "gridBefore")) or 0
            column += skipped
            for cell in _cells(row):
                properties = cell.find(W + "tcPr")
                span = _integer(_value(properties, "gridSpan")) or 1
                merge = properties.find(W + "vMerge") if properties is not None else None
                text = self._cell(cell, notes)
                if merge is not None and merge.get(W + "val") != "restart":
                    text = above.get(column, text)
                elif merge is not None:
                    above[column] = text
                else:
                    above.pop(column, None)
                cells.append(text)
                column += span
            rows.append((_on(row.find(W + "trPr"), "tblHeader"), cells, notes))
        rows = [row for row in rows if any(row[1])]
        if not rows:
            return
        # The first row names the columns, marked as a header or not, unless the table has one row alone.
        header = rows[0][1] if len(rows) > 1 else None
        for index, (marked, cells, notes) in enumerate(rows):
            if header is not None and (index == 0 or (marked and cells == header)):
                kind = "header"
            else:
                kind = "row"
            if kind == "header" and index:
                continue
            self._add(kind, " | ".join(cells), table=self.tables, header=None if kind == "header" else header, cells=cells)
            for name in notes:
                note = self.notes.get(name)
                content = _clean(" ".join(self._text(part, []) for part in note.iter(W + "p"))) if note is not None else ""
                if content:
                    self._add("footnote", content)

    def extract(self) -> Specification:
        document = self.package.part("word/document.xml")
        body = document.find(W + "body") if document is not None else None
        if body is None:
            raise SpecError("word/document.xml has no body")
        tracked: dict[str, int] = {}
        notes = self.package.part("word/footnotes.xml")
        for root in (body, notes):
            for element in root.iter() if root is not None else ():
                name = element.tag.removeprefix(W) if isinstance(element.tag, str) else ""
                if name in TRACKED:
                    tracked[name] = tracked.get(name, 0) + 1
        if tracked:
            raise SpecError(f"the file has {sum(tracked.values())} tracked change(s) ({', '.join(sorted(tracked))}). "
                            "Accept or reject them in Word, save the file, and extract it again")
        for element in _blocks(body):
            if element.tag == W + "p":
                self.paragraph(element)
            else:
                self.table(element)
        comments = self.package.part("word/comments.xml")
        for comment in comments.iter(W + "comment") if comments is not None else ():
            self.spec.comments.append(_clean(" ".join("".join(part.text or "" for part in inner.iter(W + "t")) for inner in comment.iter(W + "p"))))
        if not self.spec.sections:
            raise SpecError("the file has no heading. The headings need the heading styles of Word, or an outline level")
        return self.spec


def _through(element: ElementTree.Element, wanted: tuple[str, ...]) -> Iterator[ElementTree.Element]:
    """The children with one of the tags, also inside content controls and the like."""
    for child in element:
        if child.tag in wanted:
            yield child
        elif child.tag in (W + "sdt", W + "sdtContent", W + "customXml", W + "smartTag"):
            yield from _through(child, wanted)
        elif child.tag == MC + "AlternateContent":
            choice = child.find(MC + "Choice")
            if choice is not None:
                yield from _through(choice, wanted)


def _blocks(element: ElementTree.Element) -> Iterator[ElementTree.Element]:
    return _through(element, (W + "p", W + "tbl"))


def _rows(table: ElementTree.Element) -> Iterator[ElementTree.Element]:
    return _through(table, (W + "tr",))


def _cells(row: ElementTree.Element) -> Iterator[ElementTree.Element]:
    return _through(row, (W + "tc",))


def extract(path: Path) -> Specification:
    return Extractor(Package(path)).extract()


# The files in vplan/ ------------------------------------------------------------------------------------

def as_json(spec: Specification, source: str, sha256: str) -> str:
    items = []
    for item in spec.items:
        entry: dict[str, Any] = {"id": item.id, "kind": item.kind, "section": item.section, "text": item.text, "sha256": item.sha256}
        if item.table is not None:
            entry.update(table=item.table, cells=item.cells)
            if item.header:
                entry["header"] = item.header
        items.append(entry)
    data = {"schema": SCHEMA, "source": source, "source_sha256": sha256,
            "sections": [{"number": item.number, "title": item.title, "level": item.level, "path": item.path} for item in spec.sections],
            "items": items, "left_out": dict(sorted(spec.left_out.items())), "comments": len(spec.comments)}
    return json.dumps(data, ensure_ascii=False, indent=1) + "\n"


def as_text(spec: Specification, source: str, sha256: str) -> str:
    """The same text for people and for git: one line for each paragraph and each row."""
    out = [f"Extracted from {source} by dv.py vplan extract. Do not edit.", f"SHA-256 {sha256}"]
    out += [f"Left out: {count} {what}" for what, count in sorted(spec.left_out.items())]
    by_section: dict[str, list[Item]] = {}
    for item in spec.items:
        by_section.setdefault(item.section, []).append(item)
    for number, title in [("", ""), *((section.number, section.title) for section in spec.sections)]:
        if number:
            out += ["", f"{number} {title}"]
        for item in by_section.get(number, []):
            mark = "" if item.kind == "paragraph" else f"({item.kind}) "
            out.append(f"  [{item.id}] {mark}{item.text}")
    return "\n".join(out) + "\n"
