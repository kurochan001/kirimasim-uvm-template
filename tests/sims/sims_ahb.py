# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Self-tests and per-edge assertion diagnostics for the AHB-Lite interface."""

from __future__ import annotations

import itertools
import json
import re
from collections import Counter
from pathlib import Path

import cov_report
from harness import ERROR, PART, ROOT, finished, simulate, uvm, wrong_parts
from sims_common import TESTS, agent

AHB = "tb/agents/ahb"
INTERFACE = f"{AHB}/ahb_if.sv"
WIDTHS = ((32, [], 1342, 627), (64, ["+define+KIRIMA_AHB64"], 1482, 697))
AHB_FILES = [f"+incdir+{AHB}", INTERFACE, f"{AHB}/ahb_agent_pkg.sv"]


def ahb(work: Path) -> list[str]:
    return agent(work, "ahb", AHB_FILES)


def instance_coverage(path: Path, width: int, samples: list[int], bursts: bool = False) -> list[str]:
    """Each group must have its own bins and sample each valid observation once."""
    if not path.is_file():
        return ["no coverage file"]
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schema") != "kirimasim.coverage/1":
        return ["unexpected coverage schema"]
    sizes = 4 if width == 64 else 3
    bins = {"transfers": {"cp_write": 2, "cp_size": sizes, "cp_waits": 3, "cp_end": 3,
                          "direction_size": 2 * sizes, "direction_end": 6}}
    if bursts:
        bins["beats"] = {"cp_burst": 8, "cp_trans": 2}
    reasons = []
    observed = {group: [] for group in bins}
    for item in data["instances"]:
        group = item["type"].split("::")[-1]
        if group not in bins:
            reasons.append(f"unexpected coverage group {group}")
            continue
        counts: Counter[str] = Counter()
        hits: Counter[str] = Counter()
        for point in cov_report.counted_bins(data):
            if point["instance"] == item["id"]:
                label = point["label"]
                counts[label] += 1
                hits[label] += point["hits"]
                if point["hits"] < point["at_least"]:
                    reasons.append(f"{item['id']} {group}.{label}[{point['bin']}] was not covered")
        if counts != bins[group] or len(set(hits.values())) != 1:
            reasons.append(f"{item['id']} {group}: inconsistent bins {dict(counts)} or samples {dict(hits)}")
        else:
            observed[group].append(next(iter(hits.values())))
    for group, actual in observed.items():
        if sorted(actual) != sorted(samples):
            reasons.append(f"{group}: expected {samples} samples by instance, got {actual}")
    return reasons


def measure(work: Path, name: str, test: str, flags: list[str], seed: int = 1) -> tuple[str, Path, list[str]]:
    path = work / f"{name}.coverage.json"
    args = [*uvm(), *flags, *AHB_FILES, f"{TESTS}/tb_{test}.sv", f"+UVM_TESTNAME=t_{test}",
            f"--seed={seed}", f"--coverage={path}"]
    code, log, result = simulate(work, name, args)
    found = finished(code, result) + wrong_parts(log)
    if (code or f"Running test t_{test}..." not in log or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE)):
        found.append(f"expected a clean run of t_{test} with a count of checks")
    return log, path, found


def ahb_memory(work: Path) -> list[str]:
    reasons = []
    traces = []
    for watching in (False, True):
        name = "ahb_memory_on" if watching else "ahb_memory_off"
        flags = ["+AHB_OBSERVER"] if watching else []
        log, path, found = measure(work, name, "ahb_memory", flags)
        pins = [line for line in log.splitlines() if line.startswith("PINS ")]
        traces.append(pins)
        if len(pins) != 273 or f"OBSERVER {int(watching)}" not in log.splitlines():
            found.append("incomplete trace or wrong observer configuration")
        if "AHB matrix=fff/fff turns=f writes=11/11 observations=103" not in log.splitlines():
            found.append("incomplete response matrix or wrong transfer totals")
        found += instance_coverage(path, 32, [52, 51, 52] if watching else [52, 51])
        reasons += [f"{name}: {why}" for why in found]
    for i, (off, on) in enumerate(itertools.zip_longest(*traces)):
        if off != on:
            reasons.append(f"first observer difference at edge {i}, off={off}, on={on}")
            break
    return reasons


