# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""A small writer of Word files, with the standard library only.

It built the first versions of the specification template and of the example specification
(section 6.1 of docs/PLAN.md), and it builds the files on which the tests of the extractor run.
The Word files of docs/ are the masters now: edit them in Word or LibreOffice, not here.

    document = Document("My block specification", "en")
    document.heading(1, "Overview")
    document.paragraph("The block does one thing.")
    document.table(("Name", "Width"), [("clk", "1")], widths=(3, 1))
    document.save(path)
"""

from __future__ import annotations

import struct
import zipfile
from pathlib import Path
from typing import Sequence
from xml.sax.saxutils import escape, quoteattr

W = "http://schemas.openxmlformats.org/wordprocessingml/2006/main"
R = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
NAMESPACES = (f'xmlns:w="{W}" xmlns:r="{R}" '
              'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
              'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
              'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"')
XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
AUTHORS = "The kirimasim-uvm-template Authors"
# A4 with margins of 20 mm, in twentieths of a point.
PAGE, MARGIN = (11906, 16838), 1134
TEXT_WIDTH = PAGE[0] - 2 * MARGIN
FONTS = {"en": ("Arial", "Yu Gothic", "en-US"), "ja": ("Arial", "Yu Gothic", "ja-JP")}
BLUE, GREY = "1F3864", "595959"


def run(text: str, properties: str = "") -> str:
    head = f"<w:rPr>{properties}</w:rPr>" if properties else ""
    return f'<w:r>{head}<w:t xml:space="preserve">{escape(text)}</w:t></w:r>'


def paragraph(content: str, style: str = "", properties: str = "") -> str:
    """A paragraph around runs that are XML already."""
    name = f'<w:pStyle w:val="{style}"/>' if style else ""
    head = f"<w:pPr>{name}{properties}</w:pPr>" if name or properties else ""
    return f"<w:p>{head}{content}</w:p>"


class Document:
    def __init__(self, title: str, language: str = "en") -> None:
        self.title, self.language = title, language
        self.body: list[str] = []
        self.images: list[bytes] = []
        self.headings: list[tuple[int, str, str]] = []  # level, number and text, bookmark
        self.counters = [0, 0, 0]
        self.contents_at: int | None = None
        self.extra_parts: dict[str, tuple[str, str, str]] = {}  # name: content type, relationship type, XML

    # What a document is made of

    def raw(self, xml: str) -> None:
        """Any XML of the body, for tests."""
        self.body.append(xml)

    def paragraph(self, text: str, style: str = "") -> None:
        self.body.append(paragraph(run(text), style))

    def guidance(self, text: str) -> None:
        """Advice to the writer of a specification. The extractor skips this style."""
        self.paragraph(text, "Guidance")

    def bullets(self, texts: Sequence[str]) -> None:
        for text in texts:
            self.paragraph(text, "ListBullet")

    def heading(self, level: int, text: str) -> None:
        self.counters[level - 1] += 1
        self.counters[level:] = [0] * (3 - level)
        number = ".".join(map(str, self.counters[:level]))
        mark, index = f"_Toc{len(self.headings) + 1:06d}", len(self.headings) + 1
        self.headings.append((level, f"{number} {text}", mark))
        start = f'<w:bookmarkStart w:id="{index}" w:name="{mark}"/>'
        self.body.append(paragraph(f'{start}{run(text)}<w:bookmarkEnd w:id="{index}"/>', f"Heading{level}"))

    def contents(self) -> None:
        """The table of contents goes here. It has no page numbers, which only Word can know."""
        self.contents_at = len(self.body)
        self.body.append("")

    def table(self, head: Sequence[str], rows: Sequence[Sequence[str]], widths: Sequence[float]) -> None:
        assert all(len(row) == len(head) == len(widths) for row in rows), "each row has one cell per column"
        columns = [int(TEXT_WIDTH * width / sum(widths)) for width in widths]

        def line(cells: Sequence[str], header: bool) -> str:
            style = "TableHead" if header else "TableText"
            shade = '<w:shd w:val="clear" w:color="auto" w:fill="D9E2F3"/>' if header else ""
            inner = "".join(f'<w:tc><w:tcPr><w:tcW w:w="{width}" w:type="dxa"/>{shade}</w:tcPr>{paragraph(run(cell), style)}</w:tc>'
                            for cell, width in zip(cells, columns))
            return f'<w:tr><w:trPr><w:cantSplit/>{"<w:tblHeader/>" if header else ""}</w:trPr>{inner}</w:tr>'

        grid = "".join(f'<w:gridCol w:w="{width}"/>' for width in columns)
        self.body.append(f'<w:tbl><w:tblPr><w:tblStyle w:val="SpecTable"/><w:tblW w:w="{sum(columns)}" w:type="dxa"/>'
                         f'<w:tblLayout w:type="fixed"/><w:tblLook w:val="0420" w:firstRow="1" w:lastRow="0" w:firstColumn="0" '
                         f'w:lastColumn="0" w:noHBand="0" w:noVBand="1"/></w:tblPr><w:tblGrid>{grid}</w:tblGrid>'
                         f'{line(head, True)}{"".join(line(row, False) for row in rows)}</w:tbl>')
        self.body.append(paragraph("", "TableEnd"))

    def figure(self, png: bytes, caption: str, description: str, width_mm: float) -> None:
        assert png[:8] == b"\x89PNG\r\n\x1a\n", "a figure is a PNG"
        pixels = struct.unpack(">II", png[16:24])
        self.images.append(png)
        index = len(self.images)
        across, down = int(width_mm * 36000), int(width_mm * 36000 * pixels[1] / pixels[0])
        drawing = (f'<w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="{across}" cy="{down}"/>'
                   f'<wp:docPr id="{index}" name="Figure {index}" descr={quoteattr(description)}/><a:graphic>'
                   '<a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic>'
                   f'<pic:nvPicPr><pic:cNvPr id="{index}" name="image{index}.png"/><pic:cNvPicPr/></pic:nvPicPr>'
                   f'<pic:blipFill><a:blip r:embed="rIdImage{index}"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>'
                   f'<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="{across}" cy="{down}"/></a:xfrm>'
                   '<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r>')
        self.body.append(paragraph(drawing, "Figure"))
        self.paragraph(caption, "Caption")

    # The parts of the file

    def _contents(self) -> str:
        entries = [entry for entry in self.headings if entry[0] <= 2]
        begin = ('<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText xml:space="preserve"> TOC \\o "1-2" \\n \\h \\z \\u </w:instrText></w:r>'
                 '<w:r><w:fldChar w:fldCharType="separate"/></w:r>')
        lines = [paragraph((begin if index == 0 else "") + f'<w:hyperlink w:anchor="{mark}" w:history="1">{run(text)}</w:hyperlink>', f"TOC{level}")
                 for index, (level, text, mark) in enumerate(entries)]
        lines.append(paragraph('<w:r><w:fldChar w:fldCharType="end"/></w:r>'))
        return ('<w:sdt><w:sdtPr><w:docPartObj><w:docPartGallery w:val="Table of Contents"/><w:docPartUnique/></w:docPartObj></w:sdtPr>'
                f'<w:sdtContent>{"".join(lines)}</w:sdtContent></w:sdt>')

    def document_xml(self) -> str:
        body = list(self.body)
        if self.contents_at is not None:
            body[self.contents_at] = self._contents()
        section = ('<w:sectPr><w:headerReference w:type="default" r:id="rIdHeader"/><w:footerReference w:type="default" r:id="rIdFooter"/>'
                   f'<w:pgSz w:w="{PAGE[0]}" w:h="{PAGE[1]}"/><w:pgMar w:top="{MARGIN + 200}" w:right="{MARGIN}" w:bottom="{MARGIN}" w:left="{MARGIN}" '
                   'w:header="567" w:footer="567" w:gutter="0"/></w:sectPr>')
        return f"{XML}<w:document {NAMESPACES}><w:body>{''.join(body)}{section}</w:body></w:document>"

    def styles_xml(self) -> str:
        latin, asian, language = FONTS[self.language]

        def style(name: str, label: str, paragraph_properties: str = "", run_properties: str = "", based: str = "Normal",
                  following: str = "", extra: str = "") -> str:
            return (f'<w:style w:type="paragraph" w:styleId="{name}"{extra}><w:name w:val="{label}"/>'
                    + (f'<w:basedOn w:val="{based}"/>' if based else "") + (f'<w:next w:val="{following}"/>' if following else "") + "<w:qFormat/>"
                    + (f"<w:pPr>{paragraph_properties}</w:pPr>" if paragraph_properties else "")
                    + (f"<w:rPr>{run_properties}</w:rPr>" if run_properties else "") + "</w:style>")

        out = [f'{XML}<w:styles xmlns:w="{W}"><w:docDefaults><w:rPrDefault><w:rPr>'
               f'<w:rFonts w:ascii="{latin}" w:eastAsia="{asian}" w:hAnsi="{latin}" w:cs="{latin}"/><w:sz w:val="21"/><w:szCs w:val="21"/>'
               f'<w:lang w:val="en-US" w:eastAsia="ja-JP" w:bidi="ar-SA"/></w:rPr></w:rPrDefault><w:pPrDefault/></w:docDefaults>'.replace(
                   'w:val="en-US"', f'w:val="{language}"'),
               style("Normal", "Normal", '<w:spacing w:before="0" w:after="120" w:line="288" w:lineRule="auto"/>', based="", extra=' w:default="1"'),
               style("Title", "Title", '<w:spacing w:before="0" w:after="60"/>', f'<w:color w:val="{BLUE}"/><w:sz w:val="44"/><w:szCs w:val="44"/>', following="Subtitle"),
               style("Subtitle", "Subtitle", '<w:spacing w:before="0" w:after="200"/>', f'<w:color w:val="{GREY}"/>', following="Normal")]
        for level, size, before in ((1, 32, 360), (2, 26, 240), (3, 22, 180)):
            out.append(style(f"Heading{level}", f"heading {level}",
                             f'<w:keepNext/><w:keepLines/><w:numPr><w:ilvl w:val="{level - 1}"/><w:numId w:val="1"/></w:numPr>'
                             f'<w:spacing w:before="{before}" w:after="100"/><w:outlineLvl w:val="{level - 1}"/>',
                             f'<w:color w:val="{BLUE}"/><w:sz w:val="{size}"/><w:szCs w:val="{size}"/>', following="Normal"))
        out += [style("ListBullet", "List Bullet", '<w:numPr><w:numId w:val="2"/></w:numPr><w:spacing w:before="0" w:after="60"/>'),
                style("Figure", "Figure", '<w:keepNext/><w:spacing w:before="120" w:after="60" w:line="240" w:lineRule="auto"/><w:jc w:val="center"/>'),
                style("Caption", "caption", '<w:spacing w:before="0" w:after="200"/><w:jc w:val="center"/>', f'<w:color w:val="{GREY}"/><w:sz w:val="19"/><w:szCs w:val="19"/>'),
                style("Guidance", "Guidance", '<w:pBdr><w:left w:val="single" w:sz="18" w:space="8" w:color="A8D08D"/></w:pBdr>'
                      '<w:spacing w:before="0" w:after="120"/><w:ind w:left="240"/>', '<w:i/><w:color w:val="538135"/>'),
                style("TableHead", "Table Head", '<w:keepNext/><w:spacing w:before="40" w:after="40" w:line="240" w:lineRule="auto"/>', f'<w:b/><w:color w:val="{BLUE}"/><w:sz w:val="18"/><w:szCs w:val="18"/>'),
                style("TableText", "Table Text", '<w:spacing w:before="40" w:after="40" w:line="240" w:lineRule="auto"/>', '<w:sz w:val="18"/><w:szCs w:val="18"/>'),
                style("TableEnd", "Table End", '<w:spacing w:before="0" w:after="60" w:line="120" w:lineRule="exact"/>', '<w:sz w:val="8"/><w:szCs w:val="8"/>'),
                style("TOC1", "toc 1", '<w:spacing w:before="60" w:after="20" w:line="240" w:lineRule="auto"/>'),
                style("TOC2", "toc 2", '<w:spacing w:before="0" w:after="20" w:line="240" w:lineRule="auto"/><w:ind w:left="360"/>'),
                style("Header", "header", '<w:spacing w:before="0" w:after="0"/><w:jc w:val="right"/>', f'<w:color w:val="{GREY}"/><w:sz w:val="17"/><w:szCs w:val="17"/>'),
                style("Footer", "footer", '<w:spacing w:before="0" w:after="0"/><w:jc w:val="center"/>', f'<w:color w:val="{GREY}"/><w:sz w:val="17"/><w:szCs w:val="17"/>'),
                '<w:style w:type="table" w:default="1" w:styleId="TableNormal"><w:name w:val="Normal Table"/><w:uiPriority w:val="99"/><w:semiHidden/><w:unhideWhenUsed/>'
                '<w:tblPr><w:tblInd w:w="0" w:type="dxa"/><w:tblCellMar><w:top w:w="0" w:type="dxa"/><w:left w:w="85" w:type="dxa"/><w:bottom w:w="0" w:type="dxa"/>'
                '<w:right w:w="85" w:type="dxa"/></w:tblCellMar></w:tblPr></w:style>',
                '<w:style w:type="table" w:styleId="SpecTable"><w:name w:val="Spec Table"/><w:basedOn w:val="TableNormal"/><w:tblPr><w:tblBorders>'
                + "".join(f'<w:{side} w:val="single" w:sz="4" w:space="0" w:color="8EAADB"/>' for side in ("top", "left", "bottom", "right", "insideH", "insideV"))
                + "</w:tblBorders></w:tblPr></w:style></w:styles>"]
        return "".join(out)

    @staticmethod
    def numbering_xml() -> str:
        def level(index: int, form: str, text: str, left: int, hanging: int, style: str = "", font: str = "") -> str:
            return (f'<w:lvl w:ilvl="{index}"><w:start w:val="1"/><w:numFmt w:val="{form}"/>' + (f'<w:pStyle w:val="{style}"/>' if style else "")
                    + f'<w:lvlText w:val="{text}"/><w:lvlJc w:val="left"/><w:pPr><w:ind w:left="{left}" w:hanging="{hanging}"/></w:pPr>' + font + "</w:lvl>")

        headings = "".join(level(index, "decimal", ".".join(f"%{number}" for number in range(1, index + 2)), 720, 720, f"Heading{index + 1}") for index in range(3))
        bullet = level(0, "bullet", "\u2022", 400, 240, "ListBullet")
        return (f'{XML}<w:numbering xmlns:w="{W}"><w:abstractNum w:abstractNumId="1"><w:multiLevelType w:val="multilevel"/>{headings}</w:abstractNum>'
                f'<w:abstractNum w:abstractNumId="2"><w:multiLevelType w:val="hybridMultilevel"/>{bullet}</w:abstractNum>'
                '<w:num w:numId="1"><w:abstractNumId w:val="1"/></w:num><w:num w:numId="2"><w:abstractNumId w:val="2"/></w:num></w:numbering>')

    def parts(self) -> dict[str, bytes]:
        kind = "application/vnd.openxmlformats-officedocument.wordprocessingml."
        relation = "http://schemas.openxmlformats.org/officeDocument/2006/relationships/"
        # Word then leaves the name of the person who saves the file out of it.
        settings = (f'{XML}<w:settings xmlns:w="{W}"><w:removePersonalInformation/><w:removeDateAndTime/><w:defaultTabStop w:val="720"/>'
                    '<w:characterSpacingControl w:val="doNotCompress"/><w:compat><w:compatSetting w:name="compatibilityMode" '
                    'w:uri="http://schemas.microsoft.com/office/word" w:val="15"/></w:compat></w:settings>')
        number = '<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>' \
                 '<w:r><w:fldChar w:fldCharType="separate"/></w:r><w:r><w:t>1</w:t></w:r><w:r><w:fldChar w:fldCharType="end"/></w:r>'
        texts = {"word/document.xml": (kind + "document.main+xml", "", self.document_xml()),
                 "word/styles.xml": (kind + "styles+xml", "styles", self.styles_xml()),
                 "word/numbering.xml": (kind + "numbering+xml", "numbering", self.numbering_xml()),
                 "word/settings.xml": (kind + "settings+xml", "settings", settings),
                 "word/header1.xml": (kind + "header+xml", "header", f"{XML}<w:hdr {NAMESPACES}>{paragraph(run(self.title), 'Header')}</w:hdr>"),
                 "word/footer1.xml": (kind + "footer+xml", "footer", f"{XML}<w:ftr {NAMESPACES}>{paragraph(number, 'Footer')}</w:ftr>"),
                 **self.extra_parts}
        names = {"word/header1.xml": "rIdHeader", "word/footer1.xml": "rIdFooter"}
        relations = [(names.get(part, f"rId{index}"), relation + target, part.removeprefix("word/"))
                     for index, (part, (_, target, _)) in enumerate(texts.items()) if target]
        relations += [(f"rIdImage{index}", relation + "image", f"media/image{index}.png") for index in range(1, len(self.images) + 1)]
        package = "http://schemas.openxmlformats.org/package/2006/"

        def links(entries: Sequence[tuple[str, str, str]]) -> str:
            inner = "".join(f'<Relationship Id="{name}" Type="{target}" Target="{part}"/>' for name, target, part in entries)
            return f'{XML}<Relationships xmlns="{package}relationships">{inner}</Relationships>'

        types = "".join(f'<Override PartName="/{part}" ContentType="{content}"/>' for part, (content, _, _) in texts.items())
        out = {"[Content_Types].xml": f'{XML}<Types xmlns="{package}content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
                                      f'<Default Extension="xml" ContentType="application/xml"/><Default Extension="png" ContentType="image/png"/>{types}'
                                      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/></Types>',
               "_rels/.rels": links([("rId1", relation + "officeDocument", "word/document.xml"),
                                     ("rId2", package + "relationships/metadata/core-properties", "docProps/core.xml")]),
               "docProps/core.xml": f'{XML}<cp:coreProperties xmlns:cp="{package}metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/">'
                                    f"<dc:title>{escape(self.title)}</dc:title><dc:creator>{AUTHORS}</dc:creator></cp:coreProperties>",
               "word/_rels/document.xml.rels": links(relations), **{part: text for part, (_, _, text) in texts.items()}}
        data = {name: text.encode("utf-8") for name, text in out.items()}
        data.update({f"word/media/image{index}.png": image for index, image in enumerate(self.images, 1)})
        return data

    def save(self, path: Path) -> None:
        """Write the file. The same document gives the same bytes."""
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as package:
            for name, data in self.parts().items():
                entry = zipfile.ZipInfo(name, (1980, 1, 1, 0, 0, 0))
                entry.compress_type = zipfile.ZIP_DEFLATED
                package.writestr(entry, data)
