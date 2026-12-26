# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/formal.py and scripts/replay.py on answers written here. No checker runs."""

from __future__ import annotations

import importlib.util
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
import replay  # noqa: E402
from toolchain import ToolError  # noqa: E402

TARGET = formal.Target("toy", "toy", Path("toy.sv"), 8)
OUT = Path("out")


def answer(state: str = "done", assumptions: tuple[str, ...] = ("am_reset",), **found: tuple) -> formal.Answer:
    """An answer with the properties name=(kind, status, sample, trigger)."""
    return formal.Answer(state, "" if state == "done" else "why", 1.0, {name: formal.Property(*item) for name, item in found.items()}, frozenset(assumptions))


def judged(native: formal.Answer, fork: formal.Answer, target: formal.Target = TARGET) -> formal.Result:
    return formal.judge(target, {"native": native, "fork": fork}, OUT)


class JudgeTest(unittest.TestCase):
    def test_two_checkers_that_agree_pass(self) -> None:
        same = {"ap_a": ("assert", "bounded"), "cp_a": ("cover", "reached", 3)}
        result = judged(answer(**same), answer(**same))
        self.assertEqual((result.problems, result.notes), ([], []))
        self.assertEqual([(check["name"], check["mode"], check["status"], check["depth"]) for check in result.checks],
                         [("toy/ap_a", "bmc", "bounded", 8), ("toy/cp_a", "cover", "reached", 4)])

    def test_a_contradiction_is_no_result(self) -> None:
        for other in (("assert", "violated", 3), ("assert", "violated", 2)):
            result = judged(answer(ap_a=("assert", "bounded") if other[2] == 3 else ("assert", "violated", 4)), answer(ap_a=other))
            self.assertEqual(result.checks[0]["status"], "error")
            self.assertIn("contradict", result.problems[0])

    def test_one_answer_is_taken_and_named(self) -> None:
        result = judged(answer(ap_a=("assert", "unknown")), answer(ap_a=("assert", "bounded")))
        self.assertEqual(result.problems, [])
        self.assertEqual(result.notes, ["the answer of one checker alone: ap_a (kirimasim-formal)"])
        self.assertEqual(result.checks[0]["engine"], "kirimasim-formal")

    def test_what_keeps_a_target_from_passing(self) -> None:
        cases = {"no answer": ("assert", "unknown"), "violated at sample 5": ("assert", "violated", 5), "unreached within 8": ("cover", "unreached"),
                 "does not occur": ("assert", "bounded", None, "unreached")}
        for text, item in cases.items():
            with self.subTest(text):
                result = judged(answer(x=item), answer(x=item))
                self.assertEqual(len(result.problems), 1)
                self.assertIn(text, result.problems[0])

    def test_a_refusal_has_to_be_expected(self) -> None:
        good = answer(ap_a=("assert", "bounded"))
        self.assertIn("refused", judged(answer("refused"), good).problems[0])
        listed = formal.Target("toy", "toy", Path("toy.sv"), 8, ("native",))
        self.assertEqual(judged(answer("refused"), good, listed).problems, [])
        self.assertIn("take it out of refused_by", judged(good, good, listed).problems[0])

    def test_contradicting_assumptions_are_a_problem(self) -> None:
        self.assertIn("inconsistent", judged(answer("inconsistent"), answer("inconsistent")).problems[0])

    def test_the_checkers_see_the_same_source(self) -> None:
        one, two = answer(ap_a=("assert", "bounded")), answer(ap_a=("assert", "bounded"), ap_b=("assert", "bounded"))
        self.assertIn("the same properties", judged(one, two).problems[0])
        self.assertIn("the same properties", judged(one, answer("done", ("am_other",), ap_a=("assert", "bounded"))).problems[0])

    def test_covers_of_a_second_run(self) -> None:
        near = answer(ap_a=("assert", "bounded"), cp_near=("cover", "reached", 1), cp_far=("cover", "unreached"))
        far = answer(ap_a=("assert", "unknown"), cp_near=("cover", "reached", 1), cp_far=("cover", "reached", 20))
        target = formal.Target("toy", "toy", Path("toy.sv"), 8, cover_depth=24)
        both = formal.deeper(near, far)
        result = judged(both, both, target)
        self.assertEqual((result.problems, both.seconds), ([], 2.0))
        self.assertEqual([(check["name"], check["status"], check["depth"]) for check in result.checks],
                         [("toy/ap_a", "bounded", 8), ("toy/cp_near", "reached", 2), ("toy/cp_far", "reached", 21)])
        still = formal.deeper(near, answer(ap_a=("assert", "unknown"), cp_near=("cover", "reached", 1), cp_far=("cover", "unreached")))
        self.assertEqual(judged(still, still, target).problems, ["cp_far: unreached within 24 samples"])
        broken = formal.deeper(near, answer(ap_a=("assert", "violated", 12), cp_near=("cover", "reached", 1), cp_far=("cover", "unknown")))
        self.assertIn("ap_a: violated at sample 12", judged(broken, broken, target).problems)
        self.assertEqual(formal.deeper(near, answer("error")).state, "error")
        self.assertEqual(formal.deeper(answer("refused"), far).state, "refused")

    def test_a_label_in_a_loop_has_a_name_that_kirimasim_regress_takes(self) -> None:
        loop = formal.Answer("done", "", 1.0, {"lane[1].unit[12].cp": formal.Property("cover", "reached", 3)})
        result = judged(loop, loop)
        self.assertEqual(result.checks[0]["name"], "toy/lane[1].unit[12].cp")
        self.assertEqual([check["name"] for check in formal.manifest([result], [])["checks"]], ["toy/lane.1.unit.12.cp"])

    def test_no_property_is_no_pass(self) -> None:
        self.assertEqual(judged(answer(), answer()).problems, ["there is no property"])

    def test_a_pair_with_state_is_not_shown_to_be_equal(self) -> None:
        pair, good = formal.Target("pair", "miter", Path("miter.sv"), 2, equivalence=True), answer(ap_same_y=("assert", "bounded"))
        self.assertEqual(judged(good, good, pair).checks[0]["mode"], "equivalence")
        good.state_bits = 1
        self.assertIn("the pair has state", judged(good, good, pair).problems[0])


