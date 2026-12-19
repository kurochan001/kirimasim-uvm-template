# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Simulate the parts of the template by themselves, on kirimasim.

    python3 tests/sims/run.py --out work/sims [--only <name> ...]

`regs_access` checks the generated register block without UVM. `regs_model` runs UVM's register
sequences with the generated register model. Exit codes: 0 each one passed, 1 one failed,
3 a tool is missing, so something was not run.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path
from typing import Any, Callable, Sequence

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import toolchain  # noqa: E402
import verdict  # noqa: E402

REGS = "rtl/regs/cmd_dma_regs.sv"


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


def regs_access(work: Path) -> list[str]:
    code, log, result = simulate(work, "regs_access", [REGS, "tests/sims/regs/tb_access.sv"])
    reasons = [line.strip() for line in log.splitlines() if re.search(r"\b(?:error|fatal): ", line)][:5]
    if code != 0 or not isinstance(result, dict) or result.get("end", {}).get("reason") != "finish":
        reasons.append(f"exit code {code}, without a normal end")
    checks = re.findall(r"^CHECKS (\d+)$", log, re.MULTILINE)
    if len(checks) != 1 or int(checks[0]) == 0:
        reasons.append("the log has no count of checks")
    return reasons


def regs_model(work: Path) -> list[str]:
    home = toolchain.find_uvm(toolchain.load_lock())
    if home is None:
        raise NotRun("UVM is not found: run dv.py fetch-uvm")
    sources = [f"+incdir+{home / 'src'}", "--uvm-dpi", str(home / "src" / "uvm_pkg.sv"), REGS, "tb/ral/cmd_dma_reg_pkg.sv",
               "tests/sims/regs/tb_model.sv", "+UVM_TESTNAME=t_reg_model", "+UVM_NO_RELNOTES"]
    code, log, result = simulate(work, "regs_model", sources)
    return verdict.judge(log, result, code, "t_reg_model", "register").reasons


SIMS: dict[str, Callable[[Path], list[str]]] = {"regs_access": regs_access, "regs_model": regs_model}


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Simulate the parts of the template by themselves.")
    parser.add_argument("--out", required=True, type=Path, help="a directory for the logs")
    parser.add_argument("--only", nargs="+", choices=list(SIMS), default=list(SIMS))
    options = parser.parse_args(argv)
    work = options.out.resolve()
    work.mkdir(parents=True, exist_ok=True)
    states = []
    for name in options.only:
        try:
            reasons = SIMS[name](work)
        except NotRun as error:
            print(f"not run  {name}: {error}")
            states.append(3)
            continue
        print(f"{'FAIL' if reasons else 'pass'}     {name}")
        for reason in reasons:
            print(f"  {reason}")
        states.append(1 if reasons else 0)
    return 1 if 1 in states else max(states, default=0)


if __name__ == "__main__":
    sys.exit(main())
