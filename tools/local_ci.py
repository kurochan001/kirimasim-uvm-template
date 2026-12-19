# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Every check before a push. CI runs the same script.

    python3 tools/local_ci.py                      what can run here
    python3 tools/local_ci.py --strict             a check that was not run counts as a failure
    python3 tools/local_ci.py --only docs tests    some of the checks

Exit codes: 0 no failure, 1 a failure. What was not run is always listed.
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
import tempfile
import time
import zipfile
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Sequence

ROOT = Path(__file__).resolve().parent.parent
LICENCE = ("Copyright (c) 2026 The kirimasim-uvm-template Authors", "SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception")
COMMENTS = {".py": "# ", **dict.fromkeys((".sv", ".svh", ".v", ".vh", ".c", ".cc", ".cpp", ".h", ".hpp"), "// ")}
# A path of one machine: a home directory with a name in it.
MACHINE_PATH = re.compile(r"(?<![\w.-])/(?:Users|home)/[A-Za-z0-9_.-]+|[A-Za-z]:\\Users\\")
NOREPLY = re.compile(r"^(?:[^@]*\bnoreply@[^@]+|[^@]+@users\.noreply\.github\.com)$")
FORBIDDEN_TRAILER = re.compile(r"^(co-authored-by|signed-off-by):", re.IGNORECASE | re.MULTILINE)
# What Word and Excel write about the person who saves a file, and the values that name nobody.
PERSON_PROPERTY = re.compile(r"<(?:dc:creator|cp:lastModifiedBy|Manager|Company)>([^<]*)<")
PERSON_ATTRIBUTE = re.compile(r"\bw:(?:author|initials)=\"([^\"]*)\"")
NO_PERSON = ("", "Author", "A", "\u4f5c\u6210\u8005", "The kirimasim-uvm-template Authors", "openpyxl")
PASS, FAIL, NOT_RUN = "pass", "FAIL", "not run"


@dataclass(frozen=True)
class Outcome:
    state: str
    output: str


