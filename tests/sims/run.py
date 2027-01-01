# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Simulate the parts of this repository by themselves, on kirimasim.

    python3 tests/sims/run.py --out work/sims [--only <name> ...] [--skip <name> ...]

The simulations stand in the files sims_*.py beside this one, so a design adds a file of its own.

sims_ahb.py: `ahb` replays the address and data phases at three ports. `ahb_rules` checks
the assertion label, count and edge of each deliberate violation.
`ahb_memory` drives two AHB-Lite subordinates from a handwritten manager.
`ahb_manager` checks the opposite role, and `ahb_ral` checks two register prediction paths.
`ahb_width` checks AHB-Lite lanes and bursts on 32- and 64-bit data buses.

sims_apb.py: `apb_profiles` checks width, pin selection, register stride and coverage.
`apb_memory` checks two completers with independent stimulus and a third in loopback.
`apb_reuse` compares the entire pin trace with and without a passive observer.

sims_axi4.py: `axi4_mem` checks the memory and saves coverage by seed. `axi4_rules`
counts the reports of each AXI4 rule. `axi4_matrix` separates normal responses from EXOKAY injection.
`axi4_order` checks ordering, stalls, reset, unknown response IDs and shared configuration.
`axi4_width` checks three width sets and two independent memories per build.
`axi4_manager` tests the manager with both a handwritten target and a memory agent.
`axi4_reuse` compares the five channels and coverage with and without a passive observer.

sims_vip.py: `vip_together` runs all three buses concurrently, with independent
memories and observers across a common reset, for every combination of profiles.

sims_common.py: `sync_bit` checks the fixed and randomized delay of twelve level synchronizers.
`sync_fifo` gives the FIFO random inputs and compares it with a queue. `apb`
and `irq` are the self-tests of the agents, without a design. `apb_rules`
breaks each rule of the APB interface and checks that the assertion of that rule reports it, and no other.
`apb_shared` checks two peripheral ports. `apb_ral` checks automatic and explicit register prediction.
`new_agent` writes two skeletons with scripts/new_agent.py, and runs both tests of each.
`gaps` checks both fixed examples and remaining diagnostics in docs/notes/tool-gaps.md. `reuse` runs the register
test of a second design, tests/reuse, with the shared parts alone.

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
    except (NotRun, toolchain.NotRun) as error:
        return 3, [str(error)]
    except (toolchain.ToolError, subprocess.TimeoutExpired, OSError) as error:
        return 1, [f"{type(error).__name__}: {error}"]
    return (1 if reasons else 0), reasons


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Simulate the parts of this repository by themselves.")
    parser.add_argument("--out", required=True, type=Path, help="a directory for the logs")
    parser.add_argument("--only", nargs="+", choices=list(SIMS), default=list(SIMS))
    parser.add_argument("--skip", nargs="+", choices=list(SIMS), default=[], help="leave these out")
    options = parser.parse_args(argv)
    chosen = [name for name in options.only if name not in options.skip]
    work = options.out.resolve()
    work.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool:
        outcomes = list(pool.map(lambda name: perform(name, work), chosen))
    for name, (state, reasons) in zip(chosen, outcomes):
        print(f"{ {0: 'pass', 1: 'FAIL', 3: 'not run'}[state]:<8} {name}")
        for reason in reasons:
            print(f"  {reason}")
    states = [state for state, _ in outcomes]
    return 1 if 1 in states else max(states, default=0)


if __name__ == "__main__":
    sys.exit(main())
