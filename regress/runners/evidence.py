# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The runner for an item that no single test shows: an assertion that runs in every test, or a covergroup.

    python3 regress/runners/evidence.py --assert ap_irq --cover cp_irq_cpl cp_irq_cmd_err --out work/one

A cover in a generate loop has the name of the loop before its label: `last_strobes[1].cp`.

It reads the summary of `dv.py cov-report`, so it runs after the simulations. The item passes when no run reported
one of its assertions, every cover matched in a passing run, and every bin of its covergroups was hit in one build.
The summary is named by DV_COVERAGE or --summary. Exit codes: 0 passed, 1 failed, 2 invalid command, 3 missing tool, 4 setup error.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path
from typing import Any, Sequence

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))

import cov_report  # noqa: E402
import junit  # noqa: E402
import sim  # noqa: E402
from toolchain import NotRun, ToolError  # noqa: E402


def judge(summary: dict[str, Any], labels: sim.Labels, asserts: Sequence[str], covers: Sequence[str], groups: Sequence[str]) -> list[str]:
    """What is missing, one line for each."""
    reasons = [] if any(run["passed"] for run in summary["runs"]) else ["no run passed"]
    for label in asserts:
        if label not in labels.asserts:
            reasons.append(f"there is no assertion {label} in the sources")
        reasons += [f"{label} failed in {run['test']}, seed {run['seed']}" for run in summary["runs"] if label in run["assertions"]]
    for label in covers:
        counts = [count for build in summary["builds"].values() for name, count in build["covers"].items() if f".{name}".endswith(f".{label}")]
        if not counts:
            reasons.append(f"there is no cover {label} in the coverage")
        elif not any(counts):
            reasons.append(f"{label} never matched")
    for name in groups:
        found = [build["groups"][name] for build in summary["builds"].values() if name in build["groups"]]
        if not found:
            reasons.append(f"there is no covergroup {name} in the coverage")
        elif not any(group["hit"] == group["bins"] for group in found):
            best = max(found, key=lambda group: group["hit"] / group["bins"])
            reasons.append(f"{name} has {len(best['missed'])} bins without a hit: {', '.join(best['missed'][:8])}")
    return reasons


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="evidence.py", description="Judge an item by the assertions, covers and covergroups of a regression.")
    parser.add_argument("--assert", dest="asserts", nargs="+", default=[], metavar="LABEL", help="assertions that must not fail")
    parser.add_argument("--cover", nargs="+", default=[], metavar="LABEL", help="cover statements that must have matched")
    parser.add_argument("--group", nargs="+", default=[], metavar="NAME", help="covergroups that must be complete")
    parser.add_argument("--summary", type=Path, default=os.environ.get("DV_COVERAGE"), help="summary.json of dv.py cov-report (default: DV_COVERAGE)")
    parser.add_argument("--out", type=Path, required=True, help="the directory for the result")
    parser.add_argument("--waves", action="store_true", help="for the second run of a failed job. It changes nothing here")
    options = parser.parse_args(argv)
    if not (options.asserts or options.cover or options.group):
        parser.error("name something with --assert, --cover or --group")
    if options.asserts and not options.cover:
        parser.error("an assertion needs a --cover, which shows that its case occurred")
    if options.summary is None:
        parser.error("name the summary with --summary or DV_COVERAGE")
    try:
        summary = cov_report._read(options.summary, cov_report.SCHEMA)
        builds, _ = sim.load()
        labels = sim.labels([builds[name] for name in summary["builds"]])
        reasons = judge(summary, labels, options.asserts, options.cover, options.group)
    except NotRun as error:
        return junit.setup_error(options.out, "evidence", error)
    except (ToolError, KeyError) as error:
        return junit.setup_error(options.out, "evidence", ToolError(f"the summary cannot be used: {error}"))
    junit.write(options.out, "evidence", " ".join([*options.asserts, *options.cover, *options.group]), reasons)
    print("\n".join(reasons or ["pass"]))
    return 1 if reasons else 0


if __name__ == "__main__":
    sys.exit(main())
