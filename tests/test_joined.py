# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/joined.py, and of what formal.py and replay.py do with a joined target. No checker runs."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import assess  # noqa: E402
import formal  # noqa: E402
import joined  # noqa: E402
import replay  # noqa: E402
from toolchain import NotRun, ToolError  # noqa: E402

INNER = """// assume property (x |-> y); is a comment here
module inner (input logic clk, rst_n, go, output logic done);
  am_go: assume property (@(posedge clk) rst_n && go |-> !done);  // a contract
  am_two: assume property (@(posedge clk) disable iff (!rst_n) (go || done) |=>  // on two lines
    !go) else $error("am_two; broken");
  am_always: assume property (@(posedge clk) !(go && done));
  ap_own: assert property (@(posedge clk) done |->
    !go);
  cp_own: cover property (@(posedge clk) done);
  logic started_q = 1'b0;
  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);
  for (genvar n = 0; n < 2; n++) begin : lane
    am_lane: assume property (@(posedge clk) go |-> rst_n);
  end
endmodule
"""
OUTER = """module outer (input logic clk, rst_n, go, output logic done);
  am_outside: assume property (@(posedge clk) go |-> rst_n);
  inner u_a (.*);
  if (1) begin : wide
    inner u_b (.*);
  end
  cp_outer: cover property (@(posedge clk) done);
endmodule
"""
BOTH = {"u_a": "inner", "wide.u_b": "inner"}


def made(**options: object) -> joined.Joined:
    return joined.join([("rtl/inner.sv", INNER), ("rtl/outer.sv", OUTER)], "outer", BOTH, **options)


def line_of(result: joined.Joined, text: str) -> tuple[int, str]:
    return next((number, line) for number, line in enumerate(result.text.splitlines(), 1) if text in line)


