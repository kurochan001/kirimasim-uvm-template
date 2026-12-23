# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The checks of the verification item table against the text of the specification (section 6.3 of docs/PLAN.md).

They find a quote that the specification does not have, a text that nobody quotes, and rows that do not
fit together. They cannot tell whether an item really verifies its requirement: a person decides that.
"""

from __future__ import annotations

import difflib
import re
import shlex
import unicodedata
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable, Sequence

import gen_regs
import items
import sim
from items import Book, Row, split_list

# What an assistant or an editor changes in a copied text without a change of its meaning.
MARKS = str.maketrans({"‘": "'", "’": "'", "“": '"', "”": '"', "‐": "-", "‑": "-", "‒": "-", "–": "-", "—": "-", "−": "-",
                       "|": " ", "\u00ad": None, "\u200b": None})
SENTENCE = re.compile(r"(?<=[.!?])\s+(?=[A-Z0-9\"(\[])|(?<=。)")
FRONT = "0"  # How a row names the text before the first heading.
NO_REQUIREMENT = ("header", "title", "caption")
DATE = re.compile(r"\d{4}-\d{2}-\d{2}")


def squash(text: str) -> str:
    """The text as it is compared: one space, half-width forms, plain quotes and dashes, no separators of cells."""
    return " ".join(unicodedata.normalize("NFKC", text).translate(MARKS).split())


def brief(text: str, length: int = 70) -> str:
    text = " ".join(text.split())
    return text if len(text) <= length else text[:length - 3] + "..."


@dataclass
class Report:
    problems: list[tuple[str, str, str]] = field(default_factory=list)
    summary: list[str] = field(default_factory=list)

    def error(self, place: str, message: str) -> None:
        self.problems.append(("error", place, message))

    def warning(self, place: str, message: str) -> None:
        self.problems.append(("warning", place, message))

    def count(self, level: str) -> int:
        return sum(problem[0] == level for problem in self.problems)


# The text of the specification ------------------------------------------------------------------------------

@dataclass
class Passage:
    """A paragraph or a table row, and the parts of it that are quoted."""
    id: str
    kind: str
    section: str
    text: str
    parts: list[str]
    quoted: list[tuple[int, int]] = field(default_factory=list)
    noted: bool = False

    def unquoted_parts(self) -> list[str]:
        """The sentences, or the cells of a row, that no quote touches."""
        left, place = [], 0
        for part in self.parts:
            start = self.text.find(part, place)
            place = max(start, place) + len(part)
            if not any(first < place and last > start for first, last in self.quoted):
                left.append(part)
        return left


class Text:
    def __init__(self, spec: dict[str, Any]) -> None:
        self.titles = {FRONT: "", **{section["number"]: section["title"] for section in spec["sections"]}}
        self.passages = []
        for item in spec["items"]:
            cells = item.get("cells") or [part for part in SENTENCE.split(item["text"]) if part]
            self.passages.append(Passage(item["id"], item["kind"], item["section"] or FRONT, squash(item["text"]),
                                         [squash(part) for part in cells if squash(part)]))

    def section(self, cited: str) -> tuple[str | None, str]:
        """The number that a cell names, and what is wrong with the cell."""
        number, _, title = squash(cited).partition(" ")
        number = number.rstrip(".") or ""
        if number not in self.titles:
            return None, f"the specification has no section {number}" if number else "the section is empty. The text before the first heading has the section 0"
        if title and title.casefold() != squash(self.titles[number]).casefold():
            return number, f"section {number} has the heading {self.titles[number]!r}"
        return number, ""

    def find(self, quote: str, section: str | None = None) -> list[tuple[Passage, int, int]]:
        """The places of a quote, whole words alone. A passage that is the quote wins over those that contain it."""
        found = []
        for passage in self.passages:
            if section is not None and passage.section != section:
                continue
            start = passage.text.find(quote)
            while start >= 0:
                end = start + len(quote)
                if not (_inside_word(passage.text, start) or _inside_word(passage.text, end)):
                    found.append((passage, start, end))
                    break
                start = passage.text.find(quote, start + 1)
        whole = [place for place in found if place[0].text == quote]
        return whole or found

    def under(self, section: str) -> Iterable[Passage]:
        return (passage for passage in self.passages if passage.section == section or passage.section.startswith(section + "."))


def _inside_word(text: str, place: int) -> bool:
    if not 0 < place < len(text):
        return False
    before, after = text[place - 1], text[place]
    return before.isascii() and after.isascii() and before.isalnum() and after.isalnum()


# The checks --------------------------------------------------------------------------------------------------

def check(book: Book, spec: dict[str, Any], block: gen_regs.Block | None = None, signoff: bool = False) -> Report:
    """Every check that needs the workbook and the extracted text alone. With `signoff`, what is open is an error."""
    report = Report(list(book.problems))
    text = Text(spec)
    requirements = _requirements(book, text, report)
    _notes(book, text, report)
    _coverage(text, report)
    listed = _items(book, requirements, report)
    _questions(book, text, report, signoff)
    for row in book.rows["drafting"]:
        for key in ("date", "assistant", "run_by"):
            if not row.get(key):
                report.error(row.at(key), "the cell is empty")
    if block is not None:
        _registers(book, block, spec, report)
    _open_points(book, listed, report, signoff)
    return report


def _unique(rows: Iterable[Row], report: Report) -> dict[str, Row]:
    found: dict[str, Row] = {}
    for row in rows:
        name = row.get("id")
        if not name:
            report.error(row.at("id"), "the ID is empty")
        elif "\n" in name or ";" in name:
            report.error(row.at("id"), f"{name!r} is not an ID: one line without ;")
        elif name.casefold() in found:
            report.error(row.at("id"), f"the ID {name} is used twice")
        else:
            found[name.casefold()] = row
    return found


def _common(row: Row, report: Report) -> None:
    """The values of the lists, and what the status of a row needs."""
    for column in items.SHEETS[row.sheet]:
        value = row.get(column.key)
        if column.values and value not in column.values:
            report.error(row.at(column.key), f"{value!r} is not one of {', '.join(column.values)}" if value else f"{column.en} is empty")
    if not row.get("drafted_by"):
        report.error(row.at("drafted_by"), "Drafted by is empty")
    if row.get("status") == "reviewed":
        for key, name in (("reviewed_by", "Reviewed by"), ("review_date", "Review date")):
            if not row.get(key):
                report.error(row.at(key), f"the status is reviewed, and {name} is empty")
    if row.get("review_date") and not DATE.fullmatch(row.get("review_date")):
        report.error(row.at("review_date"), f"{row.get('review_date')!r} is not a date such as 2026-12-19")
    if row.get("status") == "out of scope" and not row.get("notes"):
        report.error(row.at("notes"), "out of scope needs its reason in Notes")


def _requirements(book: Book, text: Text, report: Report) -> dict[str, Row]:
    found = _unique(book.rows["requirements"], report)
    for row in book.rows["requirements"]:
        _common(row, report)
        if not row.get("statement"):
            report.error(row.at("statement"), "Statement is empty")
        section, problem = text.section(row.get("section"))
        if problem:
            report.error(row.at("section"), problem)
        if not row.get("quote"):
            report.error(row.at("quote"), "Quote is empty")
        for line in filter(None, map(squash, row.get("quote").splitlines())):
            _quote(row, line, section, text, report)
    return found


def _quote(row: Row, line: str, section: str | None, text: Text, report: Report) -> None:
    places = text.find(line, section) if section is not None else []
    if len(places) == 1:
        passage, start, end = places[0]
        passage.quoted.append((start, end))
    elif places:
        report.error(row.at("quote"), f"the quote fits {len(places)} texts of section {section}, so quote more: {brief(line)}")
    else:
        elsewhere = sorted({passage.section for passage, _, _ in text.find(line)})
        if elsewhere:
            report.error(row.at("quote"), f"the quote is in section {', '.join(elsewhere)}, not in {section}: {brief(line)}")
        else:
            report.error(row.at("quote"), f"the specification does not have this text: {brief(line)}")


def _notes(book: Book, text: Text, report: Report) -> None:
    for row in book.rows["spec_notes"]:
        section, problem = text.section(row.get("section"))
        if problem:
            report.error(row.at("section"), problem)
        for key, name in (("reason", "Reason"), ("drafted_by", "Drafted by")):
            if not row.get(key):
                report.error(row.at(key), f"{name} is empty")
        if section is None:
            continue
        start = squash(row.get("paragraph"))
        covered = list(text.under(section))
        if start:
            covered = [passage for passage in covered if passage.section == section and passage.text.startswith(start)]
            if len(covered) != 1:
                report.error(row.at("paragraph"), f"{len(covered)} texts of section {section} start so: {brief(start)}")
                continue
        for passage in covered:
            passage.noted = True
            if passage.quoted:
                report.warning(row.at("paragraph"), f"the note covers [{passage.id}], which a requirement quotes")


def _coverage(text: Text, report: Report) -> None:
    counted = [passage for passage in text.passages if passage.kind not in NO_REQUIREMENT]
    for passage in counted:
        if not passage.quoted and not passage.noted:
            report.error(f"[{passage.id}]", f"no requirement quotes this text, and no note covers it: {brief(passage.text)}")
        elif passage.quoted and not passage.noted:
            for part in passage.unquoted_parts():
                report.warning(f"[{passage.id}]", f"this part of a quoted text is in no quote: {brief(part)}")
    quoted = sum(bool(passage.quoted) for passage in counted)
    noted = sum(passage.noted and not passage.quoted for passage in counted)
    report.summary.append(f"specification: {len(counted)} texts, {quoted} quoted, {noted} covered by a note, {len(counted) - quoted - noted} left out")


def _items(book: Book, requirements: dict[str, Row], report: Report) -> list[items.Item]:
    listed, problems = book.items()
    for place, message in problems:
        report.error(place, message)
    names = _unique([item.row for item in listed], report)
    for name in sorted(names.keys() & requirements.keys()):
        report.error(names[name].at("id"), f"{names[name].get('id')} is also the ID of a requirement")
    verified = set()
    for item in listed:
        row = item.row
        _common(row, report)
        for key, name in (("title", "Title"), ("scenario", "Scenario"), ("check", "Check")):
            if not row.get(key) and not (key == "scenario" and row.get("method") in ("equivalence", "UNR", "review")):
                report.error(row.at(key), f"{name} is empty")
        refs = split_list(row.get("refs"))
        if not refs:
            report.error(row.at("refs"), "Refs is empty")
        for ref in refs:
            if ref.casefold() not in requirements:
                report.error(row.at("refs"), f"there is no requirement {ref}")
            elif row.get("status") != "out of scope":
                verified.add(ref.casefold())
    for name, row in requirements.items():
        if name not in verified and row.get("status") != "out of scope":
            report.error(row.at("id"), f"no item verifies {row.get('id')}")
    return listed


def _questions(book: Book, text: Text, report: Report, signoff: bool) -> None:
    _unique(book.rows["questions"], report)
    for row in book.rows["questions"]:
        _, problem = text.section(row.get("section"))
        if problem:
            report.error(row.at("section"), problem)
        for key, name in (("question", "Question"), ("raised_by", "Raised by")):
            if not row.get(key):
                report.error(row.at(key), f"{name} is empty")
        if row.get("answer") and not row.get("answered_by"):
            report.error(row.at("answered_by"), "the question has an answer, and Answered by is empty")
        if signoff and not row.get("answer"):
            report.error(row.at("answer"), f"{row.get('id')} has no answer")


def compare_registers(spec: dict[str, Any], block: gen_regs.Block) -> list[tuple[str, str]]:
    """Where the register table and the limits of the specification are not those of the register description."""
    japanese, tables = items.register_tables(spec)
    problems = []
    for name, wanted in (("registers", gen_regs.register_rows(block, japanese)), ("limits", gen_regs.limit_rows(block, japanese))):
        rows = [tuple(row["cells"]) for row in tables[name]]
        places = {tuple(row["cells"]): row["id"] for row in tables[name]}
        if not rows:
            continue
        problems += [(f"[{places[row]}]", f"the register description has no such row: {brief(' | '.join(row))}") for row in rows if row not in wanted]
        problems += [(tables[name][0]["section"], f"the specification has no such row: {brief(' | '.join(row))}") for row in wanted if row not in rows]
    return problems


def _registers(book: Book, block: gen_regs.Block, spec: dict[str, Any], report: Report) -> None:
    for place, message in compare_registers(spec, block):
        report.error(place, message)
    wanted = set()
    for sheet, values, row, differing in items.register_changes(book, block, spec):
        wanted.add(values["id"])
        if row is None:
            report.error(sheet, f"the row {values['id']} is missing. Run dv.py vplan registers")
        elif differing:
            report.error(row.at(next(iter(differing))), f"{values['id']} is not as generated. Run dv.py vplan registers")
    for sheet in ("requirements", "plan"):
        for row in book.rows[sheet]:
            if items.is_generated(sheet, row.get("id")) and row.get("id") not in wanted:
                report.error(row.at("id"), f"the register description gives no row {row.get('id')}. Remove it, or give it another ID")


# The runners that this repository gives, with what each of their options names
NAMES = {"regress/runners/sim.py": {"--test": "test", "--build": "build"}, "regress/runners/build.py": {"--build": "build"},
         "regress/runners/evidence.py": {"--assert": "assertion", "--cover": "cover", "--group": "covergroup"},
         "regress/runners/formal.py": {"--block": "formal target", "--assert": "assertion", "--cover": "cover"}}


def check_names(book: Book, tests: Iterable[str], labels: sim.Labels, root: Path, report: Report, targets: Iterable[str] = (), builds: Iterable[str] = (),
                proved: sim.Labels | None = None) -> None:
    """Every test, build, assertion, cover, covergroup and formal target that the plan names has to be in the sources.

    Without this a misspelt name shows only at the end of a regression. `proved` has the labels of the formal targets.
    """
    in_targets = proved or labels
    known = {"test": frozenset(tests), "assertion": labels.asserts, "cover": labels.covers, "covergroup": labels.groups, "formal target": frozenset(targets), "build": frozenset(builds)}
    general = {row.get("field"): row.get("value") for row in book.rows["defaults"]}.get("script", "")
    for item in book.items()[0]:
        for row in item.tests:
            script = row.get("script") or general
            if script and not (root / script).is_file():
                report.error(row.at("script"), f"there is no file {script}")
            try:
                words = shlex.split(row.get("args"))
            except ValueError as error:
                report.error(row.at("args"), f"the arguments cannot be split: {error}")
                continue
            what = None
            for word in words:
                if word.startswith("-"):
                    what = NAMES.get(script, {}).get(word)
                elif what and script == "regress/runners/formal.py" and what in ("assertion", "cover"):  # a label may stand after the path of an inner block
                    if word.rpartition(".")[2] not in (in_targets.asserts if what == "assertion" else in_targets.covers):
                        report.error(row.at("args"), f"there is no {what} {word} in a formal target")
                elif what and re.sub(r"^(?:\w+\[\d+\]\.)+", "", word) not in known[what]:  # a label in a generate loop stands after its scope
                    report.error(row.at("args"), f"there is no {what} {word}")


def _open_points(book: Book, listed: Sequence[items.Item], report: Report, signoff: bool) -> None:
    """What does not stop a draft, but stops the sign-off."""
    level = report.error if signoff else (lambda place, message: None)
    for sheet, rows in (("requirements", book.rows["requirements"]), ("plan", [item.row for item in listed])):
        open_rows = [row for row in rows if not row.get("reviewed_by") or row.get("status") in ("draft", "changed")]
        for row in open_rows:
            level(row.at("status"), f"{row.get('id')} is not reviewed")
        changed = sum(row.get("status") == "changed" for row in rows)
        report.summary.append(f"{sheet}: {len(rows)} rows, {len(rows) - len(open_rows)} reviewed, {changed} changed")
    unread = [row for row in book.rows["spec_notes"] if not row.get("reviewed_by")]
    for row in unread:
        level(row.at("reviewed_by"), "the note is not reviewed")
    report.summary.append(f"spec_notes: {len(book.rows['spec_notes'])} rows, {len(book.rows['spec_notes']) - len(unread)} reviewed")
    untested = [item for item in listed if not item.tests and item.row.get("method") != "review" and item.row.get("status") != "out of scope"]
    for item in untested:
        level(item.row.at("test"), f"{item.row.get('id')} has no test, so a regression never decides it")
    report.summary.append(f"items without a test: {len(untested)}")
    unanswered = sum(not row.get("answer") for row in book.rows["questions"])
    report.summary.append(f"questions: {len(book.rows['questions'])}, {unanswered} without an answer")


# A new version of the specification ---------------------------------------------------------------------------

@dataclass
class Change:
    what: str  # changed, moved, removed or added
    old: dict[str, Any] | None
    new: dict[str, Any] | None


def compare(old: dict[str, Any], new: dict[str, Any]) -> list[Change]:
    """The texts that differ. A text that only has another number in its section is the same text."""
    left = [(item, squash(item["text"])) for item in old["items"]]
    right = [(item, squash(item["text"])) for item in new["items"]]

    def pair(same: Any) -> list[tuple[dict[str, Any], dict[str, Any]]]:
        pairs = []
        for entry in list(left):
            match = next((other for other in right if same(entry, other)), None)
            if match is not None:
                left.remove(entry)
                right.remove(match)
                pairs.append((entry[0], match[0]))
        return pairs

    pair(lambda a, b: a[1] == b[1] and a[0]["section"] == b[0]["section"])
    changes = [Change("moved", *entry) for entry in pair(lambda a, b: a[1] == b[1])]
    scores = sorted(((difflib.SequenceMatcher(None, a[1], b[1], autojunk=False).ratio(), i, j) for i, a in enumerate(left) for j, b in enumerate(right)
                     if a[0]["section"] == b[0]["section"] and (a[0]["kind"] == "row") == (b[0]["kind"] == "row")), key=lambda score: (-score[0], score[1], score[2]))
    used_left: set[int] = set()
    used_right: set[int] = set()
    for score, i, j in scores:
        if score >= 0.5 and i not in used_left and j not in used_right:
            used_left.add(i)
            used_right.add(j)
            changes.append(Change("changed", left[i][0], right[j][0]))
    changes += [Change("removed", entry[0], None) for i, entry in enumerate(left) if i not in used_left]
    changes += [Change("added", None, entry[0]) for j, entry in enumerate(right) if j not in used_right]
    order = {id(item): number for number, item in enumerate([*old["items"], *new["items"]])}
    return sorted(changes, key=lambda change: order[id(change.old or change.new)])


def affected(book: Book, old: dict[str, Any], changes: Sequence[Change]) -> tuple[dict[str, list[Row]], list[Row], list[Row]]:
    """The requirements that quote each text that is no longer the same, the items that cite them, and the notes in such sections."""
    text = Text(old)
    gone = {change.old["id"] for change in changes if change.old is not None}
    by_text: dict[str, list[Row]] = {}
    names = set()
    for row in book.rows["requirements"]:
        section, _ = text.section(row.get("section"))
        for line in filter(None, map(squash, row.get("quote").splitlines())):
            for passage, _, _ in text.find(line, section) or text.find(line):
                if passage.id in gone:
                    names.add(row.get("id").casefold())
                    if row not in by_text.setdefault(passage.id, []):
                        by_text[passage.id].append(row)
    cited = [item.row for item in book.items()[0] if names & {ref.casefold() for ref in split_list(item.row.get("refs"))}]
    touched = {(entry or {}).get("section") or FRONT for change in changes for entry in (change.old, change.new) if entry is not None}
    notes = []
    for row in book.rows["spec_notes"]:
        section, _ = text.section(row.get("section"))
        if section is None:
            continue
        start = squash(row.get("paragraph"))
        if (any(passage.id in gone for passage in text.under(section) if passage.section == section and passage.text.startswith(start)) if start
                else any(number == section or number.startswith(section + ".") for number in touched)):
            notes.append(row)
    return by_text, cited, notes


def mark(book: Book, rows: Iterable[Row]) -> int:
    count = 0
    for row in rows:
        if row.get("status") != "changed":
            book.put(row.sheet, row.number, {"status": "changed"})
            row.values["status"] = "changed"
            count += 1
    return count
