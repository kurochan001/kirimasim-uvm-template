# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/init.py: the classes of the files, the links, and when init stops.

tests/init_trial.py makes a whole project and runs its checks.
"""

import contextlib
import io
import subprocess
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "tools")]

import dv  # noqa: E402
import init  # noqa: E402
import local_ci  # noqa: E402
import project  # noqa: E402

TEMPLATE = "https://github.com/kurochan001/kirimasim-uvm-template"


class ClassesTest(unittest.TestCase):
    def setUp(self):
        self.classes = init.read_classes(ROOT)
        self.files = [path.relative_to(ROOT).as_posix() for path in local_ci.repository_files()]

    def test_every_file_has_one_class(self):
        for name in self.files:
            with self.subTest(file=name):
                self.assertEqual(len(init.classes_of(name, self.classes)), 1, "give it one line in init/files.toml")

    def test_every_entry_is_a_file(self):
        for label, entries in self.classes.items():
            for entry in entries:
                with self.subTest(entry=entry):
                    self.assertTrue(any(init.classes_of(name, {label: [entry]}) for name in self.files))
                    self.assertTrue(label == init.SHARED or not entry.endswith("/"), "only shared may name a directory")

    def test_a_line_of_a_file_goes_before_its_directory(self):
        classes = {init.EXAMPLE: ["docs/notes/a.sv"], init.SHARED: ["docs/notes/"]}
        self.assertEqual([init.classes_of(name, classes) for name in ("docs/notes/a.sv", "docs/notes/b.md", "docs/a.md")], [[init.EXAMPLE], [init.SHARED], []])
        self.assertEqual(init.classes_of("a", {init.EXAMPLE: ["a"], init.SHARED: ["a"]}), [init.EXAMPLE, init.SHARED])  # two lines are still a fault

    def test_bus_guides_stay_with_the_agents(self):
        for bus in ("ahb", "apb", "axi4"):
            for language in ("", ".ja"):
                for doc in ("usage", "contract", "PLAN"):
                    path = f"docs/{bus}-vip/{doc}{language}.md"
                    with self.subTest(file=path):
                        self.assertIn(path, self.files)
                        category = init.DEVELOPMENT if doc == "PLAN" else init.SHARED
                        self.assertEqual(init.classes_of(path, self.classes), [category])

    def test_the_rewritten_files(self):
        self.assertEqual(set(self.classes[init.REPLACED]), {*init.DOCUMENTS, init.BLOCKS, init.SIMULATIONS, init.SETTINGS})

    def test_no_shared_file_needs_one_that_is_removed(self):
        """Links are rewritten. A script or a testbench cannot be."""
        # every project has its own text of a specification, under the same name
        removed = [name for label in (init.EXAMPLE, init.DEVELOPMENT) for name in self.classes[label] if not name.startswith("vplan/spec.")]
        # these say what they do when the file is not there
        known = {"tools/local_ci.py": {"scripts/gen_crc.py", "tests/init_trial.py"}, "scripts/dv.py": {"scripts/init.py", "scripts/create.py"}}
        for name in self.files:
            if init.classes_of(name, self.classes) == [init.SHARED] and name.endswith((".py", ".sv", ".svh", ".yml", ".patch")) and not name.startswith("docs/notes/"):
                text = (ROOT / name).read_text(encoding="utf-8")
                with self.subTest(file=name):
                    self.assertLessEqual({file for file in removed if file in text}, known.get(name, set()))


class TextTest(unittest.TestCase):
    def test_links(self):
        removed, left = {"docs/dut/a.md", "rtl/a.sv", "docs/learn/README.md", "docs/guide/x y.md"}, {"docs/guide/b.md", "docs/dut/my.docx"}
        for text, expected, count in (
                ("[a](../dut/a.md) [b](b.md)", f"[a]({TEMPLATE}/blob/main/docs/dut/a.md) [b](b.md)", 1),
                ("[a](../dut/a.md#x-y) [c](#here)", f"[a]({TEMPLATE}/blob/main/docs/dut/a.md#x-y) [c](#here)", 1),
                ("[`a`](../../rtl/a.sv) and `[a](../../rtl/a.sv)`", f"[`a`]({TEMPLATE}/blob/main/rtl/a.sv) and `[a](../../rtl/a.sv)`", 1),
                ("[l](../learn) [l](../learn/) [d](../dut)", f"[l]({TEMPLATE}/tree/main/docs/learn) [l]({TEMPLATE}/tree/main/docs/learn) [d](../dut)", 2),
                ("[x](x%20y.md)", f"[x]({TEMPLATE}/blob/main/docs/guide/x%20y.md)", 1),
                ("[w](https://example.com/rtl/a.sv)", "[w](https://example.com/rtl/a.sv)", 0),
                ("```md\n[a](../dut/a.md)\n```\n[a](../dut/a.md)\n", f"```md\n[a](../dut/a.md)\n```\n[a]({TEMPLATE}/blob/main/docs/dut/a.md)\n", 1)):
            with self.subTest(text=text):
                self.assertEqual(init.relink(text, "docs/guide/b.md", removed, left, TEMPLATE), (expected, count))

    def test_no_picture_is_lost(self):
        """GitHub shows a page for the address that a link gets, and no picture."""
        for name, (text, _) in init.make_plan(ROOT, "toy", None).relinked.items():
            self.assertNotRegex(text, r"!\[[^\]]*\]\(" + TEMPLATE, name)

    def test_one_repository_has_many_addresses(self):
        for other in (TEMPLATE + ".git", TEMPLATE + "/", "http://github.com/kurochan001/kirimasim-uvm-template", "git@github.com:kurochan001/kirimasim-uvm-template.git\n",
                      "ssh://git@github.com/kurochan001/kirimasim-uvm-template", "ssh://git@ssh.github.com:443/kurochan001/kirimasim-uvm-template.git",
                      "https://name:token@github.com/Kurochan001/Kirimasim-UVM-Template.git", "github.com:kurochan001/kirimasim-uvm-template"):
            self.assertTrue(init.same_repository(other, TEMPLATE), other)
        for other in ("https://github.com/someone/kirimasim-uvm-template", "git@github.com:kurochan001/kirimasim-uvm-tests.git", "https://example.com/kurochan001/kirimasim-uvm-template", "/srv/git/a.git", ""):
            self.assertFalse(init.same_repository(other, TEMPLATE), other)

    def test_the_settings_of_a_project(self):
        for line, header in ((None, ()), ('Copyright 2026 "Example" Corp. 例', ('Copyright 2026 "Example" Corp. 例',))):
            settings = project.read(init.settings_of_a_project("my_block", line, TEMPLATE))
            self.assertEqual((settings.name, settings.is_template, settings.header, settings.repository), ("my_block", False, header, TEMPLATE))
            self.assertEqual([name for name, on in settings.checks.items() if on], ["licence_lines"] if line else [])

    def test_the_block_list(self):
        text = init.blocks_of_a_project((ROOT / init.BLOCKS).read_text(encoding="utf-8"))
        self.assertEqual([block["name"] for block in tomllib.loads(text)["block"]], ["sync_fifo"])
        self.assertEqual(set(tomllib.loads(text)), {"schema", "block"})  # the pairs of modules are those of the example
        self.assertIn("# same_as ", text)
        with self.assertRaisesRegex(init.InitError, "no block sync_fifo"):
            init.blocks_of_a_project("[[block]]\nname = \"a\"\n")

    def test_a_project_has_what_its_targets_need(self):
        plan = init.make_plan(ROOT, "toy", None)
        removed = {name for files in plan.removed.values() for name in files}
        targets = tomllib.loads(plan.written[init.BLOCKS].decode("utf-8"))
        needed = {name for block in targets["block"] for name in block["sources"]} | {pair["script"][0] for pair in targets.get("equivalence", [])}
        self.assertEqual({name for name in needed if name in removed or not (ROOT / name).is_file()}, set())

    def test_the_list_of_the_testbenches(self):
        text = init.simulations_of_a_project((ROOT / init.SIMULATIONS).read_text(encoding="utf-8"))
        self.assertEqual(tomllib.loads(text), {"schema": "kirimasim-uvm-template.sim/1"})
        self.assertIn("REFERENCE.md", text)

    def test_a_word_without_a_value(self):
        self.assertEqual(init.fill("{{a}} and {{a}}", {"a": "b"}), "b and b")
        with self.assertRaisesRegex(init.InitError, "no value for other"):
            init.fill("{{other}}", {"a": "b"})


class StopTest(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name).resolve()
        self.git("init", "-q")
        (self.root / "a").write_text("a")
        self.git("add", "a")
        self.git("-c", "user.name=T", "-c", "user.email=noreply@example.com", "commit", "-q", "-m", "A")

    def git(self, *arguments):
        subprocess.run(["git", "-C", str(self.root), *arguments], check=True, capture_output=True)

    def test_what_stands_in_the_way(self):
        self.assertEqual(init.obstacles(self.root, TEMPLATE, ["b"]), [])
        self.git("remote", "add", "origin", "git@github.com:someone/my_block.git")
        self.git("remote", "add", "upstream", TEMPLATE)
        self.assertEqual(init.obstacles(self.root, TEMPLATE, ["b"]), [])
        self.git("remote", "set-url", "origin", "git@github.com:kurochan001/kirimasim-uvm-template.git")
        (self.root / "b").write_text("b")
        found = init.obstacles(self.root, TEMPLATE, ["b"])
        self.assertEqual(len(found), 3)
        for text, word in zip(found, ("not committed", "origin is", "b is there already")):
            self.assertIn(word, text)

    def test_a_directory_without_git(self):
        with tempfile.TemporaryDirectory() as work, self.assertRaisesRegex(init.InitError, "git status"):
            init.obstacles(Path(work), TEMPLATE, [])

    def test_the_names(self):
        for arguments in (["--name", "My-Block"], ["--name", "../x"], ["--name", "1a"], [], ["--name", "a", "--copyright", "two\nlines"], ["--name", "a", "--copyright", " "]):
            with self.subTest(arguments=arguments), contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit) as stopped:
                dv.main(["init", *arguments])
            self.assertEqual(stopped.exception.code, 2)


if __name__ == "__main__":
    unittest.main()
