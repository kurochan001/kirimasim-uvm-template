# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/create.py: the contract of its JSON, the project that it makes, and what it refuses.

The template of these tests is a copy of the files of this repository with one commit, so they also see files that are
not committed here yet. It lies at a path with blanks and Japanese letters.
"""

import contextlib
import io
import json
import os
import re
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "tools")]

import create  # noqa: E402
import dv  # noqa: E402
import init  # noqa: E402
import local_ci  # noqa: E402
import project  # noqa: E402

SCHEMA = json.loads((ROOT / "schemas/create-1.schema.json").read_text(encoding="utf-8"))
EXAMPLES = sorted((ROOT / "schemas/examples/create-1").glob("*.json"))
LINE = "Copyright 2026 Example Corp. 例"
PERSON = ("-c", "user.name=T", "-c", "user.email=noreply@example.com")
WORK = None
TEMPLATE = None


def setUpModule():
    global WORK, TEMPLATE
    WORK = tempfile.TemporaryDirectory()
    TEMPLATE = Path(WORK.name).resolve() / "ひな 形 dir" / "template"
    for path in local_ci.repository_files():
        target = TEMPLATE / path.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, target)
    git(TEMPLATE, "init", "-q", "-b", "main")
    commit(TEMPLATE)


def tearDownModule():
    WORK.cleanup()


def git(root, *arguments):
    # A commit would start the maintenance of Git, which still writes while a test takes the directory away
    return subprocess.run(["git", "-c", "maintenance.auto=false", "-C", str(root), *arguments], check=True, capture_output=True, text=True).stdout


def commit(root):
    git(root, "add", "--", ".")
    git(root, *PERSON, "commit", "-q", "-m", "A commit")


def content(root):
    """Every file but those of Git, with its bytes and whether it can be run."""
    return {path.relative_to(root).as_posix(): (path.read_bytes(), bool(path.stat().st_mode & 0o100))
            for path in root.rglob("*") if path.is_file() and ".git" not in path.relative_to(root).parts}


def state(root):
    """What any change below a directory changes, the data of Git included."""
    return {str(path): (entry.st_mode, entry.st_size, entry.st_mtime_ns, entry.st_ino) for path in [root, *root.rglob("*")] for entry in [path.lstat()]}


class Invalid(Exception):
    """A document does not fit the schema."""


def validate(value, schema, root=SCHEMA, at="$"):
    """Check a value against the part of JSON Schema 2020-12 that the contract uses. A keyword that is not here is an error."""
    kinds = {"object": dict, "array": list, "string": str, "null": type(None), "integer": int}

    def need(condition, what):
        if not condition:
            raise Invalid(f"{at}: {what}")
    for word, rule in schema.items():
        if word in ("$schema", "$id", "$defs", "title", "description"):
            pass
        elif word == "$ref":
            part = root
            for name in rule.removeprefix("#/").split("/"):
                part = part[name]
            validate(value, part, root, at)
        elif word == "oneOf":
            fits, problems = 0, []
            for choice in rule:
                try:
                    validate(value, choice, root, at)
                    fits += 1
                except Invalid as error:
                    problems.append(str(error))
            need(fits == 1, f"{fits} choices fit: {problems}")
        elif word == "type":
            names = rule if isinstance(rule, list) else [rule]
            need(any(type(value) is kinds[name] for name in names), f"{value!r} is no {rule}")
        elif word == "const":
            need(value == rule, f"{value!r} is not {rule!r}")
        elif word == "enum":
            need(value in rule, f"{value!r} is not one of {rule}")
        elif word == "required":
            need(not set(rule) - set(value), f"{set(rule) - set(value)} is missing")
        elif word == "properties":
            for name in set(rule) & set(value):
                validate(value[name], rule[name], root, f"{at}.{name}")
        elif word == "items":
            for number, item in enumerate(value):
                validate(item, rule, root, f"{at}[{number}]")
        elif word == "pattern":
            need(value is None or re.search(rule, value), f"{value!r} does not fit {rule}")
        elif word in ("minItems", "minLength"):
            need(len(value) >= rule, f"it is shorter than {rule}")
        elif word == "maxItems":
            need(len(value) <= rule, f"it is longer than {rule}")
        elif word == "minimum":
            need(value >= rule, f"{value} is less than {rule}")
        else:
            raise AssertionError(f"the tests do not know the keyword {word}")


class Case(unittest.TestCase):
    """Each test has an empty directory for its output."""

    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.place = Path(work.name).resolve() / "出力 先　dir"  # with a wide blank too
        self.place.mkdir()
        self.output = self.place / "my_dma"

    def copy(self):
        """A template of its own for a test that changes it."""
        root = self.place.parent / "template"
        shutil.copytree(TEMPLATE, root, symlinks=True)
        return root

    def checked(self, code, text, *arguments):
        """The document, when it fits the schema, the exit code and the options."""
        answer = json.loads(text)
        validate(answer, SCHEMA)
        self.assertEqual(code == 0, answer["status"] != "error")
        if code:
            self.assertEqual(code, create.ERRORS[answer["errors"][0]["code"]])
        else:
            self.assertEqual(answer["status"], "created" if "--apply" in arguments else "preview")
        self.assertEqual("files" in answer, "--list" in arguments and code == 0)
        known = {"schema", "status", "project", "template", "warnings", "errors"}
        self.assertEqual(set(answer) - {"files"}, known if code else known | {"planId", "summary", "entryPoints"})
        return answer

    def start(self, *arguments, root=None, python=sys.executable, environment=None):
        """The command as a program starts it: from another directory, without a shell."""
        return subprocess.run([python, str((root or TEMPLATE) / "scripts/dv.py"), "create", *arguments], cwd=self.place, stdin=subprocess.DEVNULL, capture_output=True,
                              env={**os.environ, **(environment or {})})

    def cli(self, *arguments, root=None, environment=None):
        arguments = ("--name", "my_dma", "--output", str(self.output), "--json", *arguments)
        done = self.start(*arguments, root=root, environment=environment)
        return self.checked(done.returncode, done.stdout.decode("ascii"), *arguments)

    def call(self, *arguments, root=None, name="my_dma", output=None):
        """The command in this process, for the tests that change a part of it."""
        arguments, out = ("--name", name, "--output", str(output or self.output), "--json", *arguments), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            code = create.main(arguments, root or TEMPLATE)
        return self.checked(code, out.getvalue(), *arguments)

    def refused(self, code, *arguments, left=(), **options):
        """The command stops with this code, and leaves nothing beside its output."""
        answer = self.call(*arguments, **options)
        self.assertEqual([error["code"] for error in answer["errors"]], [code], answer)
        self.assertEqual(sorted(path.name for path in self.place.iterdir()), sorted(left))
        return answer


class ContractTest(unittest.TestCase):
    def test_the_examples_fit_the_schema(self):
        self.assertGreaterEqual(len(EXAMPLES), 8)
        for path in EXAMPLES:
            with self.subTest(example=path.name):
                validate(json.loads(path.read_text(encoding="utf-8")), SCHEMA)

    def test_what_does_not_fit(self):
        good = {path.stem: json.loads(path.read_text(encoding="utf-8")) for path in EXAMPLES}
        for name, change in (("created", {"schema": "kirimasim-uvm-template.create/2"}), ("created", {"status": "done"}), ("created", {"planId": "77f0"}), ("created", {"planId": None}),
                             ("created", {"errors": good["error-output-already-exists"]["errors"]}), ("created", {"project": {"name": "my_dma", "output": "my_dma"}}),
                             ("created", {"project": {"name": "My-Dma", "output": "/a"}}), ("preview", {"summary": {"files": "260", "directories": 47}}),
                             ("preview", {"files": [{"path": "/etc/passwd", "origin": "copied"}]}), ("error-output-already-exists", {"errors": []}),
                             ("error-output-already-exists", {"errors": [{"code": "OTHER", "message": "x"}]}), ("error-output-already-exists", {"status": "created"})):
            with self.subTest(example=name, change=change), self.assertRaises(Invalid):
                validate({**good[name], **change}, SCHEMA)
        for name in SCHEMA["$defs"]["success"]["required"]:
            with self.subTest(missing=name), self.assertRaises(Invalid):
                validate({key: value for key, value in good["created"].items() if key != name}, SCHEMA)

    def test_the_codes(self):
        self.assertEqual(SCHEMA["$defs"]["errorCode"]["enum"], list(create.ERRORS))
        self.assertEqual(SCHEMA["$defs"]["warningCode"]["enum"], list(create.WARNINGS))
        for end in (".md", ".ja.md"):
            text = (ROOT / f"docs/integration/create-json{end}").read_text(encoding="utf-8")
            self.assertEqual({code: int(number) for code, number in re.findall(r"^\| `([A-Z_]+)` \| (\d) \|", text, re.MULTILINE)}, create.ERRORS)
            self.assertEqual(set(re.findall(r"^\| `([A-Z_]+)` \| [^\d]", text, re.MULTILINE)), set(create.WARNINGS))

    def test_the_answer_without_this_script(self):
        """dv.py answers by itself in a project, and with a Python that is too old to read create.py."""
        out = io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(io.StringIO()):
            dv.refuse_create(["--json"], "TOOL_MISSING", "too old")
        validate(json.loads(out.getvalue()), SCHEMA)
        self.assertEqual(json.loads(out.getvalue())["schema"], create.SCHEMA)

    def test_an_old_python(self):
        """dv.py looks at the version before it needs anything new. Where an old Python is installed, it has to read the file too."""
        pretend = "import runpy, sys; sys.version_info = (3, 9, 6); sys.argv = sys.argv[1:]; runpy.run_path(sys.argv[0], run_name='__main__')"
        old = {path for path in ("/usr/bin/python3", *map(shutil.which, ("python3.9", "python3.10", "python3.11"))) if path and os.path.exists(path)
               and subprocess.run([path, "-c", "import sys; sys.exit(sys.version_info >= (3, 12))"], capture_output=True).returncode == 0}
        for start in ([sys.executable, "-c", pretend], *([path] for path in sorted(old))):
            with self.subTest(start=start):
                done = subprocess.run([*start, str(TEMPLATE / "scripts/dv.py"), "create", "--name", "a", "--output", "/x", "--json"], capture_output=True)
                answer = json.loads(done.stdout)
                validate(answer, SCHEMA)
                self.assertEqual((done.returncode, answer["errors"][0]["code"]), (3, "TOOL_MISSING"))
                other = subprocess.run([*start, str(TEMPLATE / "scripts/dv.py"), "doctor"], capture_output=True)
                self.assertEqual((other.returncode, other.stdout), (1, b""))
                self.assertIn(b"Python 3.12 or later is needed", other.stderr)


class CompareTest(Case):
    def compare(self, *arguments, directory=None):
        return subprocess.run([sys.executable, str(TEMPLATE / "scripts/compare_project.py"), "--name", "my_dma", *arguments, str(directory or self.output)],
                              cwd=self.place, capture_output=True, text=True)

    def test_compare_the_plan_without_changing_either_tree(self):
        answer = self.cli("--copyright", LINE, "--apply")
        count = answer["summary"]["files"]
        (self.output / "README.md").write_bytes(b"my project")
        (self.output / "tb/sim.toml").unlink()
        (self.output / "own.txt").write_bytes(b"only here")
        before = state(TEMPLATE), state(self.place)
        done = self.compare("--copyright", LINE)
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual((state(TEMPLATE), state(self.place)), before)
        self.assertIn("identical  project.toml\n", done.stdout)
        self.assertIn("new        tb/sim.toml\n", done.stdout)
        self.assertIn("review     README.md (different contents)\n", done.stdout)
        self.assertNotIn("own.txt", done.stdout)
        self.assertNotIn(str(self.place), done.stdout)
        self.assertEqual(done.stdout.splitlines()[-1], f"1 new, {count - 2} identical, 1 review")
        self.refused("OUTPUT_ALREADY_EXISTS", "--apply", left=["my_dma"])

    def test_links_and_obstacles(self):
        self.output.mkdir()
        (self.output / "LICENSE").symlink_to(TEMPLATE / "LICENSE")
        (self.output / "docs").symlink_to(TEMPLATE / "docs", target_is_directory=True)
        (self.output / "README.md").symlink_to("missing")
        (self.output / "AGENTS.md").mkdir()
        (self.output / "tb").touch()
        os.mkfifo(self.output / "Makefile")
        before = state(TEMPLATE), state(self.place)
        done = self.compare()
        self.assertEqual(done.returncode, 0, done.stderr)
        for line in ("LICENSE (symlink at LICENSE)", "docs/PLAN.md (symlink at docs)", "README.md (symlink at README.md)",
                     "AGENTS.md (directory in place of a file)", "tb/sim.toml (expected a directory at tb)", "Makefile (not a regular file)"):
            self.assertIn("review     " + line + "\n", done.stdout)
        self.assertEqual((state(TEMPLATE), state(self.place)), before)

    def test_an_existing_directory_is_required_without_links(self):
        self.assertNotEqual(self.compare().returncode, 0)
        self.assertFalse(self.output.exists())
        self.output.symlink_to(TEMPLATE, target_is_directory=True)
        for directory in (self.output, self.output / "docs"):
            done = self.compare(directory=directory)
            self.assertNotEqual(done.returncode, 0)
            self.assertIn("symlink", done.stderr)
            self.assertEqual(done.stdout, "")


class CommandTest(Case):
    def test_a_preview_changes_nothing(self):
        before = state(TEMPLATE), state(self.place)
        answer = self.cli()
        self.assertEqual((state(TEMPLATE), state(self.place)), before)
        self.assertEqual(answer["project"], {"name": "my_dma", "output": str(self.output)})
        self.assertEqual(answer["template"], {"name": "kirimasim-uvm-template", "revision": git(TEMPLATE, "rev-parse", "HEAD").strip()})
        self.assertEqual((answer["warnings"], answer["errors"]), ([], []))

    def test_the_project(self):
        template = state(TEMPLATE)
        preview = self.cli("--copyright", LINE, "--list")
        answer = self.cli("--copyright", LINE, "--list", "--apply", "--expect-plan-id", preview["planId"])
        self.assertEqual({**answer, "status": "preview"}, preview)
        self.assertEqual(state(TEMPLATE), template)
        self.assertEqual([path.name for path in self.place.iterdir()], ["my_dma"])  # no temporary directory is left
        self.assertEqual(stat.S_IMODE(self.output.stat().st_mode), stat.S_IMODE((self.output / "docs").stat().st_mode))  # and not 0700, as the temporary one

        found = content(self.output)
        self.assertEqual([entry["path"] for entry in answer["files"]], sorted(found))
        self.assertEqual(answer["summary"], {"files": len(found), "directories": sum(path.is_dir() for path in self.output.rglob("*"))})
        for path in answer["entryPoints"].values():
            self.assertIn(path, found)
        settings = project.load(self.output / "project.toml")
        self.assertEqual((settings.name, settings.role, settings.header), ("my_dma", "project", (LINE,)))
        with zipfile.ZipFile(self.output / answer["entryPoints"]["specification"]) as package:
            self.assertIn("word/document.xml", package.namelist())
        self.assertEqual(found["docs/dut/my_dma_spec.docx"][0], (TEMPLATE / init.SPECIFICATION).read_bytes())

        classes = init.read_classes(TEMPLATE)
        self.assertEqual({name for label in (init.EXAMPLE, init.DEVELOPMENT) for name in classes[label]} & set(found), set())
        self.assertEqual([name for name in found if "cmd_dma" in name], [])
        for directory in ("tb/agents/", "tb/common/"):
            kept = {name: value for name, value in content(TEMPLATE).items() if name.startswith(directory)}
            self.assertTrue(kept)
            self.assertEqual({name: value for name, value in found.items() if name.startswith(directory)}, kept)
        self.assertFalse((self.output / ".git").exists())

    def test_the_same_as_init(self):
        for name, line in (("my_dma", None), ("a1", LINE)):
            with self.subTest(name=name, line=line), tempfile.TemporaryDirectory() as work:
                copy, given = Path(work) / "copy", ["--copyright", line] if line else []
                shutil.copytree(TEMPLATE, copy, symlinks=True)
                subprocess.run([sys.executable, "-B", str(copy / "scripts/dv.py"), "init", "--name", name, *given, "--apply"], check=True, capture_output=True)
                self.call("--apply", *given, name=name, output=self.place / name)
                self.assertEqual(content(self.place / name), content(copy))

    def test_git_init(self):
        self.cli("--git-init", "--apply")
        self.assertEqual(git(self.output, "rev-parse", "--show-toplevel").strip(), str(self.output))
        self.assertNotEqual(subprocess.run(["git", "-C", str(self.output), "rev-parse", "--verify", "-q", "HEAD"], capture_output=True).returncode, 0, "there is a commit")
        self.assertEqual((git(self.output, "ls-files"), git(self.output, "remote")), ("", ""))

    def test_git_is_not_led_elsewhere(self):
        """A hook of Git or a terminal of an editor may set these variables."""
        other = self.place.parent / "other"
        git(self.place.parent, "init", "-q", str(other))
        before = state(other)
        self.cli("--git-init", "--apply", environment={"GIT_DIR": str(other / ".git"), "GIT_WORK_TREE": str(other), "GIT_INDEX_FILE": str(other / "index")})
        self.assertTrue((self.output / ".git").is_dir())
        self.assertEqual(state(other), before)

    def test_text_for_people(self):
        preview = self.start("--name", "my_dma", "--output", str(self.output), "--list")
        self.assertIn("This is a preview, and nothing was written", preview.stdout.decode("utf-8"))
        self.assertIn("rtl/common/sync_fifo.sv", preview.stdout.decode("utf-8"))
        done = self.start("--name", "my_dma", "--output", str(self.output), "--apply")
        self.assertEqual((done.returncode, done.stderr), (0, b""))
        again = self.start("--name", "my_dma", "--output", str(self.output), "--apply")
        self.assertEqual((again.returncode, again.stdout), (1, b""))
        self.assertIn(b"OUTPUT_ALREADY_EXISTS", again.stderr)

    def test_a_wrong_command_line_is_answered_in_json(self):
        for arguments in ([], ["--name"], ["--name", "a"], ["--nam", "a", "--output", "b"], ["--name", "a", "--output", "b", "--force"], ["--name", "a", "--output", "/b", "more"]):
            with self.subTest(arguments=arguments):
                done = self.start("--json", *arguments)
                answer = self.checked(done.returncode, done.stdout.decode("ascii"), *arguments)
                self.assertEqual((done.returncode, [error["code"] for error in answer["errors"]]), (2, ["INVALID_ARGUMENTS"]))
                self.assertIn(b"INVALID_ARGUMENTS", done.stderr)

    def test_a_relative_path_and_bytes_that_are_no_text(self):
        done = self.start("--name", "my_dma", "--output", "my_dma", "--json")
        self.assertEqual(json.loads(done.stdout)["project"]["output"], str(self.output))
        done = self.start("--name", "my_dma", "--output", os.fsencode(self.place) + b"/\xff", "--json")
        self.assertEqual(self.checked(done.returncode, done.stdout.decode("ascii"))["errors"][0]["code"], "INVALID_OUTPUT_PATH")


class ArgumentTest(Case):
    def test_the_names(self):
        for name in ("My-Block", "../x", "1a", "", "a b", "例"):
            with self.subTest(name=name):
                self.refused("INVALID_PROJECT_NAME", "--apply", name=name)
        self.assertIn("example", self.refused("INVALID_PROJECT_NAME", name="cmd_dma")["errors"][0]["message"])

    def test_the_copyright_line(self):
        for line in ("two\nlines", " ", "a ` b"):
            with self.subTest(line=line):
                self.refused("INVALID_COPYRIGHT", "--apply", "--copyright", line)

    def test_every_wrong_argument_is_named(self):
        answer = self.call("--copyright", " ", "--expect-plan-id", "x", name="1", output="~/a")
        self.assertEqual([error["code"] for error in answer["errors"]], ["INVALID_PROJECT_NAME", "INVALID_COPYRIGHT", "INVALID_ARGUMENTS", "INVALID_OUTPUT_PATH"])

    def test_paths_that_name_no_new_directory(self):
        (self.place / "file").write_text("x")
        for output in (" ", ".", "/", f"{self.place}/..", "~/my_dma", f"{self.place}/a\nb", self.place / "missing/my_dma", self.place / "file/my_dma", self.place / ("x" * 300)):
            with self.subTest(output=output):
                answer = self.refused("INVALID_OUTPUT_PATH", "--apply", output=output, left=["file"])
                self.assertIsNone(answer["template"]["revision"])

    def test_what_exists_is_never_touched(self):
        for make in (lambda: self.output.write_text("mine"), self.output.mkdir, lambda: self.output.symlink_to("nowhere"), lambda: self.output.symlink_to(self.place.parent)):
            with self.subTest():
                make()
                before = state(self.place)
                for arguments in ([], ["--apply"]):
                    self.refused("OUTPUT_ALREADY_EXISTS", *arguments, left=["my_dma"])
                self.assertEqual(state(self.place), before)
                self.output.rmdir() if self.output.is_dir() and not self.output.is_symlink() else self.output.unlink()

    def test_the_template_is_no_place_for_a_project(self):
        link = self.place / "link"
        link.symlink_to(TEMPLATE / "docs")
        before = state(TEMPLATE)
        for output in (TEMPLATE, TEMPLATE / "my_dma", TEMPLATE / "docs/my_dma", TEMPLATE / ".git/my_dma", link / "my_dma"):
            with self.subTest(output=output):
                self.refused("INVALID_OUTPUT_PATH", "--apply", output=output, left=["link"])
        self.assertEqual(state(TEMPLATE), before)

    def test_a_link_to_another_directory_is_resolved(self):
        real, link = self.place / "real", self.place / "link"
        real.mkdir()
        link.symlink_to(real)
        self.assertEqual(self.call("--apply", output=link / "my_dma")["project"]["output"], str(real / "my_dma"))
        self.assertTrue((real / "my_dma/README.md").is_file())

    @unittest.skipIf(not hasattr(os, "geteuid") or os.geteuid() == 0, "root may write everywhere")
    def test_no_permission(self):
        self.place.chmod(0o555)
        self.addCleanup(self.place.chmod, 0o755)
        for arguments in ([], ["--apply"]):
            self.refused("PERMISSION_DENIED", *arguments)

    def test_a_project_inside_another_repository(self):
        git(self.place, "init", "-q")
        self.assertEqual([warning["code"] for warning in self.call()["warnings"]], ["OUTPUT_INSIDE_REPOSITORY"])


class TemplateTest(Case):
    def test_only_the_commit_counts(self):
        root, clean = self.copy(), self.call("--list")
        for name in ("docs/notes/mine.md", ".env", "tools/secret.key", "work/out.txt", "tb/agents/new.sv"):
            (root / name).parent.mkdir(exist_ok=True)
            (root / name).write_text("mine")
        (root / "tools/local_ci.py").write_text("changed")
        (root / "LICENSE").unlink()
        git(root, "add", "tb/agents/new.sv")  # staged is not committed
        answer = self.call("--list", "--apply", root=root)
        self.assertEqual((answer["planId"], answer["files"]), (clean["planId"], clean["files"]))
        self.assertEqual([warning["code"] for warning in answer["warnings"]], ["TEMPLATE_HAS_LOCAL_CHANGES"])
        self.assertEqual((self.output / "tools/local_ci.py").read_bytes(), (TEMPLATE / "tools/local_ci.py").read_bytes())
        self.assertFalse([name for name, (data, _) in content(self.output).items() if data == b"mine"])

    def test_a_change_after_the_preview(self):
        root = self.copy()
        before = self.call("--git-init", root=root)
        same = ("--git-init", "--apply", "--expect-plan-id", before["planId"])
        for arguments, options in ((same[1:], {}), ((*same, "--copyright", LINE), {}), (same, {"name": "other"}), (same, {"output": self.place / "other"})):
            with self.subTest(arguments=arguments, options=options):
                self.refused("TEMPLATE_CHANGED", *arguments, root=root, **options)
        text = root / "docs/guide/building.md"
        text.write_text(text.read_text(encoding="utf-8") + "\nMore.\n", encoding="utf-8")
        commit(root)
        answer = self.refused("TEMPLATE_CHANGED", *same, root=root)
        self.assertNotEqual(answer["template"]["revision"], before["template"]["revision"])
        self.call(*same[:-1], self.call("--git-init", root=root)["planId"], root=root)
        self.assertTrue((self.output / "docs/guide/building.md").read_text(encoding="utf-8").endswith("\nMore.\n"))

    def test_what_is_no_template(self):
        def link(root):
            (root / "docs/notes/link.md").symlink_to("/etc/passwd")

        def secret(root):
            (root / "tools/.env").write_text("TOKEN=x")
            git(root, "add", "-f", "tools/.env")

        def unknown(root):
            (root / "mine.txt").write_text("x")

        def lost(root):
            (root / "init/README.md.tmpl").unlink()

        def broken(root):
            (root / "init/files.toml").write_text("[")

        def made(root):
            subprocess.run([sys.executable, "-B", str(root / "scripts/dv.py"), "init", "--name", "toy", "--apply"], check=True, capture_output=True)

        for change, word in ((link, "symbolic link"), (secret, "secret"), (unknown, "mine.txt"), (lost, "README.md.tmpl"), (broken, "template"), (made, "project")):
            with self.subTest(change=change.__name__):
                root = self.copy()
                change(root)
                commit(root)
                self.assertIn(word, self.refused("TEMPLATE_INVALID", "--apply", root=root)["errors"][0]["message"])
                shutil.rmtree(root)

    def test_a_template_without_git(self):
        root = self.copy()
        shutil.rmtree(root / ".git")
        self.refused("TEMPLATE_INVALID", root=root)
        git(root.parent, "init", "-q")  # the files lie inside another repository
        self.assertIn("inside another repository", self.refused("TEMPLATE_INVALID", root=root)["errors"][0]["message"])
        git(root, "init", "-q")
        self.assertIn("no commit", self.refused("TEMPLATE_INVALID", root=root)["errors"][0]["message"])

    def test_a_project_has_no_create(self):
        self.call("--apply")
        done = self.start("--name", "b", "--output", str(self.place / "b"), "--json", root=self.output)
        self.assertEqual(self.checked(done.returncode, done.stdout.decode("ascii"))["errors"][0]["code"], "TEMPLATE_INVALID")

    def test_git_is_missing(self):
        with mock.patch.dict(os.environ, {"PATH": str(self.place)}):
            self.refused("TOOL_MISSING", "--apply")

    def test_windows(self):
        with mock.patch.object(create, "POSIX", False):
            self.assertIn("WSL", self.refused("TOOL_MISSING", "--apply")["errors"][0]["message"])

    def test_names_that_leave_the_project(self):
        for raw in (b"../a", b"/a", b"a/../../b", b"a//b", b".git/config", b"a/.GIT/config", b"a\\b", b"c:a", b"a\nb", b"\xff"):
            with self.subTest(raw=raw), self.assertRaises(create.CreateError):
                create.safe_name(raw)
        self.assertEqual(create.safe_name("docs/例 1.md".encode()), "docs/例 1.md")


class FailureTest(Case):
    """A part goes wrong after the plan. Nothing of the project is left, and nothing of somebody else is lost."""

    def after(self, name, act):
        """Run the real function of create.py, then act."""
        real = getattr(create, name)

        def both(*arguments, **options):
            result = real(*arguments, **options)
            act(*arguments)
            return result
        return mock.patch.object(create, name, both)

    def test_a_full_disk(self):
        def full(made, _):
            (made / "part").write_text("x")
            raise OSError(28, "No space left on device")
        with self.after("write_files", full):
            self.assertIn("No space left", self.refused("GENERATION_FAILED", "--apply")["errors"][0]["message"])

    def test_the_rights_are_gone(self):
        with mock.patch.object(create.tempfile, "mkdtemp", side_effect=PermissionError(13, "Permission denied")):
            self.refused("PERMISSION_DENIED", "--apply")

    def test_a_fault_of_the_script(self):
        with mock.patch.object(create, "write_files", side_effect=ValueError("a bug")):
            self.assertIn("ValueError: a bug", self.refused("GENERATION_FAILED", "--apply")["errors"][0]["message"])

    def test_the_project_is_looked_at_before_it_is_published(self):
        def more(made, _):
            (made / "more").write_text("x")

        def less(made, _):
            (made / "README.md").unlink()

        def other(made, _):
            (made / "README.md").write_text("x")

        def link(made, _):
            (made / "README.md").unlink()
            (made / "README.md").symlink_to("/etc/passwd")
        for act in (more, less, other, link):
            with self.subTest(act=act.__name__), self.after("write_files", act):
                self.refused("VALIDATION_FAILED", "--apply")

    def test_git_init_fails(self):
        real = create.run_git

        def fails(directory, *arguments, **options):
            return subprocess.CompletedProcess(arguments, 1, b"", b"no templates") if arguments[0] == "init" else real(directory, *arguments, **options)
        with mock.patch.object(create, "run_git", fails):
            self.assertIn("no templates", self.refused("GIT_INIT_FAILED", "--apply", "--git-init")["errors"][0]["message"])

    def test_somebody_takes_the_name_first(self):
        def directory():
            self.output.mkdir()

        def full():
            self.output.mkdir()
            (self.output / "theirs").write_text("theirs")

        def file():
            self.output.write_text("theirs")

        def link():
            self.output.symlink_to(self.place.parent)
        for take in (directory, full, file, link):
            kept = []

            def act(*_, take=take, kept=kept):
                take()
                kept.append(state(self.place)[str(self.output)])
            with self.subTest(take=take.__name__), self.after("validate", act):
                self.refused("OUTPUT_ALREADY_EXISTS", "--apply", left=["my_dma"])
                self.assertEqual(state(self.place)[str(self.output)], kept[0])
            shutil.rmtree(self.output) if self.output.is_dir() and not self.output.is_symlink() else self.output.unlink()

    def test_a_file_comes_between_the_name_and_the_project(self):
        real = os.rename

        def late(made, output):
            (Path(output) / "theirs").write_text("theirs")
            real(made, output)
        with mock.patch.object(create.os, "rename", late):
            self.refused("OUTPUT_ALREADY_EXISTS", "--apply", left=["my_dma"])
        self.assertEqual([path.name for path in self.output.iterdir()], ["theirs"])

    def test_the_last_step_fails(self):
        with mock.patch.object(create.os, "rename", side_effect=OSError(5, "Input/output error")):
            self.refused("GENERATION_FAILED", "--apply")

    def test_two_at_a_time(self):
        command = [sys.executable, str(TEMPLATE / "scripts/dv.py"), "create", "--name", "my_dma", "--output", str(self.output), "--json", "--apply"]
        started = [subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) for _ in range(4)]
        answers = [json.loads(process.communicate()[0]) for process in started]
        self.assertEqual(sorted(answer["status"] for answer in answers), ["created", "error", "error", "error"])
        self.assertEqual({error["code"] for answer in answers for error in answer["errors"]}, {"OUTPUT_ALREADY_EXISTS"})
        self.assertEqual([path.name for path in self.place.iterdir()], ["my_dma"])
        self.assertEqual(len(content(self.output)), next(answer["summary"]["files"] for answer in answers if answer["status"] == "created"))

    def test_the_caller_ends_the_command(self):
        for number in (signal.SIGTERM, signal.SIGINT):
            # a shell starts a process in the background with SIGINT ignored
            self.addCleanup(signal.signal, number, signal.signal(number, signal.default_int_handler))
            handler = signal.getsignal(number)
            with self.subTest(signal=number), self.after("write_files", lambda *_, number=number: os.kill(os.getpid(), number)):
                self.refused("INTERRUPTED", "--apply")
            self.assertEqual(signal.getsignal(number), handler)

    def test_an_ignored_signal_stays_ignored(self):
        """nohup starts a command like this, so that it goes on after the terminal is closed."""
        self.addCleanup(signal.signal, signal.SIGHUP, signal.signal(signal.SIGHUP, signal.SIG_IGN))
        with self.after("write_files", lambda *_: os.kill(os.getpid(), signal.SIGHUP)):
            self.assertEqual(self.call("--apply")["status"], "created")

    def test_the_caller_ends_a_preview(self):
        with self.after("make_plan", lambda *_: os.kill(os.getpid(), signal.SIGTERM)):
            self.refused("INTERRUPTED")

    @unittest.skipUnless(hasattr(signal, "pthread_sigmask"), "a signal cannot wait here")
    def test_the_end_comes_with_the_temporary_directory(self):
        """The directory is there, and the command has not got its name yet."""
        real = tempfile.mkdtemp

        def ended(*arguments, **options):
            made = real(*arguments, **options)
            os.kill(os.getpid(), signal.SIGTERM)
            return made

        with mock.patch.object(create.tempfile, "mkdtemp", ended):
            self.refused("INTERRUPTED", "--apply")

    def test_the_process_is_ended(self):
        """The same from outside: the command answers, and leaves nothing."""
        command = [sys.executable, str(TEMPLATE / "scripts/dv.py"), "create", "--name", "my_dma", "--output", str(self.output), "--json", "--apply"]
        process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        while process.poll() is None and not any(self.place.iterdir()):
            pass
        process.terminate()
        answer = self.checked(process.wait() or 0, process.communicate()[0].decode("ascii"), "--apply")
        self.assertIn([answer["status"], *(error["code"] for error in answer["errors"])], (["created"], ["error", "INTERRUPTED"]))
        self.assertEqual([path.name for path in self.place.iterdir()], ["my_dma"] if answer["status"] == "created" else [])

    def test_the_end_comes_too_late(self):
        with self.after("publish", lambda *_: os.kill(os.getpid(), signal.SIGTERM)):
            self.assertEqual(self.call("--apply")["status"], "created")

    def test_a_rest_is_named(self):
        with mock.patch.object(create.shutil, "rmtree"):
            answer = self.call("--apply")
        self.assertEqual([warning["code"] for warning in answer["warnings"]], ["TEMPORARY_FILES_LEFT"])


if __name__ == "__main__":
    unittest.main()
