# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The runner that kirimasim-regress starts for each simulation: one test of tb/sim.toml with one seed.

    python3 regress/runners/sim.py --test t_smoke --seed 1 --out work/one

It builds the testbench when there is no build that fits the sources, runs the test with coverage, and judges the
run as `dv.py sim` does. Exit codes: 0 the test passed, 1 it failed, 2 the command line is wrong, 3 a tool is missing.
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
from toolchain import NotRun, ToolError  # noqa: E402


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="sim.py", description="Run one test of tb/sim.toml with one seed.")
    parser.add_argument("--test", required=True, help="the name of the test")
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--out", type=Path, required=True, help="the directory for the log, the results and the coverage")
    # kirimasim-regress enforces the item table's wall time for the whole job.
    # A second, shorter limit here stopped t_cq_wrap before its 25 minutes were up.
    limit = None if os.environ.get("KIRIMASIM_REGRESS_JOB") else 600
    parser.add_argument("--timeout", type=int, default=limit, help="seconds for the simulator (default: the job limit, or 600 when run alone)")
    parser.add_argument("--file", type=Path, default=sim.SIM_FILE, help="the list of the testbenches and tests (default: tb/sim.toml)")
    parser.add_argument("--no-cov", action="store_true", help="measure no coverage")
    options = parser.parse_args(argv)
    try:
        builds, tests = sim.load(options.file)
        test = sim.named(options.file, tests, options.test)
        outcome = sim.run(builds[test.build], test, options.seed, options.out, coverage=not options.no_cov, timeout=options.timeout)
    except NotRun as error:
        print(f"sim.py: not run: {error}", file=sys.stderr)
        return 3
    except ToolError as error:
        print(f"sim.py: {error}", file=sys.stderr)
        return 1
    junit.write(options.out, test.build, f"{test.name} seed {options.seed}", outcome.reasons)
    print("\n".join(sim.describe(test, options.seed, outcome, options.file)))
    return 0 if outcome.passed else 1


if __name__ == "__main__":
    sys.exit(main())
