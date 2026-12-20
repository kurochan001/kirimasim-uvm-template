# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""What the simulations of tests/sims share: how one is started, and how its log is judged.

A file sims_<name>.py beside this one holds simulations. Its dictionary SIMS gives each a name and a
function that takes the directory for the logs and returns the reasons for a failure, none for a pass.
"""

from __future__ import annotations

import re
import subprocess
import sys
import tomllib
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import toolchain  # noqa: E402
import verdict  # noqa: E402

PART = re.compile(r"^PART ([^:]+):(.*)$")
# An error of kirimasim, with the label of an assertion when its message starts with one
ERROR = re.compile(r"(?:^|: )(?:error|fatal): (?:(ap_\w+)|(.*))")
UVM_MESSAGE = re.compile(r"^UVM_(?:ERROR|FATAL)\b(?! :).*?\[([^\]\s]+)\]")


class NotRun(Exception):
    """A tool is missing."""


def simulate(work: Path, name: str, arguments: list[str]) -> tuple[int, str, Any]:
    kirimasim = toolchain.find_kirimasim()
    if kirimasim is None:
        raise NotRun("kirimasim is not found")
    result = work / f"{name}.result.json"
    command = [str(kirimasim), "--timescale=1ns/1ps", "--top=tb", *arguments, "--fail-on-error", "--max-time=1ms", f"--result={result}"]
    done = subprocess.run(command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", timeout=300)
    (work / f"{name}.log").write_text(done.stdout, encoding="utf-8")
    return done.returncode, done.stdout, verdict.read_result(result)


def sources(block: str) -> list[str]:
    """The files of a block, from the block list."""
    with open(ROOT / "docs/strategy/blocks.toml", "rb") as file:
        return next(entry["sources"] for entry in tomllib.load(file)["block"] if entry["name"] == block)


def counted(work: Path, name: str, arguments: list[str]) -> list[str]:
    """Run a testbench that calls $error for each fault and ends with a line CHECKS <number>."""
    code, log, result = simulate(work, name, arguments)
    reasons = [line.strip() for line in log.splitlines() if re.search(r"\b(?:error|fatal): ", line)][:5]
    if code != 0 or not isinstance(result, dict) or result.get("end", {}).get("reason") != "finish":
        reasons.append(f"exit code {code}, without a normal end")
    checks = re.findall(r"^CHECKS (\d+)$", log, re.MULTILINE)
    if len(checks) != 1 or int(checks[0]) == 0:
        reasons.append("the log has no count of checks")
    return reasons


def wrong_parts(log: str) -> list[str]:
    """Compare what each part of a test reported with what its line "PART <name>: <labels>" announces.

    The labels are those of assertions and the IDs of UVM errors. An error before the first part, and one
    without a label, is never expected.
    """
    parts: list[tuple[str, set[str], set[str]]] = [("the start", set(), set())]
    for line in log.splitlines():
        if found := PART.match(line):
            parts.append((found[1], set(found[2].split()), set()))
        elif found := UVM_MESSAGE.match(line):
            parts[-1][2].add(found[1])
        elif found := ERROR.search(line):
            parts[-1][2].add(found[1] or found[2])
    reasons = [f"{name}: expected {', '.join(sorted(want)) or 'nothing'}, reported {', '.join(sorted(got)) or 'nothing'}"
               for name, want, got in parts if want != got]
    return reasons if len(parts) > 1 else [*reasons, "the log has no part"]


def finished(code: int, result: Any) -> list[str]:
    """A test that breaks rules ends with the exit code 1, because the errors are reported."""
    if code in (0, 1) and isinstance(result, dict) and result.get("end", {}).get("reason") == "finish":
        return []
    return [f"exit code {code}, without a normal end"]


def uvm() -> list[str]:
    home = toolchain.find_uvm(toolchain.load_lock())
    if home is None:
        raise NotRun("UVM is not found: run dv.py fetch-uvm")
    return [f"+incdir+{home / 'src'}", "--uvm-dpi", str(home / "src" / "uvm_pkg.sv"), "+UVM_NO_RELNOTES"]
