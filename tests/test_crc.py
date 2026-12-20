# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The CRC generator: its arithmetic, and the Verilog that it writes, evaluated here without a simulator."""

import random
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import gen_crc  # noqa: E402


def matrix_value(text: str, width: int, crc: int, data: int) -> int:
    """What the XOR matrices give, read back from the text of the module."""
    x = data ^ (crc & (1 << width) - 1)
    result = 0
    for out, terms in re.findall(r"wire out(\d+) = ([^;]+);", text):
        names = re.findall(r"(x|crc_in)\[(\d+)\]", terms)
        result |= (sum((x if name == "x" else crc) >> int(index) & 1 for name, index in names) & 1) << int(out)
    return result


class CrcTest(unittest.TestCase):
    def test_check_value(self):
        self.assertEqual(gen_crc.crc32c(b"123456789"), 0xE3069283)
        self.assertEqual(gen_crc.crc32c(b""), 0)

    def test_matrices_equal_the_steps(self):
        chosen = random.Random(1)
        for width in gen_crc.WIDTHS:
            text = gen_crc.matrix(width)
            joined = re.search(r"assign crc_out = \{([^}]+)\};", text).group(1)
            self.assertEqual([name.strip() for name in joined.split(",")], [f"out{out}" for out in range(31, -1, -1)])
            self.assertEqual(len(re.findall(r"wire out\d+ = ", text)), 32)
            for _ in range(50):
                crc, data = chosen.getrandbits(32), chosen.getrandbits(width)
                self.assertEqual(matrix_value(text, width, crc, data), gen_crc.advance(crc, data, width), f"{width} bits")

    def test_both_forms_are_built_from_xor_alone(self):
        """The fixed inputs of tests/sims/blocks/tb_blocks.sv show equality for this reason only."""
        for width in gen_crc.WIDTHS:
            body = gen_crc.matrix(width).split(");\n", 1)[1]
            statements = [" ".join(statement.split()) for statement in body.split(";")]
            term = r"(?:x|crc_in)\[\d+\]"
            head = rf"wire \[{width - 1}:0\] x = data \^ (?:\{{{width - 32}'d0, crc_in\}}|crc_in(?:\[{width - 1}:0\])?)"
            self.assertRegex(statements[0], rf"^{head}$")
            for statement in statements[1:33]:
                self.assertRegex(statement, rf"^wire out\d+ = {term}(?: \^ {term})*$")
            self.assertEqual((statements[33][:18], statements[34]), ("assign crc_out = {", "endmodule"))
            # The other form: the test below reads each step, a shift and the polynomial times one XOR.
            self.assertIn("  wire [31:0] s0 = crc_in;\n", gen_crc.reference(width))
            self.assertIn(f"  assign crc_out = s{width};\nendmodule", gen_crc.reference(width))

    def test_the_step_of_the_design_is_built_from_xor_alone(self):
        """The comparison cmd_dma_crc_bytes looks at single bits, and shows equality for this reason only."""
        text = re.sub(r"//.*", "", (ROOT / "rtl/cmd_dma_crc.sv").read_text(encoding="utf-8")).split(");\n", 1)[1]
        self.assertEqual(re.findall(r"[&|~+*/%<>!?-]|\bif\b|==|(?<![.\w])\w+\(", text), [])
        self.assertEqual(re.findall(r"\bcase \((\w+)\)", text), ["bytes"])
        self.assertEqual(text.count("bytes"), 1)
        constants = re.findall(r"= (\d+'[dh]\w+);", text)
        self.assertEqual(set(constants), {"32'd0"})

    def test_the_sides_of_the_comparison_on_single_bits(self):
        files = gen_crc.for_bytes()
        for name in ("crc_bytes_rtl", "crc_bytes_ref"):
            bits = re.search(r"wire \[95:0\] one = \{([^}]+)\};", files[f"{name}.v"]).group(1)
            self.assertEqual([int(place) for place in re.findall(r"place == 7'd(\d+)", bits)], list(range(95, -1, -1)))
        steps = re.findall(r"wire \[31:0\] s(\d+) = \{1'b0, s(\d+)\[31:1\]\} \^ \(\{32\{s(\d+)\[0\] \^ data\[(\d+)\]\}\} & 32'h82f63b78\);", files["crc_bytes_ref.v"])
        self.assertEqual([tuple(map(int, step)) for step in steps], [(k + 1, k, k, k) for k in range(64)])
        chosen = re.findall(r"bytes == 3'd(\d) \? s(\d+)", files["crc_bytes_ref.v"])
        self.assertEqual([(int(count), int(step)) for count, step in chosen], [(count, 8 * count) for count in range(1, 8)])
        self.assertIn(": s64;", files["crc_bytes_ref.v"])

    def test_reference_has_one_step_for_each_bit(self):
        for width in gen_crc.WIDTHS:
            steps = re.findall(r"wire \[31:0\] s(\d+) = \{1'b0, s(\d+)\[31:1\]\} \^ \(\{32\{s(\d+)\[0\] \^ data\[(\d+)\]\}\} & 32'h82f63b78\);",
                               gen_crc.reference(width))
            self.assertEqual([tuple(map(int, step)) for step in steps], [(k + 1, k, k, k) for k in range(width)])

    def test_write_then_check(self):
        with tempfile.TemporaryDirectory() as name:
            def run(*arguments):
                return subprocess.run([sys.executable, str(ROOT / "scripts/gen_crc.py"), "--width", "16", "--out", name, *arguments],
                                      capture_output=True, text=True).returncode
            self.assertEqual([run("--check"), run(), run("--check")], [1, 0, 0])
            path = Path(name) / "crc32c_x16.v"
            path.write_text(path.read_text().replace("x[3]", "x[4]", 1))
            self.assertEqual(run("--check"), 1)
            refused = subprocess.run([sys.executable, str(ROOT / "scripts/gen_crc.py"), "--width", "16"], capture_output=True, text=True)
            self.assertEqual(refused.returncode, 2)


if __name__ == "__main__":
    unittest.main()
