# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Make a project out of a copy of this repository, and run its checks as CI would.

    python3 tests/init_trial.py --out work/init

It takes the place of a person who copies the template with "Use this template":

1. The preview of `dv.py init` changes nothing, --apply makes the project, and a second one is refused.
2. Every check of the workflow of CI passes there. Those without anything to check say so, and no other.
3. Files and a commit such as a company writes them pass too.
4. The commands of steps 4 and 5 of docs/guide/building.md find one workbook each.

Exit codes: 0 all of it holds, 1 something does not, 3 a tool is missing, so a part was not run.
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "tools")]

import check_docs  # noqa: E402
import local_ci  # noqa: E402
import toolchain  # noqa: E402

NAME, COPYRIGHT = "my_block", "Copyright 2026 Example Corp."
PERSON = ("-c", "user.name=Someone", "-c", "user.email=someone@example.com")
REGISTERS = """\
schema = "kirimasim-uvm-template.regs/1"
[block]
name = "my_block_regs"
address_width = 8
[outputs]
rtl = "rtl/regs/my_block_regs.sv"
uvm = "tb/ral/my_block_reg_pkg.sv"
header = "rtl/regs/my_block_regs.h"
document = "docs/dut/registers.md"
document_ja = "docs/dut/registers.ja.md"
[[register]]
name = "CTRL"
offset = 0x0
field = [{ name = "GO", bits = "0", access = "RW", reset = 0, text = "Starts.", text_ja = "始める。" }]
"""


class Failed(Exception):
    """The project is not as it should be."""


