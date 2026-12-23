# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/signoff.py: what a record says is open, and that it decides nothing."""

import json
import re
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import mutate  # noqa: E402
import signoff  # noqa: E402
from items import Item, Row  # noqa: E402
from toolchain import ToolError  # noqa: E402

COMMIT = "0123456789abcdef"


def row(sheet, **values):
    return Row(sheet, 2, {key: str(value) for key, value in values.items()})


def table(*listed, questions=()):
    """An item table with (ID, method, requirements) of each item."""
    found = [Item(row("plan", id=name, method=method, refs=refs)) for name, method, refs in listed]
    names = list(dict.fromkeys(ref for _, _, refs in listed for ref in refs.split("; ")))
    return SimpleNamespace(items=lambda: (found, []), about={"name": "one", "source.spec": "spec.docx", "source.spec_sha256": "ab" * 32},
                           rows={"requirements": [row("requirements", id=name, section="3") for name in names], "questions": [row("questions", **values) for values in questions]})


def summary(items, **changes):
    return {"run": "night", "date": "2026-12-23", "source": {"commit": COMMIT, "changed": False}, "tools": {"kirimasim": "9.9.9"}, "master_seed": 5, "partial": False, "items": items,
            "simulations": {"runs": 4, "passed": 4}, "formal": {"assert": {"bounded": 2}}, "failures": [],
            "coverage": {"one": {"runs": 4, "covergroups": [9, 10], "covers": [1, 1], "line": [3, 3], "branch": [1, 2], "toggle": [1, 3]}}, **changes}


class RecordTest(unittest.TestCase):
    def inputs(self, **changes):
        plain = {"table": table(("A-01", "simulation", "RQ-1; RQ-2"), ("A-02", "review", "RQ-2")), "book": None, "final": summary({"A-01": "pass"}),
                 "mutants": {"mutants": [{"name": "m", "state": "detected"}]}, "commit": COMMIT}
        return signoff.Inputs(**{**plain, **changes})

    def open(self, **changes):
        return signoff.open_points(self.inputs(**changes))

    def test_nothing_is_open(self):
        self.assertEqual(self.open(), [])
        text = signoff.record(self.inputs(), "one")
        for wanted in ("The decision is still open.", "| RQ-1 | 3 | A-01 pass | pass |", "| RQ-2 | 3 | A-01 pass, A-02 review | review |", "1 pass, 1 review.", "| mutants | 1 of 1 detected |"):
            self.assertIn(wanted, text)

    def test_what_is_open(self):
        for changes, wanted in (
                ({"final": summary({"A-01": "fail"})}, "1 items: fail (A-01)"), ({"final": summary({})}, "1 items: not run (A-01)"),
                ({"final": summary({"A-01": "pass"}, partial=True)}, "The regression did not run every test of the item table"),
                ({"final": summary({"A-01": "pass"}, source={"commit": COMMIT, "changed": True})}, "The regression ran on sources that are not a commit"),
                ({"commit": "fedcba9876543210"}, "The regression ran on 0123456789ab, and the sources are now at fedcba987654"),
                ({"mutants": None}, "No result of the mutants was given"),
                ({"mutants": {"mutants": [{"name": "m", "state": "missed"}]}}, "1 mutants are not detected (m)"),
                ({"planted": 3}, "Only 1 of the 3 mutants ran"),
                ({"reviews": {"rtl.md": (1, 3)}}, "2 rows of rtl.md have no decision"),
                ({"problems": ["A-01 is not reviewed", "A-02 is not reviewed", "the note is not reviewed"]}, "dv.py vplan check --signoff: 2 × is not reviewed (A-01, A-02)")):
            with self.subTest(wanted):
                self.assertIn(wanted, self.open(**changes))

    def test_the_criteria(self):
        criteria = [row("criteria", id="C-01", criterion="A-01 holds", measure="regression", target="all"), row("criteria", id="C-02", criterion="Coverage | all", measure="code coverage"),
                    row("criteria", id="C-03", criterion="No risk", measure="manual")]
        text = signoff.record(self.inputs(book=SimpleNamespace(rows={"criteria": criteria})), "one")
        self.assertIn("| C-01 | A-01 holds | all | A-01 pass | | | |", text)
        self.assertIn("| C-02 | Coverage \\| all |  | one: line 100.0 % (3 of 3), branch 50.0 % (1 of 2), toggle 33.3 % (1 of 3) | | | |", text)
        self.assertIn("| C-03 | No risk |  | No tool reports it | | | |", text)

    def test_the_nightly_runs_in_a_row(self):
        good, failed, fixed = summary({}), summary({}, failures=[{}]), summary({}, master_seed=None)
        for runs, wanted in (([], 0), ([good, good], 2), ([good, failed, good], 1), ([good, fixed], 0), ([good, summary({}, source={"commit": "other", "changed": False})], 0)):
            self.assertEqual(signoff.in_a_row(runs, COMMIT), wanted)

    def test_a_known_failure(self):
        failure = {"item": "A-01", "test": "t", "known_issue": "issue 7", "reason": "wrong"}
        self.assertIn("- A-01, t: issue 7. wrong", signoff.record(self.inputs(final=summary({"A-01": "known failure"}, failures=[failure])), "one"))

    def test_both_languages_have_the_same_figures(self):
        inputs = self.inputs(reviews={"rtl.md": (1, 3)}, nightly=[summary({})], mutants=None)
        english, japanese = signoff.record(inputs, "one"), signoff.record(inputs, "one", "ja")
        for pattern in (r"^#+ ", r"^\|"):
            self.assertEqual(len(re.findall(pattern, english, re.MULTILINE)), len(re.findall(pattern, japanese, re.MULTILINE)))
        self.assertEqual(re.findall(r"\d+\.\d %", english), re.findall(r"\d+\.\d %", japanese))
        self.assertTrue(japanese.startswith("# サインオフ記録：one\n\n[English](one.md)"))
        self.assertIn("[日本語](one.ja.md)", english)
        self.assertNotIn(".ja.md", signoff.record(inputs, "one", both=False))   # a project may keep English alone

    def test_the_names_of_one_message_stand_together(self):
        texts = ["RQ-REG-INT_STATUS is not reviewed", "A-01 is not reviewed", "sync_fifo is not reviewed", "the note is not reviewed"]
        self.assertEqual(signoff._grouped(texts), ["3 × is not reviewed (RQ-REG-INT_STATUS, A-01, sync_fifo)", "the note is not reviewed"])


