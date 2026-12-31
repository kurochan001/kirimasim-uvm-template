# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/items.py, scripts/items_check.py and the commands of dv.py vplan, on a small specification."""

import contextlib
import datetime
import io
import json
import re
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import dv  # noqa: E402
import gen_regs  # noqa: E402
import items  # noqa: E402
import items_check  # noqa: E402
import sim  # noqa: E402
import toolchain  # noqa: E402
import vplan  # noqa: E402

try:
    import openpyxl
except ImportError:
    openpyxl = None

REGISTERS = """
schema = "kirimasim-uvm-template.regs/1"
[block]
name = "toy_regs"
address_width = 8
[outputs]
rtl = "toy.sv"
uvm = "toy_pkg.sv"
header = "toy.h"
document = "toy.md"
document_ja = "toy.ja.md"
[[register]]
name = "CTRL"
offset = 0x0
field = [{ name = "GO", bits = "0", access = "RW", reset = 0, text = "Starts.", text_ja = "始める。" }]
[[register]]
name = "SIZE"
offset = 0x4
field = [{ name = "N", bits = "7:0", access = "RW", reset = 1, min = 1, max = 9, text = "Entries.", text_ja = "数。" }]
"""
BLOCK = gen_regs.read_description(REGISTERS)


def specification(japanese=False, change=None):
    """A specification as vplan/spec.json holds it. `change` may edit the list of its items."""
    heads = gen_regs.HEADS_JA if japanese else gen_regs.HEADS
    spec = vplan.Specification([vplan.Section("1", "Overview", 1, []), vplan.Section("2", "Registers", 1, []),
                                vplan.Section("3", "Functions", 1, []), vplan.Section("3.1", "Queue", 2, ["Functions"])])
    entries = [("1", "paragraph", "The block copies data."), ("1", "paragraph", "It was drawn by hand.")]
    for name, rows in (("registers", gen_regs.register_rows(BLOCK, japanese)), ("limits", gen_regs.limit_rows(BLOCK, japanese))):
        entries += [("2", "header", heads[name]), *(("2", "row", (row, heads[name])) for row in rows)]
    entries += [("3.1", "paragraph", "A full queue takes no entry. The writer waits."), ("3.1", "list", "The first entry leaves first"),
                ("3.1", "paragraph", "The first entry leaves first, and no entry is lost.")]
    if change:
        change(entries)
    counts = {}
    for section, kind, text in entries:
        counts[section] = counts.get(section, 0) + 1
        item = vplan.Item(f"{section or 0}#{counts[section]}", kind, section, text if isinstance(text, str) else "")
        if kind == "row":
            item.table, item.cells, item.header, item.text = 1, list(text[0]), list(text[1]), " | ".join(text[0])
        elif kind == "header":
            item.table, item.cells, item.text = 1, list(text), " | ".join(text)
        spec.items.append(item)
    return json.loads(vplan.as_json(spec, "toy.docx", "0" * 64))


REQUIREMENT = {"id": "RQ-Q-01", "section": "3.1 Queue", "quote": "A full queue takes no entry. The writer waits.\nThe first entry leaves first",
               "statement": "The queue keeps the order and refuses entries when full.", "kind": "function", "status": "draft", "drafted_by": "A model"}
SECOND = {**REQUIREMENT, "id": "RQ-Q-02", "quote": "The first entry leaves first, and no entry is lost.", "statement": "No entry is lost."}
ITEM = {"id": "Q-ORDER", "title": "Order", "priority": 1, "refs": "RQ-Q-01; RQ-Q-02", "method": "simulation", "scenario": "Fill and drain.",
        "check": "The order is kept.", "status": "draft", "drafted_by": "A model"}
NOTE = {"section": "1 Overview", "reason": "An introduction", "drafted_by": "A model"}


