# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of tools/check_docs.py and tools/local_ci.py."""

import contextlib
import fnmatch
import io
import json
import re
import sys
import tempfile
import tomllib
import unittest
import zipfile
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "scripts")]

import check_docs  # noqa: E402
import local_ci  # noqa: E402
import project  # noqa: E402


class WorkingDirectory(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name).resolve()

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path


class DocumentTest(WorkingDirectory):
    def problems(self, **texts):
        paths = [self.write(name.replace("_ja", ".ja") + ".md", text) for name, text in texts.items()]
        return check_docs.check_static(paths, self.root)

    def test_good_pair(self):
        self.assertEqual(self.problems(
            A="# A b\n[x](#a-b) [y](A.ja.md#日本語の-見出し)\n```text\n# not a heading **x** [z](no.md)\n```\n`**x**` [w](https://example.com/#q)\n",
            A_ja="# 日本語の 見出し\n"), [])

    def test_missing_partner_and_headings(self):
        self.assertIn("there is no A.ja.md", self.problems(A="# A\n")[0])
        self.assertIn("there is no B.md", self.problems(B_ja="# B\n")[0])
        self.assertIn("headings", self.problems(C="# C\n## D\n", C_ja="# C\n")[0])

    def test_broken_links(self):
        found = self.problems(A="# A\n[x](no.md) [y](#no) [z](GLOSSARY.md#no) [o](../../etc)\n", A_ja="# A\n",
                              GLOSSARY="# G\n## UVM\n", GLOSSARY_ja="# G\n## UVM\n")
        self.assertEqual(len(found), 4)
        self.assertIn("no file", found[0])
        self.assertIn("no heading", found[1])
        self.assertIn("no glossary entry", found[2])
        self.assertIn("no file", found[3])

    def test_bold(self):
        self.assertIn("bold", self.problems(A="# A\nsome **bold** text\n", A_ja="# A\n")[0])

    def test_the_rules_that_a_project_may_switch_off(self):
        path = self.write("A.md", "# A\nsome **bold** text, and [no file](b.md)\n")
        for pairs, plain, words in ((True, True, ["there is no A.ja.md", "bold", "no file"]), (False, True, ["bold", "no file"]), (False, False, ["no file"])):
            found = check_docs.check_static([path], self.root, pairs, plain)
            self.assertEqual(len(found), len(words))
            self.assertTrue(all(word in line for word, line in zip(words, found)), found)

    def test_slugs(self):
        for heading, anchor in (("7.7 Sequences and tests", "77-sequences-and-tests"), ("`dv.py` (entry)", "dvpy-entry"),
                                ("The [plan](x.md), again", "the-plan-again"), ("用語集（その1）", "用語集その1")):
            self.assertEqual(check_docs.slug(heading), anchor)
        self.assertEqual(check_docs.anchors("# A\n# A\n"), {"a", "a-1"})

    def test_versions(self):
        path = self.write("A.md", "Checked with: kirimasim 0.6.1, UVM 2020.3.2.\n")
        found = check_docs.stale([path], self.root, {"kirimasim": "0.6.2", "uvm": "2020.3.2"})
        self.assertEqual(len(found), 1)
        self.assertIn("kirimasim 0.6.1", found[0])
        path = self.write("B.md", "Checked with: one 1cecfc1, two 5cca453, three 5cc.\n")
        commits = {"one": "1cecfc1441c5ddbf17314d57e6d51d0dad388bf1", "two": "1cecfc1441c5ddbf17314d57e6d51d0dad388bf1", "three": "5cca4536bf33f9ae9902353e4c453a467b581f0f"}
        self.assertEqual([line.split(",")[0] for line in check_docs.stale([path], self.root, commits)],
                         ["B.md: checked with two 5cca453", "B.md: checked with three 5cc"])

    def test_marked_blocks(self):
        path = self.write("A.md", "<!-- run: kirimasim uvm -->\n```sh\n# note\npython3 a.py \\\n  --x 'b c'\n```\n"
                                  "<!-- run -->\n```sh\npython3 a.py | tee log\n```\n<!-- run -->\ntext\n")
        blocks, problems = check_docs.run_blocks(path, self.root)
        self.assertEqual(blocks[0].needs, ("kirimasim", "uvm"))
        self.assertEqual(blocks[0].commands, (("python3", "a.py", "--x", "b c"),))
        self.assertEqual(len(problems), 2)

    def test_run(self):
        self.write("good.py", "")
        self.write("bad.py", "raise SystemExit('broken')\n")
        path = self.write("A.md", "<!-- run -->\n```sh\npython3 good.py\n```\n<!-- run -->\n```sh\npython3 bad.py\n```\n"
                                  "<!-- run: kirimasim -->\n```sh\npython3 good.py\n```\n")
        with mock.patch.object(check_docs, "present_tools", return_value=set()), contextlib.redirect_stdout(io.StringIO()):
            problems, not_run = check_docs.run_documents([path], self.root)
        self.assertEqual(len(problems), 1)
        self.assertIn("broken", problems[0])
        self.assertEqual(len(not_run), 1)

    def test_a_block_about_the_example(self):
        self.write("bad.py", "raise SystemExit('broken')\n")
        path = self.write("A.md", "<!-- run: example -->\n```sh\npython3 bad.py\n```\n")
        for tools, problems, said in (({"example"}, 1, ""), (set(), 0, "nothing to check: A.md:1 is about the example of the template\n")):
            with mock.patch.object(check_docs, "present_tools", return_value=tools), contextlib.redirect_stdout(io.StringIO()) as out:
                found = check_docs.run_documents([path], self.root)
            self.assertEqual((len(found[0]), found[1], out.getvalue()), (problems, [], said))