class JoinTest(unittest.TestCase):
    def test_a_contract_becomes_an_assertion_with_a_cover_of_its_case(self) -> None:
        text = made().text
        self.assertIn("  am_go: assert property (@(posedge clk) rst_n && go |-> !done); case_am_go: cover property (@(posedge clk) rst_n && go);  // a contract\n", text)
        self.assertIn("    !go) else $error(\"am_two; broken\"); case_am_two: cover property (@(posedge clk) disable iff (!rst_n) (go || done));\n", text)
        self.assertIn("  am_always: assert property (@(posedge clk) !(go && done));\n", text)

    def test_what_stays_as_it_is(self) -> None:
        text = made().text
        self.assertIn("  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);\n", text)
        self.assertTrue(text.startswith("// rtl/inner.sv\n// assume property (x |-> y); is a comment here\n"))
        self.assertTrue(text.endswith("// rtl/outer.sv\n" + OUTER))

    def test_the_covers_of_inner_blocks_go_and_their_assertions_only_where_shown(self) -> None:
        self.assertNotIn("cp_own", made().text)
        self.assertIn("ap_own: assert", made().text)
        self.assertEqual(made().left, ())
        shown = made(shown={"inner", "other"})
        self.assertNotIn("ap_own", shown.text)
        self.assertEqual((shown.left, shown.text.count("\n")), (("inner",), made().text.count("\n")))
        whole = made(whole={"inner"})
        self.assertIn("cp_own", whole.text)
        self.assertIn("am_go: assert", whole.text)

    def test_every_place_leads_back_to_its_source(self) -> None:
        result = made(shown={"inner"})
        for text, place in (("am_go:", "rtl/inner.sv:3"), ("endmodule", "rtl/inner.sv:15"), ("module outer", "rtl/outer.sv:1"), ("cp_outer", "rtl/outer.sv:7")):
            with self.subTest(text):
                self.assertEqual(result.translate(f"error: /a/b/design.sv:{line_of(result, text)[0]}:5: bad"), f"error: {place}:5: bad")
        self.assertEqual(result.translate("design.sv:1: and design.sv:99: and other.sv:3"), "design.sv:1: and design.sv:99: and other.sv:3")
        self.assertEqual(result.find("u_a.am_two").place, "rtl/inner.sv:4")

    def test_names_lead_to_their_instance_and_their_property(self) -> None:
        result = made()
        self.assertEqual([result.instance(name) for name in ("am_outside", "u_a.am_go", "u_a.lane[1].am_lane", "wide.u_b.am_go", "wide.x")], ["", "u_a", "u_a", "wide.u_b", ""])
        self.assertEqual((result.find("wide.u_b.case_am_go").label, result.find("cp_outer").module, result.find("u_a.nothing")), ("am_go", "outer", None))
        self.assertTrue(result.is_case("u_a.lane[0].case_am_lane"))
        self.assertFalse(result.is_case("u_a.am_go"))
        self.assertEqual(result.contracts(), 8)

    def test_an_assumption_that_nobody_allowed_is_named(self) -> None:
        names = {"am_outside", "u_a.am_reset", "wide.u_b.am_reset", "u_a.am_go", "wide.u_b.lane[0].am_lane", "u_a.am_macro"}
        self.assertEqual(made().unexpected(names), ["u_a.am_go", "u_a.am_macro", "wide.u_b.lane[0].am_lane"])
        self.assertEqual(made().outside(names), ["am_outside"])
        named = made(assumed={"u_a.am_go", "wide.u_b.am_go"})
        self.assertIn("am_go: assume", named.text)
        self.assertNotIn("case_am_go", named.text)
        self.assertEqual(named.unexpected({"u_a.am_go", "wide.u_b.am_go", "u_a.am_reset"}), [])

    def test_what_cannot_be_joined_is_refused(self) -> None:
        with self.assertRaisesRegex(ToolError, "wide.u_b has the same module inner"):
            made(assumed={"u_a.am_go"})
        for path in ("u_a.am_nothing", "u_a.am_reset", "u_a.ap_own", "am_outside", "u_c.am_go"):
            with self.subTest(path), self.assertRaisesRegex(ToolError, "there is no contract"):
                made(assumed={path})
        for text, reason in (("`include \"x.svh\"\n" + INNER, "`include"), (INNER.replace("am_go: ", ""), "rtl/inner.sv:3: .* needs a label")):
            with self.assertRaisesRegex(ToolError, reason):
                joined.join([("rtl/inner.sv", text), ("rtl/outer.sv", OUTER)], "outer", BOTH)
        with self.assertRaisesRegex(ToolError, "no module top"):
            joined.join([("rtl/inner.sv", INNER)], "top", {})

    def test_the_body_of_a_macro_is_not_read(self) -> None:
        text = "`define RULE(x) \\\n  assume property (x);\nmodule inner; am_x: `RULE(a |-> b) endmodule\n"
        result = joined.join([("inner.sv", text), ("outer.sv", OUTER)], "outer", BOTH)
        self.assertIn(text, result.text)
        self.assertEqual(result.unexpected({"u_a.am_x"}), ["u_a.am_x"])