@unittest.skipUnless(openpyxl, "openpyxl is not installed")
class Base(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name).resolve()
        self.path = self.work / "toy_items.xlsx"

    def book(self, spec=None, japanese=False, rows=None):
        """A workbook without an error: the generated rows, and the rows above."""
        items.new_workbook(japanese, "toy").save(self.path)
        book = items.Book(self.path)
        items.write_registers(book, BLOCK, spec or specification())
        for sheet, values in rows or [("requirements", REQUIREMENT), ("requirements", SECOND), ("plan", ITEM), ("spec_notes", NOTE)]:
            book.add(sheet, values)
        book.save()
        return items.Book(self.path)

    def change(self, sheet, name, **values):
        """Change the row with this ID, and read the workbook again."""
        book = items.Book(self.path)
        row = next(row for row in book.rows[sheet] if row.get("id") == name)
        book.put(sheet, row.number, values)
        book.save()
        return items.Book(self.path)

    def errors(self, book, spec=None, block=BLOCK, **options):
        report = items_check.check(book, spec or specification(), block, **options)
        return [f"{place}: {message}" for level, place, message in report.problems if level == "error"]

    def warnings(self, book, spec=None):
        return [message for level, _, message in items_check.check(book, spec or specification(), BLOCK).problems if level == "warning"]

    def command(self, *arguments):
        with contextlib.redirect_stdout(io.StringIO()) as text, contextlib.redirect_stderr(text):
            return dv.main(["vplan", *map(str, arguments)]), text.getvalue()


class LayoutTest(Base):
    def test_both_languages_read_the_same(self):
        for japanese in (False, True):
            items.new_workbook(japanese, "toy").save(self.path)
            book = items.Book(self.path)
            self.assertEqual((book.problems, book.japanese, book.workbook.sheetnames), ([], japanese, list(items.SHEETS)))
            self.assertEqual(book.about["name"], "toy")
            self.assertEqual([table.displayName for sheet in book.workbook for table in sheet.tables.values()], [f"t_{name}" for name in items.SHEETS])

    def test_the_guide_names_columns_that_exist(self):
        for sheet, key, english, japanese in items.GUIDE:
            self.assertIn(key, [column.key for column in items.SHEETS[sheet]])
            self.assertTrue(english and japanese)

    def test_a_list_of_values_has_no_comma_inside_and_fits_excel(self):
        for columns in items.SHEETS.values():
            for column in columns:
                self.assertFalse(any("," in value for value in column.values))
                self.assertLessEqual(len(",".join(column.values)), 255)

    def test_the_committed_templates_are_those_of_the_command(self):
        for end, japanese in ((".xlsx", False), (".ja.xlsx", True)):
            self.assertEqual(items.template_differs(ROOT / "docs/templates" / f"items_template{end}", items.new_workbook(japanese, "my_block")), [])

    def test_a_changed_template_is_found(self):
        items.new_workbook(False, "toy").save(self.path)
        workbook = openpyxl.load_workbook(self.path)
        workbook["plan"]["B1"] = "Name"
        workbook["plan"].data_validations.dataValidation.pop()
        workbook.save(self.path)
        self.assertEqual(items.template_differs(self.path, items.new_workbook(False, "toy")), ["plan: the cells differ B1", "plan: the lists differ"])

    def test_rows_grow_the_table_and_keep_the_lists(self):
        book = self.book()
        sheet = book.workbook["requirements"]
        self.assertEqual(sheet.tables["t_requirements"].ref, f"A1:J{len(book.rows['requirements']) + 1}")
        self.assertEqual(len(sheet.data_validations.dataValidation), 2)
        self.assertEqual(book.problems, [])

    def test_the_form_of_a_workbook(self):
        self.book()
        workbook = openpyxl.load_workbook(self.path)
        workbook["requirements"]["D2"] = "=1+1"
        workbook["requirements"]["K1"] = "Extra"
        workbook["plan"]["C1"] = None
        del workbook["questions"]
        workbook["spec_notes"]["A9"] = "far below"
        workbook.save(self.path)
        messages = [f"{level} {place}: {message}" for level, place, message in items.Book(self.path).problems]
        for wanted in ("error requirements!D2: a formula", "warning requirements!K1: the column Extra", "error plan: the sheet has no column Priority",
                       "error questions: the workbook has no such sheet", "warning spec_notes: rows stand outside the Excel table"):
            self.assertTrue(any(message.startswith(wanted) for message in messages), (wanted, messages))

    def test_a_table_from_before_the_last_columns(self):
        self.book()
        workbook = openpyxl.load_workbook(self.path)
        sheet = workbook["plan"]
        self.assertEqual([cell.value for cell in sheet[1][-4:]], ["Measurements", "Formal", "Functional coverage", "Experiment evidence"])
        sheet.delete_cols(sheet.max_column - 3, 4)
        table = sheet.tables["t_plan"]
        del table.tableColumns[-4:]
        table.ref = table.autoFilter.ref = table.ref.replace("AA", "W")
        workbook.save(self.path)
        book = items.Book(self.path)
        self.assertEqual([problem for problem in book.problems if problem[0] == "error"], [])
        for key in ("measurements", "formal", "functional_coverage", "experiment"):
            with self.assertRaisesRegex(toolchain.ToolError, f"no column for {key}"):
                book.put("plan", 2, {key: "{}"})

    def test_files_that_are_no_workbook(self):
        for data in (None, b"text"):
            if data:
                self.path.write_bytes(data)
            with self.assertRaises(toolchain.ToolError):
                items.Book(self.path)

    def test_a_number_is_kept_as_a_number(self):
        self.book()
        book = self.change("plan", "Q-ORDER", priority="2", title="3")
        row = next(row for row in book.rows["plan"] if row.get("id") == "Q-ORDER")
        cell = lambda key: book.workbook["plan"].cell(row.number, book.columns["plan"][key]).value
        self.assertEqual((cell("priority"), cell("title"), row.get("priority")), (2, "3", "2"))
        self.assertEqual([items._number(value) for value in ("1.5", "", None, "W3", 4)], [1.5, "", None, "W3", 4])

    def test_a_text_that_starts_with_an_equals_sign_stays_text(self):
        book = self.book()
        book.add("questions", {"id": "Q-01", "section": "3.1", "question": "=1+1", "raised_by": "A model"})
        book.save()
        self.assertEqual(items.Book(self.path).rows["questions"][0].get("question"), "=1+1")


