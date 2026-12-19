# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The entry point of the verification environment.

    python3 scripts/dv.py doctor
    python3 scripts/dv.py fetch-uvm [--archive <file>]
    python3 scripts/dv.py vplan extract <file.docx> [--out <directory>] [--check]

Later milestones add the other commands of section 12 of docs/PLAN.md. Exit codes: 0 done,
1 the command found a problem, 2 the command line is wrong.
"""

from __future__ import annotations

import argparse
import platform
import shutil
import sys
import tarfile
import tempfile
import urllib.error
import urllib.request
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Sequence

import toolchain
import vplan
from toolchain import ToolError

# The state of a tool. A tool that a later milestone needs may be missing without a problem.
OK, DIFFERS, MISSING, LATER = "ok", "DIFFERS", "MISSING", "not found"
CURRENT_NEEDS = ("M0",)


@dataclass(frozen=True)
class Finding:
    tool: str
    pinned: str
    found: str
    state: str


def _release(text: str) -> tuple[int, ...]:
    return tuple(int(part) for part in text.split("."))


def check_python(entry: dict[str, Any], running: tuple[int, int] | None = None) -> Finding:
    running = running or sys.version_info[:2]
    found = ".".join(map(str, running))
    pinned = f"{entry['version']} ({entry['minimum']} or later)"
    return Finding("python", pinned, found, OK if running >= _release(entry["minimum"]) else DIFFERS)


def check_kirimasim(entry: dict[str, Any]) -> Finding:
    pinned = f"{entry['version']} ({entry['commit'][:12]})"
    executable = toolchain.find_kirimasim()
    if executable is None:
        return Finding("kirimasim", pinned, "set KIRIMASIM or PATH", MISSING)
    try:
        version, commit = toolchain.kirimasim_version(executable)
    except ToolError as error:
        return Finding("kirimasim", pinned, str(error), DIFFERS)
    same = version == entry["version"] and entry["commit"].startswith(commit)
    return Finding("kirimasim", pinned, f"{version} ({commit})", OK if same else DIFFERS)


def check_uvm(lock: dict[str, Any]) -> Finding:
    pinned = lock["uvm"]["version"]
    home = toolchain.find_uvm(lock)
    if home is None:
        return Finding("uvm", pinned, "run dv.py fetch-uvm", MISSING)
    if toolchain.sha256_tree(home) != lock["uvm"]["tree_sha256"]:
        return Finding("uvm", pinned, "its files differ from the release", DIFFERS)
    return Finding("uvm", pinned, pinned, OK)


def check_package(name: str, entry: dict[str, Any]) -> Finding:
    from importlib import metadata
    try:
        found = metadata.version(name)
    except metadata.PackageNotFoundError:
        return Finding(name, entry["version"], f"needed from {entry['needed_from']}", _absent(entry))
    return Finding(name, entry["version"], found, OK if found == entry["version"] else DIFFERS)


def check_repository(name: str, entry: dict[str, Any]) -> Finding:
    pinned = entry["commit"][:12]
    path = toolchain.find_repository(name)
    if path is None:
        return Finding(name, pinned, f"needed from {entry['needed_from']}; set KIRIMA_TOOLS", LATER)
    try:
        commit = toolchain.repository_commit(path)
    except ToolError as error:
        return Finding(name, pinned, str(error), DIFFERS)
    return Finding(name, pinned, commit[:12], OK if commit == entry["commit"] else DIFFERS)


def _absent(entry: dict[str, Any]) -> str:
    return MISSING if entry["needed_from"] in CURRENT_NEEDS else LATER


def examine(lock: dict[str, Any]) -> list[Finding]:
    findings = []
    for name, entry in lock.items():
        if name == "python":
            findings.append(check_python(entry))
        elif name == "kirimasim":
            findings.append(check_kirimasim(entry))
        elif name == "uvm":
            findings.append(check_uvm(lock))
        elif "repository" in entry:
            findings.append(check_repository(name, entry))
        else:
            findings.append(check_package(name, entry))
    return findings


def doctor() -> int:
    findings = examine(toolchain.load_lock())
    print(f"{platform.system()} {platform.machine()}; pinned versions from {toolchain.LOCK_FILE.name}")
    width = max(len(item.tool) for item in findings)
    for item in findings:
        print(f"{item.state:<10} {item.tool:<{width}}  pinned {item.pinned}; found {item.found}"
              if item.state in (OK, DIFFERS) else f"{item.state:<10} {item.tool:<{width}}  pinned {item.pinned}; {item.found}")
    problems = [item for item in findings if item.state in (DIFFERS, MISSING)]
    print(f"{len(problems)} problem(s)")
    return 1 if problems else 0


def fetch_uvm(archive: Path | None) -> int:
    """Put the pinned UVM release under third_party/uvm/, from Accellera or from a given archive."""
    lock = toolchain.load_lock()
    entry, target = lock["uvm"], toolchain.uvm_directory(lock)
    if target.exists():
        if toolchain.sha256_tree(target) == entry["tree_sha256"]:
            print(f"UVM {entry['version']} is already in {target.relative_to(toolchain.ROOT)}")
            return 0
        raise ToolError(f"{target.relative_to(toolchain.ROOT)} differs from the release. Move it away, then run this again")
    target.parent.mkdir(parents=True, exist_ok=True)
    if archive is None:
        archive = target.parent / f"uvm-{entry['version']}.tar.gz"
        if not archive.is_file():
            _download(entry["archive"], archive, entry)
    _check_archive(archive, entry)
    _unpack(archive, target, entry)
    print(f"UVM {entry['version']} is in {target.relative_to(toolchain.ROOT)}")
    return 0


def _check_archive(archive: Path, entry: dict[str, Any]) -> None:
    if not archive.is_file():
        raise ToolError(f"there is no file {archive}")
    found = toolchain.sha256_file(archive)
    if found != entry["archive_sha256"]:
        raise ToolError(f"{archive.name} has SHA-256 {found}, and the release has {entry['archive_sha256']}")


def _download(url: str, archive: Path, entry: dict[str, Any]) -> None:
    print(f"fetching {url}")
    with tempfile.TemporaryDirectory(dir=archive.parent) as work:
        partial = Path(work) / archive.name
        try:
            with urllib.request.urlopen(url, timeout=60) as response, open(partial, "wb") as out:
                shutil.copyfileobj(response, out)
        except (urllib.error.URLError, TimeoutError, OSError) as error:
            raise ToolError(f"the download failed: {error}. Download the archive from {entry['page']} "
                            "and pass it with --archive") from error
        _check_archive(partial, entry)
        partial.replace(archive)


def _unpack(archive: Path, target: Path, entry: dict[str, Any]) -> None:
    """Unpack beside the target and rename at the end, so that a broken run leaves no half of a library."""
    with tempfile.TemporaryDirectory(dir=target.parent) as work:
        with tarfile.open(archive, "r:gz") as tar:
            tar.extractall(work, filter="data")
        root = Path(work) / entry["archive_root"]
        if not root.is_dir() or toolchain.sha256_tree(root) != entry["tree_sha256"]:
            raise ToolError("the unpacked files are not those of the release")
        root.replace(target)


def vplan_extract(docx: Path, out: Path, check: bool) -> int:
    """Write the text of a specification to spec.txt and spec.json, or compare them with the Word file."""
    path = docx.resolve()
    source = path.relative_to(toolchain.ROOT).as_posix() if path.is_relative_to(toolchain.ROOT) else path.name
    spec = vplan.extract(path)
    sha256 = toolchain.sha256_file(path)
    files = {out / "spec.txt": vplan.as_text(spec, source, sha256), out / "spec.json": vplan.as_json(spec, source, sha256)}
    print(f"{source}: {len(spec.sections)} sections, {len(spec.items)} paragraphs and rows")
    for what, count in sorted(spec.left_out.items()):
        print(f"left out: {count} {what}")
    for text in spec.comments:
        print(f"comment in the file: {text}")
    differing = [target for target, text in files.items() if not target.is_file() or target.read_text(encoding="utf-8") != text]
    if check:
        for target in differing:
            print(f"differs from the Word file: {target}")
        return 1 if differing else 0
    out.mkdir(parents=True, exist_ok=True)
    for target, text in files.items():
        target.write_text(text, encoding="utf-8")
        print(f"wrote {target}")
    return 0


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="dv.py", description="The entry point of the verification environment.")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("doctor", help="compare the tools present with tools.lock.json")
    fetch = commands.add_parser("fetch-uvm", help="fetch the pinned UVM release and check its SHA-256")
    fetch.add_argument("--archive", type=Path, help="an archive that you downloaded, instead of a download")
    plan = commands.add_parser("vplan", help="the verification plan").add_subparsers(dest="step", required=True)
    extract = plan.add_parser("extract", help="extract the text of a specification in Word")
    extract.add_argument("docx", type=Path, help="the specification, a .docx file without tracked changes")
    extract.add_argument("--out", type=Path, default=Path("vplan"), help="the directory of spec.txt and spec.json (default: vplan)")
    extract.add_argument("--check", action="store_true", help="compare the files with the specification and write nothing")
    options = parser.parse_args(argv)
    try:
        if options.command == "doctor":
            return doctor()
        if options.command == "fetch-uvm":
            return fetch_uvm(options.archive)
        return vplan_extract(options.docx, options.out, options.check)
    except (ToolError, vplan.SpecError) as error:
        print(f"dv.py: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