class TargetTest(unittest.TestCase):
    """The files and the keys of a target, with an answer of kirimasim that is written here."""

    def target(self, block: dict | None = None, own: dict | None = None, parameters: dict[str, dict[str, str]] | None = None) -> formal.Target:
        blocks = [{"name": "outer", "top": "outer", "sources": ["inner.sv", "outer.sv"], "clock": "clk", "reset": "rst_n", "formal": 8} | (block or {}),
                  {"name": "inner", "top": "inner", "sources": ["inner.sv"], "clock": "clk", "formal": 4} | (own or {})]

        def inspect(_kirimasim: Path, asked: dict, _root: Path, _seconds: int, read: object = None) -> dict:
            prefix = "u_dut." if asked["top"] == "env" else ""
            inner = {prefix + path: (module, (parameters or {}).get(path, {})) for path, module in BOTH.items()} if asked["top"] != "inner" else {}
            if prefix:
                inner["u_dut"] = ("outer", {})
            return {"inner": inner, "parameters": assess.measured([{"name": "WIDTH", "value": "8"}] if asked["top"] == "inner" else [], "")}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            for name, text in (("inner.sv", INNER), ("outer.sv", OUTER), ("env.sv", "module env; am_env: assume property (@(posedge clk) x); outer u_dut (.*); endmodule\n")):
                (root / name).write_text(text, encoding="utf-8")
            with mock.patch.object(assess, "inspect", inspect):
                target = formal.target_of(blocks[0], blocks, root, root / "out", Path("kirimasim"))
            self.assertEqual(target.source.read_text(encoding="utf-8"), target.joined.text)
            return target

    def test_the_assertions_of_a_target_of_its_own_are_left_to_it(self) -> None:
        target = self.target()
        self.assertEqual((target.top, target.depth, target.reset, target.joined.left), ("outer", 8, "rst_n", ("inner",)))

    def test_other_parameters_keep_the_assertions(self) -> None:
        same, other = {"WIDTH": "8"}, {"WIDTH": "32"}
        self.assertEqual(self.target(parameters={"u_a": same, "wide.u_b": same}).joined.left, ("inner",))
        self.assertEqual(self.target(parameters={"u_a": same, "wide.u_b": other}).joined.left, ())

    def test_a_target_in_a_wrapper_shows_nothing_for_others(self) -> None:
        self.assertEqual(self.target(own={"formal_wrapper": "env.sv"}).joined.left, ())

    def test_a_wrapper_is_the_top_and_its_block_keeps_its_properties(self) -> None:
        target = self.target({"formal_wrapper": "env.sv", "formal_assumed": ["am_outside"]})
        self.assertEqual((target.top, target.joined.whole, target.joined.assumed), ("env", {"outer"}, {"u_dut.am_outside"}))
        self.assertIn("cp_outer", target.joined.text)
        with self.assertRaisesRegex(ToolError, "outer: there is no file other.sv"):
            self.target({"formal_wrapper": "other.sv"})

    def test_without_kirimasim_it_is_not_run(self) -> None:
        with self.assertRaises(NotRun):
            formal.target_of({"name": "a", "top": "a", "sources": ["a.sv", "b.sv"], "clock": "clk", "formal": 4}, [], ROOT, ROOT, None)


def answer(**found: tuple) -> formal.Answer:
    names = {name.replace("__", "."): formal.Property(*item) for name, item in found.items()}
    return formal.Answer("done", "", 1.0, names, frozenset({"am_outside", "u_a.am_reset"}))


class JudgeTest(unittest.TestCase):
    def judged(self, native: formal.Answer | None, fork: formal.Answer, **options: object) -> formal.Result:
        target = formal.Target("outer", "outer", Path("design.sv"), 8, joined=made(**options))
        return formal.judge(target, {**({"native": native} if native else {}), "fork": fork}, Path("out"))

    def test_the_basis_of_the_result_is_named(self) -> None:
        good = answer(u_a__am_go=("assert", "bounded"), u_a__case_am_go=("cover", "reached", 2))
        result = self.judged(good, good)
        self.assertEqual(result.problems, [])
        self.assertEqual(result.notes, ["contracts of inner blocks checked as assertions: 8", "assumed of the outside: am_outside"])
        named = self.judged(good, good, assumed={"u_a.am_go", "wide.u_b.am_go"}, shown={"inner"})
        self.assertEqual(named.notes[2:], ["contracts that stay assumptions, as blocks.toml says: u_a.am_go, wide.u_b.am_go", "left to targets of their own: inner"])

    def test_a_hidden_assumption_is_a_problem(self) -> None:
        good = answer(u_a__am_go=("assert", "bounded"))
        good.assumptions = frozenset({"u_a.am_macro"})
        self.assertIn("u_a.am_macro: an assumption of an inner block that hides", self.judged(good, good).problems[0])

    def test_the_case_of_a_contract_has_to_occur(self) -> None:
        native = answer(u_a__am_go=("assert", "bounded", None, "unreached"), u_a__case_am_go=("cover", "unreached"))
        fork = answer(u_a__am_go=("assert", "bounded"), u_a__case_am_go=("cover", "unknown"))
        self.assertEqual(self.judged(native, fork).problems, ["u_a.case_am_go: the case of a contract does not occur within 8 samples, so the contract says nothing"])
        self.assertEqual(self.judged(None, fork).problems, ["u_a.case_am_go: not reached within 8 samples, or no answer within the limit of time"])

    def test_an_assertion_of_an_inner_block_may_have_no_case_here(self) -> None:
        native, fork = answer(u_a__ap_own=("assert", "bounded", None, "unreached")), answer(u_a__ap_own=("assert", "bounded"))
        result = self.judged(native, fork)
        self.assertEqual((result.problems, result.notes[-1]), ([], "the case of these assertions of inner blocks does not occur within 8 samples: u_a.ap_own"))
        self.assertEqual(len(self.judged(native, fork, whole={"inner"}).problems), 1)


