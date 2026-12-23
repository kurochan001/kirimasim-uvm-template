# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Every check before a push. CI runs the same script.

    python3 tools/local_ci.py                      what can run here
    python3 tools/local_ci.py --strict             a check that was not run counts as a failure
    python3 tools/local_ci.py --only docs tests    some of the checks

project.toml says which rules of the repository hold (scripts/project.py). A rule that it switches off is
shown as off. A check that finds nothing to look at is shown as none: that is normal in a new project, and
in the template it is a failure, because the template has an example for every check.

Exit codes: 0 no failure, 1 a failure. What was not run is always listed.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib
import zipfile
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable, Sequence

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import project  # noqa: E402

COMMENTS = {".py": "# ", **dict.fromkeys((".sv", ".svh", ".v", ".vh", ".c", ".cc", ".cpp", ".h", ".hpp"), "// ")}
# A path of one machine: a home directory with a name in it.
MACHINE_PATH = re.compile(r"(?<![\w.-])/(?:Users|home)/[A-Za-z0-9_.-]+|[A-Za-z]:\\Users\\")
NOREPLY = re.compile(r"^(?:[^@]*\bnoreply@[^@]+|[^@]+@users\.noreply\.github\.com)$")
FORBIDDEN_TRAILER = re.compile(r"^(co-authored-by|signed-off-by):", re.IGNORECASE | re.MULTILINE)
# What Word and Excel write about the person who saves a file, and the values that name nobody.
PERSON_PROPERTY = re.compile(r"<(?:dc:creator|cp:lastModifiedBy|Manager|Company)>([^<]*)<")
PERSON_ATTRIBUTE = re.compile(r"\bw:(?:author|initials)=\"([^\"]*)\"")
NO_PERSON = ("", "Author", "A", "\u4f5c\u6210\u8005", project.TEMPLATE_AUTHORS, "openpyxl")
# NONE: there is nothing of this kind to check. OFF: project.toml switches the rule off. Neither is a pass.
PASS, FAIL, NOT_RUN, NONE, OFF = "pass", "FAIL", "not run", "none", "off"
# A script of this repository ends with this code when it found nothing to check, and names each part without a target in such a line.
EXIT_NONE, NOTHING = 4, "nothing to check: "


@dataclass(frozen=True)
class Outcome:
    state: str
    output: str
    notes: tuple[str, ...] = ()  # shown also after a pass


