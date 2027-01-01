# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Standalone AXI4 checks and the unmerged coverage of each memory test."""

from __future__ import annotations

import json
import re
from pathlib import Path

import cov_report
from harness import ERROR, PART, ROOT, UVM_MESSAGE, finished, simulate, uvm, wrong_parts
from sims_common import AXI4, AXI4_FILES, TESTS


def exact_reports(log: str, monitors: int = 1) -> list[str]:
    """Compare reports within a part, preserving multiplicity even when IDs repeat."""
    reasons = wrong_parts(log)
    name, expected, actual = "the start", [], []
    for line in log.splitlines() + ["PART end:"]:
        if part := PART.match(line):
            if sorted(expected) != sorted(actual):
                reasons.append(f"{name}: expected reports {expected}, got {actual}")
            name, expected, actual = part[1], part[2].split() * monitors, []
        elif message := UVM_MESSAGE.match(line):
            actual.append(message[1])
        elif error := ERROR.search(line):
            actual.append(error[1] or error[2])
    return reasons


def burst_coverage(path: Path, test: str = "axi4_mem") -> list[str]:
    """Keep the simulator data, including injected responses, separate from DUT results."""
    if not path.is_file():
        return ["missing coverage file"]
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schema") != "kirimasim.coverage/1":
        return ["unexpected coverage schema"]
    report = []
    reasons = []
    groups = []
    for item in data["instances"]:
        group = item["type"].split("::")[-1]
        groups.append(group)
        bins = [p for p in cov_report.counted_bins(data) if p["instance"] == item["id"]]
        misses = [f"{p['label']}[{p['bin']}]" for p in bins if p["hits"] < p["at_least"]]
        hits = len(bins) - len(misses)
        report.append(f"{group} {hits}/{len(bins)} missed=" + (", ".join(misses) or "none"))
        if group == "cg_burst":
            responses = {p["bin"] for p in bins if p["label"] == "x_resp" and p["hits"] >= p["at_least"]}
            # Read bins precede write bins. The diagnostic has EXOKAY on both
            # directions and a mixed read ending in DECERR.
            expected = {"axi4_mem": {0, 2, 3, 4, 6}, "axi4_matrix": {0, 2, 3, 4, 6, 7},
                        "axi4_injection": {1, 3, 5}}[test]
            if len(bins) != 31 or responses != expected:
                reasons.append(f"expected response bins {sorted(expected)}, got {sorted(responses)}: {report[-1]}")
            if test != "axi4_injection" and hits != 22 + len(expected):
                reasons.append(report[-1])
        if group == "cg_time" and (len(bins) != 20 or (test == "axi4_mem" and misses)):
            reasons.append(report[-1])
    if sorted(groups) != ["cg_burst", "cg_time"]:
        reasons.append(f"expected coverage on the active agent only, got {groups}")
    path.with_suffix(".txt").write_text("\n".join(report) + "\n", encoding="utf-8")
    return reasons


def run_memory(work: Path, name: str, test: str, seed: int, flags: list[str]) -> tuple[str, list[str]]:
    args = [*uvm(), *flags, *AXI4_FILES, f"+incdir+{TESTS}", f"{TESTS}/tb_axi4_mem.sv", f"+UVM_TESTNAME=t_{test}", f"--seed={seed}"]
    code, log, result = simulate(work, name, args)
    reasons = finished(code, result) + exact_reports(log, monitors=2)
    if code or f"Running test t_{test}..." not in log or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE):
        reasons.append(f"expected a clean run of t_{test} with a count of checks")
    return log, reasons


def axi4_mem(work: Path) -> list[str]:
    reasons = []
    for seed in (1, 2):
        name = f"axi4_mem_{seed}"
        path = work / f"{name}.coverage.json"
        _, found = run_memory(work, name, "axi4_mem", seed, [f"--coverage={path}"])
        found += burst_coverage(path)
        reasons += [f"seed {seed}: {reason}" for reason in found]
    return reasons


def axi4_rules(work: Path) -> list[str]:
    interface = f"{AXI4}/axi4_if.sv"
    code, log, result = simulate(work, "axi4_rules", [f"{AXI4}/axi4_pkg.sv", interface, f"{TESTS}/tb_axi4_rules.sv"])
    labels = set(re.findall(r"\b(ap_\w+)\s*:\s*assert\b", (ROOT / interface).read_text(encoding="utf-8")))
    parts = {m[1]: m[2].split() for line in log.splitlines() if (m := PART.match(line))}
    tried = {label for values in parts.values() for label in values}
    reasons = finished(code, result) + exact_reports(log)
    for channel in ("ar", "aw"):
        case = f"{channel}_4k"
        if parts.get(case + "_legal") != [] or parts.get(case) != [f"ap_{case}"]:
            reasons.append(f"missing separate legal and illegal parts for {case}")
    return reasons + [f"no part breaks {label}" for label in sorted(labels - tried)]


def axi4_matrix(work: Path) -> list[str]:
    reasons = []
    for test in ("axi4_matrix", "axi4_injection"):
        path = work / f"{test}.coverage.json"
        log, found = run_memory(work, test, test, 1, [f"--coverage={path}"])
        found += burst_coverage(path, test)
        if test == "axi4_matrix" and "MATRIX pairs=217 read=d write=d" not in log.splitlines():
            found.append("incomplete shape or response matrix")
        reasons += [f"{test}: {why}" for why in found]
    return reasons


def axi4_order(work: Path) -> list[str]:
    reasons = []
    for test, seed in (("axi4_order", 1), ("axi4_order", 2), ("axi4_conflict", 1)):
        name = f"{test}_{seed}"
        log, found = run_memory(work, name, test, seed, [])
        if test == "axi4_order" and "ORDER phases=7 stalls=1f resets=3" not in log.splitlines():
            found.append("missing order, stall or reset cases")
        if test == "axi4_conflict" and "CONFIG conflicts=1 unknown_ids=2" not in log.splitlines():
            found.append("missing shared interface or unknown ID checks")
        reasons += [f"{name}: {why}" for why in found]
    return reasons


SIMS = {"axi4_mem": axi4_mem, "axi4_rules": axi4_rules, "axi4_matrix": axi4_matrix, "axi4_order": axi4_order}
