# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The block assessment: facts, rules and output, with a stand-in for kirimasim."""

import json
import stat
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import assess  # noqa: E402


def instance(path, module, ports=(), parameters=()):
    return {"path": path, "definition": module,
            "ports": [{"name": name, "direction": direction, "size": size} for name, direction, size in ports],
            "parameters": [{"name": name, "local": local, "value": {"dec": value}} for name, local, value in parameters]}


ANSWER = {"schema": "kirimasim.introspect/1", "instances": [
    instance("toy", "toy", [("clk", "input", 1), ("q", "output", 8)], [("N", False, "4"), ("AW", True, "2")]),
    instance("toy.u_a", "leaf"), instance("toy.u_a.u_b", "leaf")]}


def facts(**known):
    every = {name: {"state": "not_run"} for name in assess.FACTS}
    for name, value in known.items():
        every[name.replace("__", ".")] = value if isinstance(value, dict) else assess.measured(value, "t")
    return every


CLOCKED, REFUSED = {"name": "a", "clock": "clk"}, {"state": "refused", "detail": "why"}


class RulesTest(unittest.TestCase):
    def rules(self, block, found, reference=None):
        chosen, missing = assess.candidates(block, found, reference)
        return [item["rule"] for item in chosen], missing

    def test_properties(self):
        late = {"accepts__unr": REFUSED, "missed_covers": []}
        for native, fork, expected in ((True, True, "P1"), (True, REFUSED, "P2"), (REFUSED, True, "P2"), (REFUSED, REFUSED, "A1")):
            with self.subTest(native=native, fork=fork):
                self.assertEqual(self.rules(CLOCKED, facts(accepts__native=native, accepts__fork=fork, **late)), (["S1", expected], []))

    def test_a_missing_answer_gives_no_candidate(self):
        for state in ("timeout", "error", "not_reported", "not_run"):
            with self.subTest(state=state):
                found = facts(accepts__native=True, accepts__fork={"state": state}, accepts__unr=REFUSED, missed_covers=[])
                self.assertEqual(self.rules(CLOCKED, found), (["S1"], ["accepts.fork"]))

    def test_no_clock_no_properties(self):
        self.assertEqual(self.rules({"name": "a"}, facts(accepts__native=True, accepts__fork=True, accepts__unr=True, missed_covers=[])), (["S1"], []))

    def test_equivalence(self):
        block, late = {"name": "a", "same_as": "b"}, {"accepts__unr": REFUSED, "missed_covers": []}
        ports = [{"name": "x", "direction": "input", "width": 1}]
        good = facts(ports=ports, state_bits=0, **late)
        self.assertEqual(self.rules(block, good, good), (["S1", "E1"], []))
        self.assertEqual(self.rules(block, good, facts(ports=ports, state_bits=3)), (["S1"], []))
        self.assertEqual(self.rules(block, good, facts(ports=[], state_bits=0)), (["S1"], []))
        self.assertEqual(self.rules(block, good, facts(ports=ports)), (["S1"], ["state_bits of b"]))
        refused = facts(ports=REFUSED, state_bits=0, **late)
        self.assertEqual(self.rules(block, refused, refused), (["S1"], ["ports", "ports of b"]))

    def test_unr(self):
        block = {"name": "a"}
        self.assertEqual(self.rules(block, facts(accepts__unr=True, missed_covers=["c"])), (["S1", "U1"], []))
        self.assertEqual(self.rules(block, facts(accepts__unr=True, missed_covers=[])), (["S1"], []))
        self.assertEqual(self.rules(block, facts(accepts__unr={"state": "not_run"}, missed_covers=[])), (["S1"], []))
        self.assertEqual(self.rules(block, facts(accepts__unr={"state": "not_run"}, missed_covers=["c"])), (["S1"], ["accepts.unr"]))


class GatherTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        (self.root / "toy.sv").write_text("module toy; endmodule\n")

    def stand_in(self, body):
        path = self.root / "kirimasim"
        path.write_text(f"#!{sys.executable}\nimport sys, time\n{body}\n")
        path.chmod(path.stat().st_mode | stat.S_IXUSR)
        return path

    def run_it(self, body, seconds=30):
        blocks = [{"name": "toy", "top": "toy", "sources": ["toy.sv"], "clock": "clk", "reset": "rst_n"}]
        return assess.assess(blocks, ["toy"], self.root, self.stand_in(body), {"kirimasim": "1.2.3"}, seconds)

    def test_measured(self):
        data = self.run_it(f"print({json.dumps(json.dumps(ANSWER))})")
        found = data["blocks"][0]["facts"]
        self.assertEqual(data["schema"], "kirimasim-assess/1")
        self.assertEqual([port["width"] for port in found["ports"]["value"]], [1, 8])
        self.assertEqual(found["parameters"]["value"], [{"name": "N", "value": "4"}])
        self.assertEqual([item["path"] for item in found["instances"]["value"]], ["u_a", "u_a.u_b"])
        self.assertEqual(set(found), set(assess.FACTS))
        self.assertTrue(all(fact["state"] in assess.STATES for fact in found.values()))
        self.assertEqual(found["state_bits"]["state"], "not_run")
        self.assertEqual(data["blocks"][0]["open"], ["accepts.native", "accepts.fork", "accepts.unr", "missed_covers"])
        self.assertEqual(len(data["blocks"][0]["sources"][0]["sha256"]), 64)
        text = assess.markdown(data)
        self.assertIn("| `toy` | 2 ports, 9 bits | N = 4 | 2 | not_run | not_run | not_run | not_run | not_run | not_run | simulation (S1) |", text)

    def test_what_the_tool_did_is_kept(self):
        for body, state, detail in (("sys.stderr.write('toy.sv:1:1: error: no\\n'); sys.exit(2)", "refused", "toy.sv:1:1: error: no"),
                                    ("sys.exit(3)", "error", "exit code 3"), ("print('{}')", "error", "cannot be read"),
                                    ("print('not json')", "error", "cannot be read")):
            with self.subTest(body=body):
                data = self.run_it(body)
                self.assertEqual(data["blocks"][0]["facts"]["ports"]["state"], state)
                self.assertIn(detail, data["blocks"][0]["facts"]["ports"]["detail"])
                self.assertIn("What the tools said", assess.markdown(data))
        self.assertEqual(self.run_it("time.sleep(20)", seconds=1)["blocks"][0]["facts"]["ports"]["state"], "timeout")


class BlockListTest(unittest.TestCase):
    def test_wrong_lists(self):
        good = 'schema = "kirimasim-uvm-template.blocks/1"\n[[block]]\nname = "a"\ntop = "a"\nsources = ["a.sv"]\n'
        with tempfile.TemporaryDirectory() as name:
            path = Path(name) / "blocks.toml"
            path.write_text(good)
            self.assertEqual(assess.read_blocks(path)[0]["name"], "a")
            for text, message in ((good.replace("blocks/1", "blocks/9"), "schema"), (good + 'same_as = "b"\n', "no block b"),
                                  (good + "extra = 1\n", "has name, top and sources"), (good + good.split("\n", 1)[1], "two blocks"), ("x = [", "cannot be read")):
                with self.subTest(message=message):
                    path.write_text(text)
                    with self.assertRaisesRegex(assess.BlocksError, message):
                        assess.read_blocks(path)


if __name__ == "__main__":
    unittest.main()
