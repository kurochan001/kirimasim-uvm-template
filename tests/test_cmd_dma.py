# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of the files of the example cmd_dma: its specification, its workbooks and its mutants."""

import re
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "tests")]

import copies  # noqa: E402
import gen_regs  # noqa: E402
import items  # noqa: E402
import mutate  # noqa: E402
import plan  # noqa: E402
import vplan  # noqa: E402
from test_copies import openpyxl, there_and_back  # noqa: E402
from test_vplan import shape  # noqa: E402


class SpecificationTest(unittest.TestCase):
    """Both languages have one structure, and the registers are those of the description."""

    def test_both_languages_have_the_same_structure(self):
        self.assertEqual(*(shape(ROOT / f"docs/dut/cmd_dma_spec{end}") for end in (".docx", ".ja.docx")))

    def test_the_register_tables_are_those_of_the_description(self):
        block = gen_regs.read_description((ROOT / "rtl/regs/cmd_dma_regs.toml").read_text(encoding="utf-8"))
        for name, japanese in (("cmd_dma_spec.docx", False), ("cmd_dma_spec.ja.docx", True)):
            items = vplan.extract(ROOT / "docs/dut" / name).items
            for section, rows in (("4.2", gen_regs.register_rows(block, japanese)), ("4.3", gen_regs.limit_rows(block, japanese))):
                found = [tuple(item.cells) for item in items if item.section == section and item.kind == "row"]
                self.assertEqual(found, rows, f"{name}, section {section}")

    def test_the_example_has_the_chapters_of_the_template(self):
        for end in (".docx", ".ja.docx"):
            chapters = [[section.title for section in vplan.extract(ROOT / name).sections if section.level == 1]
                        for name in (f"docs/dut/cmd_dma_spec{end}", f"docs/templates/spec_template{end}")]
            self.assertEqual(*chapters)


@unittest.skipUnless(openpyxl, "openpyxl is not installed")
class WorkbooksTest(unittest.TestCase):
    def test_the_workbooks_come_back_whole(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        for path, kind, seen in ((items.find_workbook(ROOT / "vplan"), items.Book, items.content), (plan.find_workbook(ROOT / "vplan"), plan.Plan, plan.content)):
            book = kind(path)
            back = there_and_back(book, Path(work.name).resolve())
            self.assertEqual(copies.left_out(book), [])
            self.assertEqual(copies.as_toml(back, "x.xlsx"), copies.as_toml(book, "x.xlsx"))
            before, after = seen(book.workbook), seen(back.workbook)
            for title in before:
                for part in before[title]:
                    self.assertEqual(after[title][part], before[title][part], f"{path.name}, {title}, {part}")
            for sheet in book.workbook.worksheets:
                for cell in (cell for row in sheet.iter_rows() for cell in row if cell.value is not None):
                    self.assertIs(type(back.workbook[sheet.title][cell.coordinate].value), type(cell.value), f"{sheet.title}!{cell.coordinate}")


class MessagesTest(unittest.TestCase):
    def test_the_table_of_the_environment_has_every_message(self):
        sources = [path.read_text(encoding="utf-8") for path in sorted((ROOT / "tb").rglob("*.sv*"))]
        raised = {name for text in sources for name in re.findall(r'(?:`uvm_error|`uvm_fatal|\bfault)\("([A-Z][A-Z0-9_]*)"', text)}
        self.assertIn("SCB_ENTRY", raised)
        for page in ("environment.md", "environment.ja.md"):
            text = (ROOT / "docs/guide" / page).read_text(encoding="utf-8")
            self.assertEqual(sorted(name for name in raised if f"`{name}`" not in text), [], page)


class MutantsTest(unittest.TestCase):
    def test_every_block_has_a_mutant(self):
        blocks = tomllib.loads((ROOT / "docs/strategy/blocks.toml").read_text(encoding="utf-8"))["block"]
        mutants = {mutate.read_mutant(path).block for path in (ROOT / "mutants").glob("*.patch")}
        # the reference of the CRC has none: its matrices are compared with it
        self.assertEqual(mutants, {block["name"] for block in blocks} - {"crc32c_ref"})


if __name__ == "__main__":
    unittest.main()