class RunnerTest(unittest.TestCase):
    """What regress/runners/formal.py asks of a target before an item passes."""

    def reasons(self, asserts: tuple[str, ...], covers: tuple[str, ...], depth: int = 8, **found: tuple) -> list[str]:
        spec = importlib.util.spec_from_file_location("formal_runner", ROOT / "regress/runners/formal.py")
        runner = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(runner)
        return runner.judge([judged(answer(**found), answer(**found))], asserts, covers, depth)

    def test_the_named_properties_have_to_be_there(self) -> None:
        good = {"ap_a": ("assert", "bounded"), "cp_a": ("cover", "reached", 3)}
        self.assertEqual(self.reasons(("ap_a",), ("cp_a",), **good), [])
        self.assertEqual(self.reasons(("ap_b",), ("cp_a",), **good), ["there is no assertion ap_b in the target"])
        self.assertEqual(self.reasons(("ap_a",), ("ap_a",), **good), ["there is no cover ap_a in the target"])

    def test_too_few_samples_do_not_pass(self) -> None:
        self.assertEqual(self.reasons((), (), 16, ap_a=("assert", "bounded")), ["toy: 8 samples, and the item asks for 16"])

    def test_another_property_of_the_target_that_breaks_counts_too(self) -> None:
        found = {"ap_a": ("assert", "bounded"), "cp_a": ("cover", "reached", 3), "ap_b": ("assert", "violated", 2)}
        self.assertEqual(len(self.reasons(("ap_a",), ("cp_a",), **found)), 1)


