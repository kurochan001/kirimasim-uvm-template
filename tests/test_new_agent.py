# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/new_agent.py. tests/sims/run.py simulates what it writes."""

import contextlib
import io
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import new_agent  # noqa: E402

PAYLOAD = ["data:8", "last:1"]
HEADER = ("Copyright Example", "SPDX-License-Identifier: MIT")


def skeleton(name: str = "stream", payload: list[str] = PAYLOAD, header: tuple[str, ...] = HEADER) -> dict[str, str]:
    return new_agent.files(name, new_agent.signals(payload), header)


class SkeletonTest(unittest.TestCase):
    def test_every_file_of_the_skeleton_is_written(self) -> None:
        kinds = {path.name.removesuffix(".tmpl") for path in new_agent.SKELETON.iterdir()}
        self.assertEqual(kinds, {*new_agent.AGENT_FILES, "tb_agent.sv", "tb_rules.sv", "sims.py"})
        self.assertEqual(len(skeleton()), len(kinds))

    def test_no_place_of_the_skeleton_is_left(self) -> None:
        for place, text in skeleton().items():
            with self.subTest(place):
                self.assertNotRegex(text, r"\{\{[A-Za-z_]+\}\}")
                self.assertTrue(text.endswith("\n"))

    def test_the_files_have_the_header_of_the_project(self) -> None:
        for place, text in skeleton().items():
            comment = "#" if place.endswith(".py") else "//"
            self.assertTrue(text.startswith(f"{comment} {HEADER[0]}\n{comment} {HEADER[1]}\n"), place)
        self.assertTrue(skeleton(header=())["tb/agents/stream/stream_if.sv"].startswith("// The signals of stream"))

    def test_a_signal_comes_once_in_each_repeated_part(self) -> None:
        texts = skeleton()
        interface, driver = texts["tb/agents/stream/stream_if.sv"], texts["tb/agents/stream/stream_driver.svh"]
        self.assertIn("  logic [7:0] data;\n  logic       last;\n", interface)
        self.assertIn("wire [8:0] payload = {data, last};", interface)
        self.assertIn("    vif.data <= tr.data;\n    vif.last <= tr.last;\n", driver)
        self.assertIn("1 + 2: bus.last = 'x;", texts["tests/sims/agents/tb_stream.sv"])

    def test_payload_of_one_bit_has_no_range(self) -> None:
        self.assertIn("  logic flag;\n", skeleton(payload=["flag:1"])["tb/agents/stream/stream_if.sv"])

    def test_wide_signal_gets_enough_random_bits(self) -> None:
        self.assertIn("64'({$urandom, $urandom})", skeleton(payload=["word:64"])["tests/sims/agents/tb_stream.sv"])
        self.assertIn("32'($urandom)", skeleton(payload=["word:32"])["tests/sims/agents/tb_stream.sv"])

    def test_the_python_file_offers_both_tests(self) -> None:
        text = skeleton("my_bus")["tests/sims/sims_my_bus.py"]
        compile(text, "sims_my_bus.py", "exec")
        self.assertIn('SIMS = {"my_bus": self_test, "my_bus_rules": rule_test}', text)

    def test_the_skeleton_says_what_to_change(self) -> None:
        marked = [place for place, text in skeleton().items() if "CHANGE" in text]
        self.assertGreaterEqual(len(marked), 6)

    def test_unknown_place_is_an_error(self) -> None:
        with self.assertRaisesRegex(ValueError, "unknown place {{colour}}"):
            new_agent.fill("{{colour}}\n", "stream", new_agent.signals(PAYLOAD))


class RefusedTest(unittest.TestCase):
    def test_signals_that_cannot_be(self) -> None:
        for texts, message in ((["data"], "is not a signal"), (["data:0"], "is not a signal"), (["Data:8"], "is not a signal"), (["data:65"], "at most 64 bits"),
                               (["valid:1"], "is taken"), (["idle:4"], "is taken"), (["byte:8"], "is taken"), (["data:8", "data:8"], "there twice"), ([], "needs a signal")):
            with self.subTest(texts), self.assertRaisesRegex(ValueError, message):
                new_agent.signals(texts)

    def test_names_that_cannot_be(self) -> None:
        for name in ("Stream", "1st", "a__b", "end_", "wire", "a-b", "../a", ""):
            with self.subTest(name), self.assertRaisesRegex(ValueError, "is not a name"):
                skeleton(name)

    def test_nothing_is_written_over(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            mine = root / "tests/sims/agents/tb_stream.sv"
            mine.parent.mkdir(parents=True)
            mine.write_text("mine", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "nothing is written.*tb_stream.sv"):
                new_agent.write(root, skeleton())
            self.assertEqual([path for path in root.rglob("*") if path.is_file()], [mine])
            self.assertEqual(mine.read_text(encoding="utf-8"), "mine")


class CommandTest(unittest.TestCase):
    def run_main(self, root: Path, *arguments: str) -> tuple[int, str, str]:
        out, err = io.StringIO(), io.StringIO()
        with mock.patch.object(new_agent, "ROOT", root), contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = new_agent.main(arguments)
        return code, out.getvalue(), err.getvalue()

    def test_command_writes_and_names_every_file(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            code, out, err = self.run_main(Path(directory), "stream", "--payload", *PAYLOAD)
            self.assertEqual((code, err), (0, ""))
            for place in skeleton():
                self.assertTrue((Path(directory) / place).is_file())
                self.assertIn(f"wrote {place}\n", out)
            self.assertIn("--only stream stream_rules", out)
            self.assertEqual(self.run_main(Path(directory), "stream")[0], 2)

    def test_wrong_name_ends_with_2(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            code, out, err = self.run_main(Path(directory), "Stream")
            self.assertEqual((code, out), (2, ""))
            self.assertIn("is not a name for an agent", err)
            self.assertEqual(list(Path(directory).iterdir()), [])


if __name__ == "__main__":
    unittest.main()
