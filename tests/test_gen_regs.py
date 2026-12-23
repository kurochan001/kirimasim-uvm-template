# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/gen_regs.py on a small description."""

import contextlib
import io
import re
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import gen_regs  # noqa: E402

SMALL = '''
schema = "kirimasim-uvm-template.regs/1"
[block]
name = "toy_regs"
address_width = 8
[outputs]
rtl = "toy_regs.sv"
uvm = "toy_reg_pkg.sv"
header = "toy_regs.h"
document = "registers.md"
document_ja = "registers.ja.md"
[parameters.CH]
default = 2
min = 1
max = 3
[conditions.off]
all_zero = ["CTRL.ON"]
text = "while CTRL.ON is 0"
text_ja = "CTRL.ON が 0 の間"
[[register]]
name = "CTRL"
offset = 0x00
field = [
  { name = "ON", bits = "0", access = "RW", reset = 1, rise = true, text = "On.", text_ja = "動作。" },
  { name = "LEVEL", bits = "11:4", access = "RW", reset = 0x10, min = 2, max = 200, writable = "off", text = "Level.", text_ja = "水準。" },
]
[[register]]
name = "EVENT"
offset = 0x04
field = [
  { name = "DONE", bits = "0", access = "W1C", reset = 0, text = "Done.", text_ja = "終了。" },
  { name = "VERSION", bits = "31:24", access = "RO", constant = true, reset = 0x2A, text = "Version.", text_ja = "版。" },
  { name = "COUNT", bits = "23:16", access = "RO", reset = 0, text = "Count.", text_ja = "数。" },
]
[[register]]
name = "SIZE"
offset = 0x20
count = "CH"
stride = 0x08
field = [
  { name = "N", bits = "3:0", access = "RW", reset = 4, text = "Size.", text_ja = "大きさ。" },
  { name = "GO", bits = "8", access = "RW", reset = 0, rise = true, text = "Go.", text_ja = "開始。" },
]
[[register]]
name = "BELL"
offset = 0x24
count = "CH"
stride = 0x08
field = [{ name = "I", bits = "3:0", access = "WO", less_than = "SIZE.N", text = "Bell.", text_ja = "ベル。" }]
'''


def changed(old, new):
    assert SMALL.count(old) == 1, old
    return SMALL.replace(old, new)


class ReadTest(unittest.TestCase):
    def test_fields(self):
        block = gen_regs.read_description(SMALL)
        ctrl, event, size, bell = block.registers
        self.assertEqual([(field.msb, field.lsb, field.reset) for field in ctrl.fields], [(0, 0, 1), (11, 4, 0x10)])
        self.assertEqual((ctrl.reset, event.reset), (0x101, 0x2A000000))
        self.assertEqual([item.bashable for item in block.registers], [False, True, True, False])
        self.assertEqual((size.count, bell.stride), ("CH", 8))

    def test_wrong_descriptions(self):
        for old, new, message in (
                ('schema = "kirimasim-uvm-template.regs/1"', 'schema = "other"', "schema"),
                ('bits = "11:4"', 'bits = "4:11"', "higher one first"),
                ('bits = "11:4"', 'bits = "32:4"', "32 bits"),
                ('bits = "11:4"', 'bits = "7:0"', "overlap"),
                ("reset = 0x10, min = 2", "reset = 1, min = 2", "outside min and max"),
                ("reset = 0x10,", "reset = 0x100,", "does not fit"),
                ("reset = 0x10, min", "min", "reset is missing"),
                ('access = "RW", reset = 0x10', 'access = "RX", reset = 0x10', "access"),
                ('writable = "off"', 'writable = "never"', "no condition never"),
                ('writable = "off"', 'writeable = "off"', "unknown key writeable"),
                ('less_than = "SIZE.N"', 'less_than = "SIZE.M"', "no field SIZE.M"),
                ('less_than = "SIZE.N"', 'less_than = "EVENT.COUNT"', "no RW field"),
                ('access = "W1C", reset = 0', 'access = "W1C", reset = 0, min = 0', "limits on writes"),
                ('bits = "0", access = "W1C"', 'bits = "2:1", access = "W1C"', "one bit"),
                ('access = "WO", ', 'access = "WO", reset = 0, ', "no reset"),
                ('bits = "0", access = "RW", reset = 1', 'bits = "0", access = "RW", constant = true, reset = 1', "constant"),
                ("reset = 0x10, min", "reset = 0x10, rise = true, min", "rise is true"),
                ("reset = 1, rise = true", "reset = 1, rise = false", "rise is true"),
                ('all_zero = ["CTRL.ON"]', 'all_zero = ["CTRL.LEVEL"]', "single bit"),
                ('all_zero = ["CTRL.ON"]', "", "all_zero or any_one"),
                ("offset = 0x04", "offset = 0x00", "also that of CTRL"),
                ("offset = 0x04", "offset = 0x02", "multiples of 4"),
                ("address_width = 8", "address_width = 5", "does not fit in 5 bits"),
                ('name = "EVENT"', 'name = "CTRL"', "two registers"),
                ("default = 2", "default = 9", "min <= default <= max"),
                ('name = "BELL"\noffset = 0x24\ncount = "CH"', 'name = "BELL"\noffset = 0x24\ncount = "NO"', "no parameter NO")):
            with self.subTest(new=new), self.assertRaisesRegex(gen_regs.DescriptionError, re.escape(message)):
                gen_regs.read_description(changed(old, new))


