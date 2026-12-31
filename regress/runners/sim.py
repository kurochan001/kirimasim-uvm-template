# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The runner that kirimasim-regress starts for each simulation: one test of tb/sim.toml with one seed.

    python3 regress/runners/sim.py --test t_smoke --seed 1 --out work/one
    python3 regress/runners/sim.py --test t_smoke t_commands --build cmd_dma_1sq --out work/two

With several tests it runs one after the other, each in a directory of its own below --out, and passes when all do.
This is for a row of the item table that repeats tests on another build.

With --waves each test writes waves.fst too. The field wave_arg of the item table gives this option to the second run of
a failed job (dv.py regress --wave-rerun). The other runners take the option too, and it changes nothing there.

It builds the testbench when there is no build that fits the sources, runs the test with coverage, and judges the
run as `dv.py sim` does. Exit codes: 0 the test passed, 1 it failed, 2 the command line is wrong, 3 a tool is missing.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import sys
from pathlib import Path
from typing import Sequence

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))

import junit  # noqa: E402
import sim  # noqa: E402
from toolchain import NotRun, ToolError, UVM_MODES  # noqa: E402


def original_inputs(directory: Path, test: sim.Test, multiple: bool) -> str | None:
    """A wave rerun uses the first attempt's manifest, even if that job timed out before run.json."""
    # The pinned kirimasim-regress passes runs/<test>/<seed>/attempt-N/out to this runner.
    if directory.name != "out" or not directory.parent.name.startswith("attempt-"):
        if test.inputs:
            raise ToolError(f"{test.name}: cannot locate the original regression attempt")
        return None
    first = directory.parent.parent / "attempt-1" / "out"
    if multiple:
        first /= test.name
    path = first / "inputs.json"
    try:
        if (first / "run.json").is_file():
            record = json.loads((first / "run.json").read_text(encoding="utf-8"))
            if record.get("test") != test.name:
                raise ToolError(f"{test.name}: the original run names another test")
            if "inputs" in record or "inputs_sha256" in record:
                digest = sim.input_digest(record["inputs"])
                if digest != record["inputs_sha256"]:
                    raise ToolError(f"{test.name}: the original input record is inconsistent")
                return digest
            if test.inputs:
                raise ToolError(f"{test.name}: the original run did not declare inputs")
        if test.inputs or path.exists():
            return sim.input_digest(json.loads(path.read_text(encoding="utf-8")))
    except (OSError, ValueError, KeyError, AttributeError) as error:
        raise ToolError(f"{test.name}: cannot verify the original runtime inputs: {error}") from error
    return None


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="sim.py", description="Run one test of tb/sim.toml, or several, with one seed.")
    parser.add_argument("--test", nargs="+", required=True, metavar="NAME", help="the names of the tests")
    parser.add_argument("--build", help="run them on this build instead of their own ones")
    parser.add_argument("--seed", type=int)
    parser.add_argument("--sync-random", action="store_true", default=os.environ.get("DV_SYNC_RANDOM") == "1")
    parser.add_argument("--out", type=Path, required=True, help="the directory for the log, the results and the coverage")
    # kirimasim-regress enforces the item table's wall time for the whole job.
    # A second, shorter limit here stopped t_cq_wrap before its 25 minutes were up.
    limit = None if os.environ.get("KIRIMASIM_REGRESS_JOB") else 600
    parser.add_argument("--timeout", type=int, default=limit, help="seconds for the simulator (default: the job limit, or 600 when run alone)")
    parser.add_argument("--file", type=Path, default=sim.SIM_FILE, help="the list of the testbenches and tests (default: tb/sim.toml)")
    parser.add_argument("--no-cov", action="store_true", help="measure no coverage")
    parser.add_argument("--waves", action="store_true", help=f"write {sim.WAVES} too")
    parser.add_argument("--uvm", choices=UVM_MODES, default=os.environ.get("DV_UVM", "accellera"))
    options = parser.parse_args(argv)
    try:
        builds, tests = sim.load(options.file, uvm=options.uvm)
        chosen = [sim.named(options.file, tests, name) for name in dict.fromkeys(options.test)]
        on = [sim.chosen(options.file, builds, test, options.build) for test in chosen]
        # A row without Seeds gets no --seed. Derive one per test and build
        # without depending on process order, the job ID or the attempt number.
        master = os.environ.get("DV_SYNC_MASTER_SEED") if options.sync_random and options.seed is None else None
        if master is None and options.sync_random and options.seed is None and os.environ.get("KIRIMASIM_REGRESS_JOB"):
            raise ToolError("a randomized job needs a seed. Run dv.py regress --sync-random or set Seeds in the item table")
        outcomes, cases = [], {}
        for test, build in zip(chosen, on):
            out = options.out if len(chosen) == 1 else options.out / test.name
            if master is not None:
                key = f"{master}:{test.name}:{build.name}"
                seed = int.from_bytes(hashlib.sha256(key.encode()).digest()[:4], "big")
            else:
                seed = sim.run_seed(options.seed, options.sync_random)
            expected = None
            if options.waves and os.environ.get("KIRIMASIM_REGRESS_JOB"):
                expected = original_inputs(options.out, test, len(chosen) > 1)
            outcomes.append(sim.run(build, test, seed, out, coverage=not options.no_cov, waves=options.waves, timeout=options.timeout,
                                    sync_random=options.sync_random, expect_inputs=expected, config=options.file.resolve()))
            cases[f"{test.name} seed {seed}"] = outcomes[-1].reasons
            print("\n".join(sim.describe(test, seed, outcomes[-1], options.file, build.name, options.timeout or sim.TIMEOUT,
                                         uvm=options.uvm, coverage=not options.no_cov)), flush=True)
    except NotRun as error:
        print(f"sim.py: not run: {error}", file=sys.stderr)
        return 3
    except ToolError as error:
        print(f"sim.py: {error}", file=sys.stderr)
        return 1
    junit.write_cases(options.out, on[0].name, cases)
    return 0 if all(outcome.passed for outcome in outcomes) else 1


if __name__ == "__main__":
    sys.exit(main())