class MiterTest(unittest.TestCase):
    def test_two_modules_side_by_side(self) -> None:
        ports = [{"name": name, "direction": way, "width": width} for name, way, width in (("a", "input", 8), ("b", "input", 1), ("y", "output", 4), ("z", "output", 1))]
        with tempfile.TemporaryDirectory() as work, mock.patch.object(assess, "inspect", return_value={"ports": {"state": "measured", "value": ports}}):
            source = Path(work, "both.v")
            source.write_text("module one; endmodule\nmodule two; endmodule\n", encoding="utf-8")
            target = formal.miter("pair", ("one", "two"), [source], Path(work), Path("kirimasim"), Path(work, "out"))
            text = target.source.read_text(encoding="utf-8")
        self.assertEqual(text.splitlines()[-12:], [
            "module miter (", "  input logic clk,", "  input logic [7:0] a,", "  input logic [0:0] b", ");",
            "  wire [3:0] a_y, b_y;", "  wire [0:0] a_z, b_z;",
            "  one u_a (.a(a), .b(b), .y(a_y), .z(a_z));", "  two u_b (.a(a), .b(b), .y(b_y), .z(b_z));",
            "  ap_same_y: assert property (@(posedge clk) a_y == b_y);", "  ap_same_z: assert property (@(posedge clk) a_z == b_z);", "endmodule"])


class ReadTest(unittest.TestCase):
    def native(self, **changes: object) -> formal.Answer:
        data = {"schema": "kirimasim-formal/1", "top": "toy", "depth": 8, "status": "BOUNDED_SAFE", "assumptions": ["am_reset"],
                "signals": {"a": {"kind": "input", "width": 1}, "q": {"kind": "state", "width": 3}, "mem[0]": {"kind": "state", "width": 8}},
                "properties": [{"id": "ap_a", "kind": "assert", "status": "BOUNDED_SAFE", "checked_samples": 8, "antecedent": {"status": "NOT_REACHED"}}]}
        return formal.read_native({**data, **changes}, TARGET, 1.0, Path("report.json"))

    def test_the_report_of_the_native_checker(self) -> None:
        found = self.native()
        self.assertEqual((found.state, found.state_bits, found.memory_bits), ("done", 3, 8))
        self.assertEqual(found.properties["ap_a"], formal.Property("assert", "bounded", None, "unreached"))

    def test_fewer_samples_than_asked_are_no_answer(self) -> None:
        short = [{"id": "ap_a", "kind": "assert", "status": "BOUNDED_SAFE", "checked_samples": 7}]
        self.assertEqual(self.native(properties=short).properties["ap_a"].status, "unknown")

    def test_a_report_of_something_else_is_refused(self) -> None:
        with self.assertRaises(ValueError):
            self.native(depth=9)

    def fork(self, legal: int = 7, depth: int = 7) -> formal.Answer:
        log = f'KF_INFO {{"design": {{"flop_bits": 3, "memories": [{{"words": 4, "width": 2}}]}}}}\nKF_ASSUME toy.am_reset\nKF_LEGAL {legal}\n'
        data = {"schema": "informal.shell/1", "top": "toy", "properties": [
            {"name": "toy.ap_a", "kind": "assert", "status": "bounded_proven", "depth": depth}, {"name": "toy.cp_a", "kind": "cover", "status": "undetermined", "depth": 7}]}
        return formal.read_fork(data, log, TARGET, 1.0, OUT)

    def test_the_report_of_kirimasim_formal(self) -> None:
        found = self.fork()
        self.assertEqual((found.state, found.state_bits, found.memory_bits, found.assumptions), ("done", 3, 8, frozenset({"am_reset"})))
        self.assertEqual({name: item.status for name, item in found.properties.items()}, {"ap_a": "bounded", "cp_a": "unknown"})
        self.assertEqual(self.fork(depth=6).properties["ap_a"].status, "unknown")

    def test_a_memory_in_another_form_is_an_error(self) -> None:
        log = 'KF_INFO {"design": {"flop_bits": 3, "memories": [{"bits": 8}]}}\nKF_ASSUME\nKF_LEGAL 7\n'
        with self.assertRaises(KeyError):
            formal.read_fork({"schema": "informal.shell/1", "top": "toy", "properties": []}, log, TARGET, 1.0, OUT)

    def test_assumptions_without_a_path_are_seen(self) -> None:
        self.assertEqual(self.fork(legal=0).state, "inconsistent")


VCD = """$timescale 1ns $end
$scope module toy $end
$var wire 1 ! clk $end
$var wire 1 " en $end
$var wire 4 # count [3:0] $end
$upscope $end
$enddefinitions $end
#0
0"
b0 #
#10
1"
#30
b10 #
"""


