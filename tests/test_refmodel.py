# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Builds and runs the C++ unit tests of the reference model (tb/refmodel/test_model.cpp)."""

import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

MODEL = Path(__file__).resolve().parent.parent / "tb" / "refmodel"


class ReferenceModelTest(unittest.TestCase):
    def test_model(self):
        compiler = shutil.which(os.environ.get("CXX", "c++"))
        if compiler is None:
            self.skipTest("no C++ compiler: set CXX, or install one named c++")
        with tempfile.TemporaryDirectory() as name:
            program = Path(name) / "test_model"
            command = [compiler, "-std=c++17", "-O1", "-Wall", "-Wextra", "-Werror", "-o", str(program),
                       str(MODEL / "test_model.cpp"), str(MODEL / "cmd_dma_model.cpp")]
            built = subprocess.run(command, capture_output=True, text=True)
            self.assertEqual(built.returncode, 0, built.stderr)
            done = subprocess.run([str(program)], capture_output=True, text=True, timeout=60)
        self.assertEqual(done.returncode, 0, done.stdout)
        found = re.fullmatch(r"CHECKS (\d+) FAILURES 0\n", done.stdout)
        self.assertTrue(found and int(found[1]) > 300, done.stdout)


if __name__ == "__main__":
    unittest.main()
