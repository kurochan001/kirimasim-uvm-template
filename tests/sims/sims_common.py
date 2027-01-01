# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The simulations of the parts that no design owns: the FIFO, the agents, the gaps of the tools, and a second design."""

from __future__ import annotations

import json
import re
import shutil
from pathlib import Path
from typing import Callable, Sequence

import new_agent as skeleton
import sim
import toolchain
from harness import PART, ROOT, NotRun, counted, finished, simulate, sources, uvm, wrong_parts

APB = "tb/agents/apb"
AXI4 = "tb/agents/axi4_mem"
IRQ = "tb/agents/irq"
TESTS = "tests/sims/agents"
APB_FILES = [f"+incdir+{APB}", f"{APB}/apb_if.sv", f"{APB}/apb_agent_pkg.sv"]
AXI4_FILES = [f"+incdir+{AXI4}", f"{AXI4}/axi4_pkg.sv", f"{AXI4}/axi4_if.sv", f"{AXI4}/axi4_mem_agent_pkg.sv"]
IRQ_FILES = [f"{IRQ}/irq_if.sv", f"{IRQ}/irq_agent_pkg.sv"]


def sync_bit(work: Path) -> list[str]:
    """Check latency in SV and compare the per-instance choices across launches here."""
    files = ["tb/common/dv_sync_bit.sv", "tests/sims/sync_bit_tb.sv"]
    reasons = counted(work, "sync_fixed", files)
    if sim.sync_depths((work / "sync_fixed.log").read_text(encoding="utf-8"), 1):
        reasons.append("the fixed test drew depths")
    draws = {}
    for index, seed in enumerate([42, *range(32), 2**32, 2**64 - 1, 42]):
        name = f"sync_draw_{index}"
        reasons += counted(work, name, [*files, f"--seed={seed}", *sim.sync_arguments(seed)])
        chosen = sim.sync_depths((work / f"{name}.log").read_text(encoding="utf-8"), seed)
        if len(chosen) != 12 or "request" not in chosen:
            reasons.append(f"seed {seed}: expected 12 unique IDs including request")
        if seed in draws and chosen != draws[seed]:
            reasons.append(f"seed {seed}: the same instance has another depth on replay")
        draws[seed] = chosen
    if set(draws[42].values()) != {1, 2, 3}:
        reasons.append("seed 42: expected all three depths in the same simulation")
    if draws[0] == draws[2**32]:
        reasons.append("the upper half of the seed had no effect")
    for key in draws[42]:
        if {row.get(key) for row in draws.values()} != {1, 2, 3}:
            reasons.append(f"{key}: expected every depth across seeds")
    return reasons


def sync_fifo(work: Path) -> list[str]:
    return counted(work, "sync_fifo", [*sources("sync_fifo"), "tests/sims/fifo/tb_sync_fifo.sv", "--seed=1"])


def agent(work: Path, name: str, files: list[str], seeds: Sequence[int] = (1,), tests: str = TESTS,
          bench: str | None = None) -> list[str]:
    """Run t_<name> in tb_<name>.sv, or in a shared bench when several tests use the same fixture."""
    reasons = []
    for seed in seeds:
        code, log, result = simulate(work, f"{name}_{seed}", [*uvm(), *files, f"{tests}/tb_{bench or name}.sv", f"+UVM_TESTNAME=t_{name}", f"--seed={seed}"])
        found = finished(code, result) + wrong_parts(log)
        if f"Running test t_{name}..." not in log or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE):
            found.append(f"t_{name} did not run, or it has no count of checks")
        reasons += [f"seed {seed}: {reason}" for reason in found]
    return reasons


def rules(work: Path, name: str, interface: str, files: list[str], tests: str = TESTS) -> list[str]:
    """The rule test, in the file tb_<name>.sv of the directory tests. Each assertion of the interface needs a part that breaks it."""
    code, log, result = simulate(work, name, [*files, interface, f"{tests}/tb_{name}.sv"])
    labels = set(re.findall(r"\b(ap_\w+)\s*:\s*assert\b", (ROOT / interface).read_text(encoding="utf-8")))
    broken = {label for line in log.splitlines() if (found := PART.match(line)) for label in found[2].split()}
    return finished(code, result) + wrong_parts(log) + [f"no part breaks {label}" for label in sorted(labels - broken)]


def apb(work: Path) -> list[str]:
    return agent(work, "apb", [*APB_FILES, f"+incdir+{TESTS}"], seeds=(1, 2))


def apb_ral(work: Path) -> list[str]:
    return [f"{mode}: {reason}" for mode in ("auto", "explicit")
            for reason in agent(work, f"apb_{mode}", [*APB_FILES, f"+incdir+{TESTS}"], bench="apb")]


def apb_rules(work: Path) -> list[str]:
    return rules(work, "apb_rules", f"{APB}/apb_if.sv", [])


def apb_shared(work: Path) -> list[str]:
    return agent(work, "apb_shared", APB_FILES)


def axi4_mem(work: Path) -> list[str]:
    return agent(work, "axi4_mem", AXI4_FILES, seeds=(1, 2))


def irq(work: Path) -> list[str]:
    return agent(work, "irq", IRQ_FILES)