class ReplayTest(unittest.TestCase):
    def test_a_waveform_becomes_one_row_for_each_sample(self) -> None:
        widths, rows = replay.read_vcd(VCD, "toy", 5)
        self.assertEqual(widths, {"en": 1, "count": 4})
        self.assertEqual([(row["en"], row["count"]) for row in rows], [("0", "0000"), ("1", "0000"), ("1", "0000"), ("1", "0010"), ("1", "0010")])

    def test_the_report_has_the_inputs_and_the_state(self) -> None:
        data = replay.as_report(VCD, "toy", "ap_a", 3, {"clk", "en"})
        self.assertEqual({name: signal["kind"] for name, signal in data["signals"].items()}, {"en": "input", "count": "state"})
        self.assertEqual((data["depth"], data["properties"][0]["sample"], len(data["properties"][0]["trace"])), (4, 3, 4))

    def test_a_waveform_without_the_module_or_an_input_is_refused(self) -> None:
        with self.assertRaises(ToolError):
            replay.read_vcd(VCD, "other", 2)
        with self.assertRaises(ToolError):
            replay.as_report(VCD, "toy", "ap_a", 3, {"clk", "load"})


# The form in which kirimasim writes the waveform of a replay. The property asks for `busy` one cycle after `go`
WAVES = """$timescale
\t1 ps
$end
$scope module kf_tb $end
$var reg 1 ! clock $end
$scope module dut $end
$var wire 1 " clk $end
$var wire 1 # go $end
$var wire 8 $ size [7:0] $end
$var wire 1 % mode $end
$var reg 1 & busy $end
$var reg 6 ' left_q [5:0] $end
$scope module inner $end
$var reg 1 ( seen_q $end
$upscope $end
$upscope $end
$upscope $end
$enddefinitions $end
#0
$dumpvars
0!
0"
0#
b0 $
1%
x&
bx '
0(
$end
#5000
1!
1"
0&
b10xxxx '
#10000
0!
0"
1#
b10100 $
#15000
1!
1"
1(
#20000
0!
0"
0#
#25000
1!
1"
#31000
"""
TOY = """module toy(input logic clk, go, mode, input logic [7:0] size, output logic busy);
  // ap_busy: the text of a comment is no property
  ap_busy: assert property (@(posedge clk) go |=>   // one cycle later
    $past(size) == 8'd0 || busy) else $error("busy; is late");
endmodule
"""


