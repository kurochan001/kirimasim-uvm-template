# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/plan.py and scripts/plan_check.py, on a small plan."""

import argparse
import contextlib
import io
import json
import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import dv  # noqa: E402
import items  # noqa: E402
import plan  # noqa: E402
import plan_check  # noqa: E402
import progress  # noqa: E402
import toolchain  # noqa: E402
import vplan  # noqa: E402

try:
    import openpyxl
    from openpyxl.chart.data_source import AxDataSource, StrRef
except ImportError:
    openpyxl = None

BLOCKS = ["arb", "fifo"]
ITEMS = ["ARB-01", "ARB-02", "FIFO-01"]
LOCK = {"sim": {"version": "1.0", "role": "simulator"}, "checker": {"commit": "abc", "role": "formal checker"}}
DRAFT = {"status": "draft", "drafted_by": "A model"}
ASSESSMENT = {"blocks": [{"name": "arb", "candidates": [{"rule": "S1", "method": "simulation"}, {"rule": "P1", "method": "formal_property"}], "open": ["unr"]},
                         {"name": "fifo", "candidates": [{"rule": "S1", "method": "simulation"}], "open": []}]}
TASKS = (
    {"id": "T-01", "task": "Tests of the arbiter", "covers": "arb; ARB-*", "effort": 4, "basis": "An estimate", "owner": "engineer 1", "start": 1, "end": 2},
    {"id": "T-02", "task": "Tests of the FIFO", "covers": "fifo; FIFO-01", "depends": "T-01", "effort": 5, "basis": "An estimate", "owner": "engineer 1", "start": 3, "end": 3},
    {"id": "T-03", "task": "Sign-off", "depends": "T-01; T-02", "effort": 0, "owner": "engineer 1", "start": 4, "end": 4},
)


