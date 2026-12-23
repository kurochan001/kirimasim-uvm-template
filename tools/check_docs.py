# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Check the documents (section 14.2 of docs/PLAN.md).

    python3 tools/check_docs.py          links, pairs of languages, glossary entries, bold
    python3 tools/check_docs.py --run    the same, and run the commands marked to be run

A code block is run when `<!-- run -->` stands on the line before it. `<!-- run: kirimasim uvm -->`
names the tools the block needs; without them the block is reported as not run. `example` among them
says that the block is about the example of the template. A project made from the template has none, and
the block is then reported as having nothing to check. Each line of the block is one command, started as
a list of arguments and never through a shell.

project.toml may switch off two rules: the pairs of languages, and the ban on bold.

A document names the versions it was checked with in a line `Checked with: <tool> <version>, ...`.
A tool that is pinned by its commit alone is named with the first digits of it. When tools.lock.json has
another version or commit, the document is listed, to be checked again.

Exit codes: 0 no problem, 1 a problem, 3 no problem but a block was not run.
"""

from __future__ import annotations

import argparse
import importlib.util
import re
import shlex
import subprocess
import sys
import unicodedata
import urllib.parse
from dataclasses import dataclass
from pathlib import Path
from typing import Iterator, Sequence

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import project  # noqa: E402
import toolchain  # noqa: E402

FENCE = re.compile(r"^\s*(`{3,}|~{3,})(.*)$")
HEADING = re.compile(r"^(#{1,6})\s+(.*?)\s*#*\s*$")
LINK = re.compile(r"!?\[(?:[^\[\]]|\[[^\[\]]*\])*\]\(\s*<?([^)>\s]+)>?(?:\s+\"[^\"]*\")?\s*\)")
EXPLICIT_ANCHOR = re.compile(r"<a\s+(?:id|name)=\"([^\"]+)\"")
CODE_SPAN = re.compile(r"(`+)(?!`).*?(?<!`)\1(?!`)")
BOLD = re.compile(r"\*\*\S|(?<!\w)__[^\s_]")
RUN = re.compile(r"^\s*<!-- run(?::\s*([\w -]+?))?\s*-->\s*$")
COMMIT = re.compile(r"[0-9a-f]{40}")
CHECKED_WITH = re.compile(r"^Checked with: (.+?)\.?\s*$", re.MULTILINE)
SHELL_SYNTAX = re.compile(r"[|;&<>$`*?(){}]")


@dataclass(frozen=True)
class Block:
    line: int
    needs: tuple[str, ...]
    commands: tuple[tuple[str, ...], ...]


def documents(root: Path) -> list[Path]:
    """Every Markdown file that git tracks or would add."""
    done = subprocess.run(["git", "-C", str(root), "ls-files", "-z", "--cached", "--others", "--exclude-standard", "*.md"],
                          capture_output=True, check=True)
    names = {name.decode("utf-8") for name in done.stdout.split(b"\0") if name}
    return sorted(root / name for name in names if (root / name).is_file())


def prose(text: str) -> Iterator[tuple[int, str]]:
    """The numbered lines outside fenced code."""
    fence = ""
    for number, line in enumerate(text.splitlines(), 1):
        found = FENCE.match(line)
        if fence:
            if found and found[1].startswith(fence) and not found[2].strip():
                fence = ""
        elif found:
            fence = found[1]
        else:
            yield number, line


def slug(heading: str) -> str:
    """The anchor that GitHub gives a heading."""
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", heading).replace("`", "")
    kept = (char for char in text.strip().lower()
            if char in "-_ " or unicodedata.category(char)[0] in "LN" or unicodedata.category(char) in ("Mn", "Mc", "Pc"))
    return "".join(kept).replace(" ", "-")


def anchors(text: str) -> set[str]:
    found: set[str] = set()
    seen: dict[str, int] = {}
    for _, line in prose(text):
        found.update(EXPLICIT_ANCHOR.findall(line))
        heading = HEADING.match(line)
        if heading:
            base = slug(heading[2])
            count = seen.get(base, 0)
            seen[base] = count + 1
            found.add(f"{base}-{count}" if count else base)
    return found


def levels(text: str) -> list[int]:
    return [len(found[1]) for _, line in prose(text) if (found := HEADING.match(line))]


def partner(path: Path) -> Path:
    if path.name.endswith(".ja.md"):
        return path.with_name(path.name.removesuffix(".ja.md") + ".md")
    return path.with_name(path.name.removesuffix(".md") + ".ja.md")


def check_links(path: Path, text: str, root: Path) -> list[str]:
    problems = []
    for number, line in prose(text):
        for target in LINK.findall(CODE_SPAN.sub("", line)):
            if re.match(r"[a-z][a-z0-9+.-]*:", target, re.IGNORECASE):
                continue
            name, _, anchor = target.partition("#")
            where = f"{path.relative_to(root)}:{number}"
            file = (path.parent / urllib.parse.unquote(name)).resolve() if name else path
            if not file.is_relative_to(root) or not file.exists():
                problems.append(f"{where}: no file for the link {target}")
            elif anchor and file.suffix == ".md" and urllib.parse.unquote(anchor) not in anchors(file.read_text(encoding="utf-8")):
                kind = "glossary entry" if file.name.startswith("GLOSSARY") else "heading"
                problems.append(f"{where}: no {kind} for the link {target}")
    return problems


def check_static(paths: Sequence[Path], root: Path, pairs: bool = True, plain: bool = True) -> list[str]:
    """`pairs` and `plain` are the rules language_pairs and no_bold of project.toml."""
    problems = []
    for path in paths:
        text, name = path.read_text(encoding="utf-8"), path.relative_to(root)
        other = partner(path)
        if not pairs:
            pass
        elif not other.is_file():
            problems.append(f"{name}: there is no {other.name}")
        elif not path.name.endswith(".ja.md") and levels(text) != levels(other.read_text(encoding="utf-8")):
            problems.append(f"{name}: its headings and those of {other.name} differ in number or level")
        problems += [f"{name}:{number}: bold is not used" for number, line in prose(text) if plain and BOLD.search(CODE_SPAN.sub("", line))]
        problems += check_links(path, text, root)
    return problems


def stale(paths: Sequence[Path], root: Path, versions: dict[str, str]) -> list[str]:
    """The documents checked with another version than tools.lock.json has."""
    found = []
    for path in paths:
        for stated in CHECKED_WITH.findall(path.read_text(encoding="utf-8")):
            for item in stated.split(", "):
                tool, _, version = item.rpartition(" ")
                pinned = versions.get(tool.lower())
                if pinned is None or not (pinned == version or (COMMIT.fullmatch(pinned) and len(version) >= 7 and pinned.startswith(version))):
                    found.append(f"{path.relative_to(root)}: checked with {item}, {f'tools.lock.json has {pinned}' if pinned else 'which is not in tools.lock.json'}")
    return found


def run_blocks(path: Path, root: Path) -> tuple[list[Block], list[str]]:
    """The blocks marked to be run, and the problems of the marks."""
    blocks, problems = [], []
    lines = path.read_text(encoding="utf-8").splitlines()
    for index, line in enumerate(lines):
        mark = RUN.match(line)
        if not mark:
            continue
        where = f"{path.relative_to(root)}:{index + 1}"
        fence = FENCE.match(lines[index + 1]) if index + 1 < len(lines) else None
        if not fence:
            problems.append(f"{where}: no code block follows the mark")
            continue
        body = []
        for inner in lines[index + 2:]:
            if inner.strip() == fence[1]:
                break
            body.append(inner)
        commands = []
        for command in "\n".join(body).replace("\\\n", " ").splitlines():
            if not command.strip() or command.lstrip().startswith("#"):
                continue
            if SHELL_SYNTAX.search(command):
                problems.append(f"{where}: needs a shell, so it cannot be run: {command.strip()}")
            else:
                commands.append(tuple(shlex.split(command)))
        blocks.append(Block(index + 1, tuple((mark[1] or "").split()), tuple(commands)))
    return blocks, problems


def present_tools() -> set[str]:
    lock = toolchain.load_lock()
    found = {name for name in lock if toolchain.find_repository(name)}
    if toolchain.find_kirimasim():
        found.add("kirimasim")
    if toolchain.find_uvm(lock):
        found.add("uvm")
    if importlib.util.find_spec("openpyxl"):
        found.add("openpyxl")
    if project.load().is_template:
        found.add("example")
    return found


def run_documents(paths: Sequence[Path], root: Path) -> tuple[list[str], list[str]]:
    """Run the marked blocks. Returns the problems and the blocks that were not run."""
    problems, not_run = [], []
    for path in paths:
        blocks, _ = run_blocks(path, root)
        for block in blocks:
            where = f"{path.relative_to(root)}:{block.line}"
            # A block may fetch what the next one needs, so look at the tools each time.
            missing = [need for need in block.needs if need not in present_tools()]
            if "example" in missing:
                print(f"nothing to check: {where} is about the example of the template")
                continue
            if missing:
                not_run.append(f"{where}: not run, without {', '.join(missing)}")
                continue
            for command in block.commands:
                program = [sys.executable] if command[0] == "python3" else [command[0]]
                done = subprocess.run([*program, *command[1:]], cwd=root, capture_output=True, text=True, errors="replace", timeout=900)
                if done.returncode != 0:
                    last = (done.stdout + done.stderr).strip().splitlines()[-1:]
                    problems.append(f"{where}: exit code {done.returncode}: {shlex.join(command)}: {''.join(last)}")
                    break
            else:
                print(f"ran {where}")
    return problems, not_run


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Check the documents.")
    parser.add_argument("--run", action="store_true", help="also run the code blocks marked to be run")
    options = parser.parse_args(argv)
    paths, checks = documents(ROOT), project.load().checks
    problems, not_run = check_static(paths, ROOT, checks["language_pairs"], checks["no_bold"]), []
    for name in ("language_pairs", "no_bold"):
        if not checks[name]:
            print(f"off in project.toml: {name}")
    # The Japanese version repeats the commands of the main version, which are run once.
    main_versions = [path for path in paths if not path.name.endswith(".ja.md")]
    for path in paths:
        problems += run_blocks(path, ROOT)[1]
    if options.run:
        failed, not_run = run_documents(main_versions, ROOT)
        problems += failed
    versions = {name: entry.get("version") or entry["commit"] for name, entry in toolchain.load_lock().items() if "version" in entry or "commit" in entry}
    for line in stale(main_versions, ROOT, versions):
        print(f"check again: {line}")
    for line in not_run + problems:
        print(line)
    print(f"{len(paths)} documents, {len(problems)} problem(s), {len(not_run)} block(s) not run")
    return 1 if problems else 3 if not_run else 0


if __name__ == "__main__":
    sys.exit(main())
