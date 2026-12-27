# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Check the arguments that reach dv.py through GNU Make, without a simulator."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STUB = """\
import json, sys
with open("args.json", "x") as record:
    json.dump(sys.argv[1:], record)
sys.exit(1 if "t_fail" in sys.argv else 0)
"""


class MakefileTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        for name in ("make", "gmake"):
            if shutil.which(name) and "GNU Make" in subprocess.run([name, "--version"], capture_output=True, text=True).stdout:
                cls.program = name
                return
        raise unittest.SkipTest("GNU Make is not installed")

    def make(self, *args, success=True):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            shutil.copyfile(ROOT / "Makefile", root / "Makefile")
            (root / "scripts").mkdir()
            (root / "scripts/dv.py").write_text(STUB, encoding="utf-8")
            done = subprocess.run([self.program, f"PYTHON={sys.executable}", *args], cwd=root, env={"PATH": os.environ["PATH"]},
                                  capture_output=True, text=True, timeout=15)
            self.assertEqual(done.returncode == 0, success, done.stdout + done.stderr)
            if args in ((), ("help",)):
                self.assertIn("make run", done.stdout)
            record = root / "args.json"
            return json.loads(record.read_text()) if record.exists() else None

    def test_help_does_not_start_python(self):
        self.assertIsNone(self.make())
        self.assertIsNone(self.make("help"))

    def test_run_and_sim_leave_defaults_to_dv(self):
        for target in ("run", "sim"):
            self.assertEqual(self.make(target, "TEST=t_read", "WAVES=0", "COV=0"), ["sim", "--test", "t_read"])

    def test_sim_options_and_output_path(self):
        out = "work/run one's results"
        args = self.make("run", "TEST=t_read", "SEED=7", "WAVES=1", "COV=1", f"OUT={out}")
        self.assertEqual(args, ["sim", "--test", "t_read", "--seed", "7", "--waves", "--cov", "--out", out])

    def test_build_and_regress(self):
        self.assertEqual(self.make("build"), ["build"])
        args = self.make("sim", "TEST=t_read", "BUILD=core", "FILE=tb/custom.toml", "TIMEOUT=90")
        self.assertEqual(args, ["sim", "--test", "t_read", "--build", "core", "--file", "tb/custom.toml", "--timeout", "90"])
        self.assertEqual(self.make("build", "BUILD=core", "COV=1"), ["build", "--name", "core", "--cov"])
        self.assertEqual(self.make("regress"), ["regress", "--tag", "smoke", "--out", "work/regress/smoke"])
        for tag in ("TAG=smoke", "LIST=smoke"):
            args = self.make("regress", tag, "JOBS=3", "OUT=work/out")
            self.assertEqual(args, ["regress", "--tag", "smoke", "--jobs", "3", "--out", "work/out"])
        args = self.make("regress", "TAG=functional", "MASTER_SEED=79", "EVIDENCE=1", "FORMAL=1", "WAVE_RERUN=1")
        self.assertEqual(args, ["regress", "--tag", "functional", "--out", "work/regress/functional",
                                "--master-seed", "79", "--evidence", "--formal", "--wave-rerun"])

    def test_uvm_choice(self):
        for command in ("doctor", "fetch-uvm", "build", "run", "sim", "regress"):
            args = ["TEST=t_a"] if command in ("run", "sim") else []
            self.assertEqual(self.make(command, *args, "UVM=kirima-fix")[-2:], ["--uvm", "kirima-fix"])

    def test_setup_and_reports(self):
        self.assertEqual(self.make("doctor"), ["doctor"])
        self.assertEqual(self.make("fetch-uvm", "ARCHIVE=a.gz"), ["fetch-uvm", "--archive", "a.gz"])
        self.assertEqual(self.make("cov-report", "DIR=run", "FILE=tests/sims/sync.toml"), ["cov-report", "run", "--file", "tests/sims/sync.toml"])
        self.assertEqual(self.make("perf", "DIR=run", "COMMANDS=5"), ["perf", "run", "--commands", "5"])
        self.assertEqual(self.make("cov-report", "DIR=run", "OUT=cov"), ["cov-report", "run", "--out", "cov"])

    def test_random_sync_is_opt_in(self):
        self.assertEqual(self.make("run", "TEST=t_sync", "SEED=0", "SYNC_RANDOM=1", "UVM=kirima"),
                         ["sim", "--test", "t_sync", "--seed", "0", "--uvm", "kirima", "--sync-random"])
        self.assertEqual(self.make("regress", "SYNC_RANDOM=1", "MASTER_SEED=42")[-3:], ["--master-seed", "42", "--sync-random"])
        self.assertIsNone(self.make("run", "TEST=t_sync", "SYNC_RANDOM=2", success=False))

    def test_bad_input_and_failed_command(self):
        self.assertIsNone(self.make("run", success=False))
        self.assertIsNone(self.make("run", "TEST=t_read", "WAVES=bad", success=False))
        self.assertIsNone(self.make("regress", "TAG=smoke", "LIST=other", success=False))
        self.assertEqual(self.make("run", "TEST=t_fail", success=False), ["sim", "--test", "t_fail"])