def repository_files(root: Path = ROOT) -> list[Path]:
    """Every file that git tracks or would add."""
    done = subprocess.run(["git", "-C", str(root), "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
                          capture_output=True, check=True)
    names = {name.decode("utf-8") for name in done.stdout.split(b"\0") if name}
    return sorted(root / name for name in names if (root / name).is_file())


def licence_problems(files: Sequence[Path], root: Path, header: Sequence[str] = project.TEMPLATE_HEADER) -> list[str]:
    """The source files that start with neither the header nor that of the template, which its files keep in a project."""
    problems = []
    for path in files:
        comment = COMMENTS.get(path.suffix)
        if comment is None:
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        if not any(lines[:len(known)] == [comment + line for line in known] for known in (header, project.TEMPLATE_HEADER)):
            problems.append(f"{path.relative_to(root)}: the first lines are not those of the licence")
    return problems


def content_problems(files: Sequence[Path], root: Path) -> list[str]:
    problems = []
    for path in files:
        try:
            text = path.read_text(encoding="utf-8")
        except UnicodeDecodeError:
            continue  # A binary file, such as a workbook.
        problems += [f"{path.relative_to(root)}:{number}: a path of one machine"
                     for number, line in enumerate(text.splitlines(), 1) if MACHINE_PATH.search(line)]
    return problems


def person_problems(files: Sequence[Path], root: Path, authors: str = project.TEMPLATE_AUTHORS) -> list[str]:
    """The names of people that Word and Excel put into the files that they save."""
    problems = []
    for path in files:
        if path.suffix not in (".docx", ".xlsx"):
            continue
        with zipfile.ZipFile(path) as package:
            texts = {name: package.read(name).decode("utf-8", "replace") for name in package.namelist() if name.endswith(".xml")}
        found = [value for name in ("docProps/core.xml", "docProps/app.xml") for value in PERSON_PROPERTY.findall(texts.get(name, ""))]
        found += [value for text in texts.values() for value in PERSON_ATTRIBUTE.findall(text)]
        if any(value.strip() not in (*NO_PERSON, authors) for value in found):
            problems.append(f"{path.relative_to(root)}: it names a person or a company. In Word: File, Info, Inspect Document "
                            "(on a Mac: Tools, Protect Document, Remove personal information), then save it again")
    return problems


def commit_problems(commit: str, emails: Sequence[str], message: str, address: bool = True, text: bool = True) -> list[str]:
    """`address` and `text` are the rules noreply_address and commit_messages of project.toml."""
    problems = []
    if address and not all(NOREPLY.match(email) for email in emails):
        problems.append(f"{commit}: an address of the author or the committer is not a noreply address")
    if not text:
        return problems
    if len(message.splitlines()[0] if message.strip() else "") > 72:
        problems.append(f"{commit}: the first line has more than 72 characters")
    found = FORBIDDEN_TRAILER.search(message)
    if found:
        problems.append(f"{commit}: the trailer {found[1]} is not used here")
    return problems


def _listed(problems: list[str], notes: tuple[str, ...] = ()) -> Outcome:
    return Outcome(FAIL if problems else PASS, "\n".join(problems), notes)


def nothing(what: str) -> Outcome:
    """There is nothing of this kind to check. In the template that is a fault of the search."""
    return Outcome(FAIL if project.load().is_template else NONE, NOTHING + what, (NOTHING + what,))


def _switched_off(*names: str) -> tuple[str, ...]:
    """The rules among these that project.toml switches off, as notes."""
    checks = project.load().checks
    return tuple(f"off in project.toml: {name}" for name in names if not checks[name])


def licence(_: Path) -> Outcome:
    off = _switched_off("licence_lines")
    return Outcome(OFF, "", off) if off else _listed(licence_problems(repository_files(), ROOT, project.load().header))


def content(_: Path) -> Outcome:
    files, off = repository_files(), _switched_off("office_names")
    return _listed(content_problems(files, ROOT) + ([] if off else person_problems(files, ROOT, project.load().authors)), off)


def generated(_: Path) -> Outcome:
    """The files made from others: the register files, the CRC modules, the text of the specification, the templates in Excel."""
    descriptions = sorted((ROOT / "rtl/regs").glob("*_regs.toml"))
    if project.load().is_template:  # in a project the generated files would start with the licence of the project
        descriptions += sorted((ROOT / "tests/reuse").glob("*_regs.toml"))
    extracted = ROOT / "vplan/spec.json"
    parts = [_command(["scripts/gen_regs.py", path.relative_to(ROOT).as_posix(), "--check"]) for path in descriptions] or [nothing("rtl/regs/*_regs.toml")]
    if (ROOT / "scripts/gen_crc.py").is_file():  # the example has it
        parts.append(_command(["scripts/gen_crc.py", "--check"]))
    if extracted.is_file():
        source = json.loads(extracted.read_text(encoding="utf-8"))["source"]
        parts.append(_command(["scripts/dv.py", "vplan", "extract", source, "--check"]))
    else:
        parts.append(nothing("vplan/spec.json, the text of the specification"))
    templates = [["scripts/dv.py", "vplan", "template", "--kind", kind, "--check", "--out", f"docs/templates/{kind}_template{end}", "--headings", language]
                 for kind in ("items", "plan") for end, language in ((".xlsx", "en"), (".ja.xlsx", "ja"))]
    return _together(parts + [_command(arguments) for arguments in templates])


def item_table(_: Path) -> Outcome:
    """The verification item table against the specification, the plan, and their TOML copies."""
    if not any(list((ROOT / "vplan").glob(pattern)) for pattern in ("*_items.xlsx", "*_plan.xlsx")):
        return nothing("vplan/*_items.xlsx and vplan/*_plan.xlsx")
    return _together([_command(["scripts/dv.py", "vplan", "check"]), _command(["scripts/dv.py", "vplan", "export", "--check"])])


def commits(_: Path) -> Outcome:
    """The commits that the upstream branch does not have yet."""
    off, checks = _switched_off("noreply_address", "commit_messages"), project.load().checks
    if len(off) == 2:
        return Outcome(OFF, "", off)
    done = subprocess.run(["git", "-C", str(ROOT), "log", "-z", "--format=%h%n%ae%n%ce%n%B", "@{upstream}..HEAD"],
                          capture_output=True, text=True)
    if done.returncode != 0:
        return Outcome(NOT_RUN, "the branch has no upstream to compare with")
    problems = []
    for entry in filter(None, done.stdout.split("\0")):
        commit, author, committer, message = entry.split("\n", 3)
        problems += commit_problems(commit, (author, committer), message, checks["noreply_address"], checks["commit_messages"])
    return _listed(problems, off)


def _command(arguments: list[str]) -> Outcome:
    """Run a script of this repository. Its exit code 3 says that a part was not run, and 4 that there is nothing to check."""
    done = subprocess.run([sys.executable, *arguments], cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, errors="replace", timeout=1800)
    output = done.stdout.strip()
    notes = tuple(line for line in output.splitlines() if line.startswith((NOTHING, "off in project.toml: ")))
    if done.returncode == EXIT_NONE:
        return nothing(notes[0].removeprefix(NOTHING) if notes else arguments[0])
    return Outcome({0: PASS, 3: NOT_RUN}.get(done.returncode, FAIL), output, notes)


def _together(parts: Sequence[Outcome]) -> Outcome:
    """One outcome of several parts. It passes when a part passed and no part is worse."""
    states = [part.state for part in parts]
    state = next((state for state in (FAIL, NOT_RUN, PASS) if state in states), NONE)
    return Outcome(state, "\n".join(part.output for part in parts), tuple(note for part in parts for note in part.notes))


def docs(_: Path) -> Outcome:
    return _command(["tools/check_docs.py", "--run"])


def tests(_: Path) -> Outcome:
    outcome = _command(["-m", "unittest", "discover", "-s", "tests"])
    return Outcome(NOT_RUN, outcome.output, outcome.notes) if outcome.state == PASS and "skipped=" in outcome.output else outcome


def sims(work: Path) -> Outcome:
    return _command(["tests/sims/run.py", "--out", str(work / "sims")])


def smoke(work: Path) -> Outcome:
    """The tests with the tag smoke in the item table, through kirimasim-regress, and their coverage."""
    tables = list((ROOT / "vplan").glob("*_items.xlsx"))
    if not tables:
        return nothing("vplan/*_items.xlsx")
    if not any("smoke" in entry.get("tags", []) for entry in _tests_of(tables[0].with_suffix(".toml"))):
        return nothing(f"a test with the tag smoke in {tables[0].name}")
    return _command(["scripts/dv.py", "regress", "--tag", "smoke", "--jobs", "4", "--out", str(work / "smoke")])


def _tests_of(plan: Path) -> list[dict[str, Any]]:
    """The tests in the copy of the item table that kirimasim-regress reads."""
    if not plan.is_file():
        return []
    return [test for item in tomllib.loads(plan.read_text(encoding="utf-8")).get("item", []) for test in item.get("test", [])]


def assessment(work: Path) -> Outcome:
    return _command(["scripts/dv.py", "assess", "--out", str(work / "assess")])


def mutants(work: Path) -> Outcome:
    return _command(["scripts/mutate.py", "--out", str(work / "mutants")])


def properties(work: Path) -> Outcome:
    """The properties and the equivalences on both checkers, the counterexample of each mutant that breaks one, and the
    small design of several files with its planted faults."""
    return _together([_command(["scripts/dv.py", "formal", "--out", str(work / "formal")]),
                      _command(["scripts/mutate.py", "--formal", "--out", str(work / "formal_mutants")]),
                      _command(["tests/formal/run.py", "--out", str(work / "formal_small")])])


def missed_points(work: Path) -> Outcome:
    """The blocks with conditions of a person for kirimasim-unr: a change of the RTL can make a condition wrong."""
    blocks = sorted(path.parent.name for path in (ROOT / "unr").glob("*/toggles.toml"))
    if not blocks:
        return nothing("unr/*/toggles.toml")
    outcome = _command(["scripts/dv.py", "unr", "--block", *blocks, "--out", str(work / "unr")])
    if outcome.state == PASS and "no proof was tried" in outcome.output:
        return Outcome(NOT_RUN, outcome.output, ("no proof was tried: the checkers of certificates are not found",))
    return outcome


def trials(work: Path) -> Outcome:
    return _command(["docs/notes/m0-probes/run.py", "--out", str(work / "trials")])


def copy_of_the_template(work: Path) -> Outcome:
    """A project does not have this script, so that it makes no projects of its own."""
    trial = "tests/init_trial.py"
    return _command([trial, "--out", str(work / "init")]) if (ROOT / trial).is_file() else nothing(f"{trial}, which is about the template")


CHECKS: dict[str, tuple[Callable[[Path], Outcome], str]] = {
    "licence": (licence, "the licence lines of the source files"),
    "content": (content, "no path of one machine, no person in a Word or Excel file"),
    "generated": (generated, "the generated files and the templates match their sources"),
    "items": (item_table, "the item table against the specification, the plan, and their TOML copies"),
    "commits": (commits, "addresses, first lines and trailers of the commits to push"),
    "docs": (docs, "links, pairs of languages, glossary entries, marked commands"),
    "tests": (tests, "unit tests of the scripts"),
    "assess": (assessment, "kirimasim reads each block of the block list"),
    "sims": (sims, "the parts of the template, each simulated by itself"),
    "smoke": (smoke, "the tests with the tag smoke in the item table, with their coverage"),
    "mutants": (mutants, "each planted bug is found by the check aimed at it"),
    "formal": (properties, "the properties hold on both checkers, and a planted bug breaks them"),
    "unr": (missed_points, "kirimasim-unr takes the conditions of unr/, and the answers count"),
    "trials": (trials, "the trials of M0 on kirimasim, with the minimal UVM test"),
    "init": (copy_of_the_template, "a copy of the template becomes a project with dv.py init, and passes its checks"),
}


# An answer of a formal checker depends on the time that it gets, so these checks run when the others have ended.
ALONE = ("formal", "unr")


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Run every check before a push.")
    parser.add_argument("--only", nargs="+", action="extend", choices=list(CHECKS), help="the checks to run (default: all)")
    parser.add_argument("--strict", action="store_true", help="count a check that was not run as a failure")
    options = parser.parse_args(argv)
    options.only = list(dict.fromkeys(options.only or CHECKS))
    try:
        project.load()
    except project.ProjectError as error:
        print(f"FAIL  {error}")
        return 1
    (ROOT / "work").mkdir(exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="local_ci-", dir=ROOT / "work"))

    def perform(name: str) -> tuple[Outcome, float]:
        start = time.monotonic()
        try:
            outcome = CHECKS[name][0](work)
        except (OSError, subprocess.SubprocessError, ValueError, LookupError) as error:
            outcome = Outcome(FAIL, f"{type(error).__name__}: {error}")
        return outcome, time.monotonic() - start

    together = [name for name in options.only if name not in ALONE]
    with ThreadPoolExecutor(max_workers=3) as pool:
        found = dict(zip(together, pool.map(perform, together)))
    found |= {name: perform(name) for name in options.only if name in ALONE}
    outcomes = {name: found[name] for name in options.only}
    for name, (outcome, _) in outcomes.items():
        if outcome.state in (FAIL, NOT_RUN) and outcome.output:
            print(f"--- {name}\n{outcome.output}")
    print("--- summary")
    for name, (outcome, seconds) in outcomes.items():
        state = "PART" if outcome.state == NOT_RUN else outcome.state
        print(f"{state:<5} {name:<9} {seconds:6.1f} s  {CHECKS[name][1]}")
        for note in outcome.notes:
            print(f"{'':<23} {note}")
    states = [outcome.state for outcome, _ in outcomes.values()]
    if NOT_RUN in states:
        print("PART: something was not run; it is listed above and is not a pass")
    if NONE in states:
        print("none: there is nothing of this kind to check yet; it is not a pass")
    failed = FAIL in states or (options.strict and NOT_RUN in states)
    if failed:
        print(f"the logs are in {work.relative_to(ROOT)}")
    else:
        shutil.rmtree(work)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
