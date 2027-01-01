# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Standalone AXI4 checks and the unmerged coverage of each memory test."""

from __future__ import annotations

import itertools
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
            name, expected, actual = part[1], [], []
            for label in part[2].split():
                # Both monitors share the same set of interface assertions.
                expected.extend([label] * (1 if label.startswith("ap_") else monitors))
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
    # The routing test also trips the pin assertions, which set the exit code.
    expected_code = 1 if test == "axi4_routing" else 0
    if code != expected_code or f"Running test t_{test}..." not in log or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE):
        reasons.append(f"expected t_{test} with exit code {expected_code} and a count of checks")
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
    for test, seed in (("axi4_order", 1), ("axi4_order", 2), ("axi4_conflict", 1), ("axi4_routing", 1)):
        name = f"{test}_{seed}"
        log, found = run_memory(work, name, test, seed, [])
        if test == "axi4_order" and "ORDER phases=7 stalls=1f resets=3" not in log.splitlines():
            found.append("missing order, stall or reset cases")
        if test == "axi4_conflict" and "CONFIG conflicts=1 unknown_ids=2" not in log.splitlines():
            found.append("missing shared interface or unknown ID checks")
        if test == "axi4_routing" and "ROUTING accepted=2 completed=2 passive=2" not in log.splitlines():
            found.append("missing unknown routing field or recovery checks")
        reasons += [f"{name}: {why}" for why in found]
    return reasons


PROFILES = ((32, 32, 1), (32, 64, 4), (64, 128, 8))


def width_flags(width: int) -> list[str]:
    return [] if width == 64 else [f"+define+KIRIMA_AXI4_DATA_W={width}"]


def width_coverage(path: Path, first: int) -> list[str]:
    """Two active ports. Only the second port refuses a write, and it gets one more read."""
    if not path.is_file():
        return ["no width coverage file"]
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schema") != "kirimasim.coverage/1":
        return ["unexpected coverage schema"]
    observed = []
    for item in data["instances"]:
        group = item["type"].split("::")[-1]
        points = [p for p in cov_report.counted_bins(data) if p["instance"] == item["id"]]
        samples = sum(p["hits"] for p in points if p["label"] == "cp_write")
        hits = sum(p["hits"] >= p["at_least"] for p in points)
        refused = sum(p["hits"] for p in points if p["label"] == "x_resp" and p["bin"] == 7)
        observed.append((group, samples, len(points), hits, refused))
    expected = [("cg_burst", first, 31, 22, 0), ("cg_burst", first + 1, 31, 24, 1),
                ("cg_time", first, 20, 8, 0), ("cg_time", first + 1, 20, 8, 0)]
    if sorted(observed) != expected:
        return [f"expected per-port coverage {expected}, got {observed}"]
    return []


def axi4_width(work: Path) -> list[str]:
    reasons = []
    for aw, dw, ids in PROFILES:
        name = f"axi4_width_{dw}"
        path = work / f"{name}.coverage.json"
        args = [*uvm(), *width_flags(dw), *AXI4_FILES, f"{TESTS}/tb_axi4_width.sv",
                "+UVM_TESTNAME=t_axi4_width", "--seed=1", f"--coverage={path}"]
        code, log, result = simulate(work, name, args)
        found = finished(code, result) + wrong_parts(log)
        first = 15 + 2 * (dw // 8)
        expected = f"PROFILE aw={aw} dw={dw} id={ids} first={first} second={first + 1}"
        if (code or expected not in log.splitlines() or "Running test t_axi4_width..." not in log
                or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE)):
            found.append(f"expected a clean run with {expected}")
        found += width_coverage(path, first)
        reasons += [f"{name}: {why}" for why in found]
    args = [*width_flags(48), f"{AXI4}/axi4_pkg.sv", f"{AXI4}/axi4_if.sv", f"{TESTS}/tb_axi4_profile_error.sv"]
    code, log, result = simulate(work, "axi4_invalid_width", args)
    end = (result or {}).get("end", {})
    errors = [line for line in log.splitlines() if ERROR.search(line)]
    if (code != 1 or end.get("reason") != "fatal" or end.get("time", {}).get("steps") != "0"
            or len(errors) != 1 or "fatal: AXI4_PROFILE: select 32, 64 or 128 data bits" not in errors[0]):
        reasons.append("expected only AXI4_PROFILE at time zero for a 48-bit selection")
    return reasons