def ahb_manager(work: Path) -> list[str]:
    return agent(work, "ahb_manager", [*AHB_FILES, f"+incdir+{TESTS}"])


def ahb_ral(work: Path) -> list[str]:
    reasons = []
    for width, flags, *_ in WIDTHS:
        for explicit, mode in enumerate(("auto", "explicit")):
            name = f"ahb_{mode}_{width}"
            args = [*uvm(), *flags, *AHB_FILES, f"+incdir+{TESTS}", f"{TESTS}/tb_ahb_manager.sv",
                    f"+UVM_TESTNAME=t_ahb_{mode}", "--seed=1"]
            code, log, result = simulate(work, name, args)
            found = finished(code, result) + wrong_parts(log)
            transfers, writes = (13, 5) if width == 64 else (11, 4)
            expected = f"RAL {width} explicit={explicit} transfers={transfers} writes={writes}"
            if (code or f"Running test t_ahb_{mode}..." not in log or expected not in log.splitlines()
                    or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE)):
                found.append(f"expected a clean t_ahb_{mode} run with {expected}")
            warnings = len(re.findall(r"^UVM_WARNING .*\[PREDICT_NOK\]", log, re.MULTILINE))
            if warnings != (0 if explicit else 3):
                found.append(f"unexpected PREDICT_NOK warning count {warnings}")
            reasons += [f"{name}: {reason}" for reason in found]
    return reasons


def wrong_edges(log: str) -> list[str]:
    """A label on another edge or a duplicate must fail, even within the right part."""
    reasons = []
    edge = -1
    expected = []
    actual = []
    for line in log.splitlines() + ["PART end:"]:
        match = re.fullmatch(r"EDGE (\d+):\s*(.*)", line)
        if match or PART.match(line):
            if actual != expected:
                reasons.append(f"edge {edge}: expected {expected}, got {actual}")
            actual, expected = [], []
            if match:
                edge += 1
                if int(match[1]) != edge:
                    reasons.append(f"expected edge {edge}, got {match[1]}")
                expected = match[2].split()
        elif (error := ERROR.search(line)) and error[1]:
            actual.append(error[1])
    return reasons if edge >= 0 else [*reasons, "no EDGE records"]


def ahb_rules(work: Path) -> list[str]:
    reasons = []
    labels = set(re.findall(r"\b(ap_\w+)\s*:\s*assert\b", (ROOT / INTERFACE).read_text(encoding="utf-8")))
    for width, flags, *_ in WIDTHS:
        code, log, result = simulate(work, f"ahb_rules_{width}", [*flags, INTERFACE, f"{TESTS}/tb_ahb_rules.sv"])
        tried = {label for line in log.splitlines() if (part := PART.match(line)) for label in part[2].split()}
        found = finished(code, result) + wrong_parts(log) + wrong_edges(log)
        found += [f"no part breaks {label}" for label in sorted(labels - tried)]
        reasons += [f"{width} bits: {why}" for why in found]
    return reasons


def ahb_width(work: Path) -> list[str]:
    reasons = []
    for width, flags, accepted, writes in WIDTHS:
        for seed in (1, 2):
            name = f"ahb_width_{width}_{seed}"
            log, path, found = measure(work, name, "ahb_width", flags, seed)
            expected = f"WIDTH {width} accepted={accepted} writes={writes}"
            if expected not in log.splitlines():
                found.append(f"expected {expected}")
            found += instance_coverage(path, width, [accepted, accepted], bursts=True)
            reasons += [f"{name}: {why}" for why in found]
    return reasons


SIMS = {"ahb": ahb, "ahb_rules": ahb_rules, "ahb_memory": ahb_memory,
        "ahb_manager": ahb_manager, "ahb_ral": ahb_ral, "ahb_width": ahb_width}