class Copy:
    def __init__(self, root: Path) -> None:
        self.root = root
        uvm = toolchain.find_uvm(toolchain.load_lock())
        self.environment = {**os.environ, **({"UVM_HOME": str(uvm)} if uvm else {})}

    def git(self, *arguments: str) -> str:
        return subprocess.run(["git", "-C", str(self.root), *arguments], capture_output=True, text=True, check=True).stdout

    def commit(self, message: str) -> None:
        self.git("add", "--", ".")
        self.git(*PERSON, "commit", "-q", "-m", message)

    def python(self, *arguments: str, code: int | None = 0) -> str:
        done = subprocess.run([sys.executable, *arguments], cwd=self.root, env=self.environment, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", timeout=1800)
        if code is not None and done.returncode != code:
            raise Failed(f"{' '.join(arguments)}: exit code {done.returncode}, not {code}\n{done.stdout.strip()}")
        return done.stdout


def expect(condition: object, what: str) -> None:
    if not condition:
        raise Failed(what)


def states(said: str) -> dict[str, str]:
    """What the summary of local_ci.py says about each check."""
    return {name: state for state, name in re.findall(r"^(pass|FAIL|PART|none|off) +(\w+) +[\d.]+ s", said.partition("--- summary")[2], re.MULTILINE)}


def make_project(copy: Copy) -> None:
    for path in local_ci.repository_files():
        target = copy.root / path.relative_to(ROOT)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(path, target)
    copy.git("init", "-q", "-b", "main")
    copy.commit("Initial commit")
    before = local_ci.repository_files(copy.root)
    copy.python("scripts/dv.py", "init", "--name", NAME)
    expect(not copy.git("status", "--porcelain"), "the preview changed a file")
    print(copy.python("scripts/dv.py", "init", "--name", NAME, "--copyright", COPYRIGHT, "--apply").partition("\n\n")[0])
    copy.commit("Make the project")
    expect(len(local_ci.repository_files(copy.root)) < len(before), "no file was removed")
    expect("is a project already" in copy.python("scripts/dv.py", "init", "--name", NAME, code=1), "a second init is not refused")
    # The first files keep to the rules of the template, though the project need not.
    written = [path for path in check_docs.documents(copy.root) if path.parent == copy.root]
    expect(len(written) == 8, f"{len(written)} documents at the top, not 8")
    problems = check_docs.check_static(written, copy.root)
    expect(not problems, "\n".join(problems))


def run_its_checks(copy: Copy) -> bool:
    """Whether every check was run. The ones of CI stand in its workflow."""
    workflow = (copy.root / ".github/workflows/ci.yml").read_text(encoding="utf-8")
    names = re.findall(r"tools/local_ci\.py --strict --only ([\w ]+)$", workflow, re.MULTILINE)
    expect(len(names) == 1, "the workflow has no line with local_ci.py --strict --only")
    said = copy.python("tools/local_ci.py", "--strict", "--only", *names[0].split(), code=None)
    found = states(said)
    expect(set(found) == set(names[0].split()), f"the summary has other checks than the workflow:\n{said}")
    print("\n".join(f"  {line}" for line in said.partition("--- summary\n")[2].splitlines()))
    expect("FAIL" not in found.values(), said)
    expect({name for name, state in found.items() if state == "none"} == {"items", "smoke", "init"}, "other checks than items, smoke and init have nothing to check")
    return "PART" not in found.values()


def add_ordinary_files(copy: Copy) -> None:
    (copy.root / "rtl/my_block.sv").write_text(f"// {COPYRIGHT}\nmodule my_block; endmodule\n", encoding="utf-8")
    (copy.root / "docs/memo.ja.md").write_text("# メモ\n\n**大事な点**です。\n", encoding="utf-8")
    specification = copy.root / f"docs/dut/{NAME}_spec.docx"
    with zipfile.ZipFile(specification) as package:
        parts = {name: package.read(name) for name in package.namelist()}
    core = re.sub(rb"(<dc:creator>)[^<]*", rb"\1Someone of Example Corp.", parts["docProps/core.xml"])
    expect(core != parts["docProps/core.xml"], "the Word file has no author to change")
    with zipfile.ZipFile(specification, "w", zipfile.ZIP_DEFLATED) as package:
        for name, data in parts.items():
            package.writestr(name, core if name == "docProps/core.xml" else data)
    copy.commit("x" * 80 + "\n\nCo-Authored-By: Someone Else <else@example.com>\n")
    found = states(copy.python("tools/local_ci.py", "--strict", "--only", "licence", "content", "docs", "commits"))
    expect(found == {"licence": "pass", "content": "pass", "docs": "pass", "commits": "off"}, f"the checks of ordinary files say {found}")


def follow_the_guide(copy: Copy) -> None:
    (copy.root / "rtl/regs").mkdir(parents=True, exist_ok=True)
    (copy.root / "rtl/regs/my_block_regs.toml").write_text(REGISTERS, encoding="utf-8")
    copy.python("scripts/dv.py", "vplan", "extract", f"docs/dut/{NAME}_spec.docx")
    copy.python("scripts/gen_regs.py", "rtl/regs/my_block_regs.toml")
    expect((copy.root / "rtl/regs/my_block_regs.sv").read_text(encoding="utf-8").startswith(f"// {COPYRIGHT}\n// Generated"), "a generated file has another first line")
    copy.python("scripts/dv.py", "vplan", "template", "--kind", "items", "--name", NAME, "--out", f"vplan/{NAME}_items.xlsx")
    copy.python("scripts/dv.py", "vplan", "registers", "--registers", "rtl/regs/my_block_regs.toml")
    copy.python("scripts/dv.py", "vplan", "template", "--kind", "plan", "--name", NAME, "--out", f"vplan/{NAME}_plan.xlsx")
    copy.python("scripts/dv.py", "assess")
    copy.python("scripts/dv.py", "vplan", "sources")
    copy.python("scripts/dv.py", "vplan", "assess")
    # The tables are empty, so the check has to find errors. It reads both of them.
    said = copy.python("scripts/dv.py", "vplan", "check", code=1)
    expect(all(f"{NAME}_{kind}.xlsx: " in said for kind in ("items", "plan")), said)


def main() -> int:
    parser = argparse.ArgumentParser(description="Make a project out of a copy of the template, and run its checks.")
    parser.add_argument("--out", required=True, type=Path, help="a new directory for the copy")
    options = parser.parse_args()
    if options.out.exists():
        parser.error(f"{options.out} exists already; name a new directory")
    options.out.mkdir(parents=True)
    copy = Copy(options.out.resolve())
    try:
        make_project(copy)
        complete = run_its_checks(copy)
        if complete:
            add_ordinary_files(copy)
            follow_the_guide(copy)
    except (Failed, subprocess.SubprocessError) as error:
        print(error)
        return 1
    print("the project passes its checks" if complete else "not run: a part of the checks of the project, as its summary says")
    return 0 if complete else 3


if __name__ == "__main__":
    sys.exit(main())
