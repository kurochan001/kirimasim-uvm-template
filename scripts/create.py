# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Make a project in a new directory: `dv.py create`. The template itself stays as it is.

kirimasim-vscode calls this command. schemas/create-1.schema.json is the contract of --json, and
docs/integration/create-json.md explains it.

The work has four steps, and only the last two write:

    template   the files of the commit HEAD of the template, read from Git and not from the working tree
    plan       scripts/init.py decides what becomes of each file, as it does for `dv.py init`
    make       everything is written into a temporary directory beside the output, and read back there
    publish    the finished directory gets the name of the output in one step, and never replaces anything

Nothing is fetched, staged, committed or pushed. Exit codes: 0 done, and the code of the first error otherwise (ERRORS).
"""

from __future__ import annotations

import argparse
import contextlib
import errno
import fnmatch
import hashlib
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
import threading
import tomllib
import traceback
import unicodedata
import zipfile
from dataclasses import dataclass, field
from pathlib import Path, PurePosixPath
from typing import Any, Iterator, Sequence

import init
import project
from toolchain import ToolError

SCHEMA = "kirimasim-uvm-template.create/1"
PREVIEW, CREATED, ERROR = "preview", "created", "error"
# Each code of an error with the exit code of the process. schemas/create-1.schema.json lists the same codes.
ERRORS = {
    "INVALID_ARGUMENTS": 2,
    "INVALID_PROJECT_NAME": 2,
    "INVALID_COPYRIGHT": 2,
    "INVALID_OUTPUT_PATH": 2,
    "OUTPUT_ALREADY_EXISTS": 1,
    "PERMISSION_DENIED": 1,
    "TEMPLATE_INVALID": 1,
    "TEMPLATE_CHANGED": 1,
    "GENERATION_FAILED": 1,
    "VALIDATION_FAILED": 1,
    "GIT_INIT_FAILED": 1,
    "INTERRUPTED": 1,
    "TOOL_MISSING": 3,
}
WARNINGS = ("TEMPLATE_HAS_LOCAL_CHANGES", "OUTPUT_INSIDE_REPOSITORY", "TEMPORARY_FILES_LEFT")
COPIED, RELINKED, GENERATED = "copied", "relinked", "generated"
README, GUIDE = "README.md", "docs/guide/building.md"
TEMPORARY = ".kirimasim-create-"
POSIX = os.name == "posix"  # publish needs the rename of POSIX, which replaces an empty directory
SIGNALS = ("SIGINT", "SIGTERM", "SIGHUP")  # kirimasim-vscode ends a process with SIGTERM
PLAN_ID = re.compile(r"sha256:[0-9a-f]{64}")
# A file with such a name never gets into a project, even when somebody has committed it to the template.
KEPT_OUT = ("*/.git/*", "*/.env", "*/.env.*", "*.pem", "*.key", "*.p12", "*.pfx", "*/id_rsa*", "*/id_ed25519*", "*/.netrc", "*/.npmrc", "*/.pypirc",
            "*/settings.local.json", "*/.DS_Store", "*/__pycache__/*", "*.pyc", "*.so", "*.dylib", "*.o", "*.vcd", "*.fst", "/work/*", "/build/*", "/out/*",
            "/runs/*", "/third_party/*", "/.venv/*")
# These variables point Git to another repository than the directory it is started for.
ELSEWHERE = ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR", "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES", "GIT_NAMESPACE", "GIT_PREFIX")


class CreateError(ToolError):
    """The project is not made, for the reason that `code` names."""

    def __init__(self, code: str, message: str) -> None:
        super().__init__(message)
        self.code = code


@dataclass
class Report:
    """What the JSON document says. It is filled while the command goes on, so that an error has what is known by then."""
    name: str | None = None
    output: str | None = None
    template: str | None = None
    revision: str | None = None
    warnings: list[dict[str, str]] = field(default_factory=list)

    def warn(self, code: str, message: str) -> None:
        assert code in WARNINGS
        self.warnings.append({"code": code, "message": message})


@dataclass(frozen=True)
class File:
    content: bytes
    executable: bool
    origin: str


@dataclass(frozen=True)
class Project:
    """Everything that --apply would write. The same arguments and the same template give the same plan_id."""
    name: str
    output: Path
    revision: str
    copyright_line: str | None
    git_init: bool
    files: dict[str, File]
    left_out: frozenset[str]  # the files of the template that a project does not get

    @property
    def specification(self) -> str:
        return f"docs/dut/{self.name}_spec.docx"

    @property
    def directories(self) -> set[str]:
        return {parent.as_posix() for name in self.files for parent in PurePosixPath(name).parents} - {"."}

    @property
    def plan_id(self) -> str:
        said = {"schema": SCHEMA, "name": self.name, "output": str(self.output), "revision": self.revision, "copyright": self.copyright_line, "gitInit": self.git_init,
                "files": [[name, file.executable, hashlib.sha256(file.content).hexdigest()] for name, file in sorted(self.files.items())]}
        return "sha256:" + hashlib.sha256(json.dumps(said, sort_keys=True, separators=(",", ":")).encode("ascii")).hexdigest()


# The template ---------------------------------------------------------------------------------------------

def run_git(directory: Path, *arguments: str, given: bytes | None = None) -> subprocess.CompletedProcess[bytes]:
    """Git in this directory and no other. It asks nothing, fetches nothing, and writes nothing by the way."""
    environment = {name: value for name, value in os.environ.items() if name not in ELSEWHERE}
    environment |= {"GIT_OPTIONAL_LOCKS": "0", "GIT_NO_REPLACE_OBJECTS": "1", "GIT_NO_LAZY_FETCH": "1", "GIT_TERMINAL_PROMPT": "0"}
    try:
        return subprocess.run(["git", *arguments], cwd=directory, env=environment, capture_output=True, **({"input": given} if given is not None else {"stdin": subprocess.DEVNULL}))
    except FileNotFoundError as error:
        raise CreateError("TOOL_MISSING", "git is not found. Install Git, and see that PATH leads to it") from error


def said(done: subprocess.CompletedProcess[bytes]) -> str:
    return done.stderr.decode("utf-8", "replace").strip() or f"exit code {done.returncode}"


def same_place(one: Path, other: Path) -> bool:
    """Whether two paths lead to one directory, also where the case of a name does not count."""
    with contextlib.suppress(OSError):
        return os.path.samefile(one, other)
    return False


class Commit:
    """The template as its commit HEAD has it. What is not committed cannot get into a project.

    This is the one part that knows Git. A distribution without Git needs another class with `name` of each file,
    `executable`, `revision` and `source`, such as one that reads a list of files with their SHA-256.
    """

    def __init__(self, root: Path) -> None:
        top = run_git(root, "rev-parse", "--show-toplevel")
        if top.returncode != 0 or not same_place(Path(os.fsdecode(top.stdout.removesuffix(b"\n"))), root):
            raise CreateError("TEMPLATE_INVALID", f"the template is not a clone with Git: {said(top) if top.returncode else 'it lies inside another repository'}. "
                                                  "An archive without its .git directory is not supported yet")
        head = run_git(root, "rev-parse", "--verify", "--quiet", "HEAD^{commit}")
        if head.returncode != 0:
            raise CreateError("TEMPLATE_INVALID", "the template has no commit")
        self.revision = head.stdout.decode("ascii").strip()
        listed = run_git(root, "ls-tree", "-r", "-z", "--full-tree", self.revision)
        if listed.returncode != 0:
            raise CreateError("TEMPLATE_INVALID", f"the files of the template cannot be listed: {said(listed)}")
        self._objects: dict[str, str] = {}
        self.executable: set[str] = set()
        for entry in listed.stdout.split(b"\0")[:-1]:
            about, _, raw = entry.partition(b"\t")
            mode, _, identity = about.decode("ascii").split(" ")
            name = safe_name(raw)
            if mode not in ("100644", "100755"):
                raise CreateError("TEMPLATE_INVALID", f"{name} is a symbolic link or a submodule, and a project is made from ordinary files alone")
            self._objects[name] = identity
            if mode == "100755":
                self.executable.add(name)
        self._contents = self._read_all(root)

    def _read_all(self, root: Path) -> dict[str, bytes]:
        done = run_git(root, "cat-file", "--batch", given="".join(f"{identity}\n" for identity in self._objects.values()).encode("ascii"))
        stream, contents = io.BytesIO(done.stdout), {}
        for name in self._objects:
            header = stream.readline().split()
            if done.returncode != 0 or len(header) != 3 or header[1] != b"blob":
                raise CreateError("TEMPLATE_INVALID", f"{name} cannot be read from the repository of the template. The clone is not complete: {said(done)}")
            contents[name] = stream.read(int(header[2]))
            stream.read(1)
        return contents

    @property
    def source(self) -> init.Source:
        def read(name: str) -> bytes:
            if name not in self._contents:
                raise init.InitError(f"the commit has no {name}")
            return self._contents[name]
        return init.Source(list(self._contents), read)


def safe_name(raw: bytes) -> str:
    """The name of a file of the template. It has to stay inside the project on every system."""
    try:
        name = raw.decode("utf-8")
    except UnicodeDecodeError as error:
        raise CreateError("TEMPLATE_INVALID", f"the name of a file is not UTF-8: {raw!r}") from error
    parts = name.split("/")
    if not name.isprintable() or "\\" in name or ":" in name or any(part in ("", ".", "..") or part.lower() == ".git" for part in parts):
        raise CreateError("TEMPLATE_INVALID", f"{name!r} is no name for a file of a project")
    return name


# The plan -------------------------------------------------------------------------------------------------

def check_output(text: str, root: Path) -> Path:
    """The absolute path of the new directory, with the links of its parent resolved. Nothing is there yet."""
    given = Path(text)
    if not text.strip() or any(unicodedata.category(letter) in ("Cc", "Cs") for letter in text) or given.name in ("", "..") or given.parts[0].startswith("~"):
        raise CreateError("INVALID_OUTPUT_PATH", f"{text!r} does not name a new directory. Give its path in full; ~ is not expanded")
    place = given.absolute().parent
    try:
        parent = place.resolve(strict=True)
        output = parent / given.name
    except PermissionError as error:
        raise CreateError("PERMISSION_DENIED", f"{place} cannot be looked at: {error.strerror}") from error
    except (OSError, RuntimeError) as error:
        raise CreateError("INVALID_OUTPUT_PATH", f"the directory {place} does not exist. Make it first") from error
    if not parent.is_dir():
        raise CreateError("INVALID_OUTPUT_PATH", f"{place} is not a directory")
    if ".git" in parent.parts or any(same_place(directory, root) for directory in (output, parent, *parent.parents)):
        raise CreateError("INVALID_OUTPUT_PATH", f"{output} is inside the template or the data of a repository. Choose a directory outside of {root}")
    try:
        os.lstat(output)  # also finds a link that leads nowhere
    except FileNotFoundError:
        if not os.access(parent, os.W_OK | os.X_OK):
            raise CreateError("PERMISSION_DENIED", f"there is no permission to write into {parent}") from None
        return output
    except PermissionError as error:
        raise CreateError("PERMISSION_DENIED", f"{output} cannot be looked at: {error.strerror}") from error
    except OSError as error:
        raise CreateError("INVALID_OUTPUT_PATH", f"{given.name} cannot be the name of a directory: {error.strerror}") from error
    raise CreateError("OUTPUT_ALREADY_EXISTS", f"{output} exists already, and nothing there is ever replaced. Choose another name")


def make_plan(root: Path, name: str, output: Path, copyright_line: str | None, git_init: bool, report: Report) -> Project:
    """Read the template and decide about each file. Nothing is written."""
    commit = Commit(root)
    report.revision = commit.revision
    try:
        source = commit.source
        report.template = project.read(source.text(init.SETTINGS)).name
        plan = init.plan_of(source, name, copyright_line)
        contents = init.content_of(source, plan)
    except (ToolError, tomllib.TOMLDecodeError, UnicodeDecodeError) as error:
        raise CreateError("TEMPLATE_INVALID", f"this is no template that a project can be made from: {error}") from error
    if plan.own:
        raise CreateError("TEMPLATE_INVALID", f"{init.CLASS_LIST} does not say what to do with {', '.join(plan.own[:5])}{' and others' if len(plan.own) > 5 else ''}")
    if set(plan.new) & set(source.files):
        raise CreateError("INVALID_PROJECT_NAME", f"{name} is the name of the example design. Choose the name of your own")
    kept_out = [file for file in contents if any(fnmatch.fnmatchcase(f"/{file}", pattern) for pattern in KEPT_OUT)]
    if kept_out:
        raise CreateError("TEMPLATE_INVALID", f"{kept_out[0]} looks like a secret, a local setting or the output of a tool, and the template has it in its commit")
    if run_git(root, "status", "--porcelain").stdout.strip():
        report.warn("TEMPLATE_HAS_LOCAL_CHANGES", f"the template has changes that are not committed. The project is made from its commit {commit.revision[:12]}, without them")
    if run_git(output.parent, "rev-parse", "--show-toplevel").returncode == 0:
        report.warn("OUTPUT_INSIDE_REPOSITORY", f"{output.parent} belongs to another Git repository, so the project would lie inside of it")
    files = {file: File(content, file in commit.executable, GENERATED if file in plan.written else RELINKED if file in plan.relinked else COPIED)
             for file, content in sorted(contents.items())}
    return Project(name, output, commit.revision, copyright_line, git_init, files, frozenset(file for files_of in plan.removed.values() for file in files_of))


# Writing --------------------------------------------------------------------------------------------------

@contextlib.contextmanager
def stoppable() -> Iterator[None]:
    """A request to end the process becomes an exception, so that the temporary files are taken away and the caller gets its answer."""
    if threading.current_thread() is not threading.main_thread():
        yield
        return
    before = {}
    for number in [getattr(signal, name) for name in SIGNALS if hasattr(signal, name)]:
        if signal.getsignal(number) is not signal.SIG_IGN:  # nohup lets a process ignore SIGHUP, and that stays so
            before[number] = signal.signal(number, signal.default_int_handler)
    try:
        yield
    finally:
        for number, handler in before.items():
            signal.signal(number, handler)


@contextlib.contextmanager
def signals_wait() -> Iterator[None]:
    """A request to end the process waits for the end of this block. Windows cannot do this, and ends a process without asking."""
    if not hasattr(signal, "pthread_sigmask"):
        yield
        return
    before = signal.pthread_sigmask(signal.SIG_BLOCK, [getattr(signal, name) for name in SIGNALS])
    try:
        yield
    finally:
        signal.pthread_sigmask(signal.SIG_SETMASK, before)


def hold_signals() -> None:
    """From here on nothing stops the command: the project is there as a whole or not at all, and the report says which."""
    if threading.current_thread() is threading.main_thread():
        for name in SIGNALS:
            if hasattr(signal, name):
                signal.signal(getattr(signal, name), signal.SIG_IGN)


def write_files(made: Path, files: dict[str, File]) -> None:
    os.mkdir(made)
    for name, file in files.items():
        target = made / name
        target.parent.mkdir(parents=True, exist_ok=True)
        handle = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_EXCL | getattr(os, "O_NOFOLLOW", 0), 0o777 if file.executable else 0o666)
        with open(handle, "wb") as stream:
            stream.write(file.content)


def validate(made: Path, wanted: Project) -> None:
    """Read the directory back. It has the files of the plan and nothing else, and it is a project."""
    found: dict[str, Path] = {}
    for place, directories, names in os.walk(made):
        for entry in (Path(place) / name for name in [*directories, *names]):
            kind = os.lstat(entry).st_mode
            if stat.S_ISREG(kind):
                found[entry.relative_to(made).as_posix()] = entry
            elif not stat.S_ISDIR(kind):
                raise CreateError("VALIDATION_FAILED", f"{entry.relative_to(made)} is neither a file nor a directory")
    problems = [f"{name} is missing" for name in wanted.files if name not in found] + [f"{name} does not belong here" for name in found if name not in wanted.files]
    problems += [f"{name} is not as it was written" for name, file in wanted.files.items() if name in found and found[name].read_bytes() != file.content]
    problems += [f"{name} belongs to the template alone" for name in found if name in wanted.left_out]
    problems += [f"{name} is missing" for name in (README, GUIDE, wanted.specification, init.SETTINGS) if name not in wanted.files]
    if not problems:
        try:
            settings = project.load(made / init.SETTINGS)
            if settings.is_template or settings.name != wanted.name:
                problems.append("project.toml is not that of the project")
            for name in (init.BLOCKS, init.SIMULATIONS):
                tomllib.loads((made / name).read_text(encoding="utf-8"))
            with zipfile.ZipFile(made / wanted.specification) as package:
                if package.testzip() or "word/document.xml" not in package.namelist():
                    problems.append(f"{wanted.specification} is no Word file")
        except (ToolError, ValueError, zipfile.BadZipFile) as error:
            problems.append(str(error))
    if problems:
        raise CreateError("VALIDATION_FAILED", "the new project is not as planned, and it was not published: " + "; ".join(problems[:5]))


def start_repository(made: Path) -> None:
    done = run_git(made, "init", "--quiet")
    if done.returncode != 0 or not (made / ".git").is_dir():
        raise CreateError("GIT_INIT_FAILED", f"git init failed, and the project was not published: {said(done)}")


def publish(made: Path, output: Path) -> None:
    """Give the finished directory its name.

    A rename alone would replace an empty directory of somebody else. So mkdir takes the name first, which fails when
    anything has it. The rename can then replace nothing but this empty directory: it fails as soon as a file is in it.
    """
    taken = CreateError("OUTPUT_ALREADY_EXISTS", f"{output} appeared while the project was made, and it was left as it is")
    try:
        os.mkdir(output)
    except FileExistsError as error:
        raise taken from error
    try:
        os.rename(made, output)
    except OSError as error:
        with contextlib.suppress(OSError):
            os.rmdir(output)  # takes away an empty directory alone
        if error.errno in (errno.ENOTEMPTY, errno.EEXIST, errno.ENOTDIR):
            raise taken from error
        raise


def make(wanted: Project, report: Report) -> None:
    """Write the project beside its place, look at it, and publish it. After a failure nothing of it is left."""
    holder = None
    try:
        try:
            with signals_wait():  # or the directory is there, and nobody knows its name
                holder = Path(tempfile.mkdtemp(prefix=TEMPORARY, dir=wanted.output.parent))
            made = holder / wanted.output.name
            write_files(made, wanted.files)
            validate(made, wanted)
            if wanted.git_init:
                start_repository(made)
            hold_signals()
            publish(made, wanted.output)
        finally:
            hold_signals()
            if holder is not None:
                shutil.rmtree(holder, ignore_errors=True)
                if os.path.lexists(holder):
                    report.warn("TEMPORARY_FILES_LEFT", f"{holder} could not be removed. Nothing needs it, so delete it")
    except OSError as error:
        code = "PERMISSION_DENIED" if error.errno in (errno.EACCES, errno.EPERM, errno.EROFS) else "GENERATION_FAILED"
        raise CreateError(code, f"the project could not be written beside {wanted.output}: {error.strerror or error}") from error


# The command ----------------------------------------------------------------------------------------------

class Parser(argparse.ArgumentParser):
    def error(self, message: str) -> Any:
        raise CreateError("INVALID_ARGUMENTS", message)


def parser() -> Parser:
    made = Parser(prog="dv.py create", allow_abbrev=False, description="Make a project in a new directory. The template stays as it is.")
    made.add_argument("--name", required=True, help="the name of your design, such as my_dma")
    made.add_argument("--output", required=True, help="the new directory. It must not exist, and its parent must")
    made.add_argument("--copyright", help="the first line of your source files, such as 'Copyright 2026 Example Corp.'. The check licence then looks for it")
    made.add_argument("--git-init", action="store_true", help="make a Git repository of the project. Nothing is staged or committed")
    made.add_argument("--list", action="store_true", help="name every file of the project")
    made.add_argument("--json", action="store_true", help="write one JSON document to the standard output")
    made.add_argument("--apply", action="store_true", help="do it. Without this option the command only shows what it would do")
    made.add_argument("--expect-plan-id", metavar="ID", help="stop when the plan is not the one with this planId, which a preview gave")
    return made


def check_arguments(options: argparse.Namespace, root: Path) -> tuple[Path | None, list[CreateError]]:
    """Everything that is wrong with the arguments, so that a form can show all of it at once."""
    output, errors = None, []
    for code, check, value in (("INVALID_PROJECT_NAME", init.check_name, options.name), ("INVALID_COPYRIGHT", init.check_copyright, options.copyright)):
        try:
            if value is not None:
                check(value)
        except ValueError as error:
            errors.append(CreateError(code, str(error)))
    if options.expect_plan_id is not None and not PLAN_ID.fullmatch(options.expect_plan_id):
        errors.append(CreateError("INVALID_ARGUMENTS", "--expect-plan-id takes the planId of a preview, sha256: and 64 digits"))
    try:
        output = check_output(options.output, root)
    except CreateError as error:
        errors.append(error)
    return output, errors


def clean(text: str | None) -> str | None:
    """Text that every reader of JSON takes. An argument may have bytes that are no UTF-8."""
    return None if text is None else text.encode("utf-8", "replace").decode("utf-8")


def document(report: Report, status: str, wanted: Project | None, errors: Sequence[CreateError], every: bool) -> dict[str, Any]:
    made: dict[str, Any] = {"schema": SCHEMA, "status": status, "project": {"name": clean(report.name), "output": clean(report.output)},
                            "template": {"name": report.template, "revision": report.revision}}
    if wanted is not None and status != ERROR:
        made |= {"planId": wanted.plan_id, "summary": {"files": len(wanted.files), "directories": len(wanted.directories)},
                 "entryPoints": {"readme": README, "specification": wanted.specification, "guide": GUIDE}}
        if every:
            made["files"] = [{"path": name, "origin": file.origin} for name, file in wanted.files.items()]
    return made | {"warnings": [{"code": item["code"], "message": clean(item["message"])} for item in report.warnings],
                   "errors": [{"code": error.code, "message": clean(str(error))} for error in errors]}


def describe(wanted: Project, status: str, every: bool) -> str:
    lines = [f"{'create' if status == PREVIEW else 'created':<8} {wanted.output}", f"{'from':<8} the commit {wanted.revision[:12]} of the template"]
    for origin, what in ((COPIED, "as the template has them"), (RELINKED, "documents, with links to what a project does not have"), (GENERATED, f"for {wanted.name}: the first documents, the settings and the specification")):
        names = [name for name, file in wanted.files.items() if file.origin == origin]
        lines.append(f"{origin:<9} {len(names):4} files  {what}")
        lines += [f"{'':<22} {name}" for name in names] if every else []
    lines += [f"The first line of a source file: {wanted.copyright_line or 'not checked. Give --copyright to set it'}", f"planId: {wanted.plan_id}", ""]
    if status == PREVIEW:
        return "\n".join([*lines, "This is a preview, and nothing was written. --apply does it, --list names the files."])
    return "\n".join([*lines, "Next:", f"  1. Go to {wanted.output}.",
                      "  2. Look at the files, and commit them." if wanted.git_init else "  2. git init, then commit the files. The checks of the project ask Git for its files.",
                      f"  3. Write the specification, {wanted.specification}, and go on with {GUIDE}."])


def main(arguments: Sequence[str], root: Path) -> int:
    with stoppable():
        return answer(arguments, root)


def answer(arguments: Sequence[str], root: Path) -> int:
    report, errors, wanted, status, options = Report(), [], None, ERROR, None
    as_json = "--json" in arguments  # also when the arguments cannot be read
    try:
        if not POSIX:
            raise CreateError("TOOL_MISSING", "Windows itself is not supported. Run the command in WSL")
        options = parser().parse_args(arguments)
        report.name, report.output = options.name, options.output
        output, errors = check_arguments(options, root)
        if output is not None:
            report.output = str(output)
        if not errors:
            copyright_line = None if options.copyright is None else init.check_copyright(options.copyright)
            wanted = make_plan(root, options.name, output, copyright_line, options.git_init, report)
            if options.expect_plan_id not in (None, wanted.plan_id):
                raise CreateError("TEMPLATE_CHANGED", "the template or an argument is not the one of the preview, so the project would be another. Look at a new preview")
            if options.apply:
                make(wanted, report)
            status = CREATED if options.apply else PREVIEW
    except CreateError as error:
        errors = [error]
    except KeyboardInterrupt:
        errors = [CreateError("INTERRUPTED", "the command was stopped, and no project was made")]
    except Exception as error:  # a caller gets its answer also when this script is wrong
        traceback.print_exc()
        errors = [CreateError("GENERATION_FAILED", f"an unexpected error, {type(error).__name__}: {error}")]
    hold_signals()
    if as_json:
        print(json.dumps(document(report, status, wanted, errors, bool(options and options.list)), indent=2))
    elif wanted is not None and status != ERROR:
        print(describe(wanted, status, options.list))
    for item in report.warnings:
        print(f"dv.py create: warning: {item['code']}: {clean(item['message'])}", file=sys.stderr)
    for error in errors:
        print(f"dv.py create: {error.code}: {clean(str(error))}", file=sys.stderr)
    return ERRORS[errors[0].code] if errors else 0