class LocalCiTest(WorkingDirectory):
    def test_licence_lines(self):
        good = "".join(f"// {line}\n" for line in project.TEMPLATE_HEADER)
        files = [self.write("a.sv", good), self.write("b.sv", "module b;\n"), self.write("c.py", good), self.write("d.md", "x\n")]
        found = local_ci.licence_problems(files, self.root)
        self.assertEqual([line.split(":")[0] for line in found], ["b.sv", "c.py"])

    def test_machine_paths(self):
        home = "/".join(("", "Users", "someone", "x"))
        files = [self.write("a.md", f"ok\nsee {home}\n"), self.write("b.md", "see /usr/bin and docs/home/x\n")]
        self.assertEqual(local_ci.content_problems(files, self.root), ["a.md:2: a path of one machine"])

    def test_commits(self):
        good = ("noreply@example.com", "1+name@users.noreply.github.com")
        self.assertEqual(local_ci.commit_problems("c", good, "Add a thing\n\nAssisted-by: X:y\n"), [])
        self.assertEqual(len(local_ci.commit_problems("c", ("name@example.com", good[0]), "Add a thing\n")), 1)
        self.assertEqual(len(local_ci.commit_problems("c", good, "x" * 73)), 1)
        for trailer in ("Co-Authored-By: A <a@example.com>", "Signed-off-by: A <a@example.com>"):
            self.assertEqual(len(local_ci.commit_problems("c", good, f"Add a thing\n\n{trailer}\n")), 1)


