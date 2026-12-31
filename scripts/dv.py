# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The entry point of the verification environment. docs/guide/dv-py.md explains how it works.

    python3 scripts/dv.py init --name <block> [--copyright <line>] [--list] [--apply]
    python3 scripts/dv.py create --name <block> --output <new directory> [--json] [--apply] ...
    python3 scripts/dv.py doctor [--uvm accellera|kirima|kirima-fix]
    python3 scripts/dv.py fetch-uvm [--archive <file>] [--uvm <mode>]
    python3 scripts/dv.py vplan extract <file.docx> [--out <directory>] [--check]
    python3 scripts/dv.py vplan template --kind items|plan --out <file.xlsx> [--headings ja] [--check]
    python3 scripts/dv.py vplan registers [--registers <file.toml>]
    python3 scripts/dv.py vplan check [--signoff]
    python3 scripts/dv.py vplan diff <file.docx> [--mark]
    python3 scripts/dv.py vplan export [--check]
    python3 scripts/dv.py vplan restore <copy.toml> --out <file.xlsx>
    python3 scripts/dv.py vplan sources
    python3 scripts/dv.py vplan assess [--assessment <assess.json>]
    python3 scripts/dv.py vplan progress <regression directory> ... [--coverage <summary.json>] [--week <n>]
    python3 scripts/dv.py assess [--block <name> ...] [--out <directory>] [--max-depth <n>] [--unr <directory>]
    python3 scripts/dv.py formal --out <new directory> [--block <name> ...] [--checker native|fork] [--depth <n>]
    python3 scripts/dv.py build [--name <build> ...] [--cov] [--uvm <mode>]
    python3 scripts/dv.py sim --test <name> [--seed <n>] [--uvm <mode>] [--sync-random] [--waves] [--cov] [--out <directory>]
    python3 scripts/dv.py cov-report <directory> ... [--out <directory>] [--file <list>]
    python3 scripts/dv.py unr --out <new directory> [--block <name> ...] [--coverage <directory>]
    python3 scripts/dv.py perf <run directory> [--commands <n>]
    python3 scripts/dv.py regress --out <new directory> [--tag <tag> ...] [--uvm <mode>] [--sync-random] [--evidence] [--formal] [--master-seed <n>] [--wave-rerun]
    python3 scripts/dv.py signoff --regression <directory> [--nightly <directory> ...] [--mutants <file>] --out <file.md>
    python3 scripts/dv.py figures <report> --figures <file.toml> --source <name>=<file> ...

