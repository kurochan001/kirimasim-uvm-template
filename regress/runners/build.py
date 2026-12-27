# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The runner for an item about builds: a parameter value that the design refuses, or one with which it builds.

    python3 regress/runners/build.py --build cmd_dma_0sq cmd_dma_5sq --out work/one

A build of tb/sim.toml with the key `fails` passes when it stops in the elaboration with that error. Every other
build passes when it can be made. Exit codes: 0 passed, 1 failed, 2 the command line is wrong, 3 a tool is missing.
"""

from __future__ import annotations

import argparse
import os
import sys
from pathlib import Path
from typing import Sequence

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))

import junit  # noqa: E402
import sim  # noqa: E402
from toolchain import NotRun, ToolError, UVM_MODES  # noqa: E402


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="build.py", description="Make builds of tb/sim.toml, or see that they are refused.")
    parser.add_argument("--build", nargs="+", required=True, metavar="NAME", help="the names of the builds")
    parser.add_argument("--out", type=Path, required=True, help="the directory for the results")
    parser.add_argument("--file", type=Path, default=sim.SIM_FILE, help="the list of the testbenches and tests (default: tb/sim.toml)")
    parser.add_argument("--waves", action="store_true", help="for the second run of a failed job. It changes nothing here")
    parser.add_argument("--uvm", choices=UVM_MODES, default=os.environ.get("DV_UVM", "accellera"))
    options = parser.parse_args(argv)
    cases: dict[str, list[str]] = {}
    try:
        builds, _ = sim.load(options.file, uvm=options.uvm)
        for build in [sim.named(options.file, builds, name) for name in dict.fromkeys(options.build)]:
            if build.fails:
                cases[build.name] = sim.refusal(build, options.out / build.name)
                continue
            try:
                with sim.ready(build, True):
                    cases[build.name] = []
            except NotRun:
                raise
            except ToolError as error:
                cases[build.name] = [str(error)]
    except NotRun as error:
        print(f"build.py: not run: {error}", file=sys.stderr)
        return 3
    except ToolError as error:
        print(f"build.py: {error}", file=sys.stderr)
        return 1
    junit.write_cases(options.out, "builds", cases)
    for name, reasons in cases.items():
        print("\n  ".join([f"{'FAIL' if reasons else 'pass'}  {name}", *reasons]))
    return 1 if any(cases.values()) else 0


if __name__ == "__main__":
    sys.exit(main())
