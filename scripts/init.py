# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Make a project out of a copy of the template: `dv.py init`. scripts/create.py shares what stands here.

init/files.toml sorts every file of the template into four classes:

    example      belongs to the example cmd_dma. It is removed
    development  is about the development of the template. It is removed
    replaced     is written anew, from init/*.tmpl or by this script
    shared       stays. In the documents, links to a removed file go to the repository of the template

Only files that stand in this list are touched. A file that the list does not have belongs to the user.
Nothing is staged, committed or pushed.
"""

from __future__ import annotations

import dataclasses
import json
import os
import re
import shutil
import subprocess
import tomllib
import urllib.parse
from dataclasses import dataclass
from pathlib import Path
from typing import Callable

import project
from toolchain import ToolError

SCHEMA = "kirimasim-uvm-template.init/1"
EXAMPLE, DEVELOPMENT, REPLACED, SHARED = CLASSES = ("example", "development", "replaced", "shared")
DOCUMENTS = [f"{name}{end}" for name in ("README", "AGENTS", "CLAUDE", "HANDOFF") for end in (".md", ".ja.md")]
BLOCKS, SIMULATIONS, SETTINGS = "docs/strategy/blocks.toml", "tb/sim.toml", "project.toml"
SPECIFICATION, CLASS_LIST = "docs/templates/spec_template.docx", "init/files.toml"
KEPT_BLOCK = "sync_fifo"
# https://github.com/a/b, git@github.com:a/b.git and ssh://git@ssh.github.com:443/a/b name one repository.
ADDRESS = re.compile(r"(?:[a-z+]+://)?(?:[^@/]+@)?(?:www\.|ssh\.)?([^/:]+)(?::\d+(?=/))?[:/]+(.+?)(?:\.git)?/*", re.IGNORECASE)
FENCE = re.compile(r"^\s*(`{3,}|~{3,})")
CODE_SPAN = re.compile(r"(`+)(?!`).*?(?<!`)\1(?!`)")
TARGET = re.compile(r"(\]\(\s*<?)([^)>\s]+)")


class InitError(ToolError):
    """The repository is not a fresh copy of the template, or the list of its files is wrong."""


@dataclass(frozen=True)
class Source:
    """The files of the template, apart from where they are kept: their names, and a way to read one."""
    files: list[str]
    read: Callable[[str], bytes]

    def text(self, name: str) -> str:
        return self.read(name).decode("utf-8").replace("\r\n", "\n").replace("\r", "\n")


@dataclass(frozen=True)
class Plan:
    name: str
    template: project.Project      # the settings of the template
    removed: dict[str, list[str]]  # class: the files
    written: dict[str, bytes]      # the new content of the replaced files, and of the new ones
    relinked: dict[str, tuple[str, int]]  # document: its new text and the number of links
    kept: int
    own: list[str]                 # files that the template does not have
    new: list[str]                 # files that do not exist yet
    obstacles: list[str]


def check_name(text: str) -> str:
    if not re.fullmatch(r"[a-z][a-z0-9_]*", text):
        raise ValueError(f"{text!r} is not a name of small letters, digits and _, with a letter first")
    return text


def check_copyright(text: str) -> str:
    if not text.strip() or not text.isprintable() or "`" in text:
        raise ValueError("give one line of text, without a backquote")
    return text.strip()


def read_classes(root: Path) -> dict[str, list[str]]:
    return classes_from((root / CLASS_LIST).read_text(encoding="utf-8"))


def classes_from(text: str) -> dict[str, list[str]]:
    data = tomllib.loads(text)
    if data.pop("schema", None) != SCHEMA or set(data) != set(CLASSES):
        raise InitError(f"{CLASS_LIST}: it needs the schema {SCHEMA} and the lists {', '.join(CLASSES)}")
    return data


def classes_of(name: str, classes: dict[str, list[str]]) -> list[str]:
    """The classes whose entries fit this file. An entry that ends with / stands for the rest of a directory: a line of the file itself goes first."""
    named = [label for label, entries in classes.items() for entry in entries if name == entry]
    return named or [label for label, entries in classes.items() for entry in entries if entry.endswith("/") and name.startswith(entry)]


def git(root: Path, *arguments: str) -> str:
    done = subprocess.run(["git", "-C", str(root), *arguments], capture_output=True, text=True)
    if done.returncode != 0:
        raise InitError(f"git {arguments[0]}: {done.stderr.strip() or 'it failed'}")
    return done.stdout


def tracked(root: Path) -> list[str]:
    return [name for name in git(root, "ls-files", "-z").split("\0") if name and (root / name).is_file()]


def same_repository(one: str, other: str) -> bool:
    found = [ADDRESS.fullmatch(address.strip()) for address in (one, other)]
    return all(found) and found[0][1].lower() == found[1][1].lower() and found[0][2].lower() == found[1][2].lower()


def obstacles(root: Path, template: str, new: list[str]) -> list[str]:
    """Why --apply must not write here."""
    found = []
    if git(root, "status", "--porcelain").strip():
        found.append("there are changes that are not committed. Commit them, so that git can undo what init does")
    remotes = git(root, "remote").split()
    if "origin" in remotes and same_repository(git(root, "remote", "get-url", "origin"), template):
        found.append("origin is the repository of the template itself, and this is no copy of it")
    return found + [f"{name} is there already" for name in new if (root / name).exists()]


def relink(text: str, document: str, removed: set[str], left: set[str], repository: str) -> tuple[str, int]:
    """The text with each link to a removed file pointing into the repository of the template."""
    count = 0

    def target(match: re.Match[str]) -> str:
        nonlocal count
        link, _, anchor = match[2].partition("#")
        if not link or re.match(r"[a-z][a-z0-9+.-]*:", link, re.IGNORECASE):
            return match[0]
        name = os.path.normpath(os.path.join(os.path.dirname(document), urllib.parse.unquote(link)))
        emptied = any(file.startswith(name + "/") for file in removed) and not any(file.startswith(name + "/") for file in left)
        if name not in removed and not emptied:
            return match[0]
        count += 1
        return f"{match[1]}{repository}/{'tree' if emptied else 'blob'}/main/{urllib.parse.quote(name)}{'#' + anchor if anchor else ''}"

    lines, fence = [], ""
    for line in text.splitlines(keepends=True):
        mark = FENCE.match(line)
        if fence or mark:
            if not fence:
                fence = mark[1]
            elif mark and mark[1].startswith(fence):
                fence = ""
            lines.append(line)
            continue
        parts, at = [], 0
        for span in CODE_SPAN.finditer(line):  # a command in a code span is not a link
            parts += [TARGET.sub(target, line[at:span.start()]), span[0]]
            at = span.end()
        lines.append("".join([*parts, TARGET.sub(target, line[at:])]))
    return "".join(lines), count


def blocks_of_a_project(text: str) -> str:
    """The block list with its head and the one block that stays. The pairs of an [[equivalence]] belong to the example."""
    head, *entries = re.split(r"(?m)^(?=\[\[\w+\]\]$)", text)
    kept = [entry for entry in entries if entry.startswith("[[block]]") and tomllib.loads(entry)["block"][0]["name"] == KEPT_BLOCK]
    if len(kept) != 1:
        raise InitError(f"{BLOCKS} has no block {KEPT_BLOCK}")
    return head + kept[0].rstrip() + "\n"


def simulations_of_a_project(text: str) -> str:
    """The head of the list of the testbenches. A new project has no testbench yet."""
    return re.split(r"(?m)^(?=\[\[\w+\]\]$)", text)[0].rstrip() + "\n"


def settings_of_a_project(name: str, copyright_line: str | None, repository: str) -> str:
    def quoted(text: str) -> str:
        return json.dumps(text, ensure_ascii=False)
    return f"""# What this repository is, and which rules its checks enforce. docs/manual/REFERENCE.md explains the keys.

schema = {quoted(project.SCHEMA)}
name = {quoted(name)}
role = "project"
authors = {quoted(name)}  # the author that the scripts write into a workbook

[template]
repository = {quoted(repository)}

[licence]
# The first lines of each source file, and of each generated one. The files of the template keep theirs.
header = [{quoted(copyright_line) if copyright_line else ''}]

[checks]
licence_lines = {'true' if copyright_line else 'false'}
office_names = false
noreply_address = false
commit_messages = false
language_pairs = false
no_bold = false
"""


def fill(text: str, values: dict[str, str]) -> str:
    """A template of init/ with its {{words}} filled in."""
    unknown = sorted(set(re.findall(r"\{\{(\w*)\}\}", text)) - set(values))
    if unknown:
        raise InitError(f"init/: there is no value for {', '.join(unknown)}")
    return re.sub(r"\{\{(\w+)\}\}", lambda match: values[match[1]], text)


def make_plan(root: Path, name: str, copyright_line: str | None) -> Plan:
    """Everything that init will do. It reads the repository and changes nothing."""
    plan = plan_of(Source(tracked(root), lambda file: (root / file).read_bytes()), name, copyright_line)
    return dataclasses.replace(plan, obstacles=obstacles(root, plan.template.repository, plan.new))


def plan_of(source: Source, name: str, copyright_line: str | None) -> Plan:
    """What becomes of each file of the template in a project. It does not know where the files are kept."""
    settings, classes, files = project.read(source.text(SETTINGS)), classes_from(source.text(CLASS_LIST)), source.files
    if not settings.is_template:
        raise InitError("project.toml says that this repository is a project already")
    by_class: dict[str, list[str]] = {label: [] for label in CLASSES}
    own = []
    for file in files:
        labels = classes_of(file, classes)
        (by_class[labels[0]] if labels else own).append(file)
    removed = set(by_class[EXAMPLE] + by_class[DEVELOPMENT])
    specification = f"docs/dut/{name}_spec.docx"
    values = {"name": name, "repository": settings.repository,
              "licence": f"The files written for this project start with `{copyright_line}`." if copyright_line else
                         "The licence of the files written for this project is not decided yet. Write it here.",
              "licence_ja": f"この案件のために書いたファイルの先頭には `{copyright_line}` を書きます。" if copyright_line else
                            "この案件のために書いたファイルのライセンスは、まだ決まっていません。決めたらここに書きます。"}
    written = {document: fill(source.text(f"init/{document}.tmpl"), values).encode("utf-8") for document in DOCUMENTS}
    written[BLOCKS] = blocks_of_a_project(source.text(BLOCKS)).encode("utf-8")
    written[SIMULATIONS] = simulations_of_a_project(source.text(SIMULATIONS)).encode("utf-8")
    written[specification] = source.read(SPECIFICATION)
    # last, because a repository with this file is a project
    written[SETTINGS] = settings_of_a_project(name, copyright_line, settings.repository).encode("utf-8")
    left = {*files, specification} - removed
    relinked = {}
    for document in (file for file in by_class[SHARED] if file.endswith(".md")):
        text, count = relink(source.text(document), document, removed, left, settings.repository)
        if count:
            relinked[document] = (text, count)
    return Plan(name, settings, {label: by_class[label] for label in (EXAMPLE, DEVELOPMENT)}, written, relinked, len(by_class[SHARED]), own, [specification], [])


def content_of(source: Source, plan: Plan) -> dict[str, bytes]:
    """Every file of the project. It is what `apply` leaves in a copy."""
    removed = {name for files in plan.removed.values() for name in files}
    return {**{name: source.read(name) for name in source.files if name not in removed},
            **{name: text.encode("utf-8") for name, (text, _) in plan.relinked.items()}, **plan.written}


def describe(plan: Plan, copyright_line: str | None, every: bool) -> list[str]:
    links = sum(count for _, count in plan.relinked.values())
    rows = [("remove", plan.removed[EXAMPLE], "of the example cmd_dma"), ("remove", plan.removed[DEVELOPMENT], "on the development of the template"),
            ("rewrite", [name for name in plan.written if name not in plan.new], f"for {plan.name}: README, AGENTS, CLAUDE, HANDOFF, the lists of the blocks and the testbenches, and project.toml"),
            ("add", plan.new, "the template of a specification, for you to fill in")]
    lines = []
    for verb, files, what in rows:
        lines.append(f"{verb:<8} {len(files):4} {'file ' if len(files) == 1 else 'files'}  {what}")
        lines += [f"{'':<20} {name}" for name in files] if every else []
    lines.append(f"{'relink':<8} {links:4} links  in {len(plan.relinked)} documents, from removed files to the repository of the template")
    lines.append(f"{'keep':<8} {plan.kept:4} files  of the template" + (f", and {len(plan.own)} of your own" if plan.own else ""))
    lines.append(f"The first line of a source file: {copyright_line or 'not checked. Give --copyright to set it'}")
    return lines


def apply(root: Path, plan: Plan) -> None:
    for name, (text, _) in plan.relinked.items():
        (root / name).write_text(text, encoding="utf-8")
    for name in [name for files in plan.removed.values() for name in files]:
        (root / name).unlink()
        for directory in (root / name).parents:
            if directory == root or any(entry.name != "__pycache__" for entry in directory.iterdir()):
                break
            shutil.rmtree(directory)  # at most the caches of Python are in it
    for name, content in plan.written.items():
        (root / name).parent.mkdir(parents=True, exist_ok=True)
        (root / name).write_bytes(content)


def run(root: Path, name: str, copyright_line: str | None, every: bool, write: bool) -> int:
    plan = make_plan(root, name, copyright_line)
    if write and plan.obstacles:
        raise InitError("nothing was changed. " + "; ".join(plan.obstacles))
    print("\n".join(describe(plan, copyright_line, every)))
    if not write:
        print("\nThis is a preview, and nothing was changed. --apply does it, --list names the files.")
        for text in plan.obstacles:
            print(f"--apply would stop: {text}")
        return 0
    apply(root, plan)
    print(f"""
Done. Nothing is staged or committed. Look at it with "git status" and "git diff", then commit it.
To undo it before that: "git restore .", then delete {plan.new[0]}.

Next:
  1. Write the specification, {plan.new[0]}. docs/templates/ has the form in Japanese too.
  2. python3 scripts/dv.py vplan extract {plan.new[0]}
  3. Go on with docs/guide/building.md.
  python3 tools/local_ci.py runs every check. "none" means that there is nothing of that kind yet.""")
    return 0