@unittest.skipUnless(openpyxl, "openpyxl is not installed")
class Base(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.path = Path(work.name).resolve() / "toy_plan.xlsx"
        plan.new_workbook(False, "toy").save(self.path)
        book = plan.Plan(self.path)
        for name in plan.OVERVIEW:
            if name not in ("name", "first_week"):
                book.set_about(name, "4" if name == "signoff_week" else "something")
        for name in BLOCKS:
            book.add("strategy", {"name": name, "methods": "simulation", "reason": "It suits.", "limits": "Seeds.", "owner": "engineer 1", **DRAFT})
        book.add("criteria", {"id": "C-01", "criterion": "Every item passes", "measure": "regression", "target": "100 %", "source": "The report", **DRAFT})
        book.add("risks", {"id": "R-01", "risk": "Late RTL", "impact": "high", "likelihood": "low", "mitigation": "Start with blocks.", "owner": "engineer 1",
                           "status": "open", "drafted_by": "A model"})
        plan.write_tools(book, LOCK)
        book.add("team", {"owner": "engineer 1"})
        for task in TASKS:
            book.add("schedule", {**task, "status": "planned", "drafted_by": "A model"})
        book.save()
        self.days(**{"W1": 5, "W2": 5, "W3": 5})

    def days(self, **days):
        workbook = openpyxl.load_workbook(self.path)
        sheet = workbook["team"]
        for cell in sheet[1]:
            if cell.value in days:
                sheet.cell(2, cell.column).value = days[cell.value]
        workbook.save(self.path)

    def change(self, sheet, which, /, **values):
        book = plan.Plan(self.path)
        row = next(row for row in book.rows[sheet] if which in (row.get("id"), row.get("name"), row.get("field")))
        book.put(sheet, row.number, values)
        book.save()

    def found(self, level="error", **options):
        report = plan_check.check(plan.Plan(self.path), BLOCKS, ITEMS, LOCK, **options)
        return [f"{place}: {message}" for kind, place, message in report.problems if kind == level]

    def assertOnly(self, text, level="error", **options):
        found = self.found(level, **options)
        self.assertEqual(len(found), 1, found)
        self.assertIn(text, found[0])


class LayoutTest(Base):
    def test_both_languages_read_the_same(self):
        for japanese in (False, True):
            plan.new_workbook(japanese, "toy").save(self.path)
            book = plan.Plan(self.path)
            self.assertEqual((book.problems, book.japanese, book.workbook.sheetnames), ([], japanese, list(plan.SHEETS)))
            self.assertEqual(book.about["name"], "toy")

    def test_the_guide_names_columns_that_exist(self):
        for sheet, key, english, japanese in plan.GUIDE:
            self.assertIn(key, [column.key for column in plan.SHEETS[sheet]])
            self.assertTrue(english and japanese)

    def test_the_committed_templates_are_those_of_the_command(self):
        for end, japanese in ((".xlsx", False), (".ja.xlsx", True)):
            differing = items.template_differs(ROOT / "docs/templates" / f"plan_template{end}", plan.new_workbook(japanese, "my_block"), plan.content)
            self.assertEqual(differing, [])

    def test_bars_dates_and_chart_stay_when_a_script_saves(self):
        plan.new_workbook(False, "toy").save(self.path)
        before = plan.content(openpyxl.load_workbook(self.path))
        plan.Plan(self.path).save()
        after = plan.content(openpyxl.load_workbook(self.path))
        self.assertEqual(before, after)
        self.assertEqual(len(after["schedule"]["bars"]), len(plan.COLOURS))
        self.assertEqual(len(after["progress"]["charts"][0]), 3)
        self.assertIn("overview!$B$10", after["schedule"]["cells"]["O2"])

    def test_the_chart_ends_at_the_last_snapshot(self):
        def ranges():
            chart = openpyxl.load_workbook(self.path)["progress"]._charts[0]
            sources = [(series.val.numRef, series.cat.numRef or series.cat.strRef) for series in chart.series]
            return {reference.f.replace("'", "") for pair in sources for reference in pair}

        def expected(last):
            return {f"progress!${column}$2:${column}${last}" for column in "ADEF"}
        self.assertEqual(ranges(), expected(2))
        for number in range(1, 4):
            book = plan.Plan(self.path)
            book.add("progress", {"date": f"2027-01-0{number}", "run": f"run {number}", "planned": 3})
            book.save()
            self.assertEqual(ranges(), expected(number + 1))
        # Excel writes the name of the sheet without quotes, and text categories as strRef.
        workbook = openpyxl.load_workbook(self.path)
        for series in workbook["progress"]._charts[0].series:
            series.val.numRef.f = series.val.numRef.f.replace("'", "").replace("$4", "$200")
            series.cat = AxDataSource(strRef=StrRef("progress!$A$2:$A$200"))
        workbook.save(self.path)
        self.assertEqual(ranges(), expected(200))
        plan.Plan(self.path).save()
        self.assertEqual(ranges(), expected(4))

    def test_the_dates_point_at_the_first_week(self):
        rows = plan.Plan(self.path).rows["overview"]
        self.assertEqual([row.get("field") for row in rows][10 - 2], "first_week")

    def test_numbers(self):
        self.assertEqual([plan.number_of(text) for text in ("0", "2.5", "10")], [0, 2.5, 10])
        self.assertEqual([plan.number_of(text) for text in ("", "-1", "1e3", "x", "1.", "nan", "inf", "²")], [None, None, None, None, 1.0, None, None, None])
        self.assertEqual([plan.week_number(text) for text in ("1", "0", "W1", "")], [1, None, None, None])
        self.assertEqual([plan.week_number(text, "W") for text in ("W12", "12", "Week")], [12, None, None])


class CheckTest(Base):
    def test_the_small_plan_has_no_error(self):
        self.assertEqual((self.found(), self.found("warning")), ([], []))

    def test_signoff_needs_a_review_of_every_row(self):
        self.assertEqual(len(self.found(signoff=True)), 2 + 1 + 1 + 3)

    def test_a_review_needs_both_cells(self):
        self.change("schedule", "T-01", reviewed_by="maintainer")
        self.assertOnly("a review needs both")

    def test_overview(self):
        self.change("overview", "first_week", value="2026-12-22")
        self.assertOnly("is not a Monday")
        self.change("overview", "first_week", value="2026-12-21")
        self.assertEqual(self.found(), [])
        self.change("overview", "scope.out", value="")
        self.assertOnly("scope.out is empty")

    def test_strategy(self):
        self.change("strategy", "arb", name="other", methods="simulation; hope")
        found = self.found()
        self.assertEqual(len(found), 2)
        self.assertTrue(any("'hope' is not one of" in error for error in found) and any("the block arb of blocks.toml has no row" in error for error in found))

    def test_a_difference_from_the_assessment_is_listed_and_is_no_error(self):
        book = plan.Plan(self.path)
        self.assertEqual(plan.write_candidates(book, ASSESSMENT), ["strategy: corrected arb", "strategy: corrected fifo"])
        self.assertEqual(plan.write_candidates(book, ASSESSMENT), [])
        row = next(row for row in book.rows["strategy"] if row.get("name") == "arb")
        self.assertEqual((row.get("candidates"), row.get("open")), ("simulation (S1); formal property (P1)", "unr"))
        report = plan_check.check(book, BLOCKS, ITEMS, LOCK)
        self.assertEqual(report.count("error"), 0)
        self.assertTrue(any("arb differs from the assessment: not followed: formal property" in line for line in report.summary))

    def test_environment(self):
        self.change("environment", "checker", version="old")
        self.assertOnly("tools.lock.json has abc")
        self.assertEqual(plan.write_tools(plan.Plan(self.path), LOCK), ["environment: corrected checker"])

    def test_values_of_the_lists_and_ids(self):
        self.change("criteria", "C-01", measure="a feeling")
        self.assertOnly("'a feeling' is not one of")
        self.change("criteria", "C-01", measure="manual", id="1")
        self.assertOnly("is not an ID such as C-01")

    def test_weeks_and_effort(self):
        for values, text in (({"end": 1, "start": 2}, "before it starts"), ({"start": "soon"}, "is not the number of a week"), ({"effort": "much"}, "is not a number of person-days"),
                             ({"basis": ""}, "needs its basis"), ({"owner": "nobody"}, "the sheet team has no nobody")):
            with self.subTest(values):
                self.change("schedule", "T-01", **values)
                self.assertTrue(any(text in error for error in self.found()), self.found())
                self.change("schedule", "T-01", **{key: TASKS[0][key] for key in values})
        self.assertEqual(self.found(), [])

    def test_a_milestone_has_one_week(self):
        self.change("schedule", "T-03", start=3)
        self.assertOnly("is a milestone: one week alone")

    def test_order(self):
        self.change("schedule", "T-02", start=1, end=1)
        self.assertOnly("on which it depends, ends in W2")
        self.change("schedule", "T-02", start=2, end=3)  # the same week is fine
        self.assertEqual(self.found(), [])
        self.change("schedule", "T-02", depends="T-09")
        self.assertOnly("there is no task T-09")

    def test_a_cycle(self):
        self.change("schedule", "T-01", start=3, end=3, depends="T-02")
        self.assertOnly("a cycle among T-01, T-02, T-03")

    def test_covers(self):
        self.change("schedule", "T-01", covers="arb; ARB-01; IRQ-*")
        found = self.found()
        self.assertEqual(len(found), 2)
        self.assertTrue(any("IRQ-* is no block" in error for error in found) and any("no task covers the item ARB-02" in error for error in found))

    def test_the_signoff_stands_at_the_end(self):
        self.change("overview", "signoff_week", value="3")
        self.assertEqual(sorted(error.partition(": ")[2] for error in self.found()), ["T-03 ends in W4, after the sign-off in W3", "no milestone stands in W3, the week of the sign-off"])

    def test_too_much_work(self):
        self.days(W2=1)
        self.assertOnly("engineer 1 has 2.0 person-days of work in W2 and 1 to give: T-01", "warning")

    def test_days_that_are_no_number(self):
        for value in ("all", 8, -1, "=1+1"):
            with self.subTest(value):
                self.days(W1=value)
                self.assertTrue(any("is not a number of days" in error for error in self.found()))


COVERAGE = {"schema": "kirimasim.coverage/1", "points": [{"hits": 1, "at_least": 1}, {"hits": 1, "at_least": 2}, {"hits": 0, "at_least": 1}],
            "code": {"kinds": ["line", "branch", "toggle"], "points": [{"kind": "line", "count": 3}, {"kind": "branch", "count": 0}, {"kind": "branch", "count": 1}]}}
REPORT = {"items": [["ARB-01", "pass"], ["ARB-02", "fail"], ["OLD-01", "pass"]], "summary": [["2027-01-06T22:00:00Z"], [False]],
          "tests": [["ARB-01", "a", "pass"], ["ARB-02", "b", "fail"], ["ARB-02", "c", "known failure"], ["FIFO-01", "d", "not run"]]}


class SnapshotCheckTest(Base):
    def test_a_snapshot_that_cannot_be(self):
        for values, text in (({"date": "soon"}, "is not a date"), ({"passed": "some"}, "is not a count"), ({"passed": 4}, "4 is more than the 3 items planned")):
            with self.subTest(text):
                plan_file = self.path.read_bytes()
                book = plan.Plan(self.path)
                book.add("progress", {"date": "2027-01-06", "run": "nightly", "planned": 3, **values})
                book.save()
                self.assertOnly(text)
                self.path.write_bytes(plan_file)


class ProgressTest(Base):
    def setUp(self):
        super().setUp()
        self.directory = self.path.parent / "nightly"
        self.directory.mkdir()
        self.report = self.path.parent / "report.xlsx"
        self.regression()
        self.write_report()

    def write_report(self, **changes):
        workbook = openpyxl.Workbook()
        for title, rows in {**REPORT, **changes}.items():
            sheet = workbook.create_sheet(title)
            for row in rows:
                sheet.append(row)
        workbook.save(self.report)

    def regression(self, **changes):
        data = {"schema": progress.REGRESSION, "finished": True, **changes}
        (self.directory / "regression.json").write_text(json.dumps(data), encoding="utf-8")

    def row(self, coverage=None, **options):
        found = progress.read_regression(self.directory, self.report)
        return progress.snapshot(plan.Plan(self.path), "nightly", found, [("ARB-01", True), ("ARB-02", True), ("FIFO-01", False)], 2, coverage or {}, **options)

    def test_the_verdicts_are_those_of_the_report(self):
        found = progress.read_regression(self.directory, self.report)
        self.assertEqual(found, progress.Regression(date(2027, 1, 6), False, {"ARB-01": "pass", "ARB-02": "fail", "OLD-01": "pass"}, 2))

    def test_a_row(self):
        row, remarks = self.row()
        self.assertEqual(row, {"date": "2027-01-06", "week": None, "run": "nightly", "planned": 3, "tested": 2, "passed": 1, "questions": 2, "failures": 2})
        self.assertEqual(len(remarks), 4)
        self.assertIn("OLD-01 is in the regression and not in the item table", remarks[0])

    def test_the_week(self):
        self.change("overview", "first_week", value="2026-12-21")
        self.assertEqual((self.row()[0]["week"], self.row(week=7)[0]["week"]), (3, 7))
        self.change("overview", "first_week", value="2027-02-01")  # the run came before the first week
        self.assertIsNone(self.row()[0]["week"])

    def test_a_part_of_a_regression_says_so(self):
        self.write_report(summary=[["2027-01-06T22:00:00Z"], [True]])
        self.assertEqual(self.row()[0]["run"], "nightly (partial)")

    def test_what_is_refused(self):
        for changes, text in (({"finished": False}, "did not finish"), ({"schema": "other/1"}, "the schema is not")):
            with self.subTest(text):
                self.regression(**changes)
                with self.assertRaisesRegex(toolchain.ToolError, text):
                    self.row()
        self.regression()
        book = plan.Plan(self.path)
        book.add("progress", self.row()[0])
        book.save()
        with self.assertRaisesRegex(toolchain.ToolError, "has the run nightly already"):
            self.row()
        self.write_report(items=[])
        with self.assertRaisesRegex(toolchain.ToolError, "has no item or no date"):
            self.row()

    def test_coverage(self):
        file = self.path.parent / "total.json"
        file.write_text(json.dumps(COVERAGE), encoding="utf-8")
        self.assertEqual(progress.read_coverage(file), {"functional": "33.3 %", "code": "line 100.0 %; branch 50.0 %"})
        file.write_text(json.dumps({"schema": "kirimasim.coverage/1", "points": []}), encoding="utf-8")
        self.assertEqual(progress.read_coverage(file), {})
        self.assertEqual((progress._share(1999, 2000), progress._share(0, 5)), ("99.9 %", "0.0 %"))

    def test_the_summary_of_the_coverage_report(self):
        file = self.path.parent / "summary.json"
        build = {"groups": {"cg_a": {"hit": 1, "bins": 2}, "cg_b": {"hit": 1, "bins": 2}}, "code": {"design": {"line": [2, 2], "branch": [1, 2]}}}
        file.write_text(json.dumps({"schema": progress.SUMMARY, "builds": {"one": build, "two": {"groups": {}, "code": {"design": {}}}}}), encoding="utf-8")
        self.assertEqual(progress.read_coverage(file), {"functional": "50.0 %", "code": "line 100.0 %; branch 50.0 %"})
        file.write_text(json.dumps({"schema": progress.SUMMARY, "builds": {}}), encoding="utf-8")
        self.assertEqual(progress.read_coverage(file), {})

    def test_two_regressions_of_one_plan(self):
        def part(day, failed, left, **results):
            return progress.Regression(date(2027, 1, day), bool(left), results, failed, frozenset(left))
        simulations = part(6, 1, ["e_irq"], A="pass", B="fail", IRQ="not selected", C="not run")
        judged = part(7, 0, ["t_a", "t_b"], A="not selected", B="pass", IRQ="pass", C="pass")
        self.assertEqual(progress.combine([simulations, judged]), progress.Regression(date(2027, 1, 7), False, {"A": "pass", "B": "fail", "IRQ": "pass", "C": "pass"}, 1))
        self.assertEqual(progress.combine([judged, simulations]).items["B"], "fail")
        # A test that neither of them ran leaves the whole a part
        self.assertTrue(progress.combine([simulations, part(7, 0, ["e_irq", "t_a"], A="pass")]).partial)


TOY = """[plan]
name = "toy"
[[item]]
id = "{0}"
title = "passes"
priority = 1
  [[item.test]]
  name = "good"
  script = "runner.py"
  args = ["0"]
  timeout = "60s"
[[item]]
id = "{1}"
title = "fails"
priority = 1
  [[item.test]]
  name = "bad"
  script = "runner.py"
  args = ["1"]
  timeout = "60s"
"""


@unittest.skipUnless(openpyxl, "openpyxl is not installed")
class CommandTest(unittest.TestCase):
    """The commands on an empty plan and a small item table, with the block list and the tools.lock.json of this repository."""

    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name).resolve()
        self.path = self.work / "toy_plan.xlsx"
        self.table, self.spec = self.work / "toy_items.xlsx", self.work / "spec.json"
        items.new_workbook(False, "toy").save(self.table)
        book = items.Book(self.table)
        for name in ITEMS:
            book.add("plan", {"id": name, "title": "An item", "priority": 1, "method": "simulation", "scenario": "Fill.", "check": "The order.", **DRAFT})
        book.save()
        text = vplan.Specification([vplan.Section("1", "Overview", 1, [])], [vplan.Item("1#1", "paragraph", "1", "It keeps the order.")])
        self.spec.write_text(vplan.as_json(text, "toy.docx", "0" * 64), encoding="utf-8")
        self.assertEqual(self.run_dv("template", "--kind", "plan", "--out", str(self.path), plan=False)[0], 0)

    def run_dv(self, step, *arguments, plan=True, table=False):
        command = ["vplan", step, *arguments, *(["--plan", str(self.path)] if plan else []), *(["--workbook", str(self.table)] if table else [])]
        if step in ("check", "sources"):
            command += ["--spec", str(self.spec)]
        said = io.StringIO()
        with contextlib.redirect_stdout(said), contextlib.redirect_stderr(said):
            code = dv.main(command)
        return code, said.getvalue()

    def test_sources(self):
        self.assertEqual(self.run_dv("sources", table=True)[0], 0)
        self.assertIn("0 change(s)", self.run_dv("sources", table=True)[1])
        book = plan.Plan(self.path)
        self.assertEqual([row.get("name") for row in book.rows["environment"]], list(toolchain.load_lock()))
        self.assertEqual(book.about["source.items_sha256"], toolchain.sha256_file(self.table))
        code, said = self.run_dv("check", table=True)
        self.assertEqual(code, 1)
        self.assertIn("scope.in is empty", said)
        self.assertIn("schedule: error: the sheet has no row", said)
        self.assertNotIn("no task covers", said)
        self.assertNotIn("Run dv.py vplan sources", said)

    def test_the_plan_of_vplan_belongs_to_the_item_table_of_vplan(self):
        (self.work / "vplan").mkdir()
        own, other, its_plan = self.work / "vplan/a_items.xlsx", self.work / "b_items.xlsx", self.work / "vplan/a_plan.xlsx"
        for path in (own, other, its_plan):
            path.write_bytes(b"")
        with contextlib.chdir(self.work):
            for named, table, expected in ((None, None, its_plan), (None, own, its_plan), (None, other, None), (self.path, other, self.path)):
                found = dv._plan_file(argparse.Namespace(plan=named, workbook=table))
                self.assertEqual(found and found.resolve(), expected)

    def test_assess(self):
        file = self.work / "assess.json"
        for schema, code in (("other/1", 1), (dv.assess.SCHEMA, 0)):
            file.write_text(json.dumps({"schema": schema, **ASSESSMENT}), encoding="utf-8")
            self.assertEqual(self.run_dv("assess", "--assessment", str(file))[0], code)
        self.assertEqual([row.get("name") for row in plan.Plan(self.path).rows["strategy"]], BLOCKS)

    @unittest.skipUnless(toolchain.find_repository("kirimasim-regress"), "kirimasim-regress is not here")
    def test_progress_of_a_regression(self):
        table = items.Book(self.table)
        listed = [item.row for item in table.items()[0]]
        first, second = [row.get("id") for row in listed[:2]]
        table.put("plan", listed[0].number, {"test": "t_one", "script": "runner.py"})      # one item names a test
        table.save()
        (self.work / "toy.toml").write_text(TOY.format(first, second), encoding="utf-8")
        (self.work / "runner.py").write_text("import sys\nsys.exit(int(sys.argv[1]))\n", encoding="utf-8")
        done = toolchain.run_regress(["run", str(self.work / "toy.toml"), "--out", str(self.work / "first_run")])
        self.assertEqual(done.returncode, 1, done.stderr)
        code, said = self.run_dv("progress", str(self.work / "first_run"), "--week", "2", table=True)
        self.assertEqual(code, 0, said)
        row = plan.Plan(self.path).rows["progress"][0]
        self.assertEqual([row.get(key) for key in ("week", "run", "passed", "failures", "functional", "code")], ["2", "first_run", "1", "1", "", ""])
        self.assertEqual([row.get(key) for key in ("planned", "tested")], [str(len(listed)), "1"])
        self.assertEqual(self.run_dv("progress", str(self.work / "first_run"), table=True)[0], 1)
        self.assertEqual(self.run_dv("progress", str(self.work), table=True)[0], 1)


if __name__ == "__main__":
    unittest.main()
