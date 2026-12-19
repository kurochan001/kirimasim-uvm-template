# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/vplan.py on small Word files that docx_writer builds, and on the files of docs/."""

import contextlib
import hashlib
import io
import json
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "tests")]

import dv  # noqa: E402
import gen_regs  # noqa: E402
import vplan  # noqa: E402
from docx_writer import Document, paragraph, run  # noqa: E402

KIND = "application/vnd.openxmlformats-officedocument.wordprocessingml."
W = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"'


def cell(text, properties=""):
    return f"<w:tc><w:tcPr>{properties}</w:tcPr>{paragraph(run(text))}</w:tc>"


def row(*cells, properties=""):
    return f"<w:tr><w:trPr>{properties}</w:trPr>{''.join(cells)}</w:tr>"


class Base(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.path = Path(work.name).resolve() / "spec.docx"

    def document(self):
        document = Document("Toy", "en")
        document.heading(1, "Overview")
        return document

    def extract(self, document):
        document.save(self.path)
        return vplan.extract(self.path)

    def texts(self, document):
        return [item.text for item in self.extract(document).items]

    def replace(self, name, change):
        """Change one part of the saved file."""
        with zipfile.ZipFile(self.path) as package:
            parts = {entry: package.read(entry) for entry in package.namelist()}
        parts[name] = change(parts[name])
        with zipfile.ZipFile(self.path, "w") as package:
            for entry, data in parts.items():
                package.writestr(entry, data)


class TextTest(Base):
    def test_sections_items_and_hashes(self):
        document = self.document()
        document.paragraph("One.")
        document.heading(2, "Purpose")
        document.paragraph("Two  with\u00a0spaces. ")
        document.heading(1, "Ports")
        document.bullets(["a", "b"])
        spec = self.extract(document)
        self.assertEqual([(section.number, section.title) for section in spec.sections], [("1", "Overview"), ("1.1", "Purpose"), ("2", "Ports")])
        self.assertEqual(spec.sections[1].path, ["1 Overview", "1.1 Purpose"])
        self.assertEqual([(item.id, item.kind, item.text) for item in spec.items],
                         [("1#1", "paragraph", "One."), ("1.1#1", "paragraph", "Two with spaces."), ("2#1", "list", "a"), ("2#2", "list", "b")])
        self.assertEqual(spec.items[0].sha256, hashlib.sha256(b"One.").hexdigest())

    def test_contents_guidance_and_figures_are_left_out(self):
        document = Document("Toy", "en")
        document.contents()
        document.heading(1, "Overview")
        document.guidance("Advice.")
        document.figure(b"\x89PNG\r\n\x1a\n" + b"\0\0\0\rIHDR" + b"\0\0\0\x10\0\0\0\x08", "Figure 1. Parts", "The parts", 50)
        spec = self.extract(document)
        self.assertEqual([(item.kind, item.text) for item in spec.items], [("caption", "Figure 1. Parts")])
        self.assertEqual(spec.left_out, {"paragraphs of guidance": 1, "figures": 1})

    def test_text_that_word_splits(self):
        document = self.document()
        document.raw(paragraph(run("The en") + '<w:proofErr w:type="spellStart"/>' + run("gine ", "<w:i/>")
                               + '<w:hyperlink r:id="rId1">' + run("stops") + "</w:hyperlink><w:r><w:tab/><w:t>now</w:t><w:br/><w:t>and</w:t><w:noBreakHyphen/><w:t>here</w:t></w:r>"))
        self.assertEqual(self.texts(document), ["The engine stops now and-here"])

    def test_fields_give_their_result(self):
        document = self.document()
        document.raw(paragraph(run("See section ") + '<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText> REF _Ref1 \\r </w:instrText></w:r>'
                               '<w:r><w:fldChar w:fldCharType="separate"/></w:r>' + run("5.3") + '<w:r><w:fldChar w:fldCharType="end"/></w:r>' + run(".")))
        self.assertEqual(self.texts(document), ["See section 5.3."])

    def test_content_controls_hidden_text_and_text_boxes(self):
        document = self.document()
        document.raw(f"<w:sdt><w:sdtContent>{paragraph(run('Inside.'))}</w:sdtContent></w:sdt>")
        document.raw(paragraph(run("Seen.") + run("Hidden.", "<w:vanish/>")))
        box = f'<w:r><w:pict><w:txbxContent>{paragraph(run("In a box"))}</w:txbxContent></w:pict></w:r>'
        document.raw(paragraph(run("Beside.") + box))
        spec = self.extract(document)
        self.assertEqual([item.text for item in spec.items], ["Inside.", "Seen.", "Beside."])
        self.assertEqual(spec.left_out, {"runs of hidden text": 1, "text boxes": 1})

    def test_footnotes_follow_their_paragraph(self):
        document = self.document()
        document.raw(paragraph(run("Main.") + '<w:r><w:footnoteReference w:id="2"/></w:r>'))
        document.extra_parts["word/footnotes.xml"] = (KIND + "footnotes+xml", "footnotes",
                                                      f'<w:footnotes {W}><w:footnote w:id="2">{paragraph(run("The exception."))}</w:footnote></w:footnotes>')
        self.assertEqual([(item.kind, item.text) for item in self.extract(document).items], [("paragraph", "Main."), ("footnote", "The exception.")])

    def test_comments_are_reported(self):
        document = self.document()
        document.paragraph("One.")
        document.extra_parts["word/comments.xml"] = (KIND + "comments+xml", "comments",
                                                     f'<w:comments {W}><w:comment w:id="0" w:author="Author">{paragraph(run("Is this right?"))}</w:comment></w:comments>')
        self.assertEqual(self.extract(document).comments, ["Is this right?"])


class HeadingTest(Base):
    def test_typed_numbers_and_headings_without_numbers(self):
        document = self.document()
        plain = '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="0"/></w:numPr>'
        for text in ("7 Errors", "Notes", "More notes"):
            document.raw(paragraph(run(text), "Heading1", plain))
        self.assertEqual([(section.number, section.title) for section in self.extract(document).sections],
                         [("1", "Overview"), ("7", "Errors"), ("~1", "Notes"), ("~2", "More notes")])

    def test_outline_level_without_a_heading_style(self):
        document = self.document()
        document.raw(paragraph(run("2.4 Limits"), "", '<w:outlineLvl w:val="1"/>'))
        self.assertEqual(self.extract(document).sections[1].path, ["1 Overview", "2.4 Limits"])

    def test_an_empty_numbered_heading_counts_as_in_word(self):
        document = self.document()
        document.raw(paragraph("", "Heading1"))
        document.heading(1, "Third")
        self.assertEqual(self.extract(document).sections[-1].number, "3")

    def test_appendix_letters_and_restarts(self):
        document = self.document()
        document.save(self.path)
        numbering = (f'<w:numbering {W}><w:abstractNum w:abstractNumId="1"><w:lvl w:ilvl="0"><w:start w:val="1"/><w:numFmt w:val="upperLetter"/>'
                     '<w:pStyle w:val="Heading1"/><w:lvlText w:val="Appendix %1."/></w:lvl><w:lvl w:ilvl="1"><w:start w:val="1"/><w:numFmt w:val="decimal"/>'
                     '<w:pStyle w:val="Heading2"/><w:lvlText w:val="%1.%2"/></w:lvl></w:abstractNum><w:num w:numId="1"><w:abstractNumId w:val="1"/>'
                     '<w:lvlOverride w:ilvl="0"><w:startOverride w:val="2"/></w:lvlOverride></w:num></w:numbering>')
        document.heading(2, "Detail")
        document.save(self.path)
        self.replace("word/numbering.xml", lambda _: numbering.encode())
        self.assertEqual([section.number for section in vplan.extract(self.path).sections], ["Appendix B", "B.1"])

    def test_two_headings_of_one_number(self):
        document = self.document()
        document.raw(paragraph(run("1 Again"), "Heading1", '<w:numPr><w:numId w:val="0"/></w:numPr>'))
        with self.assertRaisesRegex(vplan.SpecError, "two headings"):
            self.extract(document)


class TableTest(Base):
    def test_rows_follow_their_header(self):
        document = self.document()
        document.table(("Name", "Width"), [("clk", "1"), ("data", "64")], (1, 1))
        items = self.extract(document).items
        self.assertEqual([(item.kind, item.text) for item in items], [("header", "Name | Width"), ("row", "clk | 1"), ("row", "data | 64")])
        self.assertEqual((items[2].header, items[2].cells, items[2].table), (["Name", "Width"], ["data", "64"], 1))

    def test_merged_cells(self):
        document = self.document()
        start, go_on = '<w:vMerge w:val="restart"/>', "<w:vMerge/>"
        document.raw("<w:tbl>" + row(cell("Register"), cell("Field"), cell("Bits")) + row(cell("CTRL", start), cell("ON"), cell("0"))
                     + row(cell("", go_on), cell("MODE"), cell("1")) + row(cell("All reserved", '<w:gridSpan w:val="2"/>'), cell("31:2")) + "</w:tbl>")
        self.assertEqual([item.cells for item in self.extract(document).items][1:], [["CTRL", "ON", "0"], ["CTRL", "MODE", "1"], ["All reserved", "31:2"]])

    def test_a_header_that_is_repeated_and_a_nested_table(self):
        document = self.document()
        head = row(cell("A"), cell("B"), properties="<w:tblHeader/>")
        inner = f"<w:tc><w:tcPr/>{paragraph(run('Outer'))}<w:tbl>{row(cell('x'), cell('y'))}</w:tbl>{paragraph('')}</w:tc>"
        document.raw("<w:tbl>" + head + row(cell("1"), cell("2")) + head + row(cell("3"), inner) + "</w:tbl>")
        self.assertEqual(self.texts(document), ["A | B", "1 | 2", "3 | Outer x y"])


class RefusedTest(Base):
    def test_tracked_changes(self):
        for change in (f'<w:ins w:id="1" w:author="A">{run("new")}</w:ins>', '<w:del w:id="1" w:author="A"><w:r><w:delText>old</w:delText></w:r></w:del>',
                       '<w:r><w:rPr><w:rPrChange w:id="1" w:author="A"/></w:rPr><w:t>x</w:t></w:r>'):
            document = self.document()
            document.raw(paragraph(run("Text ") + change))
            with self.subTest(change=change[:8]), self.assertRaisesRegex(vplan.SpecError, "1 tracked change"):
                self.extract(document)

    def test_files_that_are_no_word_document(self):
        self.path.write_bytes(b"\xd0\xcf\x11\xe0 an old file")
        with self.assertRaisesRegex(vplan.SpecError, "password"):
            vplan.extract(self.path)
        with zipfile.ZipFile(self.path, "w") as package:
            package.writestr("a.txt", "x")
        with self.assertRaisesRegex(vplan.SpecError, "not a Word document"):
            vplan.extract(self.path)
        with self.assertRaisesRegex(vplan.SpecError, "no file"):
            vplan.extract(self.path.with_name("absent.docx"))

    def test_a_dtd(self):
        document = self.document()
        document.save(self.path)
        self.replace("word/document.xml", lambda data: data.replace(b"<w:document", b'<!DOCTYPE d [<!ENTITY a "b">]><w:document', 1))
        with self.assertRaisesRegex(vplan.SpecError, "DTD"):
            vplan.extract(self.path)

    def test_no_heading(self):
        document = Document("Toy", "en")
        document.paragraph("Text.")
        with self.assertRaisesRegex(vplan.SpecError, "no heading"):
            self.extract(document)

    def test_the_strict_form_is_read(self):
        document = self.document()
        document.paragraph("One.")
        document.save(self.path)
        for name in ("word/document.xml", "word/styles.xml", "word/numbering.xml"):
            self.replace(name, lambda data: data.replace(b"http://schemas.openxmlformats.org/wordprocessingml/2006/main", b"http://purl.oclc.org/ooxml/wordprocessingml/main"))
        spec = vplan.extract(self.path)
        self.assertEqual((spec.sections[0].number, spec.items[0].text), ("1", "One."))


class CommandTest(Base):
    def test_write_then_check(self):
        document = self.document()
        document.paragraph("One.")
        document.save(self.path)
        out = self.path.parent / "out"

        def command(*arguments):
            with contextlib.redirect_stdout(io.StringIO()) as text, contextlib.redirect_stderr(text):
                return dv.main(["vplan", "extract", str(self.path), "--out", str(out), *arguments]), text.getvalue()

        self.assertEqual(command("--check")[0], 1)
        self.assertFalse(out.exists())
        self.assertEqual(command()[0], 0)
        self.assertEqual(command("--check")[0], 0)
        data = json.loads((out / "spec.json").read_text(encoding="utf-8"))
        self.assertEqual((data["schema"], data["source"], data["items"][0]["id"]), (vplan.SCHEMA, "spec.docx", "1#1"))
        document.paragraph("Two.")
        document.save(self.path)
        self.assertEqual(command("--check")[0], 1)


class RepositoryTest(unittest.TestCase):
    """The Word files of docs/: both languages have one structure, and the registers are those of the description."""

    def shape(self, name):
        spec = vplan.extract(ROOT / name)
        return [(section.number, section.level) for section in spec.sections], [(item.id, item.kind, len(item.cells or ())) for item in spec.items]

    def test_both_languages_have_the_same_structure(self):
        for name in ("docs/dut/cmd_dma_spec", "docs/templates/spec_template"):
            self.assertEqual(self.shape(name + ".docx"), self.shape(name + ".ja.docx"), name)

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


if __name__ == "__main__":
    unittest.main()
