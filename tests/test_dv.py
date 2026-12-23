# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/dv.py and scripts/toolchain.py, with a small archive in place of the UVM release."""

import contextlib
import io
import os
import stat
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import dv  # noqa: E402
import toolchain  # noqa: E402


class FetchUvmTest(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name).resolve()
        release = self.root / "made" / "release"
        (release / "src").mkdir(parents=True)
        (release / "src" / "uvm_pkg.sv").write_text("package uvm_pkg; endpackage\n", encoding="utf-8")
        self.archive = self.root / "given.tar.gz"
        with tarfile.open(self.archive, "w:gz") as tar:
            tar.add(release, "release")
        self.entry = {"version": "1.2", "needed_from": "M0", "page": "https://example.invalid/",
                      "archive": "https://example.invalid/a.gz", "archive_root": "release",
                      "archive_sha256": toolchain.sha256_file(self.archive), "tree_sha256": toolchain.sha256_tree(release)}
        self.target = self.root / "third_party" / "uvm" / "1.2"
        for patch in (mock.patch.object(toolchain, "ROOT", self.root),
                      mock.patch.object(toolchain, "load_lock", lambda: {"uvm": self.entry})):
            patch.start()
            self.addCleanup(patch.stop)

    def fetch(self, archive=None):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            code = dv.fetch_uvm(archive)
        return code, out.getvalue()

    def test_given_archive(self):
        self.assertEqual(self.fetch(self.archive)[0], 0)
        self.assertTrue((self.target / "src" / "uvm_pkg.sv").is_file())
        self.assertIn("already", self.fetch()[1])
        self.assertEqual([path.name for path in self.target.parent.iterdir()], ["1.2"])

    def test_download_is_checked_and_kept(self):
        with mock.patch("urllib.request.urlopen", side_effect=lambda url, timeout: open(self.archive, "rb")) as get:
            self.assertEqual(self.fetch()[0], 0)
        self.assertEqual(get.call_count, 1)
        self.assertTrue((self.target.parent / "uvm-1.2.tar.gz").is_file())

    def test_wrong_archive(self):
        wrong = self.root / "wrong.tar.gz"
        wrong.write_bytes(b"not the release")
        with self.assertRaisesRegex(toolchain.ToolError, "SHA-256"):
            self.fetch(wrong)
        with mock.patch("urllib.request.urlopen", side_effect=lambda url, timeout: open(wrong, "rb")):
            with self.assertRaisesRegex(toolchain.ToolError, "SHA-256"):
                self.fetch()
        self.assertEqual(list(self.target.parent.iterdir()), [])

    def test_download_that_fails(self):
        with mock.patch("urllib.request.urlopen", side_effect=OSError("no route")):
            with self.assertRaisesRegex(toolchain.ToolError, "--archive"):
                self.fetch()

    def test_a_file_of_the_finder_is_no_change(self):
        self.fetch(self.archive)
        (self.target / ".DS_Store").write_bytes(b"x")
        self.assertIn("already", self.fetch()[1])
        (self.target / "src" / "added.sv").write_text("", encoding="utf-8")
        with self.assertRaisesRegex(toolchain.ToolError, "differs"):
            self.fetch()

    def test_changed_library_is_kept_and_reported(self):
        self.fetch(self.archive)
        source = self.target / "src" / "uvm_pkg.sv"
        source.write_text("edited\n", encoding="utf-8")
        with self.assertRaisesRegex(toolchain.ToolError, "differs"):
            self.fetch(self.archive)
        self.assertEqual(source.read_text(encoding="utf-8"), "edited\n")
        with mock.patch.dict(os.environ):
            os.environ.pop("UVM_HOME", None)
            self.assertEqual(dv.check_uvm({"uvm": self.entry}).state, dv.DIFFERS)
        for named, wanted in (("/nowhere", "UVM_HOME names /nowhere"), ("", "run dv.py fetch-uvm")):
            with mock.patch.dict(os.environ, {"UVM_HOME": named}):
                self.assertIn(wanted, toolchain.no_uvm())


class DoctorTest(unittest.TestCase):
    ENTRY = {"version": "0.6.2", "commit": "e5be7a7c9d8d8797bce6", "needed_from": "M0"}

    def kirimasim(self, line):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        fake = Path(work.name, "kirimasim")
        fake.write_text(f"#!/bin/sh\necho '{line}'\n", encoding="utf-8")
        fake.chmod(fake.stat().st_mode | stat.S_IXUSR)
        with mock.patch.dict(os.environ, {"KIRIMASIM": str(fake)}):
            return dv.check_kirimasim(self.ENTRY)

    def test_kirimasim(self):
        self.assertEqual(self.kirimasim("kirimasim 0.6.2 (commit e5be7a7c9d8d), built with X").state, dv.OK)
        for line in ("kirimasim 0.7.0 (commit e5be7a7c9d8d), built with X", "kirimasim 0.6.2 (commit 0123456789ab)", "other"):
            self.assertEqual(self.kirimasim(line).state, dv.DIFFERS, line)
        with mock.patch.dict(os.environ, {"KIRIMASIM": "/nowhere/kirimasim"}):
            self.assertEqual(dv.check_kirimasim(self.ENTRY).state, dv.MISSING)

    def test_python(self):
        entry = {"version": "3.12", "minimum": "3.11"}
        self.assertEqual([dv.check_python(entry, running).state for running in ((3, 9), (3, 11), (3, 12), (3, 14))],
                         [dv.DIFFERS, dv.OK, dv.OK, dv.OK])

    def test_a_tool_of_a_later_milestone_may_be_missing(self):
        with mock.patch.dict(os.environ):
            os.environ.pop("KIRIMA_TOOLS", None)
            self.assertEqual(dv.check_repository("kirimasim-regress", {"commit": "0" * 40, "needed_from": "M4"}).state, dv.LATER)
            self.assertIn("set KIRIMA_TOOLS", dv.check_repository("kirimasim-regress", {"commit": "0" * 40, "needed_from": "M4"}).found)
            os.environ["KIRIMA_TOOLS"] = "/nowhere"
            self.assertIn("not in KIRIMA_TOOLS", dv.check_repository("kirimasim-regress", {"commit": "0" * 40, "needed_from": "M4"}).found)
        found = dv.check_package("no-such-package", {"version": "1", "needed_from": "M9"})
        self.assertEqual((found.state, "requirements.txt" in found.found), (dv.LATER, True))
        self.assertEqual(dv.check_package("no-such-package", {"version": "1", "needed_from": "M1b"}).state, dv.MISSING)

    def test_the_lock_file_is_complete(self):
        lock = toolchain.load_lock()
        for name, entry in lock.items():
            self.assertIn("needed_from", entry, name)
            self.assertTrue("version" in entry or "commit" in entry, name)
        self.assertRegex(lock["uvm"]["archive_sha256"], r"^[0-9a-f]{64}$")


if __name__ == "__main__":
    unittest.main()
