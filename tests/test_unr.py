# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Unit tests of scripts/unr.py. Stand-ins take the place of kirimasim and of kirimasim-unr."""

from __future__ import annotations

import contextlib
import io
import json
import stat
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import cov_report  # noqa: E402
import dv  # noqa: E402
import unr  # noqa: E402
from toolchain import ToolError  # noqa: E402

SOURCE = """module toy (input logic clk, input logic rst_n, input logic [1:0] a, output logic q);
  logic [1:0] r_q;
  always_ff @(posedge clk) r_q <= rst_n ? a : 2'd0;
  assign q = r_q[0];
  // Properties ------
  logic started_q = 1'b0;
  am_a: assume property (@(posedge clk) rst_n |-> a != 2'd3);
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
  cp_hit: cover property (@(posedge clk) a == 2'd1);
  cp_missed: cover property (@(posedge clk) a == 2'd2);
  cp_later: cover property (@(posedge clk) a == 2'd1 ##1 a == 2'd2);
endmodule
"""
PORTS = [{"name": name, "direction": way, "size": size, "type": {"text": "logic" if size == 1 else f"logic [{size - 1}:0]"}}
         for name, way, size in (("clk", "input", 1), ("rst_n", "input", 1), ("a", "input", 2), ("q", "output", 1))]
COVERAGE = {"schema": "kirimasim.coverage/1",
            "directives": [{"name": f"tb.dut.{label}", "source": [0, line, 3], "successes": 0}
                           for label, line in (("cp_hit", 9), ("cp_missed", 10), ("cp_later", 11))],
            "code": {"definitions": "code-2", "points": [
                {"instance": "tb.dut", "kind": "toggle", "source": [0, line, column], "ordinal": number, "arm": arm, "count": 0}
                for number, (line, column, arm) in enumerate(((2, 15, "rise@0"), (2, 15, "fall@0"), (2, 15, "rise@1"), (2, 15, "fall@1"), (6, 9, "rise@0"), (6, 9, "fall@0")))]}}
KIRIMASIM = f"""import json, sys
from pathlib import Path
if "inspect" in sys.argv:
    print({json.dumps(json.dumps({"schema": "kirimasim.introspect/1", "instances": [{"path": "toy", "ports": PORTS}]}))})
else:
    name = next(item for item in sys.argv if item.startswith("--coverage=")).split("=")[1]
    Path(name).write_text(Path(__file__).with_name("coverage.json").read_text())
"""
# It answers as the file answers.json beside it says, and keeps the plan that it was given
ANALYZER = """import json, sys
from pathlib import Path
plan, out = json.loads(Path(sys.argv[2]).read_text()), Path(sys.argv[sys.argv.index("--out") + 1])
answers = json.loads(Path(__file__).with_name("answers.json").read_text())
if "refuse" in answers:
    print(answers["refuse"], file=sys.stderr)
    sys.exit(2)
(out / "check").mkdir(parents=True)
(out / "check/check.json").write_text(json.dumps({"witness": {"samples": [{"rst_n": "0", "a": "00"}, {"rst_n": "1", "a": "10"}]}}))
results = [{"id": item["id"], "verdict": answers.get(item["id"], "REACHABLE"), "reason": "WHY",
            "backends": {"native": {"witness": "REPLAYED", "sample": 1, "check": "check/"}}} for item in plan["targets"]]
# As in kirimasim-unr: no proof counts when a required cover cannot be reached
if any(item["verdict"] == "UNREACHABLE" and item["id"] in plan["formal"]["required"] for item in results):
    for item in results:
        if item["verdict"] == "UNREACHABLE":
            item |= {"verdict": "INCONSISTENT", "reason": "OVERCONSTRAINED"}
(out / "report.json").write_text(json.dumps({"results": results}))
(out / "review-candidates.json").write_text(json.dumps({"candidates": [{"id": item["id"]} for item in results if item["verdict"] == "UNREACHABLE"]}))
"""


