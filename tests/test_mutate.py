# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The mutants: each patch says what it breaks, and a report is traced to the label of its property."""

import contextlib
import io
import re
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "tests/sims")]

import mutate  # noqa: E402
import run  # noqa: E402

HEAD = "What: a bug\nBlock: b\nCheck: blocks\nExpects: ap_x\n"


class MutantsTest(unittest.TestCase):
    def test_every_mutant_changes_its_block_and_has_a_check(self):
        blocks = tomllib.loads((ROOT / "docs/strategy/blocks.toml").read_text(encoding="utf-8"))["block"]
        files = {block["name"]: block["sources"][-1] for block in blocks}
        for path in sorted((ROOT / "mutants").glob("*.patch")):
            mutant = mutate.read_mutant(path)
            with self.subTest(mutant=mutant.name):
                changed = re.findall(r"^\+\+\+ b/(\S+)$", path.read_text(encoding="utf-8"), re.MULTILINE)
                self.assertEqual(changed, [files.get(mutant.block)])
                self.assertIn(mutant.check, run.SIMS)

    def test_a_repository_without_mutants(self):
        with tempfile.TemporaryDirectory() as name, mock.patch.object(mutate, "ROOT", Path(name)), contextlib.redirect_stdout(io.StringIO()) as said:
            self.assertEqual(mutate.main(["--out", str(Path(name) / "out")]), 4)
        self.assertEqual(said.getvalue(), "nothing to check: mutants/*.patch\n")

    def test_a_directory_that_a_project_does_not_have(self):
        with tempfile.TemporaryDirectory() as name:
            root, target = Path(name) / "root", Path(name) / "copy"
            (root / "rtl").mkdir(parents=True)
            (root / "rtl/a.sv").write_text("module a; endmodule\n")
            target.mkdir()
            with mock.patch.object(mutate, "ROOT", root):
                mutate.copy_design(target)
            self.assertEqual([path.relative_to(target).as_posix() for path in target.rglob("*")], ["rtl", "rtl/a.sv"])

    def test_wrong_heads(self):
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "m.patch"
            path.write_text(HEAD + "--- a/x\n+++ b/x\n")
            self.assertEqual(mutate.read_mutant(path).expects, "ap_x")
            for text in (HEAD.replace("Expects: ap_x\n", ""), HEAD + "Other: 1\n", HEAD + "What: again\n", HEAD.replace("a bug", " ")):
                path.write_text(text + "--- a/x\n+++ b/x\n")
                with self.subTest(text=text), self.assertRaises(mutate.MutantError):
                    mutate.read_mutant(path)

    def test_the_share_that_the_tests_find(self):
        chosen = [mutate.Mutant(name, Path(f"{name}.patch"), "a bug", "b", "blocks", "ap_x") for name in ("one", "two")]
        answers = {"good": (0, ""), "one": (1, "t_a seed 1: ap_x"), "two": (0, "every test passes")}
        for changes, code, wanted in (({}, 0, "1 of 2 mutants are detected"), ({"two": (2, "the patch does not fit")}, 1, "NOT RUN   two"),
                                      ({"two": (3, "no kirimasim")}, 3, "not run   two"), ({"good": (1, "t_a seed 1")}, 1, "so nothing above counts")):
            with self.subTest(wanted), contextlib.redirect_stdout(io.StringIO()) as said, \
                    mock.patch.object(mutate, "run_tests", side_effect=lambda root, *_: {**answers, **changes}[root.name]):
                self.assertEqual(mutate.try_tests(chosen, Path("out"), ["t_a"], 1, 2), code)
                self.assertIn(wanted, said.getvalue())

    def test_reports(self):
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            (root / "a.sv").write_text("  ap_one: assert property (@(posedge clk) a);\n  ap_two: assert property (@(posedge clk) a\n"
                                       "                           |-> b);\n  cp_x: cover property (@(posedge clk) a);\n")
            log = "a.sv:1: error: Assertion failed [tb @ 1ps]\ntb.sv:9: error: CQ_TAIL: 1, expected 2 [tb @ 2ps]\nMEASURED error\n"
            self.assertEqual(mutate.reported(log, root), {"Assertion failed [tb @ 1ps]", "ap_one", "CQ_TAIL: 1, expected 2 [tb @ 2ps]"})
            self.assertIn("ap_two", mutate.reported("a.sv:3: error: Assertion failed [tb @ 1ps]", root))
            self.assertEqual(mutate.reported("a.sv:4: error: Assertion failed [tb @ 1ps]", root), {"Assertion failed [tb @ 1ps]"})


if __name__ == "__main__":
    unittest.main()
