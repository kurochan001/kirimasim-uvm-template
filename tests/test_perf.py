# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""What a performance monitor measured: the file of a run, the values for kirimasim-regress, and the text for a person."""

import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import dv  # noqa: E402
import perf  # noqa: E402
from toolchain import ToolError  # noqa: E402

COMMAND = {"sq": 0, "opcode": 1, "len": 64, "status": 0, "ring": 100, "fetch": 103, "first_read": 108, "last_write": 121, "done": 125, "notice": 0}
GOOD = {"schema": perf.SCHEMA, "values": [{"name": "copy", "unit": "cycles", "value": "25"}, {"name": "rate", "unit": "bytes/cycle", "value": "2.5600"}], "stages": ["ring", "fetch", "first_read", "last_write", "done", "notice"], "commands": [COMMAND]}


class PerfTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.out = Path(directory.name)

    def write(self, data):
        (self.out / perf.PERF_FILE).write_text(data if isinstance(data, str) else json.dumps(data), encoding="utf-8")

    def test_the_values_for_kirimasim_regress(self):
        self.write(GOOD)
        self.assertEqual(perf.hand_over(self.out).commands, [COMMAND])
        self.assertEqual(json.loads((self.out / perf.MEASUREMENTS_FILE).read_text()), {"schema": "kirimasim-regress.measurements/1", "values": GOOD["values"]})

    def test_a_testbench_that_measures_nothing(self):
        self.assertIsNone(perf.hand_over(self.out))
        self.assertEqual(list(self.out.iterdir()), [])

    def test_wrong_files(self):
        value = GOOD["values"][0]
        for data, wanted in (("{", "cannot be read"), ([], "the schema is not"), ({**GOOD, "schema": "other/1"}, "the schema is not"),
                             ({**GOOD, "values": []}, "at least one value"), ({**GOOD, "values": [value, value]}, "copy is there twice"),
                             ({**GOOD, "values": [{**value, "value": 25}]}, "each a text"), ({**GOOD, "values": [{**value, "unit": ""}]}, "each a text"),
                             ({**GOOD, "values": [{**value, "value": "nan"}]}, "not a decimal number"), ({**GOOD, "values": [{**value, "value": "-1"}]}, "not a decimal number"),
                             ({**GOOD, "commands": [{**COMMAND, "done": "x"}]}, "a command needs"), ({**GOOD, "commands": [{"ring": 1}]}, "a command needs"),
                             ({**GOOD, "stages": ["ring"]}, "at least two stages"), ({**GOOD, "stages": ["ring", "ring"]}, "different names"), ({**GOOD, "stages": "ring"}, "different names")):
            self.write(data)
            with self.subTest(wanted=wanted, data=data), self.assertRaisesRegex(ToolError, wanted):
                perf.hand_over(self.out)
            self.assertFalse((self.out / perf.MEASUREMENTS_FILE).exists())

    def test_the_text_for_a_person(self):
        self.write({**GOOD, "commands": [COMMAND] * 3})
        lines = perf.describe(perf.read(self.out / perf.PERF_FILE), 2)
        self.assertEqual(lines[0].split(), ["copy", "25", "cycles"])
        self.assertEqual(lines[3:5], ["The cycles of each command, from ring:", "command   fetch  first_read  last_write    done  notice"])
        self.assertEqual(lines[5].split(), ["0", "3", "8", "21", "25", "-"])
        self.assertEqual(lines[-1], "1 more in the file")

    def test_the_stages_of_another_design(self):
        self.write({**GOOD, "stages": ["first_byte", "result"], "commands": [{"first_byte": 7, "result": 12, "bytes": 4}]})
        self.assertEqual(perf.describe(perf.read(self.out / perf.PERF_FILE))[-2:], ["command  result", "      0       5"])
        self.write({key: GOOD[key] for key in ("schema", "values")})
        self.assertEqual(len(perf.describe(perf.read(self.out / perf.PERF_FILE))), 2)

    def test_the_command(self):
        self.write(GOOD)
        with contextlib.redirect_stdout(io.StringIO()) as said:
            self.assertEqual(dv.main(["perf", str(self.out)]), 0)
        self.assertIn("2.5600 bytes/cycle", said.getvalue())
        with contextlib.redirect_stderr(io.StringIO()) as said:
            self.assertNotEqual(dv.main(["perf", str(self.out / "none")]), 0)
        self.assertIn("has no perf.json", said.getvalue())


if __name__ == "__main__":
    unittest.main()
