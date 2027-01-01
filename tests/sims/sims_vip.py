# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""One build per combination of independent APB, AHB-Lite and AXI4 buses."""

from __future__ import annotations

import itertools
import json
from collections import Counter
from pathlib import Path

import cov_report
import sims_ahb
import sims_apb
import sims_axi4
from harness import finished, simulate, uvm, wrong_parts
from sims_common import APB_FILES, AXI4_FILES, TESTS

GROUPS = {"apb_agent_pkg::apb_coverage::transfers": 3,
          "apb_agent_pkg::apb_coverage::endings": 3,
          "ahb_agent_pkg::ahb_coverage::transfers": 3,
          "axi4_mem_agent_pkg::axi4_mem_coverage::cg_burst": 2,
          "axi4_mem_agent_pkg::axi4_mem_coverage::cg_time": 2}


def samples(path: Path) -> list[str]:
    """Each group on each port should see both pairs of operations exactly once."""
    if not path.is_file():
        return ["missing coverage data"]
    data = json.loads(path.read_text(encoding="utf-8"))
    groups = Counter(item["type"] for item in data["instances"])
    if data.get("schema") != "kirimasim.coverage/1" or groups != GROUPS:
        return [f"unexpected coverage groups {groups}"]
    reasons = []
    bins = list(cov_report.counted_bins(data))
    for item in data["instances"]:
        point = "cp_end" if item["type"].endswith("::endings") else "cp_write"
        count = sum(p["hits"] for p in bins if p["instance"] == item["id"] and p["label"] == point)
        if count != 4:
            reasons.append(f"expected 4 samples for {item['type']} {item['id']}, got {count}")
    return reasons


def traffic(log: str, apb: int, ahb: int, axi4: int) -> list[str]:
    """Check direction and every observed byte independently of the SV width casts."""
    actual = [row for row in log.splitlines() if row.startswith("TRAFFIC ")]
    if len(actual) != 4:
        return [f"expected 4 simultaneous transfers on each bus, got {len(actual)}"]
    patterns = (0xca674523, 0xbb012345aabbccdd, 0xfe785634120102030405060710203040)
    for i, line in enumerate(actual):
        fields = [f"write={1 - i % 2}"]
        for label, width, value in zip(("apb", "ahb", "axi4"), (apb, ahb, axi4), patterns):
            word = (value if i < 2 else ~value) & ((1 << width) - 1)
            fields.append(f"{label}={word:0{8 if label == 'apb' else width // 4}x}")
        expected = "TRAFFIC " + " ".join(fields)
        if line != expected:
            return [f"transfer {i}: expected {expected}, got {line}"]
    return []


def vip_together(work: Path) -> list[str]:
    reasons = []
    matrix = itertools.product(sims_apb.PROFILES, sims_ahb.WIDTHS, sims_axi4.PROFILES)
    for (profile, define, _, pd, *_), (hd, flags, *_), (_, xd, _) in matrix:
        name = f"together_{profile}_h{hd}_x{xd}"
        path = work / f"{name}.coverage.json"
        pflags = [f"+define+{define}"] if define else []
        manager = sims_axi4.MANAGER
        args = [*uvm(), *pflags, *flags, *sims_axi4.width_flags(xd), *APB_FILES, *sims_ahb.AHB_FILES,
                *AXI4_FILES, f"+incdir+{manager}", f"{manager}/axi4_manager_pkg.sv",
                f"{TESTS}/tb_vip_together.sv", "+UVM_TESTNAME=t_vip_together", "--seed=1", f"--coverage={path}"]
        code, log, result = simulate(work, name, args)
        found = finished(code, result) + wrong_parts(log) + traffic(log, pd, hd, xd) + samples(path)
        expected = f"COMBINED apb3={int(profile == 'apb3')} apb={pd} ahb={hd} axi4={xd} checks=44"
        if code or expected not in log.splitlines() or "Running test t_vip_together..." not in log:
            found.append(f"expected a clean run with {expected}")
        reasons += [f"{name}: {why}" for why in found]
    return reasons


SIMS = {"vip_together": vip_together}