class RegistersTest(Base):
    def test_rows_of_the_description(self):
        for japanese in (False, True):
            spec = specification(japanese)
            requirements, checks = items.register_rows(BLOCK, spec)
            self.assertEqual([row["id"] for row in requirements], ["RQ-REG-CTRL", "RQ-REG-SIZE", "RQ-REG-LIMITS"])
            self.assertEqual([row["id"] for row in checks], ["REG-RESET", "REG-ACCESS", "REG-LIMITS", "REG-REFUSED"])
            self.assertEqual(checks[0]["refs"], "RQ-REG-CTRL; RQ-REG-SIZE")
            text = items_check.Text(spec)
            for row in requirements:
                for line in row["quote"].splitlines():
                    self.assertEqual(len(text.find(items_check.squash(line), "2")), 1, line)

    def test_the_rows_speak_only_of_what_the_registers_have(self):
        everything = gen_regs.read_description((ROOT / "tests/reuse/timer_regs.toml").read_text(encoding="utf-8"))
        for japanese, time, copy in ((False, "is accepted", "copy of a register"), (True, "書ける時", "使わない組")):
            _, checks = items.register_rows(BLOCK, specification(japanese))
            said = " ".join(text for row in checks for text in row.values())
            self.assertNotIn(copy, said)
            self.assertNotIn(time, said)
            self.assertIn(time, items._fitting(items.REGISTER_ITEMS[2][2]["scenario"][japanese], everything))
            for part, pairs in items.ONLY_WITH.items():   # each part stands in one of the texts
                old, _ = pairs[japanese]
                self.assertEqual(sum(old in texts[japanese] for _, _, fields in items.REGISTER_ITEMS for texts in fields.values()), 1, part)

    def test_a_second_run_changes_nothing_and_a_wrong_row_is_corrected(self):
        self.book()
        book = self.change("requirements", "RQ-REG-CTRL", quote="edited", status="reviewed", reviewed_by="maintainer", review_date="2026-12-19")
        self.assertTrue(any("RQ-REG-CTRL is not as generated" in error for error in self.errors(book)))
        self.assertEqual(items.write_registers(book, BLOCK, specification()), ["corrected RQ-REG-CTRL: quote"])
        self.assertEqual(items.write_registers(book, BLOCK, specification()), [])
        self.assertEqual(next(row for row in book.rows["requirements"] if row.get("id") == "RQ-REG-CTRL").get("status"), "changed")

    def test_references_that_a_person_added_stay(self):
        self.book()
        refs = "RQ-REG-CTRL; RQ-REG-SIZE; RQ-Q-01"
        book = self.change("plan", "REG-REFUSED", refs=refs)
        self.assertEqual(self.errors(book), [])
        self.assertEqual(items.write_registers(book, BLOCK, specification()), [])

    def test_missing_and_left_over_rows(self):
        book = self.book(rows=[("requirements", {**REQUIREMENT, "id": "RQ-REG-OLD"}), ("requirements", SECOND),
                               ("plan", {**ITEM, "refs": "RQ-REG-OLD; RQ-Q-02"}), ("spec_notes", NOTE)])
        self.assertEqual([error.partition(": ")[2] for error in self.errors(book)],
                         ["the register description gives no row RQ-REG-OLD. Remove it, or give it another ID"])
        items.new_workbook(False, "toy").save(self.path)
        self.assertIn("requirements: the row RQ-REG-CTRL is missing. Run dv.py vplan registers", self.errors(items.Book(self.path)))

    def test_a_table_that_differs_from_the_description(self):
        def edit(entries):
            entries[3] = ("2", "row", (("0x000", "CTRL", "GO", "0", "RO", "0x0", "Starts."), gen_regs.HEADS["registers"]))
        self.assertEqual([message.partition(":")[0] for _, message in items_check.compare_registers(specification(change=edit), BLOCK)],
                         ["the register description has no such row", "the specification has no such row"])
        self.assertEqual(items_check.compare_registers(specification(), BLOCK), [])
        with self.assertRaisesRegex(toolchain.ToolError, "no table"):
            items.register_tables(specification(change=lambda entries: entries.__delitem__(slice(2, 5))))