MANAGER = "tb/agents/axi4_manager"


def run_manager(work: Path, name: str, width: int, independent: bool, flags: list[str],
                seed: int = 1, fault: str = "") -> tuple[str, list[str]]:
    selects = ["+define+KIRIMA_TEST_TARGET"] if independent else []
    options = [f"+{fault}"] if fault else []
    args = [*uvm(), *width_flags(width), *selects, *flags, *AXI4_FILES, f"+incdir+{TESTS}", f"+incdir+{MANAGER}",
            f"{MANAGER}/axi4_manager_pkg.sv", f"{TESTS}/tb_axi4_manager.sv", *options,
            "+UVM_TESTNAME=t_axi4_manager", f"--seed={seed}"]
    code, log, result = simulate(work, name, args)
    reasons = finished(code, result) + exact_reports(log)
    completed = 2 if fault else 21
    header = f"MANAGER independent={int(independent)} dw={width} completed={completed} peak="
    if (code != int(fault == "BAD_ID") or "Running test t_axi4_manager..." not in log
            or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE)
            or not any(line.startswith(header) for line in log.splitlines())):
        reasons.append(f"expected t_axi4_manager and {header}")
    expected = {"": "[AXI4_REQUEST] cannot drive write", "BAD_ID": "[AXI4_RESPONSE] R id=1 has no request",
                "BAD_BYTE": "[AXI4_DATA] R id=0 beat=0 addr=00000100"}[fault]
    if log.count(expected) != 1:
        reasons.append(f"expected one diagnostic containing {expected}")
    return log, reasons


def axi4_manager(work: Path) -> list[str]:
    reasons = []
    for _, width, _ in PROFILES:
        for independent, seed in ((True, 1), (False, 1), (False, 2)):
            peer = "target" if independent else "memory"
            name = f"axi4_manager_{peer}_{width}_{seed}"
            _, found = run_manager(work, name, width, independent, [], seed)
            reasons += [f"{name}: {why}" for why in found]
    for fault in ("BAD_BYTE", "BAD_ID"):
        name = f"axi4_manager_{fault.lower()}"
        _, found = run_manager(work, name, 64, True, [], fault=fault)
        reasons += [f"{name}: {why}" for why in found]
    return reasons


def reuse_samples(path: Path, watching: bool) -> list[str]:
    if not path.is_file():
        return ["no reuse coverage file"]
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schema") != "kirimasim.coverage/1":
        return ["unexpected coverage schema"]
    instances = []
    for item in data["instances"]:
        group = item["type"].split("::")[-1]
        samples = sum(p["hits"] for p in cov_report.counted_bins(data)
                      if p["instance"] == item["id"] and p["label"] == "cp_write")
        instances.append((group, samples))
    expected = [("cg_burst", 21), ("cg_time", 21)] * (2 if watching else 1)
    if sorted(instances) != sorted(expected):
        return [f"expected 21 completions per group on each observer, got {instances}"]
    return []


def axi4_reuse(work: Path) -> list[str]:
    reasons = []
    for independent in (True, False):
        traces = []
        for watching in (False, True):
            name = f"axi4_reuse_{'target' if independent else 'memory'}_{'on' if watching else 'off'}"
            path = work / f"{name}.coverage.json"
            flags = ["+AXI4_TRACE", f"--coverage={path}"]
            if watching:
                flags.append("+AXI4_OBSERVER")
            log, found = run_manager(work, name, 64, independent, flags)
            trace = [line for line in log.splitlines() if line.startswith("PINS ")]
            if not trace or f"OBSERVER {int(watching)}" not in log.splitlines():
                found.append("missing trace or incorrect observer setting")
            traces.append(trace)
            found += reuse_samples(path, watching)
            reasons += [f"{name}: {why}" for why in found]
        for edge, (off, on) in enumerate(itertools.zip_longest(*traces)):
            if off != on:
                reasons.append(f"independent={independent}, first observer difference at edge {edge}: {off} vs {on}")
                break
    return reasons


SIMS = {"axi4_mem": axi4_mem, "axi4_rules": axi4_rules, "axi4_matrix": axi4_matrix,
        "axi4_order": axi4_order, "axi4_width": axi4_width, "axi4_manager": axi4_manager,
        "axi4_reuse": axi4_reuse}
