# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The block list of docs/strategy/blocks.toml is complete and agrees with itself."""

import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


class BlocksTest(unittest.TestCase):
    def test_the_block_list(self):
        data = tomllib.loads((ROOT / "docs/strategy/blocks.toml").read_text(encoding="utf-8"))
        self.assertEqual(data["schema"], "kirimasim-uvm-template.blocks/1")
        names = [block["name"] for block in data["block"]]
        self.assertEqual(len(names), len(set(names)))
        for block in data["block"]:
            with self.subTest(block=block["name"]):
                self.assertLessEqual(set(block), {"name", "top", "sources", "clock", "reset", "same_as"})
                self.assertTrue(block["top"] and block["sources"])
                self.assertEqual("clock" in block, "reset" in block)
                self.assertTrue(all(path.startswith("rtl/") and path.endswith((".sv", ".v")) for path in block["sources"]))
                if "same_as" in block:
                    self.assertIn(block["same_as"], names)


if __name__ == "__main__":
    unittest.main()