class CheckTest(Base):
    def test_a_complete_table_has_no_error(self):
        self.assertEqual(self.errors(self.book()), [])
        japanese = specification(japanese=True)
        self.assertEqual(self.errors(self.book(japanese, japanese=True), japanese), [])

    def test_one_fault_at_a_time(self):
        faults = (
            ("requirements", "RQ-Q-01", {"quote": "A full queue refuses entries."}, "the specification does not have this text"),
            ("requirements", "RQ-Q-01", {"section": "1 Overview"}, "the quote is in section 3.1, not in 1"),
            ("requirements", "RQ-Q-01", {"section": "3.1 Pipe"}, "section 3.1 has the heading 'Queue'"),
            ("requirements", "RQ-Q-01", {"section": "9"}, "the specification has no section 9"),
            ("requirements", "RQ-Q-01", {"quote": "The first entry leaves first"}, "[3.1#1]: no requirement quotes this text"),
            ("requirements", "RQ-Q-01", {"quote": "entry"}, "the quote fits 3 texts of section 3.1"),
            ("requirements", "RQ-Q-01", {"statement": None}, "Statement is empty"),
            ("requirements", "RQ-Q-01", {"kind": "feature"}, "'feature' is not one of"),
            ("requirements", "RQ-Q-01", {"drafted_by": None}, "Drafted by is empty"),
            ("requirements", "RQ-Q-01", {"status": "reviewed"}, "the status is reviewed, and Reviewed by is empty"),
            ("requirements", "RQ-Q-01", {"status": "out of scope"}, "out of scope needs its reason"),
            ("requirements", "RQ-Q-01", {"review_date": "19 Dec"}, "is not a date"),
            ("requirements", "RQ-Q-01", {"id": "RQ-Q-02"}, "the ID RQ-Q-02 is used twice"),
            ("plan", "Q-ORDER", {"refs": "RQ-Q-01"}, "no item verifies RQ-Q-02"),
            ("plan", "Q-ORDER", {"refs": "RQ-Q-01; RQ-Q-02; RQ-Q-03"}, "there is no requirement RQ-Q-03"),
            ("plan", "Q-ORDER", {"refs": None}, "Refs is empty"),
            ("plan", "Q-ORDER", {"method": "simulation, assertion"}, "is not one of simulation"),
            ("plan", "Q-ORDER", {"priority": 4}, "'4' is not one of 1, 2, 3"),
            ("plan", "Q-ORDER", {"check": None}, "Check is empty"),
            ("plan", "Q-ORDER", {"scenario": None}, "Scenario is empty"),
            ("plan", "Q-ORDER", {"id": "RQ-Q-01"}, "is also the ID of a requirement"),
        )
        for sheet, name, values, message in faults:
            with self.subTest(message=message):
                self.book()
                found = self.errors(self.change(sheet, name, **values))
                self.assertTrue(any(message in error for error in found), found)

    def test_the_names_of_tests_and_properties(self):
        labels = sim.Labels(frozenset({"ap_x"}), frozenset({"cp_x"}), frozenset({"cg_x"}))
        proved = sim.Labels(frozenset({"ap_f", "am_inner"}), frozenset({"cp_f", "case_am_inner"}), frozenset())
        runner, evidence, checker = "regress/runners/sim.py", "regress/runners/evidence.py", "regress/runners/formal.py"
        for script, args, wanted in (
                (runner, "--test t_a", None), (runner, "--test t_b", "there is no test t_b"), (runner, '--test "t_a', "the arguments cannot be split"),
                (evidence, "--assert ap_x --cover cp_x --group cg_x", None), (evidence, "--assert ap_x ap_y --cover cp_x", "there is no assertion ap_y"),
                (evidence, "--cover ap_x", "there is no cover ap_x"), (evidence, "--group cg_y", "there is no covergroup cg_y"),
                (runner, "--test t_a t_b --build one", "there is no test t_b"), (runner, "--test t_a --build two", "there is no build two"),
                ("regress/runners/build.py", "--build one", None), ("regress/runners/build.py", "--build one two", "there is no build two"),
                (checker, "--block b_a --assert ap_f u_a.u_b.am_inner gen[0].ap_f --cover cp_f u_a.u_b.case_am_inner", None),
                (checker, "--block b_a --assert ap_x --cover cp_f", "there is no assertion ap_x in a formal target"),
                (checker, "--block b_a --assert ap_f --cover u_a.cp_x", "there is no cover u_a.cp_x in a formal target"),
                (checker, "--block b_b --assert ap_f --cover cp_f", "there is no formal target b_b"),
                ("regress/none.py", "--test t_b", "there is no file regress/none.py"), ("scripts/dv.py", "--test t_b", None)):
            with self.subTest(args=args, script=script):
                self.book()
                report = items_check.Report()
                items_check.check_names(self.change("plan", "Q-ORDER", test="one", script=script, args=args), ["t_a"], labels, ROOT, report, ["b_a"], ["one"], proved)
                self.assertEqual(len(report.problems), int(wanted is not None), report.problems)
                if wanted:
                    self.assertIn(wanted, report.problems[0][2])

    def test_a_quote_is_compared_without_its_typography(self):
        spec = specification(change=lambda entries: entries.append(("3.1", "paragraph", "Set “A” to 0 – or ＦＩＦＯ\u00a0mode.")))
        rows = [("requirements", REQUIREMENT), ("requirements", SECOND), ("requirements", {**SECOND, "id": "RQ-Q-03", "quote": 'Set "A" to 0 -  or FIFO mode.'}),
                ("plan", {**ITEM, "refs": "RQ-Q-01; RQ-Q-02; RQ-Q-03"}), ("spec_notes", NOTE)]
        self.assertEqual(self.errors(self.book(spec, rows=rows), spec), [])

    def test_a_quote_ends_at_a_word(self):
        text = items_check.Text(specification())
        self.assertEqual(text.find("A full queue takes no ent"), [])
        self.assertEqual(len(text.find("full queue takes no entry")), 1)

    def test_a_sentence_that_is_left_out_is_a_warning(self):
        self.book()
        book = self.change("requirements", "RQ-Q-01", quote="A full queue takes no entry.\nThe first entry leaves first")
        self.assertEqual(self.errors(book), [])
        self.assertEqual([message for message in self.warnings(book) if "in no quote" in message],
                         ["this part of a quoted text is in no quote: The writer waits."])

    def test_notes(self):
        rows = [("requirements", REQUIREMENT), ("requirements", SECOND), ("plan", ITEM)]
        one = {**NOTE, "paragraph": "The block copies"}
        self.assertEqual([error.partition(":")[0] for error in self.errors(self.book(rows=[*rows, ("spec_notes", one)]))], ["[1#2]"])
        for note, message in (({**NOTE, "paragraph": "No such start"}, "0 texts of section 1 start so"), ({**NOTE, "reason": None}, "Reason is empty")):
            self.assertTrue(any(message in error for error in self.errors(self.book(rows=[*rows, ("spec_notes", note)]))), message)
        both = self.book(rows=[*rows, ("spec_notes", NOTE), ("spec_notes", {**NOTE, "section": "3 Functions"})])
        self.assertTrue(any("which a requirement quotes" in message for message in self.warnings(both)))

    def test_a_note_on_section_1_says_nothing_about_section_10(self):
        spec = specification(change=lambda entries: entries.append(("10", "paragraph", "A late rule.")))
        self.assertEqual([error.partition(":")[0] for error in self.errors(self.book(spec), spec)], ["[10#1]"])

    def test_an_item_out_of_scope_verifies_nothing(self):
        self.book()
        found = self.errors(self.change("plan", "Q-ORDER", status="out of scope", notes="Not now"))
        self.assertEqual([error.partition(": ")[2] for error in found], ["no item verifies RQ-Q-01", "no item verifies RQ-Q-02"])

    def test_the_text_before_the_first_heading_is_section_0(self):
        spec = specification(change=lambda entries: entries.insert(0, ("", "paragraph", "Version 1.")))
        rows = [("requirements", REQUIREMENT), ("requirements", SECOND), ("plan", ITEM), ("spec_notes", NOTE)]
        self.assertEqual([error.partition(":")[0] for error in self.errors(self.book(spec, rows=rows), spec)], ["[0#1]"])
        self.assertEqual(self.errors(self.book(spec, rows=[*rows, ("spec_notes", {**NOTE, "section": "0"})]), spec), [])
        self.assertTrue(any("has the section 0" in error for error in self.errors(self.book(spec, rows=[*rows, ("spec_notes", {**NOTE, "section": None, "paragraph": "Version"})]), spec)))

    def test_one_item_with_two_tests(self):
        rows = [("requirements", REQUIREMENT), ("requirements", SECOND), ("plan", {**ITEM, "test": "t_order"}), ("plan", {"test": "t_order_2"}), ("spec_notes", NOTE)]
        book = self.book(rows=rows)
        self.assertEqual([len(item.tests) for item in book.items()[0]][-1], 2)
        self.assertEqual(self.errors(book), [])
        book = self.book(rows=[*rows[:3], ("plan", {"test": "t_order_2", "method": "assertion"}), rows[-1]])
        self.assertTrue(any("the row goes on with Q-ORDER" in error for error in self.errors(book)))

    def test_what_is_open_stops_the_signoff_alone(self):
        book = self.book(rows=[("requirements", REQUIREMENT), ("requirements", SECOND), ("plan", ITEM), ("spec_notes", NOTE),
                               ("questions", {"id": "Q-01", "section": "3.1", "question": "And when it is empty?", "raised_by": "A model"})])
        self.assertEqual(self.errors(book), [])
        found = self.errors(book, signoff=True)
        for message in ("RQ-Q-01 is not reviewed", "Q-ORDER is not reviewed", "Q-ORDER has no test", "the note is not reviewed", "Q-01 has no answer"):
            self.assertTrue(any(message in error for error in found), message)

    def test_a_date_cell_is_read_as_text(self):
        self.book()
        book = self.change("requirements", "RQ-Q-01", status="reviewed", reviewed_by="maintainer", review_date=datetime.date(2026, 12, 19))
        self.assertEqual(self.errors(book), [])