def axi4_rules(work: Path) -> list[str]:
    return rules(work, "axi4_rules", f"{AXI4}/axi4_if.sv", [f"{AXI4}/axi4_pkg.sv"])


def new_agent(work: Path) -> list[str]:
    """The skeletons that scripts/new_agent.py writes pass their own tests, before anybody changes them."""
    reasons = []
    for name, payload in (("skeleton_a", ["data:8", "last:1"]), ("skeleton_b", ["word:64"])):
        root = work / name
        shutil.rmtree(root, ignore_errors=True)
        skeleton.write(root, skeleton.files(name, skeleton.signals(payload), ()))
        home, tests = f"{root}/tb/agents/{name}", f"{root}/tests/sims/agents"
        files = [f"+incdir+{home}", f"{home}/{name}_if.sv", f"{home}/{name}_agent_pkg.sv"]
        found = agent(work, name, files, tests=tests) + rules(work, f"{name}_rules", files[1], [], tests)
        reasons += [f"{name}: {reason}" for reason in found]
    return reasons


def gaps(work: Path) -> list[str]:
    """Check the diagnostics of the remaining gaps and the results of the fixed examples."""
    kirimasim = toolchain.find_kirimasim()
    if kirimasim is None:
        raise NotRun("kirimasim is not found")
    reasons = []
    for name, message in (
            ("array_of_queues", "unsupported: a fixed-size array of queues of unpacked structures"),
            ("wide_random", "unsupported: rand variable wider than 64 bits")):
        code, log, _ = simulate(work, f"gap_{name}", [f"docs/notes/tool-gaps/{name}.sv"])
        if code != 2 or message not in log:
            reasons.append(f"{name}: expected exit code 2 and {message!r}, got exit code {code}")

    # G11 needs an actual DPI function now that the member array reaches the call.
    library = work / "libgap"
    toolchain.build_dpi_library(kirimasim, [ROOT / "docs/notes/m0-probes/dpi_arrays/ref.cpp"], library)
    gate = work / "gap_gate.coverage.json"
    branches = work / "gap_branch.coverage.json"
    for path in (gate, branches):
        path.unlink(missing_ok=True)
    for name, expected, options in (
            ("sampled_index", "done", []),
            ("function_in_property", "done", []),
            ("not_of_past", "done", []),
            ("struct_member_in_property", "done", []),
            ("last_of_queue", "done 3", []),
            ("past_with_gate", "done", [f"--coverage={gate}"]),
            ("member_hides_method", "done 3", []),
            ("member_array_to_dpi", "done 47", ["-sv_lib", str(library)]),
            ("member_array_assigned", "done 3", []),
            ("foreach_two_indexes", "done 3", []),
            ("conditional_in_property", "done", ["--code-coverage=branch", f"--coverage={branches}"]),
            ("queue_shuffle", "done 4", ["--seed=1"]),
            ("part_of_member", "flags 59", []),
            ("mailbox_of_structs", "got 55 3", [])):
        code, log, result = simulate(work, f"gap_{name}", [*options, f"docs/notes/tool-gaps/{name}.sv"])
        if code != 0 or finished(code, result) or log.splitlines().count(expected) != 1:
            reasons.append(f"{name}: expected a normal finish and one line {expected!r}, got exit code {code}")
    # The assertion would pass vacuously if the third edge never arrived.
    if gate.is_file():
        data = json.loads(gate.read_text(encoding="utf-8"))
        if [p["successes"] for p in data.get("directives", []) if p["name"] == "tb.cp_check"] != [1]:
            reasons.append("past_with_gate: the antecedent must occur once")
    else:
        reasons.append("past_with_gate: missing coverage")
    # G14 runs ten clocks. The counter wraps once, independently of the assertion.
    if branches.is_file():
        data = json.loads(branches.read_text(encoding="utf-8"))
        counts = sorted((p["arm"], p["count"]) for p in data.get("code", {}).get("points", []) if p["kind"] == "branch")
        if counts != [("false", 9), ("true", 1)]:
            reasons.append(f"conditional_in_property: unexpected branch counts {counts}")
    else:
        reasons.append("conditional_in_property: missing branch coverage")
    return reasons


def reuse(work: Path) -> list[str]:
    """The register test of a second design. It has the shared parts alone, and runs as dv.py sim --waves runs a test."""
    path = ROOT / "tests/reuse/sim.toml"
    builds, tests = sim.load(path)
    try:
        outcome = sim.run(builds["timer"], tests["t_timer_regs"], 1, work / "reuse", waves=True, timeout=300)
    except toolchain.NotRun as error:
        raise NotRun(str(error)) from error
    waves = outcome.out / sim.WAVES
    return outcome.reasons + ([] if waves.is_file() and waves.stat().st_size else [f"there is no {sim.WAVES}"])


SIMS: dict[str, Callable[[Path], list[str]]] = {
    "sync_bit": sync_bit, "sync_fifo": sync_fifo, "gaps": gaps,
    "apb": apb, "apb_rules": apb_rules, "apb_shared": apb_shared, "apb_ral": apb_ral,
    "axi4_mem": axi4_mem, "axi4_rules": axi4_rules, "irq": irq,
    "new_agent": new_agent, "reuse": reuse}
