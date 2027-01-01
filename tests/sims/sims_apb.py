# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""End-to-end APB profile tests and coverage checks."""

from __future__ import annotations

import itertools
import json
import re
from collections import Counter
from pathlib import Path

import cov_report
from harness import ERROR, finished, simulate, uvm, wrong_parts
from sims_common import APB, APB_FILES, TESTS

# Profile name, optional build switch, expected address/data widths, transfers,
# rejected requests, and number of counted transfer bins.
PROFILES = (
    ("apb4_32", "",                32, 32, 77, 0, 45),
    ("apb4_8",  "KIRIMA_APB4_8",   16,  8, 55, 3, 39),
    ("apb4_16", "KIRIMA_APB4_16",  16, 16, 55, 3, 41),
    ("apb3",    "KIRIMA_APB3",     32, 32, 45, 1, 29),
)


def profile_coverage(path: Path, transfers: int, bins: int) -> list[str]:
    """One active agent. Three transfers end in a reset or timeout."""
    if not path.is_file():
        return ["no coverage file"]
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schema") != "kirimasim.coverage/1":
        return ["unexpected coverage schema"]
    types = {tuple(i["id"]): i["type"].split("::")[-1] for i in data["instances"]}
    counts: Counter[str] = Counter()
    samples: Counter[str] = Counter()
    reasons = []
    for point in cov_report.counted_bins(data):
        group = types[tuple(point["instance"])]
        counts[group] += 1
        samples[point["label"]] += point["hits"]
        if point["hits"] < point["at_least"]:
            reasons.append(f"{group}.{point['label']}[{point['bin']}] was not covered")
    if len(types) != 2 or counts != {"transfers": bins, "endings": 5}:
        reasons.append(f"expected {bins} transfer and 5 ending bins in two groups, got {dict(counts)}")
    if samples["cp_write"] != transfers - 3 or samples["cp_end"] != transfers:
        reasons.append(f"expected {transfers-3}/{transfers} samples, got {samples['cp_write']}/{samples['cp_end']}")
    return reasons


def run_agent(work: Path, test: str, name: str, flags: list[str]) -> tuple[str, list[str]]:
    args = [*uvm(), *flags, *APB_FILES, f"{TESTS}/tb_{test}.sv", f"+UVM_TESTNAME=t_{test}", "--seed=1"]
    code, log, result = simulate(work, name, args)
    found = finished(code, result) + wrong_parts(log)
    if (code != 0 or f"Running test t_{test}..." not in log or
            not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE)):
        found.append(f"expected a clean run of t_{test} with a count of checks")
    return log, found


def apb_profiles(work: Path) -> list[str]:
    reasons = []
    for profile, switch, aw, dw, count, rejected, bins in PROFILES:
        flags = [f"+define+{switch}"] if switch else []
        path = work / f"{profile}.coverage.json"
        log, found = run_agent(work, "apb_profiles", profile, [*flags, f"--coverage={path}"])
        expected = f"PROFILE aw={aw} dw={dw} apb3={int(profile == 'apb3')} observations={count} rejects={rejected}"
        if expected not in log.splitlines():
            found.append(f"expected a clean run with {expected}")
        found += profile_coverage(path, count, bins)
        reasons += [f"{profile}: {why}" for why in found]

    # A conflict must fail before the first clock, for the intended reason.
    for left, right in itertools.combinations([p[1] for p in PROFILES if p[1]], 2):
        name = f"{left}_{right}"
        code, log, result = simulate(work, name, [f"+define+{left}", f"+define+{right}", f"{APB}/apb_if.sv",
                                                 f"{TESTS}/tb_apb_conflict.sv"])
        end = (result or {}).get("end", {})
        errors = [line for line in log.splitlines() if ERROR.search(line)]
        if (code != 1 or end.get("reason") != "fatal" or end.get("time", {}).get("steps") != "0"
                or len(errors) != 1 or "fatal: APB_PROFILE: choose only one APB pin profile" not in errors[0]):
            reasons.append(f"{name}: expected only the conflicting profile error at time zero")
    return reasons


def apb_memory(work: Path) -> list[str]:
    reasons = []
    for profile, switch, *_ in PROFILES:
        flags = [f"+define+{switch}"] if switch else []
        _, found = run_agent(work, "apb_memory", f"memory_{profile}", flags)
        reasons += [f"{profile}: {why}" for why in found]
    return reasons


SIMS = {"apb_profiles": apb_profiles, "apb_memory": apb_memory}