class DiffTest(Base):
    def test_changes_between_two_versions(self):
        def edit(entries):
            entries[0] = ("1", "paragraph", "The block copies and fills data.")
            del entries[1]
            entries.insert(1, ("1", "paragraph", "Entirely new words stand here now"))
            entries[-2] = ("2", "list", entries[-2][2])
        old, new = specification(), specification(change=edit)
        changes = items_check.compare(old, new)
        self.assertEqual(sorted((change.what, (change.old or change.new)["id"]) for change in changes),
                         [("added", "1#2"), ("changed", "1#1"), ("moved", "3.1#2"), ("removed", "1#2")])
        self.assertEqual(items_check.compare(old, old), [])

    def test_a_text_that_only_has_another_number_is_the_same(self):
        new = specification(change=lambda entries: entries.insert(0, ("1", "paragraph", "A first line.")))
        self.assertEqual([change.what for change in items_check.compare(specification(), new)], ["added"])

    def test_the_rows_that_rest_on_a_change_are_marked(self):
        def edit(entries):
            entries[-1] = ("3.1", "paragraph", "The first entry leaves first, and one entry may be lost.")
        book, old = self.book(), specification()
        quoting, cited, notes = items_check.affected(book, old, items_check.compare(old, specification(change=edit)))
        self.assertEqual({name: [row.get("id") for row in rows] for name, rows in quoting.items()}, {"3.1#3": ["RQ-Q-02"]})
        self.assertEqual(([row.get("id") for row in cited], notes), (["Q-ORDER"], []))
        self.assertEqual(items_check.mark(book, [*quoting["3.1#3"], *cited]), 2)
        book.save()
        changed = [row.get("id") for sheet in ("requirements", "plan") for row in items.Book(self.path).rows[sheet] if row.get("status") == "changed"]
        self.assertEqual(changed, ["RQ-Q-02", "Q-ORDER"])

    def test_a_note_on_a_changed_section_is_named(self):
        old, new = specification(), specification(change=lambda entries: entries.insert(0, ("1", "paragraph", "It must never stop.")))
        self.assertEqual([row.get("section") for row in items_check.affected(self.book(), old, items_check.compare(old, new))[2]], ["1 Overview"])


