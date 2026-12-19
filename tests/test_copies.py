# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/copies.py: the TOML copies, and the way back to a workbook."""

import contextlib
import io
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import copies  # noqa: E402
import dv  # noqa: E402
import items  # noqa: E402
import plan  # noqa: E402
import toolchain  # noqa: E402

try:
    import openpyxl
except ImportError:
    openpyxl = None

HARD = ["plain", "=1+1", 'a "quoted" word', "back\\slash", "two\nlines", 'a line\n"""\nand a last one"', 'ends in quotes\n""', "a\\\nb",
        "tab\there", "日本語\n次の行", "# no comment", "2", "2026-12-20", "true", "\x7f", "[[plan]]"]


@unittest.skipUnless(openpyxl, "openpyxl is not installed")
class CopyTest(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name).resolve()

    def there_and_back(self, book):
        """The workbook that comes back from the copy of this one."""
        copy = copies.copy_path(book).name
        (self.work / copy).write_text(copies.as_toml(book, "x.xlsx"), encoding="utf-8")
        out = self.work / "back.xlsx"
        out.unlink(missing_ok=True)
        copies.restore(self.work / copy, out)
        return type(book)(out)

    def test_the_workbooks_of_the_example_come_back_whole(self):
        for path, kind, seen in ((items.find_workbook(ROOT / "vplan"), items.Book, items.content), (plan.find_workbook(ROOT / "vplan"), plan.Plan, plan.content)):
            book = kind(path)
            back = self.there_and_back(book)
            self.assertEqual(copies.left_out(book), [])
            self.assertEqual(copies.as_toml(back, "x.xlsx"), copies.as_toml(book, "x.xlsx"))
            before, after = seen(book.workbook), seen(back.workbook)
            for title in before:
                for part in before[title]:
                    self.assertEqual(after[title][part], before[title][part], f"{path.name}, {title}, {part}")
            for sheet in book.workbook.worksheets:
                for cell in (cell for row in sheet.iter_rows() for cell in row if cell.value is not None):
                    self.assertIs(type(back.workbook[sheet.title][cell.coordinate].value), type(cell.value), f"{sheet.title}!{cell.coordinate}")

    def test_every_text_comes_back(self):
        path = self.work / "toy_items.xlsx"
        items.new_workbook(True, "toy").save(path)
        book = items.Book(path)
        for number, text in enumerate(HARD):
            book.add("questions", {"id": f"Q-{number:02}", "question": text})
        book.save()
        back = self.there_and_back(items.Book(path))
        self.assertEqual([row.get("question") for row in back.rows["questions"]], HARD)
        self.assertTrue(back.japanese)

    def test_a_key_is_the_english_heading(self):
        for kind, _ in copies.KINDS.values():
            for title, columns in kind.layout.items():
                keys = [copies.key_of(column) for column in columns]
                self.assertEqual(len(set(keys)), len(keys), title)
                self.assertTrue(all(key.replace("_", "").isalnum() for key in keys))
        self.assertEqual(copies.key_of(plan.SHEETS["schedule"][3]), "depends_on")

    def test_numbers_and_days(self):
        path = self.work / "toy_plan.xlsx"
        plan.new_workbook(False, "toy").save(path)
        book = plan.Plan(path)
        book.add("schedule", {"id": "T-01", "effort": 1.5, "start": 2, "end": "3"})
        book.add("team", {"owner": "engineer"})
        book.put_days(2, {"W1": 5, "W3": 2.5})
        book.add("progress", {"date": "2026-12-20", "planned": 4, "passed": 1})
        book.add("progress", {"date": "2026-12-27", "planned": 4, "passed": 3})
        book.save()
        book = plan.Plan(path)
        data = tomllib.loads(copies.as_toml(book, "x"))
        self.assertEqual(data["schedule"], [{"id": "T-01", "effort": 1.5, "start_week": 2, "end_week": 3}])
        self.assertEqual(data["team"], [{"owner": "engineer", "days": {"W1": 5, "W3": 2.5}}])
        back = self.there_and_back(book)
        self.assertEqual(back.days, {"engineer": {1: 5, 3: 2.5}})
        self.assertEqual(plan.content(back.workbook)["progress"]["charts"], [["'progress'!$D$2:$D$3", "'progress'!$E$2:$E$3", "'progress'!$F$2:$F$3"]])

    def test_what_a_copy_leaves_out_is_named(self):
        path = self.work / "toy_items.xlsx"
        workbook = items.new_workbook(False, "toy")
        workbook.create_sheet("mine")
        workbook["questions"]["I1"], workbook["questions"]["A2"] = "Mine", "=1+1"
        workbook.save(path)
        self.assertEqual(copies.left_out(items.Book(path)), ["the sheet mine", "questions!I1, the column Mine", "questions!A2, a formula"])

    def test_a_file_that_is_no_copy_is_refused(self):
        head = f'schema = "{copies.SCHEMA}"\nkind = "plan"\nheadings = "en"\n'
        for text, message in (("x", "cannot be read"), ("[plan]\n", "is not a copy"), (head.replace("plan", "other"), "is not a copy"),
                              (head + "[[guide]]\n", "guide is not a sheet"), (head + "[risks]\n", "risks is not a sheet"),
                              (head + '[[risks]]\nname = "x"\n', "risks, row 1: name is not a cell"), (head + "[[risks]]\nrisk = true\n", "risk is not a cell"),
                              (head + '[[team]]\nowner = "x"\ndays = { W1 = "x" }\n', "days is not a cell"), (head + '[[team]]\nowner = "x"\ndays = { W99 = 1 }\n', "no week W99")):
            (self.work / "x.toml").write_text(text, encoding="utf-8")
            with self.assertRaisesRegex(toolchain.ToolError, message):
                copies.restore(self.work / "x.toml", self.work / "x.xlsx")
            self.assertFalse((self.work / "x.xlsx").exists())

    def test_the_command_does_not_write_over_a_workbook(self):
        copy, out = copies.copy_path(plan.Plan(plan.find_workbook(ROOT / "vplan"))), self.work / "x.xlsx"
        for path, code in ((out, 0), (out, 1), (self.work / "x.txt", 1)):
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(dv.main(["vplan", "restore", str(copy), "--out", str(path)]), code)


if __name__ == "__main__":
    unittest.main()
