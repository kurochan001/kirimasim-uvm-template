# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The mutants: each patch says what it breaks, and a report is traced to the label of its property."""

import contextlib
import io
import json
import re
import subprocess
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
                if mutate.ITEM.fullmatch(mutant.check):
                    table = tomllib.loads(mutate.items.find_workbook(ROOT / "vplan").with_suffix(".toml").read_text(encoding="utf-8"))
                    self.assertTrue([item for item in table["item"] if item["id"] == mutant.check and item.get("test")])
                else:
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

    def test_the_check_of_an_item(self):
        """kirimasim-regress judges it, and only what it calls a failure or an error is a report."""
        passed = {"test": "t_a", "class": "pass", "reason": "", "first_error": None}
        slow = {"test": "t_b", "class": "fail", "reason": "measurement limits", "first_error": "copy: 900 cycles is outside its limits"}
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            (root / "vplan").mkdir()
            (root / "vplan/x_items.xlsx").write_bytes(b"")

            def regress(arguments):
                out = Path(arguments[arguments.index("--out") + 1])
                out.mkdir(parents=True)
                (out / "results.jsonl").write_text("".join(json.dumps(row) + "\n" for row in (passed, slow)))
                self.assertEqual([arguments[1], arguments[arguments.index("--item") + 1]], [str(root / "vplan/x_items.toml"), "PERF-02"])
                return subprocess.CompletedProcess(arguments, 1, "", "")
            with mock.patch.object(mutate.toolchain, "run_regress", side_effect=regress):
                code, log = mutate.run_check(root, "PERF-02")
            self.assertEqual((code, mutate.reported(log, root)), (1, {"copy: 900 cycles is outside its limits"}))
            with mock.patch.object(mutate.toolchain, "run_regress", side_effect=mutate.toolchain.NotRun("no tool")):
                self.assertEqual(mutate.run_check(root, "PERF-02"), (3, "no tool"))
            with mock.patch.object(mutate.toolchain, "run_regress", return_value=subprocess.CompletedProcess([], 2, "", "a wrong table")):
                self.assertEqual(mutate.run_check(root, "PERF-03"), (2, "PERF-03: error: a wrong table"))

    def test_an_item_with_a_formal_target_too(self):
        """Only its other tests run: the checkers are for --formal."""
        formal, simulated = {"name": "f_a", "script": "regress/runners/formal.py"}, {"name": "t_a", "script": "regress/runners/sim.py"}
        with tempfile.TemporaryDirectory() as name:
            table = Path(name) / "x_items.toml"
            self.assertEqual(mutate._selection(table, "X-01"), ["--item", "X-01"])
            for tests, expected in (([formal, simulated], ["--test", "t_a"]), ([formal], ["--item", "X-01"]), ([simulated], ["--item", "X-01"])):
                table.write_text('[[item]]\nid = "X-01"\n' + "".join(f'[[item.test]]\nname = "{test["name"]}"\nscript = "{test["script"]}"\n' for test in tests))
                with self.subTest(tests=tests):
                    self.assertEqual(mutate._selection(table, "X-01"), expected)

    def test_every_reason_of_a_failing_run_is_seen(self):
        """A property of the design can fail too, and then the report that the patch names is not the first one."""
        rows = [{"test": "t_a", "class": "fail", "reason": "exit code 1", "first_error": "t_a seed 1: the exit code is 1", "directory": "runs/t_a"},
                {"test": "t_b", "class": "pass", "reason": "", "first_error": None, "directory": "runs/t_b"}]
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            (root / "vplan").mkdir()
            (root / "vplan/x_items.xlsx").write_bytes(b"")

            def regress(arguments):
                run = Path(arguments[arguments.index("--out") + 1])
                for row, text in zip(rows, ("FAIL  t_a\n  the exit code is 1\n  STAT_CPL reads 1\n", "pass  t_b\n  not a reason\n")):
                    (run / row["directory"]).mkdir(parents=True)
                    (run / row["directory"] / "output.log").write_text(text)
                (root / "one.sv").write_text("  ap_waits: assert property (@(posedge clk) a |-> b);\n")
                (run / "runs/t_a/run.log").write_text("".join(f"one.sv:1:3: error: Assertion failed [tb.u @ {time}ps]\ntwo.sv:9: error: ap_kept: it changed [tb.u @ {time}ps]\n"
                                                                     for time in (5, 15)))
                (run / "results.jsonl").write_text("".join(json.dumps(row) + "\n" for row in rows))
                return subprocess.CompletedProcess(arguments, 1, "", "")
            with mock.patch.object(mutate.toolchain, "run_regress", side_effect=regress):
                code, log = mutate.run_check(root, "STAT-03")
            self.assertEqual((code, mutate.reported(log, root)), (1, {"t_a seed 1: the exit code is 1", "the exit code is 1", "STAT_CPL reads 1", "ap_waits", "ap_kept: it changed"}))

    def test_a_mutant_against_the_checkers(self):
        """It counts when the simulation confirms the counterexample, and when the design keeps the assertion without the mutant."""
        block, pair = (mutate.formal.Target(name, name, Path("x.sv"), 8, equivalence=name == "pair") for name in ("block", "pair"))

        def result(target, status, replayed=None):
            check = {"name": f"{target.name}/ap_x", "kind": "assert", "status": status, "depth": 3, "engine": "both", "replayed": replayed}
            return mutate.formal.Result(target, {}, [check], ["ap_x: violated at sample 2. The replay does not confirm it: why"] if status == "violated" else [])
        for target, without, planted, code, wanted in (
                (block, result(block, "bounded"), result(block, "violated", True), 0, "detected  one"), (block, result(block, "bounded"), result(block, "violated", False), 1, "does not confirm"),
                (block, result(block, "bounded"), result(block, "bounded"), 1, "ap_x holds"), (block, result(block, "unknown"), result(block, "violated", True), 1, "no good result"),
                (block, result(block, "violated", True), result(block, "violated", True), 1, "no good result"),
                (pair, result(pair, "unknown"), result(pair, "violated", True), 0, "no answer in time"), (pair, result(pair, "violated", True), result(pair, "violated", True), 1, "no good result")):
            mutant = mutate.Mutant("one", Path("one.patch"), "a bug", "a_block", "blocks", "ap_x", "ap_x", target.name)
            with self.subTest(wanted), tempfile.TemporaryDirectory() as name, contextlib.redirect_stdout(io.StringIO()) as said, \
                    mock.patch.object(mutate, "copy_design"), mock.patch.object(mutate, "apply", return_value=""), \
                    mock.patch.object(mutate, "check_formal", side_effect=lambda _, root: without if root.name == "good" else planted):
                self.assertEqual(mutate.try_formal([mutant], Path(name), 2), code)
                self.assertIn(wanted, said.getvalue())

    def test_an_item_without_a_tool_is_not_run(self):
        """A missing tool is no failure of the design, and the line names it."""
        with tempfile.TemporaryDirectory() as name:
            root = Path(name)
            (root / "vplan").mkdir()
            (root / "vplan/x_items.xlsx").write_bytes(b"")

            def regress(arguments):
                run = Path(arguments[arguments.index("--out") + 1])
                (run / "runs/t_a").mkdir(parents=True)
                (run / "runs/t_a/output.log").write_text("sim.py: not run: the UVM release is not here\n")
                (run / "results.jsonl").write_text(json.dumps({"test": "t_a", "class": "fail", "reason": "exit code 3", "first_error": None}) + "\n")
                return subprocess.CompletedProcess(arguments, 1, "", "")
            with mock.patch.object(mutate.toolchain, "run_regress", side_effect=regress):
                self.assertEqual(mutate.run_check(root, "PERF-02"), (3, "sim.py: not run: the UVM release is not here"))

    def test_the_copies_get_the_uvm_release(self):
        """third_party/ is in no copy, so the release of the repository goes to them by its path."""
        seen = []
        with tempfile.TemporaryDirectory() as name, mock.patch.dict(mutate.os.environ), contextlib.redirect_stdout(io.StringIO()) as said, \
                mock.patch.object(mutate.toolchain, "find_uvm", return_value=Path("/a/uvm")), mock.patch.object(mutate, "copy_design"), \
                mock.patch.object(mutate, "run_check", side_effect=lambda *_: seen.append(mutate.os.environ["UVM_HOME"]) or (1, "start\nx: error: the cause")):
            self.assertEqual(mutate.main(["--out", str(Path(name) / "out"), "--only", sorted(path.stem for path in (ROOT / "mutants").glob("*.patch"))[0]]), 1)
        self.assertEqual(seen, ["/a/uvm"])
        self.assertIn("does not pass without the mutant: x: error: the cause", said.getvalue())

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
