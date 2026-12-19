# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Simulate the parts of the template by themselves, on kirimasim.

    python3 tests/sims/run.py --out work/sims [--only <name> ...]

`regs_access` checks the generated register block without UVM. `regs_model` runs UVM's register
sequences with the generated register model. `blocks` gives the formal targets random inputs, and
their own properties are the checks. It also compares the two forms of the CRC. `dma_1`, `dma_2` and `dma_4` check the whole design with that
many submission queues against the C++ reference model, without UVM. Exit codes: 0 each one passed,
1 one failed, 3 a tool is missing, so something was not run. `gaps` sees that kirimasim still refuses
what docs/notes/tool-gaps.md says.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
import tomllib
from concurrent.futures import ThreadPoolExecutor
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


def regs_access(work: Path) -> list[str]:
    return counted(work, "regs_access", [REGS, "tests/sims/regs/tb_access.sv"])


def blocks(work: Path) -> list[str]:
    files = [name for block in ("sync_fifo", "cmd_dma_burst", "cmd_dma_arb", "cmd_dma_irq", "cmd_dma_cq", "crc32c_x64", "crc32c_ref")
             for name in sources(block)]
    return counted(work, "blocks", [*files, "tests/sims/blocks/tb_blocks.sv", "--seed=1"])


def dma(work: Path, queues: int) -> list[str]:
    kirimasim = toolchain.find_kirimasim()
    if kirimasim is None:
        raise NotRun("kirimasim is not found")
    name, model = f"dma_{queues}", ROOT / "tb" / "refmodel"
    stem = work / f"lib{name}"
    toolchain.build_dpi_library(kirimasim, [model / "cmd_dma_model.cpp", model / "cmd_dma_dpi.cpp"], stem)
    return counted(work, name, [*sources("cmd_dma_top"), "tb/refmodel/cmd_dma_model_pkg.sv", "tests/sims/dma/tb_dma.sv",
                                f"-DNUM_SQ={queues}", f"--seed={queues}", "-sv_lib", str(stem)])


def gaps(work: Path) -> list[str]:
    """Each gap is still there. One that is gone has to leave the record, and its workaround the code."""
    reasons = []
    for name, message in (("array_of_queues", "unsupported: type 'struct{"), ("sampled_index", "unsupported: runtime selection in a sampled operand")):
        code, log, _ = simulate(work, f"gap_{name}", [f"docs/notes/tool-gaps/{name}.sv"])
        if code != 2 or message not in log:
            reasons.append(f"{name}: exit code {code}, and not the recorded message; correct docs/notes/tool-gaps.md")
    return reasons


def regs_model(work: Path) -> list[str]:
    home = toolchain.find_uvm(toolchain.load_lock())
    if home is None:
        raise NotRun("UVM is not found: run dv.py fetch-uvm")
    files = [f"+incdir+{home / 'src'}", "--uvm-dpi", str(home / "src" / "uvm_pkg.sv"), REGS, "tb/ral/cmd_dma_reg_pkg.sv",
             "tests/sims/regs/tb_model.sv", "+UVM_TESTNAME=t_reg_model", "+UVM_NO_RELNOTES"]
    code, log, result = simulate(work, "regs_model", files)
    return verdict.judge(log, result, code, "t_reg_model", "register").reasons


SIMS: dict[str, Callable[[Path], list[str]]] = {
    "regs_access": regs_access, "regs_model": regs_model, "blocks": blocks, "gaps": gaps,
    "dma_1": lambda work: dma(work, 1), "dma_2": lambda work: dma(work, 2), "dma_4": lambda work: dma(work, 4)}


def perform(name: str, work: Path) -> tuple[int, list[str]]:
    """The exit code of one simulation, and the reasons for it."""
    try:
        reasons = SIMS[name](work)
    except NotRun as error:
        return 3, [str(error)]
    except (toolchain.ToolError, subprocess.TimeoutExpired, OSError) as error:
        return 1, [f"{type(error).__name__}: {error}"]
    return (1 if reasons else 0), reasons


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Simulate the parts of the template by themselves.")
    parser.add_argument("--out", required=True, type=Path, help="a directory for the logs")
    parser.add_argument("--only", nargs="+", choices=list(SIMS), default=list(SIMS))
    options = parser.parse_args(argv)
    work = options.out.resolve()
    work.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        outcomes = list(pool.map(lambda name: perform(name, work), options.only))
    for name, (state, reasons) in zip(options.only, outcomes):
        print(f"{ {0: 'pass', 1: 'FAIL', 3: 'not run'}[state]:<8} {name}")
        for reason in reasons:
            print(f"  {reason}")
    states = [state for state, _ in outcomes]
    return 1 if 1 in states else max(states, default=0)


if __name__ == "__main__":
    sys.exit(main())