def repository_files(root: Path = ROOT) -> list[Path]:
    """Every file that git tracks or would add."""
    done = subprocess.run(["git", "-C", str(root), "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
                          capture_output=True, check=True)
    names = {name.decode("utf-8") for name in done.stdout.split(b"\0") if name}
    return sorted(root / name for name in names if (root / name).is_file())


def licence_problems(files: Sequence[Path], root: Path) -> list[str]:
    problems = []
    for path in files:
        comment = COMMENTS.get(path.suffix)
        if comment is None:
            continue
        head = path.read_text(encoding="utf-8").splitlines()[:2]
        if head != [comment + line for line in LICENCE]:
            problems.append(f"{path.relative_to(root)}: the first two lines are not those of the licence")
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


def person_problems(files: Sequence[Path], root: Path) -> list[str]:
    """The names of people that Word and Excel put into the files that they save."""
    problems = []
    for path in files:
        if path.suffix not in (".docx", ".xlsx"):
            continue
        with zipfile.ZipFile(path) as package:
            texts = {name: package.read(name).decode("utf-8", "replace") for name in package.namelist() if name.endswith(".xml")}
        found = [value for name in ("docProps/core.xml", "docProps/app.xml") for value in PERSON_PROPERTY.findall(texts.get(name, ""))]
        found += [value for text in texts.values() for value in PERSON_ATTRIBUTE.findall(text)]
        if any(value.strip() not in NO_PERSON for value in found):
            problems.append(f"{path.relative_to(root)}: it names a person or a company. In Word: File, Info, Inspect Document "
                            "(on a Mac: Tools, Protect Document, Remove personal information), then save it again")
    return problems


def commit_problems(commit: str, emails: Sequence[str], message: str) -> list[str]:
    problems = []
    if not all(NOREPLY.match(email) for email in emails):
        problems.append(f"{commit}: an address of the author or the committer is not a noreply address")
    if len(message.splitlines()[0] if message.strip() else "") > 72:
        problems.append(f"{commit}: the first line has more than 72 characters")
    found = FORBIDDEN_TRAILER.search(message)
    if found:
        problems.append(f"{commit}: the trailer {found[1]} is not used here")
    return problems


def _listed(problems: list[str]) -> Outcome:
    return Outcome(FAIL if problems else PASS, "\n".join(problems))


def licence(_: Path) -> Outcome:
    return _listed(licence_problems(repository_files(), ROOT))


def content(_: Path) -> Outcome:
    files = repository_files()
    return _listed(content_problems(files, ROOT) + person_problems(files, ROOT))


def generated(_: Path) -> Outcome:
    """The files made from others: the register files, the CRC modules, the text of the specification, the templates in Excel."""
    templates = [["scripts/dv.py", "vplan", "template", "--kind", kind, "--check", "--out", f"docs/templates/{kind}_template{end}", "--headings", language]
                 for kind in ("items", "plan") for end, language in ((".xlsx", "en"), (".ja.xlsx", "ja"))]
    return _together([["scripts/gen_regs.py", "rtl/regs/cmd_dma_regs.toml", "--check"],
                      ["scripts/gen_crc.py", "--check"],
                      ["scripts/dv.py", "vplan", "extract", "docs/dut/cmd_dma_spec.docx", "--check"], *templates])


def item_table(_: Path) -> Outcome:
    """The verification item table against the specification, the plan, and their TOML copies."""
    if not list((ROOT / "vplan").glob("*_items.xlsx")):
        return Outcome(PASS, "")
    return _together([["scripts/dv.py", "vplan", "check"], ["scripts/dv.py", "vplan", "export", "--check"]])


def commits(_: Path) -> Outcome:
    """The commits that the upstream branch does not have yet."""
    done = subprocess.run(["git", "-C", str(ROOT), "log", "-z", "--format=%h%n%ae%n%ce%n%B", "@{upstream}..HEAD"],
                          capture_output=True, text=True)
    if done.returncode != 0:
        return Outcome(NOT_RUN, "the branch has no upstream to compare with")
    problems = []
    for entry in filter(None, done.stdout.split("\0")):
        commit, author, committer, message = entry.split("\n", 3)
        problems += commit_problems(commit, (author, committer), message)
    return _listed(problems)


def _command(arguments: list[str]) -> Outcome:
    """Run a script of this repository. Its exit code 3 says that a part was not run."""
    done = subprocess.run([sys.executable, *arguments], cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                          text=True, errors="replace", timeout=1800)
    state = {0: PASS, 3: NOT_RUN}.get(done.returncode, FAIL)
    return Outcome(state, done.stdout.strip())


def _together(commands: Sequence[list[str]]) -> Outcome:
    parts = [_command(arguments) for arguments in commands]
    states = [part.state for part in parts]
    return Outcome(FAIL if FAIL in states else NOT_RUN if NOT_RUN in states else PASS, "\n".join(part.output for part in parts))


def docs(_: Path) -> Outcome:
    return _command(["tools/check_docs.py", "--run"])


def tests(_: Path) -> Outcome:
    outcome = _command(["-m", "unittest", "discover", "-s", "tests"])
    return Outcome(NOT_RUN, outcome.output) if outcome.state == PASS and "skipped=" in outcome.output else outcome


def sims(work: Path) -> Outcome:
    return _command(["tests/sims/run.py", "--out", str(work / "sims")])


def assessment(work: Path) -> Outcome:
    return _command(["scripts/dv.py", "assess", "--out", str(work / "assess")])


def mutants(work: Path) -> Outcome:
    return _command(["scripts/mutate.py", "--out", str(work / "mutants")])


def trials(work: Path) -> Outcome:
    return _command(["docs/notes/m0-probes/run.py", "--out", str(work / "trials")])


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
    "mutants": (mutants, "each planted bug is found by the check aimed at it"),
    "trials": (trials, "the trials of M0 on kirimasim, with the minimal UVM test"),
}


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Run every check before a push.")
    parser.add_argument("--only", nargs="+", choices=list(CHECKS), default=list(CHECKS), help="the checks to run")
    parser.add_argument("--strict", action="store_true", help="count a check that was not run as a failure")
    options = parser.parse_args(argv)
    (ROOT / "work").mkdir(exist_ok=True)
    work = Path(tempfile.mkdtemp(prefix="local_ci-", dir=ROOT / "work"))

    def perform(name: str) -> tuple[Outcome, float]:
        start = time.monotonic()
        try:
            outcome = CHECKS[name][0](work)
        except (OSError, subprocess.SubprocessError, ValueError) as error:
            outcome = Outcome(FAIL, f"{type(error).__name__}: {error}")
        return outcome, time.monotonic() - start

    with ThreadPoolExecutor(max_workers=3) as pool:
        outcomes = dict(zip(options.only, pool.map(perform, options.only)))
    for name, (outcome, _) in outcomes.items():
        if outcome.state != PASS and outcome.output:
            print(f"--- {name}\n{outcome.output}")
    print("--- summary")
    for name, (outcome, seconds) in outcomes.items():
        state = "PART" if outcome.state == NOT_RUN else outcome.state
        print(f"{state:<5} {name:<9} {seconds:6.1f} s  {CHECKS[name][1]}")
    states = [outcome.state for outcome, _ in outcomes.values()]
    if NOT_RUN in states:
        print("PART: something was not run; it is listed above and is not a pass")
    failed = FAIL in states or (options.strict and NOT_RUN in states)
    if failed:
        print(f"the logs are in {work.relative_to(ROOT)}")
    else:
        shutil.rmtree(work)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