def summary(missed, reached=(), toggles=()):
    """A summary of scripts/cov_report.py in which these labels of toy.sv were missed and these reached."""
    covers = [{"name": f"tb_top.u_dut.u_toy.{label}", "file": "toy.sv", "line": 1, "column": 1, "successes": count} for labels, count in ((missed, 0), (reached, 3)) for label in labels]
    code = [{"instance": "tb_top.u_dut.u_toy", "kind": "toggle", "file": "toy.sv", "line": line, "column": column, "ordinal": 0, "arm": arm} for line, column, arm in toggles]
    return {"schema": cov_report.SCHEMA, "covers": covers, "never": {"covers": [cover for cover in covers if not cover["successes"]], "code": code}}


class PartsTest(unittest.TestCase):
    def test_missed_labels(self):
        found = summary(["cp_b", "many[2].cp"], ["cp_a"])
        found["covers"] += [{"name": "tb_top.u_dut.u_other.cp_c", "file": "other.sv", "successes": 0}, {"name": "tb_top.u_dut.u_second.cp_a", "file": "toy.sv", "successes": 0}]
        # cp_a was reached in one place and missed in the other, so it is asked
        self.assertEqual(unr.missed_covers(found, "toy.sv"), ({"cp_b": ["tb_top.u_dut.u_toy.cp_b"], "many[2].cp": ["tb_top.u_dut.u_toy.many[2].cp"],
                                                              "cp_a": ["tb_top.u_dut.u_second.cp_a"]}, {"cp_a"}))

    def test_a_summary_is_found_in_a_regression_too(self):
        with tempfile.TemporaryDirectory() as place:
            with self.assertRaisesRegex(ToolError, "has no summary.json"):
                unr.read_summary(Path(place))
            (Path(place) / "coverage").mkdir()
            (Path(place) / "coverage/summary.json").write_text(json.dumps(summary([])))
            (Path(place) / "summary.json").write_text(json.dumps({"schema": "kirimasim-uvm-template.regression/1"}))
            self.assertEqual(unr.read_summary(Path(place)), summary([]))

    def test_the_steps_show_only_changes(self):
        way = [{"rst_n": "0", "a": "00"}, {"rst_n": "1", "a": "10"}, {"rst_n": "1", "a": "10"}]
        self.assertEqual(unr._steps(way), "0: nothing changes; 1: rst_n=0x1, a=0x2; 2: nothing changes")