class CommandTest(Base):
    def setUp(self):
        super().setUp()
        self.spec, self.registers = self.work / "spec.json", self.work / "toy.toml"
        self.spec.write_text(json.dumps(specification()), encoding="utf-8")
        self.registers.write_text(REGISTERS, encoding="utf-8")

    def test_template_registers_check_and_export(self):
        self.assertEqual(self.command("template", "--kind", "items", "--out", self.path, "--name", "toy")[0], 0)
        self.assertEqual(self.command("template", "--kind", "items", "--out", self.path)[0], 1)
        where = ("--workbook", self.path, "--spec", self.spec)
        self.assertEqual(self.command("registers", *where)[0], 1)
        code, text = self.command("registers", *where, "--registers", self.registers)
        self.assertEqual(code, 0)
        self.assertIn("added RQ-REG-CTRL", text)
        self.assertEqual(items.Book(self.path).about, {"name": "toy", "source.spec": "toy.docx", "source.spec_sha256": "0" * 64, "source.registers": "toy.toml"})
        with mock.patch.object(toolchain, "ROOT", self.work), mock.patch.object(dv, "_check_regress"):
            code, text = self.command("check", *where)
            self.assertEqual(code, 1)
            self.assertIn("no requirement quotes this text", text)
            self.book()
            self.assertEqual(self.command("registers", *where, "--registers", self.registers)[0], 0)
            code, text = self.command("check", *where)
            self.assertEqual((code, "0 error(s)" in text), (0, True), text)
            self.spec.write_text(json.dumps({**specification(), "source_sha256": "1" * 64}), encoding="utf-8")
            self.assertIn("source.spec_sha256 is 000", self.command("check", *where)[1])

    def test_a_part_that_was_not_run_is_no_pass(self):
        self.book()
        with mock.patch.object(toolchain, "ROOT", self.work), mock.patch.object(toolchain, "find_repository", lambda name: None):
            self.command("registers", "--workbook", self.path, "--spec", self.spec, "--registers", self.registers)
            code, text = self.command("check", "--workbook", self.path, "--spec", self.spec)
        self.assertEqual(code, 3, text)
        self.assertIn("not run: plan validate was not run", text)

    def test_what_regress_finds_is_reported(self):
        done = mock.Mock(returncode=1, stderr="", stdout="x.xlsx:plan!E1: warning: the column 'Method' is not known; it is kept for the report\n"
                         "x.xlsx:plan!A2: warning: the item has no test\nx.xlsx:plan!O2: error: the build 'b' is not defined\n")
        report = items_check.Report()
        with mock.patch.object(toolchain, "run_regress", lambda arguments: done):
            dv._check_regress(self.path, report)
        self.assertEqual(report.problems, [("error", "plan!O2", "kirimasim-regress: the build 'b' is not defined")])

    def test_a_table_with_an_error_writes_no_copy(self):
        self.book()
        done = mock.Mock(returncode=1, stdout="toy_items.xlsx:plan!O2: error: wrong\n", stderr="")
        with mock.patch.object(toolchain, "run_regress", lambda arguments: done):
            code, said = self.command("export", "--workbook", self.path)
        self.assertEqual((code, "nothing is written" in said, self.path.with_suffix(".sheets.toml").exists()), (1, True, False), said)

    def test_the_copy_of_every_sheet(self):
        self.book()
        done = mock.Mock(returncode=0, stdout="", stderr="")
        with mock.patch.object(toolchain, "run_regress", lambda arguments: done):
            self.assertEqual(self.command("export", "--workbook", self.path, "--check")[0], 1)
            self.assertEqual(self.command("export", "--workbook", self.path)[0], 0)
            self.assertEqual(self.command("export", "--workbook", self.path, "--check")[0], 0)
            self.change("plan", "Q-ORDER", notes="New")
            code, said = self.command("export", "--workbook", self.path, "--check")
            self.assertEqual((code, "toy_items.sheets.toml: differs from the workbook" in said), (1, True))
        self.assertNotIn(str(self.work), self.path.with_suffix(".sheets.toml").read_text(encoding="utf-8"))

    def test_the_one_item_table_of_a_directory(self):
        with self.assertRaisesRegex(toolchain.ToolError, "0 files"):
            items.find_workbook(self.work)
        self.book()
        self.assertEqual(items.find_workbook(self.work), self.path)
        (self.work / "~$toy_items.xlsx").write_bytes(b"")  # Excel has the workbook open
        self.assertEqual(items.find_workbook(self.work), self.path)


class PinTest(unittest.TestCase):
    def test_requirements_has_the_pins_of_the_lock_file(self):
        found = re.findall(r"^(\S+)==(\S+) --hash=sha256:([0-9a-f]{64})$", (ROOT / "requirements.txt").read_text(encoding="utf-8"), re.MULTILINE)
        wanted = [(name, entry["version"], entry["wheel_sha256"]) for name, entry in toolchain.load_lock().items() if "wheel_sha256" in entry]
        self.assertEqual(found, wanted)

    def test_without_openpyxl_the_command_says_what_to_install(self):
        with mock.patch.dict(sys.modules, {"openpyxl": None}), contextlib.redirect_stderr(io.StringIO()) as text:
            self.assertEqual(dv.main(["vplan", "template", "--kind", "items", "--out", "never.xlsx"]), 3)
        self.assertIn("requirements.txt", text.getvalue())


if __name__ == "__main__":
    unittest.main()
