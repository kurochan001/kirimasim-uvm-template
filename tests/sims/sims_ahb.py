# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Self-tests and per-edge assertion diagnostics for the AHB-Lite interface."""

from __future__ import annotations

import re
from pathlib import Path

from harness import ERROR, PART, ROOT, finished, simulate, uvm, wrong_parts
from sims_common import TESTS, agent

AHB = "tb/agents/ahb"
INTERFACE = f"{AHB}/ahb_if.sv"
WIDTHS = ((32, [], 1342, 627), (64, ["+define+KIRIMA_AHB64"], 1482, 697))
AHB_FILES = [f"+incdir+{AHB}", INTERFACE, f"{AHB}/ahb_agent_pkg.sv"]


def ahb(work: Path) -> list[str]:
    return agent(work, "ahb", AHB_FILES)


def ahb_memory(work: Path) -> list[str]:
    return agent(work, "ahb_memory", AHB_FILES)


def ahb_manager(work: Path) -> list[str]:
    return agent(work, "ahb_manager", [*AHB_FILES, f"+incdir+{TESTS}"])


def ahb_ral(work: Path) -> list[str]:
    return [f"{mode}: {reason}" for mode in ("auto", "explicit")
            for reason in agent(work, f"ahb_{mode}", [*AHB_FILES, f"+incdir+{TESTS}"], bench="ahb_manager")]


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
            args = [*uvm(), *flags, *AHB_FILES, f"{TESTS}/tb_ahb_width.sv",
                    "+UVM_TESTNAME=t_ahb_width", f"--seed={seed}"]
            code, log, result = simulate(work, name, args)
            found = finished(code, result) + wrong_parts(log)
            expected = f"WIDTH {width} accepted={accepted} writes={writes}"
            if (code or expected not in log.splitlines() or "Running test t_ahb_width..." not in log
                    or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE)):
                found.append(f"expected a clean run with {expected}")
            reasons += [f"{name}: {why}" for why in found]
    return reasons


SIMS = {"ahb": ahb, "ahb_rules": ahb_rules, "ahb_memory": ahb_memory,
        "ahb_manager": ahb_manager, "ahb_ral": ahb_ral, "ahb_width": ahb_width}
