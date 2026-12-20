# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Simulate the parts of this repository by themselves, on kirimasim.

    python3 tests/sims/run.py --out work/sims [--only <name> ...]

The simulations stand in the files sims_*.py beside this one, so a design adds a file of its own.

sims_common.py: `sync_fifo` gives the FIFO random inputs and compares it with a queue. `apb`,
`axi4_mem` and `irq` are the self-tests of the agents, without a design. `apb_rules` and `axi4_rules`
break each rule of an interface, and see that the assertion of that rule reports it, and no other.
`gaps` sees that kirimasim still refuses what docs/notes/tool-gaps.md says.

sims_cmd_dma.py, for the example: `regs_access` checks the generated register block without UVM.
`regs_model` runs UVM's register sequences with the generated register model. `blocks` gives the formal
targets random inputs, and their own properties are the checks. It also compares the two forms of the
CRC. `dma_1`, `dma_2` and `dma_4` check the whole design with that many submission queues against the
C++ reference model, without UVM. `learn_apb` is the exercise of chapter 3 of the course.

Exit codes: 0 each one passed, 1 one failed, 3 a tool is missing, so something was not run.
"""

from __future__ import annotations

import argparse
import importlib
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Callable, Sequence

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from harness import NotRun, toolchain  # noqa: E402


def simulations(directory: Path = HERE) -> dict[str, Callable[[Path], list[str]]]:
    """What every file sims_*.py offers. Two simulations of one name would hide each other."""
    found: dict[str, Callable[[Path], list[str]]] = {}
    for path in sorted(directory.glob("sims_*.py")):
        offered = importlib.import_module(path.stem).SIMS
        if twice := sorted(set(found) & set(offered)):
            raise SystemExit(f"{path.name}: another file has a simulation {', '.join(twice)}")
        found |= offered
    return found


SIMS = simulations()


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
    parser = argparse.ArgumentParser(description="Simulate the parts of this repository by themselves.")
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
