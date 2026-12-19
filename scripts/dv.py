# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The entry point of the verification environment.

    python3 scripts/dv.py doctor
    python3 scripts/dv.py fetch-uvm [--archive <file>]
    python3 scripts/dv.py vplan extract <file.docx> [--out <directory>] [--check]
    python3 scripts/dv.py vplan template --kind items --out <file.xlsx> [--headings ja] [--check]
    python3 scripts/dv.py vplan registers [--registers <file.toml>]
    python3 scripts/dv.py vplan check [--signoff]
    python3 scripts/dv.py vplan diff <file.docx> [--mark]
    python3 scripts/dv.py vplan export [--check]
    python3 scripts/dv.py assess [--block <name> ...] [--out <directory>]

Later milestones add the other commands of section 12 of docs/PLAN.md. Exit codes: 0 done,
1 the command found a problem, 2 the command line is wrong, 3 a part was not run.
"""

from __future__ import annotations

import argparse
import json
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

import assess
import gen_regs
import items
import items_check
import toolchain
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


def vplan_template(out: Path, japanese: bool, name: str, check: bool) -> int:
    workbook = items.new_workbook(japanese, name)
    if check:
        differing, report = items.template_differs(out, workbook), items_check.Report()
        print(f"{out}: {len(differing)} difference(s) from the template")
        for line in differing:
            print(f"  {line}")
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


def vplan_check(workbook: Path, spec_file: Path, signoff: bool) -> int:
    spec, book = _load_spec(spec_file), items.Book(workbook)
    registers = book.about.get("source.registers")
    report = items_check.check(book, spec, _load_registers(toolchain.ROOT / registers) if registers else None, signoff)
    _check_source(book, spec, report)
    not_run = "" if registers else "the registers were not compared: about has no source.registers"
    try:
        _check_regress(workbook, report)
    except NotRun as error:
        not_run = f"plan validate was not run: {error}"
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


def vplan_export(workbook: Path, check: bool) -> int:
    """Write the text copies: every sheet as text, and the plan as kirimasim-regress reads it."""
    text = items.as_text(items.Book(workbook), _source(workbook))
    copy, plan = workbook.with_suffix(".txt"), workbook.with_suffix(".toml")
    differs = not copy.is_file() or copy.read_text(encoding="utf-8") != text
    if check:
        print(f"{copy}: {'differs from the workbook' if differs else 'as the workbook'}")
        done = toolchain.run_regress(["plan", "check", str(workbook), str(plan)])
    else:
        copy.write_text(text, encoding="utf-8")
        print(f"wrote {copy}")
        done = toolchain.run_regress(["plan", "export", str(workbook), "--out", str(plan)])
    if done.returncode != 0:
        print("\n".join(line for line in (done.stdout + done.stderr).splitlines() if ": warning: " not in line))
    else:
        print(f"{plan}: as the workbook" if check else f"wrote {plan}")
    return 1 if done.returncode != 0 or (check and differs) else 0


def run_assess(names: list[str] | None, blocks_file: Path, out: Path, seconds: int) -> int:
    """Write assess.json and assess.md. A fact that kirimasim should give and did not is a problem."""
    try:
        blocks = assess.read_blocks(blocks_file)
    except assess.BlocksError as error:
        raise ToolError(str(error)) from error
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
    data = assess.assess(blocks, list(dict.fromkeys(names or known)), toolchain.ROOT, kirimasim, {"kirimasim": version}, seconds)
    out.mkdir(parents=True, exist_ok=True)
    (out / "assess.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    (out / "assess.md").write_text(assess.markdown(data), encoding="utf-8")
    failed = [(block["name"], fact) for block in data["blocks"] for fact in (block["facts"]["ports"],) if fact["state"] != "measured"]
    for name, fact in failed:
        print(f"{name}: {fact['state']}: {fact.get('detail', '')}")
    print(f"{len(data['blocks'])} blocks, {len(data['blocks']) - len(failed)} read by kirimasim; wrote assess.json and assess.md")
    return 1 if failed else 0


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
    template = plan.add_parser("template", help="write an empty workbook")
    template.add_argument("--kind", choices=("items",), required=True, help="items: the verification item table")
    template.add_argument("--out", type=Path, required=True, help="the workbook to write; it must not exist yet")
    template.add_argument("--headings", choices=("en", "ja"), default="en", help="the language of the headings (default: en)")
    template.add_argument("--name", default="my_block", help="the name of the design, for the sheet about")
    template.add_argument("--check", action="store_true", help="compare the workbook with the template and write nothing")
    registers = plan.add_parser("registers", help="write the rows of the registers into the item table")
    registers.add_argument("--registers", type=Path, help="the register description (default: source.registers of the sheet about)")
    check = plan.add_parser("check", help="check the item table against the extracted specification")
    check.add_argument("--signoff", action="store_true", help="also refuse what is open: rows without a review, items without a test, questions without an answer")
    diff = plan.add_parser("diff", help="list what a new version of the specification changes")
    diff.add_argument("docx", type=Path, help="the new version, a .docx file without tracked changes")
    diff.add_argument("--mark", action="store_true", help="set the status of the rows that rest on a changed text to changed")
    export = plan.add_parser("export", help="write the text copies of the item table")
    export.add_argument("--check", action="store_true", help="compare the copies with the workbook and write nothing")
    for command in (registers, check, diff, export):
        command.add_argument("--workbook", type=Path, help="the item table (default: the one file vplan/*_items.xlsx)")
    for command in (registers, check, diff):
        command.add_argument("--spec", type=Path, default=Path("vplan/spec.json"), help="the extracted specification (default: vplan/spec.json)")
    facts = commands.add_parser("assess", help="gather facts about the blocks and draft candidates for their methods")
    facts.add_argument("--block", nargs="+", help="the blocks (default: every block of the list)")
    facts.add_argument("--blocks", type=Path, default=toolchain.ROOT / "docs/strategy/blocks.toml", help="the block list (default: docs/strategy/blocks.toml)")
    facts.add_argument("--out", type=Path, default=Path("work/assess"), help="the directory of assess.json and assess.md (default: work/assess)")
    facts.add_argument("--seconds", type=int, default=60, help="the limit of each run of a tool (default: 60)")
    options = parser.parse_args(argv)
    try:
        if options.command == "assess":
            return run_assess(options.block, options.blocks, options.out, options.seconds)
        if options.command == "doctor":
            return doctor()
        if options.command == "fetch-uvm":
            return fetch_uvm(options.archive)
        if options.step == "extract":
            return vplan_extract(options.docx, options.out, options.check)
        if options.step == "template":
            return vplan_template(options.out, options.headings == "ja", options.name, options.check)
        workbook = options.workbook or items.find_workbook(Path("vplan"))
        if options.step == "registers":
            return vplan_registers(workbook, options.spec, options.registers)
        if options.step == "check":
            return vplan_check(workbook, options.spec, options.signoff)
        if options.step == "diff":
            return vplan_diff(options.docx, workbook, options.spec, options.mark)
        return vplan_export(workbook, options.check)
    except NotRun as error:
        print(f"dv.py: not run: {error}", file=sys.stderr)
        return 3
    except (ToolError, vplan.SpecError) as error:
        print(f"dv.py: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