class GenerateTest(unittest.TestCase):
    def setUp(self):
        self.files = gen_regs.generate(gen_regs.read_description(SMALL), "toy.toml")

    def has(self, name, *lines):
        stripped = [line.strip() for line in self.files[name].splitlines()]
        for line in lines:
            self.assertIn(line, stripped)

    def test_rtl_of_each_access_type(self):
        text = self.files["toy_regs.sv"]
        self.has("toy_regs.sv",
                 # RW: reset value, write, read and limits
                 "ctrl_level_q <= 8'h10;", "if (write && sel_ctrl) ctrl_level_q <= pwdata[11:4];",
                 "if (sel_ctrl) rdata[11:4] = ctrl_level_q;",
                 "if (pwrite && sel_ctrl && (!cond_off || 32'(pwdata[11:4]) < 32'd2 || 32'(pwdata[11:4]) > 32'd200)) refused = 1'b1;",
                 # rise: 1 in the cycle that ends with the change from 0 to 1, for one copy or for each
                 "assign ctrl_on_rise_o = write & sel_ctrl & pwdata[0] & ~ctrl_on_q;",
                 "assign size_go_rise_o = {CH{write}} & sel_size & {CH{pwdata[8]}} & ~size_go_q;",
                 # W1C: a set wins over a clear
                 "if (event_done_set_i) event_done_q <= 1'b1;", "else if (write && sel_event && pwdata[0]) event_done_q <= 1'b0;",
                 "assign event_done_clear_o = write & sel_event & pwdata[0];",
                 # RO: an input, or a constant
                 "if (sel_event) rdata[23:16] = event_count_i;", "if (sel_event) rdata[31:24] = 8'h2a;",
                 # WO: a strobe and a value, and a limit of the same copy
                 "assign bell_i_we_o = {CH{write}} & sel_bell;",
                 "if (pwrite && sel_bell[n] && (32'(pwdata[3:0]) >= 32'(size_n_q[n]))) refused = 1'b1;")
        self.assertNotIn("event_version_i", text)
        self.assertNotIn("bell_i_q", text)
        self.assertNotRegex(text, r"rdata\[[0-9:]+\] = bell")

    def test_reserved_bits_read_as_zero_and_are_not_stored(self):
        text = self.files["toy_regs.sv"]
        self.assertIn("rdata = 32'h0;", text)
        self.assertEqual(set(re.findall(r"pwdata\[([0-9:]+)\]", text)), {"0", "11:4", "3:0", "8"})

    def test_uvm_model(self):
        self.has("toy_reg_pkg.sv",
                 "constraint legal_level { LEVEL.value inside {[2:200]}; }",
                 'LEVEL.configure(this, 8, 4, "RW", 0, 8\'h10, 1, 1, 0);', 'DONE.configure(this, 1, 0, "W1C", 1, 1\'h0, 1, 0, 0);',
                 'VERSION.configure(this, 8, 24, "RO", 0, 8\'h2a, 1, 0, 0);', 'COUNT.configure(this, 8, 16, "RO", 1, 8\'h0, 1, 0, 0);',
                 'I.configure(this, 4, 0, "WO", 0, 4\'h0, 0, 1, 0);', "default_map.add_reg(BELL[n], 'h24 + 'h8 * n, \"WO\");",
                 "exclude(CTRL);", "foreach (BELL[n]) exclude(BELL[n]);")
        self.assertNotIn("exclude(SIZE", self.files["toy_reg_pkg.sv"])

    def test_header(self):
        self.has("toy_regs.h", "#define TOY_CTRL_OFFSET 0x000u", "#define TOY_CTRL_RESET 0x00000101u", "#define TOY_CTRL_LEVEL_MASK 0x00000ff0u",
                 "#define TOY_CTRL_LEVEL_SHIFT 4u", "#define TOY_SIZE_OFFSET(n) (0x020u + 0x08u * (n))", "#define TOY_CH_MAX 3u")
        self.assertNotIn("TOY_BELL_RESET", self.files["toy_regs.h"])

    def test_documents(self):
        self.has("registers.md", "| 0x20 + 0x08 × n | SIZE[n] | N | 3:0 | RW | 0x4 | Size. |".replace("0x20", "0x020"),
                 "| CTRL.LEVEL | 2 to 200 | While CTRL.ON is 0 |", "| BELL[n].I | 0 to SIZE[n].N - 1 | Always |")
        self.has("registers.ja.md", "| CTRL.LEVEL | 2 から 200 | CTRL.ON が 0 の間 |", "| BELL[n].I | 0 以上 SIZE[n].N 未満 | いつでも |")

    def test_a_description_without_japanese(self):
        english = re.sub(r', text_ja = "[^"]*"|^text_ja = .*\n', "", SMALL, flags=re.MULTILINE)
        self.assertNotIn("text_ja", english)
        with self.assertRaisesRegex(gen_regs.DescriptionError, "text_ja is missing"):
            gen_regs.read_description(english)
        block = gen_regs.read_description(english.replace('document_ja = "registers.ja.md"\n', ""))
        files = gen_regs.generate(block, "toy.toml")
        self.assertEqual(set(self.files) - set(files), {"registers.ja.md"})
        self.assertNotIn("日本語", files["registers.md"])
        self.assertEqual({name: text for name, text in files.items() if name != "registers.md"},
                         {name: text for name, text in self.files.items() if not name.startswith("registers")})
        with self.assertRaisesRegex(gen_regs.DescriptionError, "document_ja"):
            gen_regs.register_rows(block, True)


class CommandTest(unittest.TestCase):
    def test_write_then_check(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work).resolve()
            (root / "toy.toml").write_text(SMALL, encoding="utf-8")

            def run(*arguments):
                with mock.patch.object(gen_regs, "ROOT", root), contextlib.redirect_stdout(io.StringIO()) as out, \
                        contextlib.redirect_stderr(out):
                    return gen_regs.main([str(root / "toy.toml"), *arguments]), out.getvalue()

            self.assertEqual(run("--check")[0], 1)
            self.assertEqual(sorted(path.name for path in root.iterdir()), ["toy.toml"])
            self.assertEqual(run()[0], 0)
            self.assertEqual(run("--check")[0], 0)
            (root / "toy_regs.h").write_text("edited\n", encoding="utf-8")
            code, out = run("--check")
            self.assertEqual(code, 1)
            self.assertIn("toy_regs.h", out)
            self.assertEqual((root / "toy_regs.h").read_text(encoding="utf-8"), "edited\n")


if __name__ == "__main__":
    unittest.main()