VCD = """$timescale 1ns $end
$scope module outer $end
$var wire 1 ! clk $end
$var wire 1 " go $end
$scope module u_a $end
$var wire 1 ! clk $end
$var wire 1 " go $end
$var reg 2 # n_q [1:0] $end
$var reg 1 $ late_q $end
$upscope $end
$upscope $end
$scope module other $end
$var wire 1 % go $end
$upscope $end
$enddefinitions $end
#0
0"
1%
b0 #
#10
1"
1$
b10 #
"""


class ReplayTest(unittest.TestCase):
    def test_the_signals_of_inner_blocks_have_their_path(self) -> None:
        widths, rows = replay.read_vcd(VCD, "outer", 2)
        self.assertEqual(widths, {"go": 1, "u_a.go": 1, "u_a.n_q": 2})     # late_q has no value in the first sample
        self.assertEqual(rows, [{"go": "0", "u_a.go": "0", "u_a.n_q": "00"}, {"go": "1", "u_a.go": "1", "u_a.n_q": "10"}])

    def test_a_target_that_begins_in_reset_gets_its_inputs_alone(self) -> None:
        def given(start: int, reset: str) -> tuple[set[str], int]:
            with tempfile.TemporaryDirectory() as directory:
                place = Path(directory).resolve()
                signals = {"rst_n": {"kind": "input"}, "u_a.n_q": {"kind": "state"}, "u_a.mem[0]": {"kind": "state"}}
                row = {"rst_n": start, "u_a.n_q": "00", "u_a.mem[0]": "00"}
                (place / "report.json").write_text(json.dumps({"signals": signals, "properties": [{"id": "u_a.am_go", "sample": 0, "trace": [row]}]}))
                seen = []

                def run(command: list[str], **_: object) -> mock.Mock:
                    seen.append((set(json.loads(Path(command[2]).read_text())["signals"]), command.count("--deposit")))
                    return mock.Mock(returncode=0, stdout="Verified\n")
                with mock.patch.object(replay.subprocess, "run", run):
                    self.assertEqual(replay.replay(place, place, place / "report.json", "u_a.am_go", place, place / "replay", reset), (True, "Verified"))
                return seen[0]
        self.assertEqual(given(0, "rst_n"), ({"rst_n"}, 0))
        self.assertEqual(given(1, "rst_n"), ({"rst_n", "u_a.n_q"}, 1))
        self.assertEqual(given(0, ""), ({"rst_n", "u_a.n_q"}, 1))

    def test_names_of_a_property_are_looked_up_in_its_block(self) -> None:
        values = {name: ["1"] for name in ("go", "full", "u_a.go", "u_a.lane[0].bit_q", "u_a.bit_q")}
        text = "am_x: assume property (@(posedge clk) go |-> full && bit_q);"
        self.assertEqual(replay.choose(values, text, (), (), "u_a.lane[0]", "u_a")[0], ("property", ["u_a.go", "u_a.lane[0].bit_q"]))
        self.assertEqual(replay.choose(values, text, (), (), "u_a", "u_a")[0], ("property", ["u_a.go", "u_a.bit_q"]))
        self.assertEqual(replay.choose(values, text, (), ())[0], ("property", ["go", "full"]))


if __name__ == "__main__":
    unittest.main()