class AskTest(unittest.TestCase):
    def setUp(self):
        place = tempfile.TemporaryDirectory()
        self.addCleanup(place.cleanup)
        self.root = Path(place.name).resolve()
        (self.root / "toy.sv").write_text(SOURCE)
        (self.root / "blocks.toml").write_text('schema = "kirimasim-uvm-template.blocks/1"\n[[block]]\nname = "toy"\ntop = "toy"\nsources = ["toy.sv"]\n'
                                               'clock = "clk"\nreset = "rst_n"\nformal = 4\n')
        kirimasim = self.root / "kirimasim"
        kirimasim.write_text(f"#!{sys.executable}\n{KIRIMASIM}")
        self.coverage(COVERAGE)
        kirimasim.chmod(kirimasim.stat().st_mode | stat.S_IXUSR)
        (self.root / "tool/kirimasim_unr").mkdir(parents=True)
        (self.root / "tool/kirimasim_unr/__init__.py").write_text("")
        (self.root / "tool/kirimasim_unr/__main__.py").write_text(ANALYZER)
        self.tools = unr.Tools(kirimasim, self.root / "tool", self.root / "fork", self.root / "native", self.root / "proof")
        for name in ("toolchain.repository_commit", "formal.version"):
            patch = mock.patch(name, return_value="0123456789abcdef")
            patch.start()
            self.addCleanup(patch.stop)

    def run_it(self, found, answers=None, tools=None, names=None):
        (self.root / "tool/kirimasim_unr/answers.json").write_text(json.dumps(answers or {}))
        out = self.root / f"out{len(list(self.root.glob('out*')))}"
        out.mkdir()
        result = unr.run(names, found, tools or self.tools, out, self.root / "blocks.toml", self.root, unr.Limits(), 1)
        self.assertEqual(json.loads((out / "unr.json").read_text()), result)
        plan = out / "toy/plan.json"
        return result, json.loads(plan.read_text()) if plan.is_file() else None, (out / "unr.md").read_text()

    def coverage(self, data):
        (self.root / "coverage.json").write_text(json.dumps(data))

    def table(self, text):
        (self.root / "unr/toy").mkdir(parents=True)
        (self.root / "unr/toy/toggles.toml").write_text(text)

    def test_only_what_the_regression_missed_is_asked(self):
        result, plan, text = self.run_it(summary(["cp_missed"], ["cp_hit", "cp_later"]))
        self.assertEqual([item["id"] for item in plan["targets"]], ["cp_missed"])
        self.assertEqual(plan["formal"]["assumption_roles"], {"am_a": "environment", "am_reset": "reset"})
        # What the regression reached must stay possible. A cover of several cycles cannot show that
        self.assertEqual((plan["formal"]["required"], plan["formal"]["backends"]), (["cp_hit"], ["informal", "native"]))
        self.assertEqual([item["name"] for item in plan["formal"]["inputs"]], ["rst_n", "a"])
        self.assertIn("proof", plan)
        points = {point["id"]: point for point in result["blocks"][0]["points"]}
        self.assertEqual((points["cp_missed"]["verdict"], points["cp_missed"]["way"][1]), ("REACHABLE", {"rst_n": "1", "a": "10"}))
        self.assertIn("- cp_missed: 0: nothing changes; 1: rst_n=0x1, a=0x2", text)
        self.assertEqual(unr.broken(result), [])

    def test_a_property_in_a_generate_block_leaves_the_whole_block_out(self):
        self.coverage(COVERAGE | {"directives": [*COVERAGE["directives"], {"name": "tb.dut.many[2].cp", "source": [0, 12, 3], "successes": 0}]})
        result, plan, _ = self.run_it(summary(["cp_missed", "many[2].cp"], ["cp_hit"]))
        self.assertEqual([(point["id"], point["verdict"], point["reason"]) for point in result["blocks"][0]["points"]],
                         [(label, "NOT_GIVEN", "PROPERTY_IN_GENERATE_BLOCK") for label in ("cp_missed", "many[2].cp")])
        self.assertIsNone(plan)

    def test_a_checker_that_refuses_the_block_is_not_asked(self):
        blocks = self.root / "blocks.toml"
        blocks.write_text(blocks.read_text() + 'refused_by = ["native"]\n')
        result, plan, _ = self.run_it(summary(["cp_missed"], ["cp_hit"]))
        self.assertEqual((plan["formal"]["backends"], unr.broken(result)), (["informal"], []))

    def test_nothing_missed(self):
        result, plan, _ = self.run_it(summary([], ["cp_hit"]))
        self.assertEqual((result["blocks"][0]["state"], plan), ("nothing", None))

    def test_a_summary_without_the_block_is_no_sign_that_it_was_reached(self):
        result, plan, _ = self.run_it(summary([]))
        self.assertEqual((unr.broken(result), plan), (["toy: error: the coverage names no cover of toy.sv: no run passed, or the block is not in the design"], None))

    def test_a_part_that_the_design_does_not_use_is_left_out_unless_it_is_named(self):
        (self.root / "other.sv").write_text(SOURCE)
        blocks = self.root / "blocks.toml"
        blocks.write_text(blocks.read_text() + '[[block]]\nname = "other"\ntop = "toy"\nsources = ["other.sv"]\nclock = "clk"\nreset = "rst_n"\nformal = 4\n')
        result, _, text = self.run_it(summary([], ["cp_hit"]))
        self.assertEqual([entry["state"] for entry in result["blocks"]], ["nothing", "left out"])
        self.assertIn("the coverage names no cover of other.sv", text)
        self.assertEqual(unr.broken(result), [])
        result, _, _ = self.run_it(summary([], ["cp_hit"]), names=["toy", "other"])
        self.assertEqual([entry["state"] for entry in result["blocks"]], ["nothing", "error"])

    def test_without_a_summary_every_cover_is_asked(self):
        result, plan, _ = self.run_it(None)
        self.assertEqual([item["id"] for item in plan["targets"]], ["cp_hit", "cp_missed", "cp_later"])
        self.assertEqual(plan["formal"]["required"], ["cp_hit", "cp_missed"])
        self.assertIsNone(result["blocks"][0]["missed"])

    def test_a_cover_that_nothing_reaches_without_a_summary(self):
        result, plan, text = self.run_it(None, {"cp_missed": "UNREACHABLE"})
        self.assertEqual(plan["formal"]["required"], ["cp_hit", "cp_missed"])
        self.assertEqual(json.loads((self.root / "out0/toy/plan2.json").read_text())["formal"]["required"], ["cp_hit"])
        point = next(point for point in result["blocks"][0]["points"] if point["id"] == "cp_missed")
        self.assertEqual((point["verdict"], point["candidate"], unr.broken(result)), ("UNREACHABLE", False, []))
        self.assertIn("Ask again with --coverage before a review", text)
        # With a summary the first answer stands: the regression reached the cover, or it is not required
        result, _, _ = self.run_it(summary(["cp_missed"], ["cp_hit"]), {"cp_missed": "UNREACHABLE"})
        self.assertTrue(result["blocks"][0]["points"][0]["candidate"])
        self.assertFalse((self.root / "out1/toy/plan2.json").exists())

    def test_what_the_reviewer_is_told(self):
        for more, said in (({"candidate": True}, "to be reviewed"), ({"candidate": True, "needs": ["am_a"]}, "to be reviewed; the proof needs am_a"),
                           ({"candidate": False, "withheld": ["UNINITIALIZED_STATE"]}, "no candidate: UNINITIALIZED_STATE"), ({"candidate": False}, "no candidate")):
            self.assertEqual(unr._review({"verdict": "UNREACHABLE", **more}), said)
        self.assertEqual(unr._review({"verdict": "REACHABLE", "candidate": False}), "")
        proof = {"status": "unreachable", "without_each": {"leans_on": ["am_a"]}}
        answer = unr._answer({"verdict": "UNREACHABLE", "reason": "WHY", "proof": proof, "withheld": [{"code": "B"}, {"code": "A"}, {"code": "B"}]}, self.root, [])
        self.assertEqual((answer["withheld"], answer["needs"]), (["A", "B"], ["am_a"]))

    def test_a_way_that_is_longer_than_the_depth(self):
        result = {"verdict": "INCONCLUSIVE", "reason": "SHELL_COVERED", "proof": {"status": "covered", "depth": 255}}
        self.assertEqual(unr._answer(result, self.root, [])["reason"], "SHELL_COVERED, 256 samples")

    def test_a_proof_needs_the_checkers_and_a_reached_cover(self):
        for found, tools, said in ((summary(["cp_missed"]), self.tools, "no cover that a test reached"),
                                   (summary(["cp_missed"], ["cp_hit"]), unr.Tools(*[*vars(self.tools).values()][:4], None), "the checkers of certificates are not found")):
            result, plan, _ = self.run_it(found, tools=tools)
            self.assertNotIn("proof", plan)
            self.assertIn(said, result["blocks"][0]["proof"])

    def test_toggles(self):
        self.table('[[toggle]]\nsignal = "r_q"\nbits = [0, 1]\nrise = "!r_q[{n}] && a[{n}]"\n[[toggle]]\nsignal = "started_q"\nbits = [0]\nfall = "started_q && !1\'b1"\n')
        result, plan, text = self.run_it(summary([], ["cp_hit"], [(2, 15, "rise@1")]), {"started_q_0_fall": "UNREACHABLE"})
        # The rise of bit 0 was reached. started_q belongs to the properties, of which the summary says nothing
        self.assertEqual([item["id"] for item in plan["targets"]], ["r_q_1_rise", "started_q_0_fall"])
        self.assertEqual(plan["code_target_runs"], [{"result": "events.json", "coverage": "events.cov.json"}])
        self.assertIn("| started_q_0_fall | toy.sv:6 | UNREACHABLE | WHY | to be reviewed |", text)
        self.assertEqual(unr.outline(result)[-1], "for a person to review: toy.started_q_0_fall")
        entries = json.loads((self.root / "out0/toy/targets.json").read_text())["targets"]
        self.assertEqual([(item["id"], item["condition"]) for item in entries][:2], [("r_q_0_rise", "!r_q[0] && a[0]"), ("r_q_1_rise", "!r_q[1] && a[1]")])

    def test_a_toggle_that_the_simulator_does_not_count(self):
        self.table('[[toggle]]\nsignal = "r_q"\nbits = [2]\nrise = "a[{n}]"\n')
        result, _, _ = self.run_it(summary([], ["cp_hit"], [(2, 15, "rise@1")]))
        self.assertEqual(unr.broken(result), ["toy: error: toggles.toml: the simulator counts no rise@2 of r_q"])

    def test_answers_that_do_not_count(self):
        result, _, _ = self.run_it(summary(["cp_missed"], ["cp_hit"]), {"cp_missed": "DISAGREEMENT"})
        self.assertEqual(unr.broken(result), ["toy.cp_missed: DISAGREEMENT (WHY)"])
        result["blocks"][0]["points"][0].update(verdict="ERROR", reason="REPLAY_SIGNAL_MISSING")
        self.assertEqual((unr.broken(result), unr.outline(result)[-1]), ([], "no answer because of the tool gap G19 (docs/notes/tool-gaps.md), so still open: toy.cp_missed"))
        result, _, _ = self.run_it(summary(["cp_missed"], ["cp_hit"]), {"refuse": "no such label"})
        self.assertEqual(unr.broken(result), ["toy: refused: no such label"])

    def test_facts_for_the_assessment(self):
        def facts(found, answers=None):
            self.run_it(found, answers)
            mine = unr.facts(sorted(self.root.glob("out*"), key=lambda path: int(path.name[3:]))[-1])["toy"]
            return {name: fact.get("value", fact["state"]) for name, fact in mine.items()}

        self.assertEqual(facts(summary(["cp_missed"], ["cp_hit"])), {"missed_covers": ["cp_missed"], "accepts.unr": True, "unr": {"REACHABLE": 1}})
        self.assertEqual(facts(summary(["cp_missed"]), {"cp_missed": "UNSUPPORTED"}), {"missed_covers": ["cp_missed"], "accepts.unr": False, "unr": {"UNSUPPORTED": 1}})
        self.assertEqual(facts(summary(["cp_missed"]), {"refuse": "no"}), {"missed_covers": ["cp_missed"], "accepts.unr": "refused"})
        self.assertEqual(facts(summary([], ["cp_hit"])), {"missed_covers": []})
        self.assertEqual(facts(None), {"accepts.unr": True, "unr": {"REACHABLE": 3}})

    def test_an_unknown_target(self):
        with self.assertRaisesRegex(ToolError, "there is no formal target tuy; the targets are toy"):
            self.run_it(None, names=["tuy"])


class CommandTest(unittest.TestCase):
    def call(self, *arguments):
        with contextlib.redirect_stdout(io.StringIO()) as said, contextlib.redirect_stderr(said):
            code = dv.main(["unr", *arguments])
        return code, said.getvalue()

    def test_a_directory_that_is_there_and_tools_that_are_not(self):
        with tempfile.TemporaryDirectory() as place:
            code, said = self.call("--out", place)
            self.assertEqual(code, 1, said)
            self.assertIn("exists already", said)
            with mock.patch.object(unr.toolchain, "find_repository", return_value=None):
                code, said = self.call("--out", f"{place}/new")
            self.assertEqual(code, 3, said)
            self.assertFalse((Path(place) / "new").exists())

    def test_the_tools_of_certificates(self):
        with tempfile.TemporaryDirectory() as place, mock.patch.dict(unr.os.environ, {"PROOF_TOOLS": place}):
            self.assertIsNone(unr.find_proof())
            for tool in unr.PROOF_TOOLS:
                (Path(place) / tool).parent.mkdir(parents=True, exist_ok=True)
                (Path(place) / tool).write_text("")
            self.assertEqual(unr.find_proof(), Path(place).resolve())


if __name__ == "__main__":
    unittest.main()
