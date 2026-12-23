# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/regression.py and of what `dv.py regress` hands to kirimasim-regress."""

import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path
from unittest import mock
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import dv  # noqa: E402
import progress  # noqa: E402
import regression  # noqa: E402
import sim  # noqa: E402
from toolchain import NotRun, ToolError  # noqa: E402

SOURCE = {"commit": "0123456789abcdef", "changed": False}

HOME = "/".join(["", "home", "one"])          # put together here, because no file may hold a path of one machine


class Case(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.out = Path(work.name).resolve() / "night"

    def part(self, name, jobs, master=None):
        """A saved part. Each job is (item, test, class, simulations, more keys)."""
        directory = self.out / name
        directory.mkdir(parents=True)
        (directory / "regression.json").write_text(json.dumps({"schema": progress.REGRESSION, "finished": True, "selection": {"tags": ["functional"]}, "master_seed": master,
                                                               "start": "2026-12-23T00:00:00Z", "end": "2026-12-23T00:01:00Z"}), encoding="utf-8")
        lines = []
        for item, test, verdict, runs, more in jobs:
            place = directory / "runs" / test
            for number, (passed, reason) in enumerate(runs):
                (place / f"out{number}").mkdir(parents=True)
                record = {"schema": sim.RUN_SCHEMA, "test": test, "build": "one", "seed": 7 + number, "passed": passed, "reasons": [reason] if reason else []}
                (place / f"out{number}/run.json").write_text(json.dumps(record), encoding="utf-8")
            lines.append(json.dumps({"schema": regression.RESULTS, "item": item, "test": test, "seed": 7, "class": verdict, "reason": "", "first_error": "", "directory": f"runs/{test}", **more}))
        (directory / "results.jsonl").write_text("\n".join(lines) + "\n", encoding="utf-8")
        (directory / "junit.xml").write_text(f'<testsuite name="x" tests="{len(jobs)}" failures="0"/>', encoding="utf-8")

    def gather(self, items, partial=False, source=SOURCE):
        return regression.gather(self.out, progress.Regression(date(2026, 12, 23), partial, items, 0), source, {"kirimasim": "9.9.9 abc"})


class SummaryTest(Case):
    def test_a_regression_without_a_failure(self):
        self.part("sim", [("A", "t_a", "pass", [(True, ""), (True, "")], {})], master=99)
        self.part("formal", [("B", "f_b", "pass", [], {"formal": {"observations": [{"kind": "assert", "status": "proven"}, {"kind": "assert", "status": "bounded"},
                                                                                 {"kind": "cover", "status": "reached"}]}})])
        found = self.gather({"A": "pass", "B": "pass", "C": "not run"})
        self.assertEqual((found["simulations"], found["seeds"], found["master_seed"]), ({"runs": 2, "passed": 2}, {"t_a": [7, 8]}, 99))
        self.assertEqual(found["formal"], {"assert": {"bounded": 1, "proven": 1}, "cover": {"reached": 1}})
        self.assertEqual((found["failures"], list(found["parts"])), ([], ["sim", "formal"]))
        text = regression.markdown(found)
        for wanted in ("the commit 0123456789ab.", "`--master-seed 99`", "| pass | 2 |\n| not run | 1 |", "2 of 2 simulations passed.", "None."):
            self.assertIn(wanted, text)

    def test_a_failure_names_its_simulation_and_no_absolute_path(self):
        self.part("sim", [("A", "t_a", "fail", [(True, ""), (False, f"rtl {HOME}/rtl/a.sv(3): wrong\nmore")], {"reason": f"exit code 1 in {HOME}/out"})])
        found = self.gather({"A": "fail"}, partial=True, source={"commit": None, "changed": None})
        self.assertEqual(found["failures"][0]["runs"], [{"run": "t_a, one, seed 8", "reason": "rtl a.sv(3): wrong",
                                                         "again": "python3 scripts/dv.py sim --test t_a --build one --seed 8 --waves"}])
        self.assertNotIn(HOME, json.dumps(found))
        text = regression.markdown(found)
        for wanted in ("sources that are not in git", "This regression is partial", "- A, t_a, seed 7: fail. exit code 1 in out"):
            self.assertIn(wanted, text)

    def test_a_failure_without_a_simulation_names_the_error_and_the_log(self):
        self.part("sim", [("A", "t_a", "pass", [(True, "")], {})])
        self.part("evidence", [("B", "e_b", "fail", [], {"seed": None, "reason": "exit code 1", "first_error": "ap_a cp_a: cp_a never matched"})])
        found = self.gather({"A": "pass", "B": "fail"})["failures"][0]
        self.assertEqual((found["reason"], found["log"].startswith("evidence/"), found["log"].endswith("/output.log")), ("cp_a never matched", True, True))
        self.assertEqual([regression._cause(job) for job in ({"reason": "exit code 1"}, {"reason": "timeout", "first_error": "x: y"}, {"first_error": "y"}, {})], ["exit code 1", "timeout", "y", ""])

    def test_the_reason_says_what_went_wrong(self):
        counts = ["the exit code is 1", "the result file counts 40 of assertion_failures"]
        self.assertEqual(regression._telling([*counts, "1 UVM_ERROR or UVM_FATAL message(s), the first: x"]), "1 UVM_ERROR or UVM_FATAL message(s), the first: x")
        self.assertEqual((regression._telling(counts), regression._telling([])), (counts[0], ""))

    def test_the_files(self):
        self.part("sim", [("A", "t_a", "pass", [(True, "")], {})])
        self.part("evidence", [("B", "e_b", "pass", [], {"seed": None})])
        found = self.gather({"A": "pass", "B": "pass"})
        regression.write(self.out, found)
        self.assertEqual(regression.read(self.out / "summary.json"), found)
        self.assertEqual([suite.get("name") for suite in ElementTree.parse(self.out / "junit.xml").getroot()], ["sim.x", "evidence.x"])

    def test_a_file_of_another_kind(self):
        self.part("sim", [("A", "t_a", "pass", [], {"schema": "other/1"})])
        with self.assertRaisesRegex(ToolError, "the schema is 'other/1'"):
            self.gather({"A": "pass"})

    def test_the_state_of_the_sources(self):
        self.out.mkdir()
        self.assertEqual(regression.source_state(self.out), {"commit": None, "changed": None})
        for arguments in (["init", "-q"], ["-c", "user.name=x", "-c", "user.email=x@example.invalid", "commit", "-q", "--allow-empty", "-m", "x"]):
            subprocess.run(["git", "-C", str(self.out), *arguments], check=True)
        self.assertIs(regression.source_state(self.out)["changed"], False)
        (self.out / "new").touch()
        self.assertIs(regression.source_state(self.out)["changed"], True)


class CommandTest(Case):
    """The arguments that kirimasim-regress gets, without a run of it."""

    def regress(self, *arguments, missing=False, openpyxl=True):
        calls = []

        def run(words, shown=False, environment=None):
            calls.append(words)
            if words[0] == "run":
                (Path(words[words.index("--out") + 1]) / "x").mkdir(parents=True)
                (Path(words[words.index("--out") + 1]) / "x/run.json").touch()
            return subprocess.CompletedProcess(words, 0, "", "")

        find = mock.Mock(side_effect=NotRun("kirimasim-formal is not found")) if missing else mock.Mock()
        package = mock.Mock() if openpyxl else None  # None: an import of it fails
        with mock.patch.object(dv.toolchain, "run_regress", run), mock.patch.object(dv, "run_build"), mock.patch.object(dv, "_builds_for"), mock.patch.object(dv, "_known_tags"), \
                mock.patch.object(dv, "run_cov_report"), \
                mock.patch.object(dv, "_summarize"), mock.patch.object(dv.formal, "find", find), mock.patch.object(dv.items, "find_workbook", return_value=Path("vplan/x.xlsx")), \
                mock.patch.dict(sys.modules, {"openpyxl": package}), \
                contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            code = dv.main(["regress", *arguments, "--out", str(self.out)])
        return code, [words for words in calls if words[0] == "run"]

    def test_nightly_is_every_row_with_new_seeds(self):
        code, runs = self.regress("--tag", "nightly")
        self.assertEqual(code, 0)
        self.assertEqual([Path(words[words.index("--out") + 1]).name for words in runs], ["sim", "evidence", "formal"])
        self.assertEqual(["--random-seeds" in words for words in runs], [True, False, False])
        self.assertNotIn("--master-seed", runs[0])
        self.assertEqual(runs[0][-2:], ["--tag", "functional"])

    def test_a_master_seed(self):
        runs = self.regress("--tag", "smoke", "--master-seed", "0")[1]
        self.assertEqual(len(runs), 1)
        self.assertEqual(runs[0][runs[0].index("--random-seeds"):], ["--random-seeds", "--master-seed", "0", "--tag", "smoke"])

    def test_without_openpyxl_nothing_starts(self):
        self.assertEqual(self.regress("--tag", "smoke", openpyxl=False), (3, []))

    def test_the_name_of_a_snapshot(self):
        for places, name in ((["night/sim"], "night"), (["night/sim", "night/evidence"], "night"), (["one", "two"], Path.cwd().name), (["one"], "one"), (["a/sim", "b/sim"], "sim + sim")):
            with self.subTest(places):
                self.assertEqual(dv._run_name([Path(place) for place in places]), name)

    def test_the_builds_of_the_selected_rows(self):
        self.out.with_suffix(".toml").write_text("""
[[item]]
test = [{ args = ["--test", "t_a", "t_b"], tags = ["short", "long"] }, { args = ["--test", "t_a", "--build", "three"], tags = ["long"] }]
[[item]]
test = [{ args = ["--build", "refused"], tags = ["long"] }, { args = ["--cover", "cp_a"], tags = ["evidence"] }]
""", encoding="utf-8")
        tests = {name: mock.Mock(build=build) for name, build in (("t_a", "one"), ("t_b", "two"))}
        with mock.patch.object(dv.sim, "load", return_value=({}, tests)):
            for tag, builds in (("short", ["one", "two"]), ("long", ["one", "two", "three"]), ("evidence", None)):
                with self.subTest(tag):
                    self.assertEqual(dv._builds_for(self.out.with_suffix(".toml"), [tag]), builds)

    def test_a_tag_that_no_row_carries(self):
        copy = self.out.with_suffix(".toml")
        copy.write_text('[[item]]\ntest = [{ args = [], tags = ["short", "long"] }]\n', encoding="utf-8")
        dv._known_tags(copy, ["long"])
        with self.assertRaisesRegex(dv.ToolError, "no row of the item table has the tag shrt. It has: long, short"):
            dv._known_tags(copy, ["long", "shrt"])

    def test_the_seeds_of_the_table(self):
        self.assertNotIn("--random-seeds", self.regress("--tag", "functional")[1][0])

    def test_nightly_with_another_tag_and_without_a_checker(self):
        self.assertEqual(self.regress("--tag", "nightly", "smoke"), (1, []))
        self.assertEqual(self.regress("--tag", "nightly", missing=True), (3, []))


if __name__ == "__main__":
    unittest.main()