Each command has --help. Run them from the top of the repository: some defaults are paths below the
current directory. Section 12 of docs/PLAN.md lists the commands. Exit codes: 0 done, 1 the command found a
problem, 2 the command line is wrong, 3 a part was not run, 4 nothing to check (dv.py formal alone).
"""

from __future__ import annotations

import argparse
import dataclasses
import json
import os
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


def refuse_create(arguments: Sequence[str], code: str, message: str) -> None:
    """Answer `create` where scripts/create.py cannot: with a Python that is too old for it, or in a project, which has it no more."""
    if "--json" in arguments:
        print(json.dumps({"schema": "kirimasim-uvm-template.create/1", "status": "error", "project": {"name": None, "output": None},
                          "template": {"name": None, "revision": None}, "warnings": [], "errors": [{"code": code, "message": message}]}, indent=2))
    print(f"dv.py create: {code}: {message}", file=sys.stderr)


if __name__ == "__main__":
    if sys.version_info < (3, 12):
        too_old = f"Python 3.12 or later is needed, and this is {platform.python_version()} at {sys.executable}"
        if sys.argv[1:2] != ["create"]:
            sys.exit(f"dv.py: {too_old}")
        refuse_create(sys.argv[2:], "TOOL_MISSING", too_old)
        sys.exit(3)
    if sys.argv[1:2] == ["create"]:
        sys.dont_write_bytecode = True  # the template stays as it is, down to the caches of Python

import tomllib  # not above: an older Python has to reach the check of its version

import assess
import copies
import cov_report
import figures
import formal
import gen_regs
import items
import items_check
import perf
import plan
import plan_check
import progress
import project
import regression
import signoff
import sim
import toolchain
import unr
import vplan
from toolchain import NotRun, ToolError

# The state of a tool. A tool that a later milestone needs may be missing without a problem.
OK, DIFFERS, MISSING, LATER = "ok", "DIFFERS", "MISSING", "not found"
CURRENT_NEEDS = ("M0", "M1b")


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


def check_uvm(lock: dict[str, Any], uvm: str = "accellera") -> Finding:
    entry = toolchain.uvm_release(lock, uvm)
    pinned = entry["version"]
    name = "uvm" if uvm == "accellera" else "kirima-uvm"
    try:
        home = toolchain.find_uvm(lock, uvm)
    except ToolError as error:
        return Finding(name, pinned, str(error), DIFFERS)
    if home is None:
        return Finding(name, pinned, toolchain.no_uvm(uvm), MISSING)
    if uvm == "accellera" and toolchain.sha256_tree(home) != entry["tree_sha256"]:
        return Finding(name, pinned, "its files differ from the release", DIFFERS)
    return Finding(name, pinned, pinned, OK)


def check_package(name: str, entry: dict[str, Any]) -> Finding:
    from importlib import metadata
    try:
        found = metadata.version(name)
    except metadata.PackageNotFoundError:
        return Finding(name, entry["version"], "run python3 -m pip install --require-hashes -r requirements.txt", _absent(entry))
    return Finding(name, entry["version"], found, OK if found == entry["version"] else DIFFERS)


def check_repository(name: str, entry: dict[str, Any]) -> Finding:
    pinned = entry["commit"][:12]
    path = toolchain.find_repository(name)
    if path is None:
        return Finding(name, pinned, "not in KIRIMA_TOOLS" if os.environ.get("KIRIMA_TOOLS") else "set KIRIMA_TOOLS", LATER)
    try:
        commit = toolchain.repository_commit(path)
    except ToolError as error:
        return Finding(name, pinned, str(error), DIFFERS)
    return Finding(name, pinned, commit[:12], OK if commit == entry["commit"] else DIFFERS)


def _absent(entry: dict[str, Any]) -> str:
    return MISSING if entry["needed_from"] in CURRENT_NEEDS else LATER


def examine(lock: dict[str, Any], uvm: str = "accellera") -> list[Finding]:
    findings = []
    for name, entry in lock.items():
        if name == "python":
            findings.append(check_python(entry))
        elif name == "kirimasim":
            findings.append(check_kirimasim(entry))
        elif name == "uvm":
            findings.append(check_uvm(lock, uvm))
        elif "repository" in entry:
            findings.append(check_repository(name, entry))
        else:
            findings.append(check_package(name, entry))
    return findings


def doctor(uvm: str = "accellera") -> int:
    findings = examine(toolchain.load_lock(), uvm)
    print(f"{platform.system()} {platform.machine()}; pinned versions from {toolchain.LOCK_FILE.name}")
    width = max(len(item.tool) for item in findings)
    for item in findings:
        print(f"{item.state:<10} {item.tool:<{width}}  pinned {item.pinned}; found {item.found}"
              if item.state in (OK, DIFFERS) else f"{item.state:<10} {item.tool:<{width}}  pinned {item.pinned}; {item.found}")
    problems = [item for item in findings if item.state in (DIFFERS, MISSING)]
    print(f"{len(problems)} problem(s)")
    return 1 if problems else 0


def fetch_uvm(archive: Path | None, uvm: str = "accellera") -> int:
    """Put the selected release under third_party/uvm/, from its site or from a given archive."""
    lock = toolchain.load_lock()
    entry, target = toolchain.uvm_release(lock, uvm), toolchain.uvm_directory(lock, uvm)
    name = "UVM" if uvm == "accellera" else "Kirima UVM"
    if target.exists():
        if toolchain.sha256_tree(target) == entry["tree_sha256"]:
            print(f"{name} {entry['version']} is already in {target.relative_to(toolchain.ROOT)}")
            return 0
        raise ToolError(f"{target.relative_to(toolchain.ROOT)} differs from the release. Move it away, then run this again")
    target.parent.mkdir(parents=True, exist_ok=True)
    if archive is None:
        archive = target.parent / (f"uvm-{entry['version']}.tar.gz" if uvm == "accellera" else f"{target.name}.tar.gz")
        if not archive.is_file():
            _download(entry["archive"], archive, entry)
    _check_archive(archive, entry)
    _unpack(archive, target, entry)
    print(f"{name} {entry['version']} is in {target.relative_to(toolchain.ROOT)}")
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


def _source(path: Path) -> str:
    """How a file names the one that it comes from: without the path of this machine."""
    path = path.resolve()
    return path.relative_to(toolchain.ROOT).as_posix() if path.is_relative_to(toolchain.ROOT) else path.name


def vplan_extract(docx: Path, out: Path, check: bool) -> int:
    """Write the text of a specification to spec.txt and spec.json, or compare them with the Word file."""
    path, source = docx.resolve(), _source(docx)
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


def _load_spec(path: Path) -> dict[str, Any]:
    if not path.is_file():
        raise ToolError(f"there is no {path}. Run dv.py vplan extract")
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schema") != vplan.SCHEMA:
        raise ToolError(f"{path.name}: the schema is {data.get('schema')!r}, not {vplan.SCHEMA!r}")
    return data


def _load_registers(path: Path) -> gen_regs.Block:
    if not path.is_file():
        raise ToolError(f"there is no register description {path}")
    try:
        return gen_regs.read_description(path.read_text(encoding="utf-8"))
    except gen_regs.DescriptionError as error:
        raise ToolError(f"{path.name}: {error}") from error


def vplan_template(kind: str, out: Path, japanese: bool, name: str, check: bool) -> int:
    layout = {"items": items, "plan": plan}[kind]
    workbook = layout.new_workbook(japanese, name)
    if check:
        differing, report = items.template_differs(out, workbook, layout.content), items_check.Report()
        print(f"{out}: {len(differing)} difference(s) from the template")
        for line in differing:
            print(f"  {line}")
        if kind == "items":
            _check_regress(out, report)
        for level, place, message in report.problems:
            print(f"  {place}: {level}: {message}")
        return 1 if differing or report.count("error") else 0
    if out.exists():
        raise ToolError(f"{out} is there already. Move it away, or choose another name")
    out.parent.mkdir(parents=True, exist_ok=True)
    workbook.save(out)
    print(f"wrote {out}")
    return 0


def vplan_registers(workbook: Path, spec_file: Path, registers: Path | None) -> int:
    """Write the generated rows, and the files that the table is checked against, into the workbook."""
    spec, book = _load_spec(spec_file), items.Book(workbook)
    description = registers or toolchain.ROOT / (book.about.get("source.registers") or "")
    if not description.is_file():
        raise ToolError("name the register description with --registers")
    done = items.write_registers(book, _load_registers(description), spec)
    for name, value in (("source.spec", spec["source"]), ("source.registers", _source(description))):
        done += [f"about: {name} is {value}"] if book.set_about(name, value) else []
    if not book.about.get("source.spec_sha256"):
        book.set_about("source.spec_sha256", spec["source_sha256"])
        done.append("about: source.spec_sha256 is that of the extracted text")
    if done:
        book.save()
    print("\n".join([*done, f"{workbook}: {len(done)} change(s)"]))
    return 0


def _check_source(book: items.Book, spec: dict[str, Any], report: items_check.Report) -> None:
    """The workbook, the extracted text and the Word file have to be of one version."""
    about = book.about
    for name, wanted in (("source.spec", spec["source"]), ("source.spec_sha256", spec["source_sha256"])):
        if about.get(name) != wanted:
            report.error("about", f"{name} is {about.get(name) or 'empty'}, and the extracted text comes from {wanted}")
    word = toolchain.ROOT / spec["source"]
    if word.is_file() and toolchain.sha256_file(word) != spec["source_sha256"]:
        report.error("about", f"{spec['source']} is not the version that was extracted. Run dv.py vplan diff, then dv.py vplan extract")


def _check_regress(workbook: Path, report: items_check.Report) -> None:
    """What kirimasim-regress says about the plan, without the warnings that this layout always gives."""
    done = toolchain.run_regress(["plan", "validate", str(workbook)])
    own = {text for column in items.SHEETS["plan"] if column.key in items.OWN_PLAN_KEYS for text in (column.en, column.ja)}
    lines = (done.stdout + done.stderr).splitlines()
    for line in lines:
        place, found, message = line.partition(": error: ")
        level = "error"
        if not found:
            place, found, message = line.partition(": warning: ")
            level = "warning"
            if any(message == f"the column {name!r} is not known; it is kept for the report" for name in own) or message.endswith("the item has no test"):
                continue
        if found:
            report.problems.append((level, place.partition(":")[2] or place, f"kirimasim-regress: {message}"))
    if done.returncode != 0 and not report.count("error"):
        report.error("plan", f"kirimasim-regress ended with exit code {done.returncode}: {''.join(lines[-1:])}")


def _items_report(workbook: Path, spec_file: Path, open_is_error: bool) -> tuple[items_check.Report, str]:
    """What is wrong with the item table, and what could not be looked at."""
    spec, book = _load_spec(spec_file), items.Book(workbook)
    registers = book.about.get("source.registers")
    report = items_check.check(book, spec, _load_registers(toolchain.ROOT / registers) if registers else None, open_is_error)
    _check_source(book, spec, report)
    if sim.SIM_FILE.is_file():
        builds, tests = sim.load()
        blocks = toolchain.ROOT / "docs/strategy/blocks.toml"
        names, proved = (formal.names(blocks), formal.labels(blocks, toolchain.ROOT)) if blocks.is_file() else ([], ((), ()))
        items_check.check_names(book, tests, sim.labels(builds.values()), toolchain.ROOT, report, names, builds,
                                sim.Labels(frozenset(proved[0]), frozenset(proved[1]), frozenset()))
    not_run = "" if registers else "the registers were not compared: about has no source.registers"
    try:
        _check_regress(workbook, report)
    except NotRun as error:
        not_run = f"plan validate was not run: {error}"
    return report, not_run


def vplan_check(workbook: Path, spec_file: Path, open_is_error: bool) -> int:
    report, not_run = _items_report(workbook, spec_file, open_is_error)
    for level, place, message in report.problems:
        print(f"{place}: {level}: {message}")
    for line in report.summary:
        print(line)
    if not_run:
        print(f"not run: {not_run}")
    errors = report.count("error")
    print(f"{workbook}: {errors} error(s), {report.count('warning')} warning(s)")
    return 1 if errors else 3 if not_run else 0


def vplan_diff(docx: Path, workbook: Path, spec_file: Path, mark: bool) -> int:
    """What a new version of the specification changes, and the rows that rest on it."""
    old = _load_spec(spec_file)
    new = json.loads(vplan.as_json(vplan.extract(docx.resolve()), _source(docx), toolchain.sha256_file(docx)))
    book = items.Book(workbook)
    changes = items_check.compare(old, new)
    quoting, cited, notes = items_check.affected(book, old, changes)
    for change in changes:
        for sign, entry in (("-", change.old), ("+", change.new)):
            if entry is not None:
                print(f"{change.what if sign == '-' or change.old is None else '':<8} {sign} [{entry['id']}] {items_check.brief(entry['text'], 150)}")
        if change.old is not None and change.old["id"] in quoting:
            print(f"{'':<10} quoted by {', '.join(row.get('id') for row in quoting[change.old['id']])}")
    rows = list({row.number: row for found in quoting.values() for row in found}.values())
    print(f"{len(changes)} text(s) differ; {len(rows)} requirement(s) and {len(cited)} item(s) rest on them")
    if cited:
        print(f"items: {', '.join(row.get('id') for row in cited)}")
    for row in notes:
        print(f"{row.at('section')}: read this note again, its section changed")
    if mark:
        count = items_check.mark(book, [*rows, *cited])
        for name, value in (("source.spec", new["source"]), ("source.spec_sha256", new["source_sha256"])):
            book.set_about(name, value)
        book.save()
        print(f"{workbook}: {count} row(s) set to changed. Now run dv.py vplan extract {docx}")
    return 0


def _export(book: items.Book, check: bool) -> bool:
    """Write the copy of every sheet, or compare it. Gives whether the copy is as the workbook."""
    text, copy = copies.as_toml(book, _source(book.path)), copies.copy_path(book)
    for part in copies.left_out(book):
        print(f"{copy}: warning: not in the copy: {part}")
    if check:
        same = copy.is_file() and copy.read_text(encoding="utf-8") == text
        print(f"{copy}: {'as the workbook' if same else 'differs from the workbook'}")
        return same
    copy.write_text(text, encoding="utf-8")
    print(f"wrote {copy}")
    return True


def vplan_export(workbook: Path, check: bool) -> int:
    """Write the TOML copies: every sheet, and the plan as kirimasim-regress reads it."""
    book, regress = items.Book(workbook), workbook.with_suffix(".toml")
    done = toolchain.run_regress(["plan", "check", str(workbook), str(regress)] if check else ["plan", "export", str(workbook), "--out", str(regress)])
    if done.returncode != 0:
        print("\n".join(line for line in (done.stdout + done.stderr).splitlines() if ": warning: " not in line))
        if not check:   # the copies of one commit belong together
            print("nothing is written: correct the item table first (dv.py vplan check)")
            return 1
    else:
        print(f"{regress}: as the workbook" if check else f"wrote {regress}")
    return 0 if _export(book, check) and done.returncode == 0 else 1


def vplan_restore(copy: Path, out: Path) -> int:
    """Write a new workbook from a copy. Only the content comes back."""
    print(f"wrote {out} with {copies.restore(copy, out)} rows. A look given by hand, comments and other sheets are not in a copy")
    return 0


# The plan workbook (section 5.2 of docs/PLAN.md) ---------------------------------------------------------------

def _plan_file(options: argparse.Namespace) -> Path | None:
    """The plan that the command line names, or the one of vplan/, which belongs to the item table of vplan/ and to no other."""
    directory, table = Path("vplan"), getattr(options, "workbook", None)
    if options.plan or (table and table.resolve() not in [path.resolve() for path in items.workbooks(directory, "*_items.xlsx")]):
        return options.plan
    return plan.find_workbook(directory)


def _plan_sources(workbook: Path, spec: dict[str, Any]) -> dict[str, str]:
    """What the sheet overview says about the files that the plan rests on."""
    return {"source.spec": spec["source"], "source.spec_sha256": spec["source_sha256"],
            "source.items": _source(workbook), "source.items_sha256": toolchain.sha256_file(workbook)}


def plan_sources(book_file: Path, workbook: Path, spec_file: Path) -> int:
    """Write the specification, the item table and the versions of the tools into the plan."""
    book = plan.Plan(book_file)
    done = [f"overview: {name} is {value}" for name, value in _plan_sources(workbook, _load_spec(spec_file)).items() if book.set_about(name, value)]
    done += plan.write_tools(book, toolchain.load_lock())
    if done:
        book.save()
    print("\n".join([*done, f"{book_file}: {len(done)} change(s)"]))
    return 0


def plan_assess(book_file: Path, assessment: Path) -> int:
    """Copy the candidates and the open facts of assess.json into the strategy."""
    if not assessment.is_file():
        raise ToolError(f"there is no {assessment}. Run dv.py assess")
    data = json.loads(assessment.read_text(encoding="utf-8"))
    if data.get("schema") != assess.SCHEMA:
        raise ToolError(f"{assessment.name}: the schema is {data.get('schema')!r}, not {assess.SCHEMA!r}")
    book = plan.Plan(book_file)
    done = plan.write_candidates(book, data)
    if done:
        book.save()
    print("\n".join([*done, f"{book_file}: {len(done)} change(s)"]))
    return 0


def _plan_report(book_file: Path, workbook: Path, spec_file: Path, blocks_file: Path, open_is_error: bool) -> plan_check.Report:
    book = plan.Plan(book_file)
    item_ids = [item.row.get("id") for item in items.Book(workbook).items()[0] if item.row.get("status") != "out of scope"]
    report = plan_check.check(book, [block["name"] for block in _load_blocks(blocks_file)], item_ids, toolchain.load_lock(), open_is_error)
    for name, wanted in _plan_sources(workbook, _load_spec(spec_file)).items():
        if book.about.get(name) and book.about[name] != wanted:
            report.error("overview", f"{name} is {book.about[name]}, and the current one is {wanted}. Read what changed, then run dv.py vplan sources")
    return report


def plan_checked(book_file: Path, workbook: Path, spec_file: Path, blocks_file: Path, open_is_error: bool) -> int:
    report = _plan_report(book_file, workbook, spec_file, blocks_file, open_is_error)
    for level, place, message in report.problems:
        print(f"{place}: {level}: {message}")
    print("\n".join([*report.summary, f"{book_file}: {report.count('error')} error(s), {report.count('warning')} warning(s)"]))
    return 1 if report.count("error") else 0


def _read_regression(directory: Path) -> progress.Regression:
    if not (directory / "regression.json").is_file():
        raise ToolError(f"{directory} has no regression.json. Name the directory of a regression of kirimasim-regress")
    with tempfile.TemporaryDirectory() as work:
        template, mapping = progress.write_request(Path(work).resolve())
        report = template.with_name("report.xlsx")
        done = toolchain.run_regress(["report", str(directory.resolve()), "--template", str(template), "--report-map", str(mapping), "--out", str(report)])
        if done.returncode != 0 or not report.is_file():
            raise ToolError(f"kirimasim-regress report ended with {done.returncode}: {(done.stderr or done.stdout).strip()[-400:]}")
        return progress.read_regression(directory, report)


def plan_progress(directories: list[Path], book_file: Path, workbook: Path, coverage: Path | None, week: int | None) -> int:
    """Add a row to the sheet progress. kirimasim-regress judges each item, and several regressions make one row."""
    book, table = plan.Plan(book_file), items.Book(workbook)
    regression = progress.combine([_read_regression(directory) for directory in directories])
    in_scope = [(item.row.get("id"), bool(item.tests)) for item in table.items()[0] if item.row.get("status") != "out of scope"]
    open_questions = sum(not row.get("answer") for row in table.rows["questions"])
    row, remarks = progress.snapshot(book, _run_name(directories), regression, in_scope, open_questions,
                                     progress.read_coverage(coverage) if coverage else {}, week)
    book.add("progress", row)
    book.save()
    print("\n".join([*remarks, *(f"{column.en}: {row[column.key]}" for column in plan.SHEETS["progress"] if row.get(column.key) is not None),
                     f"{book_file}: 1 row added to progress"]))
    return 0


def _run_name(directories: list[Path]) -> str:
    """The directories `sim`, `evidence` and `formal` of dv.py regress carry the name of the one above them."""
    places = [directory.resolve() for directory in directories]
    parts = all(place.name in regression.PARTS for place in places)
    return places[0].parent.name if (parts or len(places) > 1) and len({place.parent for place in places}) == 1 else " + ".join(place.name for place in places)


def plan_export(book_file: Path, check: bool) -> int:
    return 0 if _export(plan.Plan(book_file), check) else 1


def _load_blocks(path: Path) -> list[dict[str, Any]]:
    try:
        return assess.read_blocks(path)
    except assess.BlocksError as error:
        raise ToolError(str(error)) from error


def run_assess(names: list[str] | None, blocks_file: Path, out: Path, seconds: int, max_depth: int | None = None, unreached: Path | None = None) -> int:
    """Write assess.json and assess.md. A fact that kirimasim should give and did not is a problem. The facts of the formal
    checkers are gathered when both are there, and are not_run otherwise. `unreached` is the directory of dv.py unr."""
    blocks = _load_blocks(blocks_file)
    known = [block["name"] for block in blocks]
    unknown = [name for name in names or [] if name not in known]
    if unknown:
        raise ToolError(f"there is no block {', '.join(unknown)}; the blocks are {', '.join(known)}")
    absent = [source for block in blocks for source in block["sources"] if not (toolchain.ROOT / source).is_file()]
    if absent:
        raise ToolError(f"{blocks_file.name} names files that do not exist: {', '.join(dict.fromkeys(absent))}")
    kirimasim = toolchain.find_kirimasim()
    if kirimasim is None:
        raise NotRun("kirimasim is not found; set KIRIMASIM")
    version, _ = toolchain.kirimasim_version(kirimasim)
    tools = {"kirimasim": version}
    try:
        executables = {checker: formal.find(checker) for checker in formal.CHECKERS}
        tools |= {formal.REPOSITORIES[checker]: formal.version(checker) for checker in executables}
    except NotRun as error:
        if max_depth is not None:
            raise
        executables = {}
        print(f"without the formal checkers: {error}")
    asked = unr.facts(unreached) if unreached else {}
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="checkers-", dir=out) as place:
        def checked(block: dict[str, Any], gathered: dict[str, assess.Fact]) -> dict[str, assess.Fact]:
            work = Path(place).resolve() / block["name"]
            target = formal.target_of(block, blocks, toolchain.ROOT, work.with_name(f"{block['name']}_made"), kirimasim) if max_depth is not None and "formal" in block else None
            found = formal.facts(block, gathered["ports"], toolchain.ROOT, work, executables, seconds, max_depth, target) if executables else {}
            return found | asked.get(block["name"], {})
        data = assess.assess(blocks, list(dict.fromkeys(names or known)), toolchain.ROOT, kirimasim, tools, seconds, checked, max_depth)
    (out / "assess.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    (out / "assess.md").write_text(assess.markdown(data), encoding="utf-8")
    failed = [(block["name"], fact) for block in data["blocks"] for fact in (block["facts"]["ports"],) if fact["state"] != "measured"]
    for name, fact in failed:
        print(f"{name}: {fact['state']}: {fact.get('detail', '')}")
    print(f"{len(data['blocks'])} blocks, {len(data['blocks']) - len(failed)} read by kirimasim; wrote assess.json and assess.md")
    return 1 if failed else 0


def run_formal(options: argparse.Namespace) -> int:
    """Check the formal targets with the checkers. An answer that is missing, or that two checkers do not share, is a problem."""
    out = options.out.resolve()
    if out.exists():
        raise ToolError(f"{options.out} exists already; name a new directory")
    chosen = formal.targets(options.blocks, options.block, toolchain.ROOT, out)
    if not chosen:
        print(f"nothing to check: a block with the key formal in {options.blocks.name}")
        return 4
    if options.depth:
        chosen = [target if target.equivalence else dataclasses.replace(target, depth=options.depth) for target in chosen]
    results = formal.run(chosen, options.checker, out, toolchain.ROOT, formal.Limits(options.seconds, options.total), options.jobs)
    (out / "formal.json").write_text(json.dumps(formal.manifest(results, options.checker), indent=2) + "\n", encoding="utf-8")
    print("\n".join(line for result in results for line in formal.describe(result, Path.cwd())))
    failed = sum(bool(result.problems) for result in results)
    print(f"{len(results) - failed} of {len(results)} targets pass" + ("" if len(options.checker) == 2 else f", with {formal.REPOSITORIES[options.checker[0]]} alone"))
    return 1 if failed else 0


def run_unr(options: argparse.Namespace) -> int:
    """Ask kirimasim-unr about the missed points. A point that stays undecided is no problem of the command, a wrong answer is."""
    out = options.out.resolve()
    if out.exists():
        raise ToolError(f"{options.out} exists already; name a new directory")
    tools, summary = unr.find(), unr.read_summary(options.coverage) if options.coverage else None
    out.mkdir(parents=True)
    result = unr.run(options.block, summary, tools, out, options.blocks, toolchain.ROOT, unr.Limits(options.seconds, options.proof_seconds), options.jobs)
    problems = unr.broken(result)
    print("\n".join([*unr.outline(result), *(f"error: {problem}" for problem in problems), f"{options.out / 'unr.md'} and {options.out / 'unr.json'} written"]))
    if tools.proof is None:
        print("no proof was tried: the checkers of certificates are not found; docs/guide/unr.md has the steps")
    return 1 if problems else 0


def run_build(names: list[str] | None, coverage: bool, path: Path = sim.SIM_FILE, *, uvm: str = "accellera") -> int:
    builds, _ = sim.load(path, uvm=uvm)
    if not builds:
        print(f"nothing to build: {path.name} names no testbench")
    wrong = 0
    for build in [sim.named(path, builds, name) for name in names or builds]:
        if build.fails:
            reasons = sim.refusal(build)
            print("\n  ".join([f"{'FAIL' if reasons else 'refused as it has to be'}  {build.name}", *reasons]))
            wrong += bool(reasons)
            continue
        with sim.ready(build, coverage) as (directory, _, made):
            print(f"{'built' if made else 'up to date'}  {build.name}  {directory.relative_to(toolchain.ROOT)}")
    return 1 if wrong else 0


def run_sim(options: argparse.Namespace) -> int:
    builds, tests = sim.load(options.file, uvm=options.uvm)
    test = sim.named(options.file, tests, options.test)
    build = sim.chosen(options.file, builds, test, options.build)
    seed = sim.run_seed(options.seed, options.sync_random)
    out = options.out or sim.default_out(test, seed, build.name, uvm=options.uvm, sync_random=options.sync_random)
    outcome = sim.run(build, test, seed, out, coverage=options.cov, waves=options.waves, timeout=options.timeout, sync_random=options.sync_random,
                      expect_inputs=options.expect_inputs, config=options.file.resolve())
    print("\n".join(sim.describe(test, seed, outcome, options.file, build.name, options.timeout, uvm=options.uvm, coverage=options.cov)))
    return 0 if outcome.passed else 1


def run_cov_report(directories: list[Path], out: Path, path: Path = sim.SIM_FILE) -> int:
    result = cov_report.report(directories, out, path)
    print("\n".join([*cov_report.outline(result), f"{out / 'coverage.md'} and {out / 'summary.json'} written"]))
    return 0


def run_perf(directory: Path, most: int) -> int:
    """What the performance monitor measured in one run, as a text."""
    path = directory / perf.PERF_FILE
    if not path.is_file():
        raise ToolError(f"{directory} has no {perf.PERF_FILE}. Name the directory of a run whose testbench measures")
    print("\n".join(perf.describe(perf.read(path), most)))
    return 0


def run_regress(tags: list[str], jobs: int | None, out: Path, evidence: bool, properties: bool, master_seed: int | None = None, wave_rerun: bool = False,
                *, uvm: str = "accellera", sync_random: bool = False) -> int:
    """Run the tests of the item table with kirimasim-regress, merge their coverage, and judge what rests on it.

    `nightly` stands for every row of the table: the functional tests with new seeds, the evidence and the formal targets.
    With `wave_rerun` each failed job of the simulations runs a second time, with waveforms. Its first result stands.
    """
    if out.exists():
        raise ToolError(f"{out} exists already. Name a new directory with --out")
    # Rows with an empty Seeds column pass no --seed to the runner, even in a
    # randomized regression. Give them the same master on every wave rerun.
    if sync_random and master_seed is None:
        master_seed = sim.run_seed(None, True)
    new_seeds = master_seed is not None
    if "nightly" in tags:
        if len(tags) > 1:
            raise ToolError("nightly stands for every row of the item table. Name it without another tag")
        tags, evidence, properties, new_seeds = ["functional"], True, True, True
    if properties:  # what is missing shows now, and not after the simulations
        for checker in formal.REPOSITORIES:
            formal.find(checker)
    items.load_openpyxl()  # without it kirimasim-regress cannot read the workbook, and the copy would seem to be wrong
    workbook = items.find_workbook(Path("vplan"))
    copy = workbook.with_suffix(".toml")
    done = toolchain.run_regress(["plan", "check", str(workbook), str(copy)])
    if done.returncode != 0:
        raise ToolError(f"{copy} is not the copy of {workbook}. Run dv.py vplan export")
    coverage = ["--coverage"] if _known_tags(copy, tags) else []
    if wave_rerun:
        _known_waves(copy)
    source = regression.source_state(toolchain.ROOT)
    run_build(_builds_for(copy, tags), True, uvm=uvm)
    common = ["run", str(copy), "--root", str(toolchain.ROOT), *(["--jobs", str(jobs)] if jobs else [])]
    seeds = ["--random-seeds", *(["--master-seed", str(master_seed)] if master_seed is not None else [])] if new_seeds else []
    again = ["--wave-rerun"] if wave_rerun else []  # the other parts have no waveform
    simulation = [*common, "--out", str(out / "sim"), *coverage, *seeds, *again, *(word for tag in tags for word in ("--tag", tag))]
    settings = {"DV_UVM": uvm, "DV_SYNC_RANDOM": "1" if sync_random else "0"}
    if sync_random:
        settings["DV_SYNC_MASTER_SEED"] = str(master_seed)
    states = [toolchain.run_regress(simulation, shown=True, environment=settings).returncode]
    if not any((out / "sim").rglob("run.json")):
        raise ToolError("no simulation ran, so there is no coverage to merge")
    run_cov_report([out / "sim"], out / "coverage")
    if evidence:
        environment = {"DV_COVERAGE": str((out / "coverage" / "summary.json").resolve())}
        states.append(toolchain.run_regress([*common, "--out", str(out / "evidence"), "--tag", "evidence"], shown=True, environment=environment).returncode)
    if properties:  # last and one at a time, as an answer of a checker depends on the time that it gets
        states.append(toolchain.run_regress([*common[:4], "--jobs", "1", "--out", str(out / "formal"), "--tag", "formal"], shown=True).returncode)
    _summarize(out, source, uvm=uvm)
    return 1 if any(states) else 0


def _known_tags(copy: Path, tags: list[str]) -> bool:
    """Validate the tags and report whether the item table asks for coverage goals."""
    entries = tomllib.loads(copy.read_text(encoding="utf-8")).get("item", [])
    known = {tag for item in entries for row in item.get("test", []) for tag in row.get("tags", [])}
    if unknown := [tag for tag in tags if tag not in known]:
        raise ToolError(f"no row of the item table has the tag {', '.join(unknown)}. It has: {', '.join(sorted(known)) or 'none'}")
    return any(item.get("coverage", {}).get("goals") for item in entries)


def _known_waves(copy: Path) -> None:
    """Refuse a rerun that would write no waveform, because the item table does not say how a runner is asked for one."""
    table = tomllib.loads(copy.read_text(encoding="utf-8"))
    if not any("wave_arg" in entry for entry in (table.get("defaults", {}), *(row for item in table.get("item", []) for row in item.get("test", [])))):
        raise ToolError("the sheet defaults of the item table has no field wave_arg, so a rerun would write no waveform. Add it with the value --waves, "
                        "as docs/manual/REFERENCE.md says, and run dv.py vplan export")


def _builds_for(copy: Path, tags: list[str]) -> list[str] | None:
    """The builds that the rows with these tags run on, so that a short regression makes no other. None stands for all of them."""
    tests = sim.load(sim.SIM_FILE)[1]
    found: dict[str, None] = {}
    for item in tomllib.loads(copy.read_text(encoding="utf-8")).get("item", []):
        for row in item.get("test", []):
            words = row.get("args", [])
            if "--test" in words and set(tags) & set(row.get("tags", [])):
                named = words[words.index("--build") + 1:][:1] if "--build" in words else [tests[word].build for word in words if word in tests]
                found |= dict.fromkeys(named)
    return list(found) or None


def _summarize(out: Path, source: dict[str, Any], *, uvm: str = "accellera") -> None:
    """The Excel report of each part, and one summary and one JUnit file of all of them."""
    parts = [out / name for name in regression.PARTS if (out / name).is_dir()]
    for part in parts:
        done = toolchain.run_regress(["report", str(part), "--generic"])
        if done.returncode != 0:
            raise ToolError(f"kirimasim-regress report ended with {done.returncode}: {(done.stderr or done.stdout).strip()[-400:]}")
    executable = toolchain.find_kirimasim()
    tools = {"kirimasim": " ".join(toolchain.kirimasim_version(executable))} if executable else {}
    tools["uvm"] = uvm
    tools |= {name: toolchain.repository_commit(home)[:12] for name in ("kirimasim-regress", *formal.REPOSITORIES.values()) if (home := toolchain.find_repository(name))}
    data = regression.gather(out, progress.combine([_read_regression(part) for part in parts]), source, tools)
    data["groups"] = regression.triage(out, data["failures"])
    sync = data["sync_random"]
    if sync["requested"]:
        print(f"dv_sync_bit reported depths in {sync['active']} of {sync['requested']} simulations with --sync-random")
    for path in regression.write(out, data):
        print(path)
    print(", ".join(f"{number} items {name}" for name, number in regression.count(data["items"].values()).items()))


def run_signoff(options: argparse.Namespace) -> int:
    """Write the record, in both languages where the project keeps them. It is there to be read and decided on, so an open point is no failure."""
    places = [options.out, options.out.with_suffix(".ja.md")] if project.load().checks["language_pairs"] else [options.out]
    if options.out.suffix != ".md" or options.out.name.endswith(".ja.md"):
        raise ToolError("--out names the record in English, such as docs/signoff/my_block.md")
    for path in places:
        if path.exists():  # it may hold decisions
            raise ToolError(f"{path} exists already. Name a new file with --out")
    workbook, spec_file, blocks = items.find_workbook(Path("vplan")), Path("vplan/spec.json"), Path("docs/strategy/blocks.toml")
    book_file = plan.find_workbook(Path("vplan"))
    reports = [_items_report(workbook, spec_file, True)[0], *([_plan_report(book_file, workbook, spec_file, blocks, True)] if book_file else [])]
    inputs = signoff.Inputs(items.Book(workbook), plan.Plan(book_file) if book_file else None, regression.read(options.regression / "summary.json"),
                            [regression.read(directory / "summary.json") for directory in options.nightly], signoff.read_mutants(options.mutants) if options.mutants else None,
                            signoff.read_reviews(Path("docs/reviews")), [text for report in reports for level, _, text in report.problems if level == "error"],
                            regression.source_state(toolchain.ROOT)["commit"], len(list(Path("mutants").glob("*.patch"))))
    for path, language in zip(places, ("en", "ja")):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(signoff.record(inputs, options.out.stem, language, len(places) > 1), encoding="utf-8")
        print(path)
    waiting = signoff.open_points(inputs)
    print("\n".join([*waiting, f"{len(waiting)} open point(s). A person decides"]))
    return 0


def run_figures(report: Path, listed: Path, named: list[str]) -> int:
    """Compare the figures of a report with their sources, and show what a person has to read."""
    wrong = [text for text in named if not text.partition("=")[2]]
    if wrong:
        raise ToolError(f"--source takes <name>=<file>, not {wrong[0]!r}")
    sources = {name: figures.read_source(Path(path)) for name, _, path in (text.partition("=") for text in named)}
    result = figures.check(figures.read_report(report), figures.read_source(listed), sources)
    print("\n".join([*result.problems, *(f"to read: {text}" for text in result.plain)]))
    print(f"{result.checked} figure(s) are those of their source, {len(result.plain)} number(s) for a person to read, {len(result.problems)} problem(s)")
    return 1 if result.problems else 0


def _block_name(text: str) -> str:
    return _checked("check_name", text)


def _copyright_line(text: str) -> str:
    return _checked("check_copyright", text)


def _checked(check: str, text: str) -> str:
    """The text after a check of scripts/init.py, as a type of argparse. A project has init.py no more, and init stops there by itself."""
    if not (toolchain.ROOT / "scripts/init.py").is_file():
        return text
    import init
    try:
        return getattr(init, check)(text)
    except ValueError as error:
        raise argparse.ArgumentTypeError(str(error)) from error


def run_init(options: argparse.Namespace) -> int:
    """Make a project out of a copy of the template. A project has neither init/ nor scripts/init.py any more."""
    if not project.load().is_template:
        raise ToolError("this repository is a project already: project.toml says so")
    import init
    return init.run(toolchain.ROOT, options.name, options.copyright, options.list, options.apply)


def run_create(arguments: Sequence[str]) -> int:
    """Make a project in a new directory. This command has a parser of its own, so that a wrong command line is answered in JSON too."""
    if not (toolchain.ROOT / "scripts/create.py").is_file():
        refuse_create(arguments, "TEMPLATE_INVALID", "this repository is a project already. Run the command in a clone of the template")
        return 1
    import create
    return create.main(arguments, toolchain.ROOT)


def main(argv: Sequence[str] | None = None) -> int:
    arguments = list(sys.argv[1:] if argv is None else argv)
    if arguments[:1] == ["create"]:
        return run_create(arguments[1:])
    parser = argparse.ArgumentParser(prog="dv.py", description="The entry point of the verification environment.")
    commands = parser.add_subparsers(dest="command", required=True)
    started = commands.add_parser("init", help="make a project out of a copy of the template: take the example away and write the first files")
    started.add_argument("--name", type=_block_name, required=True, help="the name of your design, such as my_block")
    started.add_argument("--copyright", type=_copyright_line, help="the first line of your source files, such as 'Copyright 2026 Example Corp.'. The check licence then looks for it")
    started.add_argument("--list", action="store_true", help="name every file")
    started.add_argument("--apply", action="store_true", help="do it. Without this option the command only shows what it would do")
    commands.add_parser("create", help="make a project in a new directory, and leave the template as it is", add_help=False)
    diagnosed = commands.add_parser("doctor", help="compare the tools present with tools.lock.json")
    fetch = commands.add_parser("fetch-uvm", help="fetch the pinned UVM release and check its SHA-256")
    fetch.add_argument("--archive", type=Path, help="an archive that you downloaded, instead of a download")
    steps = commands.add_parser("vplan", help="the verification plan").add_subparsers(dest="step", required=True)
    extract = steps.add_parser("extract", help="extract the text of a specification in Word")
    extract.add_argument("docx", type=Path, help="the specification, a .docx file without tracked changes")
    extract.add_argument("--out", type=Path, default=Path("vplan"), help="the directory of spec.txt and spec.json (default: vplan)")
    extract.add_argument("--check", action="store_true", help="compare the files with the specification and write nothing")
    template = steps.add_parser("template", help="write an empty workbook")
    template.add_argument("--kind", choices=("items", "plan"), required=True, help="items: the verification item table. plan: the plan with its schedule")
    template.add_argument("--out", type=Path, required=True, help="the workbook to write; it must not exist yet")
    template.add_argument("--headings", choices=("en", "ja"), default="en", help="the language of the headings (default: en)")
    template.add_argument("--name", default="my_block", help="the name of the design, for the sheet about or overview")
    template.add_argument("--check", action="store_true", help="compare the workbook with the template and write nothing")
    registers = steps.add_parser("registers", help="write the rows of the registers into the item table")
    registers.add_argument("--registers", type=Path, help="the register description (default: source.registers of the sheet about)")
    check = steps.add_parser("check", help="check the item table against the extracted specification, and the plan when there is one")
    check.add_argument("--signoff", action="store_true", help="also refuse what is open: rows without a review, items without a test, questions without an answer")
    diff = steps.add_parser("diff", help="list what a new version of the specification changes")
    diff.add_argument("docx", type=Path, help="the new version, a .docx file without tracked changes")
    diff.add_argument("--mark", action="store_true", help="set the status of the rows that rest on a changed text to changed")
    export = steps.add_parser("export", help="write the TOML copies of the item table and of the plan")
    export.add_argument("--check", action="store_true", help="compare the copies with the workbooks and write nothing")
    restored = steps.add_parser("restore", help="write a new workbook from the TOML copy of every sheet")
    restored.add_argument("copy", type=Path, help="vplan/<name>_plan.toml or vplan/<name>_items.sheets.toml")
    restored.add_argument("--out", type=Path, required=True, help="the workbook to write; it must not exist yet")
    sources = steps.add_parser("sources", help="write the specification, the item table and the versions of the tools into the plan")
    drafted = steps.add_parser("assess", help="copy the candidates of dv.py assess into the strategy of the plan")
    drafted.add_argument("--assessment", type=Path, default=Path("work/assess/assess.json"), help="the output of dv.py assess (default: work/assess/assess.json)")
    snapshot = steps.add_parser("progress", help="add the results of a regression to the sheet progress of the plan")
    snapshot.add_argument("directories", type=Path, nargs="+", help="the output directory of kirimasim-regress run, or sim, evidence and formal of dv.py regress")
    snapshot.add_argument("--coverage", type=Path, help="summary.json of dv.py cov-report, or a coverage file of kirimasim")
    snapshot.add_argument("--week", type=int, help="the number of the week (default: from the date and first_week of the sheet overview)")
    for command in (registers, check, diff, export, sources, snapshot):
        command.add_argument("--workbook", type=Path, help="the item table (default: the one file vplan/*_items.xlsx)")
    for command in (registers, check, diff, sources):
        command.add_argument("--spec", type=Path, default=Path("vplan/spec.json"), help="the extracted specification (default: vplan/spec.json)")
    for command in (check, export, sources, drafted, snapshot):
        command.add_argument("--plan", type=Path, help="the plan (default: the one file vplan/*_plan.xlsx)")
    check.add_argument("--blocks", type=Path, default=toolchain.ROOT / "docs/strategy/blocks.toml", help="the block list (default: docs/strategy/blocks.toml)")
    facts = commands.add_parser("assess", help="gather facts about the blocks and draft candidates for their methods")
    facts.add_argument("--block", nargs="+", help="the blocks (default: every block of the list)")
    facts.add_argument("--blocks", type=Path, default=toolchain.ROOT / "docs/strategy/blocks.toml", help="the block list (default: docs/strategy/blocks.toml)")
    facts.add_argument("--out", type=Path, default=Path("work/assess"), help="the directory of assess.json and assess.md (default: work/assess)")
    facts.add_argument("--seconds", type=int, default=60, help="the limit of each run of a tool (default: 60)")
    facts.add_argument("--max-depth", type=int, help="measure the depth that each formal checker finishes, up to this one. Run nothing else meanwhile")
    facts.add_argument("--unr", type=Path, metavar="DIRECTORY", help="the results of dv.py unr --coverage, for the missed covers and the answers of kirimasim-unr")
    checked = commands.add_parser("formal", help="check the properties of the formal targets with both checkers, and compare the answers")
    checked.add_argument("--block", nargs="+", help="the targets (default: every block with the key formal, and every equivalence)")
    checked.add_argument("--blocks", type=Path, default=toolchain.ROOT / "docs/strategy/blocks.toml", help="the block list (default: docs/strategy/blocks.toml)")
    checked.add_argument("--checker", nargs="+", choices=formal.CHECKERS, default=list(formal.CHECKERS), help="native: kirimasim-formal-native. fork: kirimasim-formal (default: both)")
    checked.add_argument("--depth", type=int, help="the number of samples (default: that of the block list)")
    checked.add_argument("--seconds", type=int, default=formal.Limits.seconds, help=f"the limit of one question to a solver (default: {formal.Limits.seconds})")
    checked.add_argument("--total", type=int, default=formal.Limits.total, help=f"the limit of one checker on one target (default: {formal.Limits.total})")
    checked.add_argument("--jobs", type=int, default=4, help="the number of checkers at a time (default: 4)")
    checked.add_argument("--out", type=Path, required=True, help="a new directory for formal.json and the files of the checkers")
    asked = commands.add_parser("unr", help="ask kirimasim-unr whether the points that no test reached can be reached")
    asked.add_argument("--block", nargs="+", help="the formal targets (default: every block with the key formal)")
    asked.add_argument("--blocks", type=Path, default=toolchain.ROOT / "docs/strategy/blocks.toml", help="the block list (default: docs/strategy/blocks.toml)")
    asked.add_argument("--coverage", type=Path, help="the directory of dv.py cov-report or dv.py regress whose missed points are asked (default: every cover)")
    asked.add_argument("--seconds", type=int, default=unr.Limits.seconds, help=f"the limit of one checker on one block (default: {unr.Limits.seconds})")
    asked.add_argument("--proof-seconds", type=int, default=unr.Limits.proof, help=f"the limit of one proof (default: {unr.Limits.proof})")
    asked.add_argument("--jobs", type=int, default=4, help="the number of blocks at a time (default: 4)")
    asked.add_argument("--out", type=Path, required=True, help="a new directory for unr.json, unr.md and the files of kirimasim-unr")
    built = commands.add_parser("build", help="build the testbenches of tb/sim.toml")
    built.add_argument("--name", nargs="+", help="the builds (default: every build)")
    built.add_argument("--cov", action="store_true", help="for runs with coverage")
    simulated = commands.add_parser("sim", help="run one test of tb/sim.toml and judge it")
    simulated.add_argument("--test", required=True, help="the name of the test")
    simulated.add_argument("--seed", type=int, help="simulation seed (default: 1, or a fresh seed with --sync-random)")
    simulated.add_argument("--build", help="run it on this build instead of its own one")
    simulated.add_argument("--waves", action="store_true", help="write waves.fst")
    simulated.add_argument("--expect-inputs", metavar="SHA256", help="refuse a replay if the original run's inputs_sha256 differs")
    simulated.add_argument("--cov", action="store_true", help="measure functional and code coverage")
    simulated.add_argument("--out", type=Path, help="the directory of the results (default: work/sim/<test>-<seed>)")
    simulated.add_argument("--timeout", type=int, default=600, help="the limit of the run in seconds (default: 600)")
    merged = commands.add_parser("cov-report", help="merge the coverage of the passing runs and summarize it")
    merged.add_argument("directories", type=Path, nargs="+", help="directories with runs of dv.py sim --cov or of dv.py regress")
    merged.add_argument("--out", type=Path, default=Path("work/coverage"), help="the directory of summary.json and coverage.md (default: work/coverage)")
    for command in (built, simulated, merged):
        command.add_argument("--file", type=Path, default=sim.SIM_FILE, help="the list of the testbenches and tests (default: tb/sim.toml)")
    regressed = commands.add_parser("regress", help="run the tests of the item table with kirimasim-regress and merge their coverage")
    regressed.add_argument("--tag", nargs="+", default=["smoke"], help="the tests with one of these tags (default: smoke). nightly: every row of the table, with new seeds")
    regressed.add_argument("--jobs", type=int, help="the number of runs at a time (default: the number of CPUs)")
    regressed.add_argument("--master-seed", type=int, help="derive new seeds from this number, instead of the seeds 1, 2, 3 and so on. nightly draws one when it is not named")
    regressed.add_argument("--wave-rerun", action="store_true", help="run each failed job of the simulations a second time, with waveforms. The first result stands")
    regressed.add_argument("--formal", action="store_true", help="then judge the items that rest on a formal property or an equivalence. It needs both checkers")
    regressed.add_argument("--evidence", action="store_true", help="then judge the items that rest on assertions and covergroups. It needs the runs of every functional test")
    regressed.add_argument("--out", type=Path, required=True, help="a new directory for the results")
    for command in (simulated, regressed):
        command.add_argument("--sync-random", action="store_true", help="draw 1, 2 or 3 stages once per dv_sync_bit instance from the simulation seed")
    for command in (diagnosed, fetch, built, simulated, regressed):
        command.add_argument("--uvm", choices=toolchain.UVM_MODES, default="accellera",
                             help="UVM library (default: accellera). kirima is compatible, kirima-fix enables KIRIMA_UVM_FIX_ALL")
    signed = commands.add_parser("signoff", help="write the record on which a person decides about the sign-off")
    signed.add_argument("--regression", type=Path, required=True, help="the directory of the final regression, with its summary.json")
    signed.add_argument("--nightly", type=Path, nargs="+", default=[], help="the directories of the last nightly runs, the oldest first")
    signed.add_argument("--mutants", type=Path, help="the mutants.json of scripts/mutate.py")
    signed.add_argument("--out", type=Path, required=True, help="the record to write, such as docs/signoff/my_block.md. The one in Japanese goes beside it")
    compared = commands.add_parser("figures", help="compare the figures of a report with the files that they come from")
    compared.add_argument("report", type=Path, help="the report, in Markdown or in Word")
    compared.add_argument("--figures", type=Path, required=True, help="the list of its figures, in TOML")
    compared.add_argument("--source", nargs="+", required=True, metavar="NAME=FILE", help="the files that the list names, such as regression=work/night/summary.json")
    measured = commands.add_parser("perf", help="show what the performance monitor measured in a run")
    measured.add_argument("directory", type=Path, help="the directory of the run, such as work/sim/t_perf_copy-1")
    measured.add_argument("--commands", type=int, default=20, metavar="N", help="show the stages of the first N commands (default: 20)")
    options = parser.parse_args(arguments)
    try:
        if options.command == "perf":
            return run_perf(options.directory, options.commands)
        if options.command == "formal":
            return run_formal(options)
        if options.command == "unr":
            return run_unr(options)
        if options.command == "build":
            return run_build(options.name, options.cov, options.file, uvm=options.uvm)
        if options.command == "cov-report":
            return run_cov_report(options.directories, options.out, options.file)
        if options.command == "regress":
            return run_regress(options.tag, options.jobs, options.out, options.evidence, options.formal, options.master_seed, options.wave_rerun,
                               uvm=options.uvm, sync_random=options.sync_random)
        if options.command == "sim":
            return run_sim(options)
        if options.command == "figures":
            return run_figures(options.report, options.figures, options.source)
        if options.command == "signoff":
            return run_signoff(options)
        if options.command == "init":
            return run_init(options)
        if options.command == "assess":
            return run_assess(options.block, options.blocks, options.out, options.seconds, options.max_depth, options.unr)
        if options.command == "doctor":
            return doctor(options.uvm)
        if options.command == "fetch-uvm":
            return fetch_uvm(options.archive, options.uvm)
        if options.step == "extract":
            return vplan_extract(options.docx, options.out, options.check)
        if options.step == "restore":
            return vplan_restore(options.copy, options.out)
        if options.step == "template":
            return vplan_template(options.kind, options.out, options.headings == "ja", options.name, options.check)
        book_file = _plan_file(options) if "plan" in options else None
        if options.step in ("assess", "sources", "progress") and book_file is None:
            raise ToolError("there is no file *_plan.xlsx in vplan/ for this item table. Name the plan with --plan")
        if options.step == "assess":
            return plan_assess(book_file, options.assessment)
        workbook = options.workbook or items.find_workbook(Path("vplan"))
        if options.step == "sources":
            return plan_sources(book_file, workbook, options.spec)
        if options.step == "progress":
            return plan_progress(options.directories, book_file, workbook, options.coverage, options.week)
        if options.step == "registers":
            return vplan_registers(workbook, options.spec, options.registers)
        if options.step == "check":
            states = [vplan_check(workbook, options.spec, options.signoff)]
            if book_file is not None:
                states.append(plan_checked(book_file, workbook, options.spec, options.blocks, options.signoff))
            return 1 if 1 in states else max(states)
        if options.step == "diff":
            return vplan_diff(options.docx, workbook, options.spec, options.mark)
        states = [vplan_export(workbook, options.check)]
        if book_file is not None and (options.check or states == [0]):
            states.append(plan_export(book_file, options.check))
        return max(states)
    except NotRun as error:
        print(f"dv.py: not run: {error}", file=sys.stderr)
        return 3
    except (ToolError, vplan.SpecError, gen_regs.DescriptionError) as error:
        print(f"dv.py: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
