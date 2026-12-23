# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The block list of docs/strategy/blocks.toml is complete and agrees with itself."""

import sys
import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import assess  # noqa: E402


class BlocksTest(unittest.TestCase):
    def test_the_block_list(self):
        data = tomllib.loads((ROOT / "docs/strategy/blocks.toml").read_text(encoding="utf-8"))
        self.assertEqual(data["schema"], "kirimasim-uvm-template.blocks/1")
        names = [block["name"] for block in data["block"]]
        self.assertEqual(len(names), len(set(names)))
        for block in data["block"]:
            with self.subTest(block=block["name"]):
                self.assertLessEqual(set(block), assess.BLOCK_KEYS)
                self.assertTrue(block["top"] and block["sources"])
                self.assertTrue(all(path.startswith("rtl/") and path.endswith((".sv", ".v")) for path in block["sources"]))
                if "reset" in block:
                    self.assertIn("clock", block)
                else:  # a clock without a reset is there for the properties alone, so nothing may keep a value
                    text = "".join((ROOT / path).read_text(encoding="utf-8") for path in block["sources"])
                    self.assertNotRegex(text, r"\balways(_ff|_latch)?\b")
                if "formal_wrapper" in block:
                    self.assertTrue((ROOT / block["formal_wrapper"]).is_file())
                if "same_as" in block:
                    self.assertIn(block["same_as"], names)


if __name__ == "__main__":
    unittest.main()
