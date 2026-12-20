# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/project.py, and of the checks of tools/local_ci.py that project.toml steers."""

import contextlib
import dataclasses
import io
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "tools")]

import gen_regs  # noqa: E402
import local_ci  # noqa: E402
import project  # noqa: E402

TEXT = """
schema = "kirimasim-uvm-template.project/1"
name = "toy"
role = "project"
authors = "toy"
[template]
repository = "https://example.com/template"
[licence]
header = ["Copyright 2026 Example Corp."]
[checks]
licence_lines = true
office_names = false
noreply_address = false
commit_messages = false
language_pairs = false
no_bold = false
"""
TOY = project.read(TEXT)
STRICT = dataclasses.replace(TOY, role=project.TEMPLATE, header=project.TEMPLATE_HEADER, checks=dict.fromkeys(project.CHECKS, True))


class ReadTest(unittest.TestCase):
    def test_the_file_of_this_repository(self):
        self.assertIn(project.load().role, (project.TEMPLATE, project.PROJECT))

    def test_a_good_file(self):
        self.assertEqual((TOY.name, TOY.is_template, TOY.header, TOY.checks["no_bold"]), ("toy", False, ("Copyright 2026 Example Corp.",), False))

    def test_nothing_falls_back_in_silence(self):
        for old, new, message in (("project/1", "project/2", "the schema is"), ('role = "project"', 'role = "other"', "role is 'other'"), ('name = "toy"\n', "", "name is missing"),
                                  ('name = "toy"', 'name = " "', "must not be empty"), ('name = "toy"', 'name = "toy"\ncolour = 1', "colour is not known"), ("no_bold = false", "", "no_bold is missing"),
                                  ("no_bold = false", "no_bold = 0", "no_bold is not a bool"), ("no_bold = false", "no_bold = false\nverdict = false", "verdict is not known"),
                                  ('["Copyright 2026 Example Corp."]', "[]", "needs a header"), ('["Copyright 2026 Example Corp."]', '["a\\nb"]', "list of lines"), ('["Copyright 2026 Example Corp."]', '"a"', "header is not a list"),
                                  ('role = "project"', 'role = "template"', "run dv.py init"), ("[checks]", "[checks", "cannot be read")):
            self.assertEqual(TEXT.count(old), 1, old)
            with self.subTest(new=new, message=message), self.assertRaisesRegex(project.ProjectError, message):
                project.read(TEXT.replace(old, new))
        with self.assertRaisesRegex(project.ProjectError, "there is no project.toml"):
            project.load(Path("no such file"))

    def test_a_wrong_file_fails_every_check(self):
        with mock.patch.object(project, "load", side_effect=project.ProjectError("broken")), contextlib.redirect_stdout(io.StringIO()) as said:
            self.assertEqual(local_ci.main(["--only", "assess"]), 1)
        self.assertEqual(said.getvalue(), "FAIL  broken\n")


class GeneratedLinesTest(unittest.TestCase):
    def test_the_header_of_the_project_stands_in_a_generated_file(self):
        block = gen_regs.read_description("""
schema = "kirimasim-uvm-template.regs/1"
[block]
name = "toy_regs"
address_width = 8
[outputs]
rtl = "a.sv"
uvm = "b.sv"
header = "c.h"
document = "d.md"
document_ja = "d.ja.md"
[[register]]
name = "CTRL"
offset = 0x0
field = [{ name = "GO", bits = "0", access = "RW", reset = 0, text = "Starts.", text_ja = "始める。" }]
""")
        for header, first in (((), "// Generated from toy.toml"), (TOY.header, "// Copyright 2026 Example Corp.")):
            with mock.patch.object(project, "load", return_value=dataclasses.replace(TOY, header=header)):
                files = gen_regs.generate(block, "toy.toml")
            for name in ("a.sv", "b.sv", "c.h"):
                self.assertTrue(files[name].startswith(first), name)


class ChecksTest(unittest.TestCase):
    """What an ordinary project writes: refused in the template, accepted with the settings of a project."""

    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name).resolve()

    def outcome(self, settings, check, *files):
        with mock.patch.object(project, "load", return_value=settings), mock.patch.object(local_ci, "ROOT", self.root), \
                mock.patch.object(local_ci, "repository_files", return_value=list(files)):
            return check(self.root)

    def test_the_licence_lines(self):
        own, kept, other = (self.root / name for name in ("own.sv", "kept.sv", "other.sv"))
        own.write_text("// Copyright 2026 Example Corp.\nmodule own; endmodule\n")
        kept.write_text("".join(f"// {line}\n" for line in project.TEMPLATE_HEADER))
        other.write_text("module other; endmodule\n")
        self.assertEqual(self.outcome(STRICT, local_ci.licence, own, kept).output.split(":")[0], "own.sv")
        self.assertEqual(self.outcome(TOY, local_ci.licence, own, kept).state, local_ci.PASS)
        self.assertEqual(self.outcome(TOY, local_ci.licence, other).state, local_ci.FAIL)
        off = dataclasses.replace(TOY, checks={**TOY.checks, "licence_lines": False})
        self.assertEqual(self.outcome(off, local_ci.licence, other).state, local_ci.OFF)

    def test_a_path_of_one_machine_is_never_accepted(self):
        path = self.root / "a.md"
        path.write_text("/".join(("", "home", "someone", "x")))
        self.assertEqual([self.outcome(settings, local_ci.content, path).state for settings in (STRICT, TOY)], [local_ci.FAIL] * 2)

    def test_nothing_to_check(self):
        self.assertEqual([self.outcome(settings, local_ci.item_table).state for settings in (STRICT, TOY)], [local_ci.FAIL, local_ci.NONE])

    def test_what_a_script_says(self):
        for code, states in ((0, [local_ci.PASS] * 2), (1, [local_ci.FAIL] * 2), (3, [local_ci.NOT_RUN] * 2), (4, [local_ci.FAIL, local_ci.NONE])):
            (self.root / "a.py").write_text(f"import sys\nprint('nothing to check: toys')\nprint('more')\nsys.exit({code})\n")
            found = [self.outcome(settings, lambda _: local_ci._command(["a.py"])) for settings in (STRICT, TOY)]
            self.assertEqual([outcome.state for outcome in found], states)
            self.assertEqual({outcome.notes for outcome in found}, {("nothing to check: toys",)})

    def test_parts_together(self):
        for states, expected in ((("pass", "none"), "pass"), (("none", "none"), "none"), (("pass", "not run", "none"), "not run"), (("not run", "FAIL"), "FAIL")):
            self.assertEqual(local_ci._together([local_ci.Outcome(state, "", (state,)) for state in states]), local_ci.Outcome(expected, "\n" * (len(states) - 1), states))

    def test_the_rules_for_commits(self):
        mail, message = ("name@example.com",) * 2, "x" * 80 + "\n\nCo-Authored-By: A <a@example.com>\n"
        self.assertEqual([len(local_ci.commit_problems("c", mail, message, address, text)) for address, text in ((True, True), (False, True), (True, False), (False, False))], [3, 2, 1, 0])
        self.assertEqual(self.outcome(TOY, local_ci.commits).state, local_ci.OFF)


if __name__ == "__main__":
    unittest.main()
