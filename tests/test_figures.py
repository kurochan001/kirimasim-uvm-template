# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/figures.py: a wrong figure, and a figure that nobody listed, are found."""

import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import dv  # noqa: E402
import figures  # noqa: E402
from toolchain import ToolError  # noqa: E402

SOURCES = {"run": {"items": {"A": "pass", "B": "pass", "C": "fail"}, "simulations": {"runs": 1200}, "tools": {"kirimasim": "0.7.1 e7a1"}, "coverage": {"one": {"line": [575, 576]}}},
           "plan": {"progress": [{"passed": 1}, {"passed": 2, "date": "2026-12-22"}], "schedule": [{"id": "T-01", "end": 4}, {"id": "T-02", "end": 24}]}}


def figure(text, value, at, source="run"):
    return {"text": text, "value": value, "source": source, "at": at}


class CheckTest(unittest.TestCase):
    def check(self, lines, found, plain=()):
        return figures.check(lines, {"schema": figures.SCHEMA, "figure": found, "plain": list(plain)}, SOURCES)

    def test_right_figures(self):
        lines = ["On 2026-12-23 kirimasim 0.7.1 ran 1,200 simulations. 2 of 3 items pass (C-01), line 99.8 %.", "3 項目のうち2項目が合格。`--seeds 7`", "The last snapshot has 2."]
        result = self.check(lines, [figure("kirimasim 0.7.1", "0.7.1", "tools.kirimasim"), figure("1,200 simulations", "1,200", "simulations.runs"),
                                    figure("2 of 3 items", "2", "count(items, pass)"), figure("2 of 3 items", "3", "count(items)"), figure("line 99.8 %", "99.8 %", "share(coverage.one.line)"),
                                    figure("3 項目のうち2項目", "3", "count(items)"), figure("3 項目のうち2項目", "2", "count(items, pass)"), figure("snapshot has 2", "2", "progress[-1].passed", "plan")])
        self.assertEqual((result.problems, result.checked), ([], 8))

    def test_wrong_figures(self):
        for found, wanted in ((figure("3 items pass", "3", "count(items, pass)"), "count(items, pass) is 2"), (figure("4 items", "4", "count(items)"), "the report has no such figure"),
                              (figure("3 items pass", "3", "count(items)", "other"), "there is no source 'other'"), (figure("3 items pass", "3", "nothing.here"), "there is no nothing.here"),
                              (figure("3 items pass", "3", "items"), "Name one value of it"), (figure("3 items pass", "3", "share(items)"), "is no pair")):
            with self.subTest(wanted):
                self.assertTrue(any(wanted in problem for problem in self.check(["3 items pass"], [found]).problems))

    def test_a_number_that_nobody_listed(self):
        lines = ["2 of 3 items pass, see cmd_dma_4sq, M8 and 2/3.", "2 more"]
        self.assertEqual(self.check(lines, [figure("2 of 3 items", "2", "count(items, pass)")]).problems,
                         ["'3' in '2 of 3 items pass, see cmd_dma_4sq, M8 and 2/3.' is in neither list", "'2' in '2 more' is in neither list"])

    def test_a_date_is_compared_or_read(self):
        lines = ["The run of 2026-12-22, after 2026-12-21"]
        found = figure("run of 2026-12-22", "2026-12-22", "progress[-1].date", "plan")
        self.assertEqual(self.check(lines, [found]), figures.Result([], 1, ["2026-12-21 (a date that is not compared)"]))
        self.assertEqual(self.check(lines, [found | {"text": "after 2026-12-21", "value": "2026-12-21"}]).problems,
                         ["'2026-12-21' in 'after 2026-12-21': plan, progress[-1].date is 2026-12-22"])

    def test_an_entry_by_its_id(self):
        for at, problems in (("schedule[T-02].end", []), ("schedule[T-01].end", ["'24' in 'W24 or 24': plan, schedule[T-01].end is 4"]),
                             ("schedule[T-03].end", ["'24' in 'W24 or 24': plan: there is no schedule[T-03].end"]), ("progress[T-02].end", ["'24' in 'W24 or 24': plan: there is no progress[T-02].end"])):
            with self.subTest(at):
                self.assertEqual(self.check(["W24 or 24"], [figure("W24 or 24", "24", at, "plan")]).problems, problems)

    def test_a_number_that_is_no_result(self):
        result = self.check(["The limits of section 7.2"], [], [{"text": "section 7.2", "why": "a section"}])
        self.assertEqual((result.problems, result.plain), ([], ["section 7.2 (a section)"]))
        self.assertEqual(len(self.check(["The limits of section 7.2"], [], [{"text": "section 7.2"}]).problems), 2)

    def test_the_schema(self):
        with self.assertRaisesRegex(ToolError, "the schema"):
            figures.check([], {}, {})


class CommandTest(unittest.TestCase):
    def test_a_report_in_markdown(self):
        with tempfile.TemporaryDirectory() as name:
            work = Path(name)
            (work / "report.md").write_text("# Week\n\n| Items | 3 |\n| --- | --- |\n\n```text\n99\n```\n", encoding="utf-8")
            (work / "run.json").write_text(json.dumps(SOURCES["run"]), encoding="utf-8")
            for value, wanted in (("count(items)", 0), ("count(items, pass)", 1)):
                (work / "figures.toml").write_text(f'schema = "{figures.SCHEMA}"\n[[figure]]\ntext = "Items | 3"\nvalue = "3"\nsource = "run"\nat = "{value}"\n', encoding="utf-8")
                with contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(dv.main(["figures", str(work / "report.md"), "--figures", str(work / "figures.toml"), "--source", f"run={work / 'run.json'}"]), wanted)

    @unittest.skipUnless((ROOT / "docs/templates/spec_template.docx").is_file(), "there is no Word file")
    def test_a_report_in_word(self):
        self.assertTrue(figures.read_report(ROOT / "docs/templates/spec_template.docx"))


if __name__ == "__main__":
    unittest.main()