class ReadingTest(unittest.TestCase):
    def test_the_items_of_a_criterion(self):
        known = ["PERF-01", "PERF-02", "PERF-03", "CRC-03"]
        self.assertEqual(signoff.named_items("The limits (PERF-01 to PERF-03) of T-47", known), known[:3])
        self.assertEqual(signoff.named_items("CRC-03, by a checker", known), ["CRC-03"])

    def test_the_decisions_of_a_review(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "rtl.md"
            path.write_text("# A\n\n| What | Decision | By | Date |\n| --- | --- | --- | --- |\n| `a\\|b` | Accept | someone | 2026-12-23 |\n| c | | | |\n| d | Accept | | |\n\n"
                            "| Other | Table |\n| --- | --- |\n| x | y |\n", encoding="utf-8")
            (Path(name) / "rtl.ja.md").write_text(path.read_text(encoding="utf-8"), encoding="utf-8")
            (Path(name) / "none.md").write_text("# B\n", encoding="utf-8")
            self.assertEqual(signoff.read_reviews(Path(name)), {"rtl.md": (1, 3)})

    def test_the_results_of_the_mutants(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "mutants.json"
            with self.assertRaises(ToolError):
                signoff.read_mutants(path)
            path.write_text(json.dumps({"schema": "other/1"}), encoding="utf-8")
            with self.assertRaisesRegex(ToolError, "the schema is not"):
                signoff.read_mutants(path)
            path.write_text(json.dumps({"schema": mutate.SCHEMA, "mutants": []}), encoding="utf-8")
            self.assertEqual(signoff.read_mutants(path)["mutants"], [])


if __name__ == "__main__":
    unittest.main()