class WorkflowTest(unittest.TestCase):
    """GitHub does not start a workflow that is not YAML, and no tool here reads YAML."""

    # A value without quotes: GitHub reads ": " inside it as another key.
    PLAIN = re.compile(r"^\s*(?:- )?[\w-]+: (?![\"'|>\[{&*])(.*?)(?:\s+#.*)?$")

    def faults(self, text):
        found = (self.PLAIN.match(line) for line in text.splitlines())
        return [match[1] for match in found if match and (": " in match[1] or match[1].endswith(":"))]

    def test_a_colon_in_a_plain_value_is_found(self):
        self.assertEqual(self.faults("      - run: pip install --only-binary :all: -r a.txt\n"),
                         ["pip install --only-binary :all: -r a.txt"])
        self.assertEqual(self.faults("run: |\n  pip install --only-binary :all: -r a.txt\n"
                                     "uses: a/b@c # v1: text\nname: 'a: b'\nbranches: [main]\n"), [])

    def test_the_workflows(self):
        workflows = sorted((ROOT / ".github").glob("*/**/*.y*ml"))
        self.assertTrue(workflows)
        for path in workflows:
            self.assertEqual(self.faults(path.read_text(encoding="utf-8")), [], path.name)

    def test_the_release_of_kirimasim(self):
        pin = json.loads((ROOT / "tools.lock.json").read_text(encoding="utf-8"))["tools"]["kirimasim"]
        self.assertEqual(pin["tag"], "v" + pin["version"])
        self.assertEqual(set(pin["archives"]), {"linux-x86_64", "macos-arm64"})
        self.assertRegex(pin["commit"], r"^[0-9a-f]{40}$")
        for platform, archive in pin["archives"].items():
            self.assertEqual(archive["file"], f"kirimasim-{pin['version']}-{platform}.tar.gz")
            self.assertRegex(archive["sha256"], r"^[0-9a-f]{64}$")
        for name in ("ci.yml", "formal.yml", "nightly.yml"):
            with self.subTest(workflow=name):
                path = ROOT / ".github/workflows" / name
                if not project.load().is_template and not path.is_file():
                    continue
                text = path.read_text(encoding="utf-8")
                setup = re.findall(r"uses: kurochan001/kirimasim/setup@(\S+)\s+with:\s+version: (\S+)", text)
                self.assertEqual(setup, [(pin["tag"], pin["version"])])
                if name != "formal.yml":
                    # The coverage merger comes from the source checkout, not the archive.
                    source = re.findall(r"repository: kurochan001/kirimasim\s+ref: (\S+)", text)
                    self.assertEqual(source, [pin["commit"]])

    def test_formal_runs_after_a_change_of_what_it_checks(self):
        """Each source of a formal target and each model of the outside is in the paths of the workflow."""
        path = ROOT / ".github/workflows/formal.yml"
        if not path.is_file():
            self.skipTest("there is no workflow for the formal checkers")
        watched = re.findall(r'^      - "(.+)"$', path.read_text(encoding="utf-8"), re.MULTILINE)
        listed = tomllib.loads((ROOT / "docs/strategy/blocks.toml").read_text(encoding="utf-8"))
        targets = [block for block in listed.get("block", []) if "formal" in block]
        for file in {file for block in targets for file in (*block["sources"], *([block["formal_wrapper"]] if "formal_wrapper" in block else []))}:
            self.assertTrue(any(fnmatch.fnmatch(file, pattern) for pattern in watched), f"{file} is not in the paths of formal.yml")

    def test_kirimasim_regress(self):
        pin = json.loads((ROOT / "tools.lock.json").read_text(encoding="utf-8"))["tools"]["kirimasim-regress"]["commit"]
        for path in sorted((ROOT / ".github/workflows").glob("*.yml")):
            for commit in re.findall(r"repository: kurochan001/kirimasim-regress\s+ref: (\S+)", path.read_text(encoding="utf-8")):
                self.assertEqual(commit, pin, path.name)

    def test_the_commits_of_the_formal_checkers(self):
        path = ROOT / ".github/actions/checkers/action.yml"
        if not path.is_file():
            self.skipTest("there is no action for the formal checkers")
        text, tools = path.read_text(encoding="utf-8"), json.loads((ROOT / "tools.lock.json").read_text(encoding="utf-8"))["tools"]
        for name, tool in (("native", "kirimasim-formal-native"), ("fork", "kirimasim-formal"), ("unr", "kirimasim-unr")):
            self.assertRegex(text, rf"\n  {name}:\n    description: .*\n    default: {tools[tool]['commit']}\n")
        commit = re.search(r"\b[0-9a-f]{40}\b", tools["kirimasim-formal"]["built_with"]["cadical"])[0]
        self.assertRegex(text, rf"\n  cadical:\n    description: .*\n    default: {commit}\n")
        self.assertIn(f"z3-solver=={tools['kirimasim-formal-native']['built_with']['z3-solver'].split()[0]} --hash=sha256:", text)


class PersonTest(unittest.TestCase):
    def test_names_in_office_files(self):
        core = "<cp:coreProperties><dc:creator>{}</dc:creator><cp:lastModifiedBy>{}</cp:lastModifiedBy></cp:coreProperties>"
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            for name, parts in (("nobody.docx", {"docProps/core.xml": core.format("The kirimasim-uvm-template Authors", "")}),
                                ("removed.docx", {"word/comments.xml": '<w:comment w:author="Author" w:initials="A"/>'}),
                                ("saver.docx", {"docProps/core.xml": core.format("", "Some Person")}),
                                ("comment.docx", {"word/comments.xml": '<w:comment w:author="Some Person"/>'}),
                                ("company.xlsx", {"docProps/app.xml": "<Properties><Company>Some Company</Company></Properties>"})):
                with zipfile.ZipFile(root / name, "w") as package:
                    for part, text in parts.items():
                        package.writestr(part, text)
            problems = local_ci.person_problems(sorted(root.iterdir()), root)
        self.assertEqual([line.partition(":")[0] for line in problems], ["comment.docx", "company.xlsx", "saver.docx"])


if __name__ == "__main__":
    unittest.main()
