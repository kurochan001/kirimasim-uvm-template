# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Self-tests and per-edge assertion diagnostics for the AHB-Lite interface."""

from __future__ import annotations

import re
from pathlib import Path

from harness import ERROR, PART, ROOT, finished, simulate, wrong_parts
from sims_common import TESTS, agent

AHB = "tb/agents/ahb"
INTERFACE = f"{AHB}/ahb_if.sv"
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
    code, log, result = simulate(work, "ahb_rules", [INTERFACE, f"{TESTS}/tb_ahb_rules.sv"])
    labels = set(re.findall(r"\b(ap_\w+)\s*:\s*assert\b", (ROOT / INTERFACE).read_text(encoding="utf-8")))
    tried = {label for line in log.splitlines() if (part := PART.match(line)) for label in part[2].split()}
    missing = [f"no part breaks {label}" for label in sorted(labels - tried)]
    return finished(code, result) + wrong_parts(log) + wrong_edges(log) + missing


SIMS = {"ahb": ahb, "ahb_rules": ahb_rules, "ahb_memory": ahb_memory,
        "ahb_manager": ahb_manager, "ahb_ral": ahb_ral}