class ShowTest(unittest.TestCase):
    """The table and the view of a counterexample, made from the waveform of its replay."""

    def setUp(self) -> None:
        held = tempfile.TemporaryDirectory()
        self.addCleanup(held.cleanup)
        self.place = Path(held.name).resolve() / "replay_ap_busy"
        self.place.mkdir()
        (self.place / "replay.vcd").write_text(WAVES, encoding="utf-8")
        (self.place / "design.sv").write_text(TOY, encoding="utf-8")

    def report(self, sample: int) -> Path:
        kinds = {"go": "input", "size": "input", "mode": "input", "busy": "state", "left_q": "state", "inner.seen_q": "state", "mem[0]": "state"}
        path = self.place.with_suffix(".json")
        path.write_text(json.dumps({"signals": {name: {"kind": kind} for name, kind in kinds.items()}, "properties": [{"id": "ap_busy", "sample": sample}]}), encoding="utf-8")
        return path

    def test_the_table_has_the_values_before_each_edge(self) -> None:
        shown = replay.show(self.report(2), "ap_busy", self.place)
        self.assertEqual(shown.table.splitlines(), [
            "ap_busy breaks at sample 2: rising edge 3 of the clock, at 25 ns.",
            "Values are hexadecimal, read just before the edge.",
            """design.sv:3: ap_busy: assert property (@(posedge clk) go |=> $past(size) == 8'd0 || busy) else $error("busy; is late");""",
            "",
            "sample          0   1   2",
            "ns              5  15  25",
            "property",
            "  go            0   1   0",
            "  size          0  14  14",
            "  busy          x   0   0",
            "others",
            "  left_q        x  2x  2x",
            "  inner.seen_q  0   0   1"])
        written = (self.place / replay.TABLE).read_text(encoding="utf-8")
        self.assertEqual(written.removeprefix(shown.table).split("\n\n")[1:], ["The same in every sample: mode 1", "Not in the waveform: mem[0]\n"])

    def test_the_view_has_the_same_signals_and_a_cursor_before_the_edge(self) -> None:
        replay.show(self.report(2), "ap_busy", self.place)
        lines = [line for line in (self.place / replay.VIEW).read_text(encoding="utf-8").splitlines() if not line.startswith("#")]
        self.assertEqual(lines, ["variable_add kf_tb.clock", "divider_add property", "variable_add kf_tb.dut.go", "variable_add kf_tb.dut.size",
                                 "variable_add kf_tb.dut.busy", "divider_add others", "variable_add kf_tb.dut.left_q",
                                 "variable_add kf_tb.dut.inner.seen_q", "zoom_fit", "cursor_set 24000"])

    def test_many_signals_stay_in_the_file(self) -> None:
        with mock.patch.object(replay, "MOST", 1):
            shown = replay.show(self.report(2), "ap_busy", self.place)
        self.assertTrue(shown.table.endswith("  busy          x   0   0\nothers\n  2 signals, in counterexample.txt"))
        self.assertIn("  left_q        x  2x  2x\n", (self.place / replay.TABLE).read_text(encoding="utf-8"))

    def test_one_sample_shows_what_is_not_zero(self) -> None:
        table = replay.show(self.report(0), "ap_busy", self.place).table
        self.assertIn("\n  mode    1\n", table)
        self.assertNotIn("seen_q", table)

    def test_a_waveform_that_does_not_fit_is_refused(self) -> None:
        with self.assertRaisesRegex(ToolError, "ends before sample 3"):
            replay.show(self.report(3), "ap_busy", self.place)
        for old, new in (("1 ps", "1 ns"), ("clock", "other")):
            with self.assertRaises(ToolError):
                replay.before_edges(WAVES.replace(old, new))

    def test_the_output_has_the_shortest_table_and_each_way_to_surfer(self) -> None:
        result = formal.Result(TARGET, {}, shown=[replay.Shown("ap_late", 4, "the late table", self.place), replay.Shown("ap_soon", 1, "the table", self.place)])
        lines = formal.describe(result, self.place.parent)
        self.assertEqual(lines[1:], ["", "      the table", "", "      ap_soon: replay_ap_busy/counterexample.txt",
                                     "        surfer -c replay_ap_busy/view.sucl replay_ap_busy/replay.vcd", "      ap_late: replay_ap_busy/counterexample.txt",
                                     "        surfer -c replay_ap_busy/view.sucl replay_ap_busy/replay.vcd"])
        self.assertIn(f"      ap_soon: {self.place / replay.TABLE}", formal.describe(result))


class FactsTest(unittest.TestCase):
    """The facts for dv.py assess, with checkers that answer as told."""

    def facts(self, native: formal.Answer, fork: formal.Answer, block: dict | None = None, max_depth: int | None = None) -> dict:
        block = block or {"name": "toy", "top": "toy", "sources": ["toy.sv"], "clock": "clk", "formal": 8}
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "toy.sv").write_text("module toy (input logic clk); endmodule\nmodule other; endmodule\n")
            answers = {"native": native, "fork": fork}
            run = {name: lambda _executable, target, _out, _limits, answer=answer: answer(target) if callable(answer) else answer for name, answer in answers.items()}
            with mock.patch.dict(formal.RUN, run):
                target = formal.target_of(block, [block], root, root / "made", None)
                return formal.facts(block, assess.measured([], "kirimasim"), root, root / "out", {"native": Path(), "fork": Path()}, 10, max_depth, target)

    def sized(self, bits: int, memory: int) -> formal.Answer:
        found = answer()
        found.state_bits, found.memory_bits = bits, memory
        return found

    def test_both_take_the_block(self) -> None:
        found = self.facts(self.sized(3, 8), self.sized(3, 8))
        self.assertEqual([found[name]["value"] for name in ("accepts.native", "accepts.fork", "state_bits", "memory_bits")], [True, True, 3, 8])
        self.assertEqual(found["depth.native"]["state"], "not_run")

    def test_a_refusal_keeps_its_reason(self) -> None:
        found = self.facts(answer("refused"), self.sized(3, 0))
        self.assertEqual((found["accepts.native"]["state"], found["accepts.native"]["detail"], found["state_bits"]["value"]), ("refused", "why", 3))
        self.assertNotIn("depth.native", found)

    def test_different_counts_are_an_error(self) -> None:
        self.assertEqual(self.facts(self.sized(3, 8), self.sized(3, 0))["state_bits"]["state"], "error")

    def test_the_depth_that_a_checker_finishes(self) -> None:
        def until(last: int):
            def run(target: formal.Target) -> formal.Answer:
                found = self.sized(3, 0)
                found.properties = {"ap_a": formal.Property("assert", "bounded" if target.depth <= last else "unknown"), "cp_far": formal.Property("cover", "unknown")}
                return found
            return run
        found = self.facts(until(16), until(2), max_depth=64)
        self.assertEqual((found["depth.native"]["value"], found["depth.fork"]["state"]), (16, "timeout"))
        self.assertEqual(self.facts(until(99), until(99), max_depth=32)["depth.fork"]["value"], 32)

    def test_the_probe_stands_in_the_top_or_around_it(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "toy.sv").write_text("module toy (input logic a);\nendmodule\nmodule other; endmodule\n")
            block = {"name": "toy", "top": "toy", "sources": ["toy.sv"]}
            text, top = formal.probe({**block, "clock": "clk"}, [], root)
            self.assertEqual(top, "toy")
            self.assertLess(text.index("cp_probe"), text.index("module other"))
            text, top = formal.probe(block, [{"name": "a", "direction": "input", "width": 1}], root)
            self.assertEqual(top, "probe_top")
            self.assertIn("toy u (.a(a));", text)


class BlocksTest(unittest.TestCase):
    def read(self, text: str) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory, "blocks.toml")
            path.write_text('schema = "kirimasim-uvm-template.blocks/1"\n' + text, encoding="utf-8")
            assess.read_blocks(path)
            assess.read_pairs(path)

    def test_the_labels_that_an_item_may_name(self) -> None:
        """The small design of tests/formal/. am_reset speaks of the first sample alone, so it stays an assumption."""
        asserts, covers = formal.labels(ROOT / "tests/formal/blocks.toml", ROOT)
        self.assertEqual(asserts, {"am_cancel", "am_drop", "am_pop", "am_push", "am_word", "ap_held", "ap_kept", "ap_room", "ap_words"})
        self.assertEqual(covers, {"case_am_cancel", "case_am_drop", "case_am_pop", "case_am_push", "case_am_word", "cp_both", "cp_swap", "cp_through"})

    def test_the_keys_of_a_formal_target(self) -> None:
        block = '[[block]]\nname = "a"\ntop = "a"\nsources = ["a.sv"]\nclock = "clk"\n'
        pair = '[[equivalence]]\nname = "p"\nscript = ["s.py"]\nsources = ["x.v"]\ntops = ["x", "y"]\n'
        self.read(block + 'formal = 16\nformal_covers = 34\nrefused_by = ["native"]\n' + pair)
        several = block.replace('"a.sv"', '"b.sv", "a.sv"') + "formal = 16\n"
        wrapper, assumed = 'formal_wrapper = "a_env.sv"\n', 'formal_assumed = ["u_b.am_x"]\n'
        for good in (several, several + assumed, several + wrapper + assumed, block + "formal = 16\n" + wrapper + assumed):
            self.read(good)
        for wrong in (block + wrapper, block + "formal = 16\n" + assumed, several + "formal_assumed = []\n", several + 'formal_assumed = "u_b.am_x"\n', several + "formal_wrapper = 1\n"):
            with self.subTest(wrong), self.assertRaises(assess.BlocksError):
                self.read(wrong)
        for wrong in (block + "formal = 1\n", block + "formal_covers = 34\n", block + "formal = 16\nformal_covers = 16\n", block + 'refused_by = ["native"]\n', block.replace('clock = "clk"\n', "formal = 16\n"),
                      block + pair.replace('"x", "y"', '"x"'), block + pair.replace('"p"', '"a"')):
            with self.subTest(wrong), self.assertRaises(assess.BlocksError):
                self.read(wrong)


if __name__ == "__main__":
    unittest.main()
