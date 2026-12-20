# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The simulations of the parts that no design owns: the FIFO, the agents, the gaps of the tools, and a second design."""

from __future__ import annotations

import re
from pathlib import Path
from typing import Callable, Sequence

import sim
import toolchain
from harness import PART, ROOT, NotRun, counted, finished, simulate, sources, uvm, wrong_parts

APB = "tb/agents/apb"
AXI4 = "tb/agents/axi4_mem"
IRQ = "tb/agents/irq"
APB_FILES = [f"+incdir+{APB}", f"{APB}/apb_if.sv", f"{APB}/apb_agent_pkg.sv"]
AXI4_FILES = [f"+incdir+{AXI4}", f"{AXI4}/axi4_pkg.sv", f"{AXI4}/axi4_if.sv", f"{AXI4}/axi4_mem_agent_pkg.sv"]
IRQ_FILES = [f"{IRQ}/irq_if.sv", f"{IRQ}/irq_agent_pkg.sv"]


def sync_fifo(work: Path) -> list[str]:
    return counted(work, "sync_fifo", [*sources("sync_fifo"), "tests/sims/fifo/tb_sync_fifo.sv", "--seed=1"])


def agent(work: Path, name: str, files: list[str], seeds: Sequence[int] = (1,)) -> list[str]:
    """The self-test t_<name> of an agent, in tests/sims/agents/tb_<name>.sv."""
    reasons = []
    for seed in seeds:
        code, log, result = simulate(work, f"{name}_{seed}", [*uvm(), *files, f"tests/sims/agents/tb_{name}.sv", f"+UVM_TESTNAME=t_{name}", f"--seed={seed}"])
        found = finished(code, result) + wrong_parts(log)
        if f"Running test t_{name}..." not in log or not re.search(r"^CHECKS [1-9]\d*$", log, re.MULTILINE):
            found.append(f"t_{name} did not run, or it has no count of checks")
        reasons += [f"seed {seed}: {reason}" for reason in found]
    return reasons


def rules(work: Path, name: str, interface: str, files: list[str]) -> list[str]:
    """The rule test tests/sims/agents/tb_<name>.sv. Each assertion of the interface needs a part that breaks it."""
    code, log, result = simulate(work, name, [*files, interface, f"tests/sims/agents/tb_{name}.sv"])
    labels = set(re.findall(r"\b(ap_\w+)\s*:\s*assert\b", (ROOT / interface).read_text(encoding="utf-8")))
    broken = {label for line in log.splitlines() if (found := PART.match(line)) for label in found[2].split()}
    return finished(code, result) + wrong_parts(log) + [f"no part breaks {label}" for label in sorted(labels - broken)]


def apb(work: Path) -> list[str]:
    return agent(work, "apb", APB_FILES, seeds=(1, 2))


def apb_rules(work: Path) -> list[str]:
    return rules(work, "apb_rules", f"{APB}/apb_if.sv", [])


def axi4_mem(work: Path) -> list[str]:
    return agent(work, "axi4_mem", AXI4_FILES, seeds=(1, 2))


def irq(work: Path) -> list[str]:
    return agent(work, "irq", IRQ_FILES)


def axi4_rules(work: Path) -> list[str]:
    return rules(work, "axi4_rules", f"{AXI4}/axi4_if.sv", [f"{AXI4}/axi4_pkg.sv"])


def gaps(work: Path) -> list[str]:
    """Each gap is still there. One that is gone has to leave the record, and its workaround the code."""
    reasons = []
    branches = ["--code-coverage=branch", f"--coverage={work / 'gap.coverage.json'}"]
    for name, wanted, message, options in (
            ("array_of_queues", 2, "unsupported: type 'struct{", []), ("sampled_index", 2, "unsupported: runtime selection in a sampled operand", []),
            ("function_in_property", 2, "unsupported: sampled operand of this form", []), ("not_of_past", 2, "unsupported: effectful sampled operand", []),
            ("past_with_gate", 2, "unsupported: $past with a gating expression", []),
            ("last_of_queue", 2, "unsupported: '$' in a select of a container of unpacked structures", []),
            ("member_hides_method", 3, "concrete class leaves a virtual method abstract", []),
            ("member_array_to_dpi", 2, "unsupported: DPI-C open array actual without fixed unpacked storage", []),
            ("member_array_assigned", 2, "unsupported: aggregate assignment target", []),
            ("foreach_two_indexes", 2, "unsupported: foreach of this fixed array representation", []),
            ("queue_shuffle", 2, "unsupported: dynamic container method 'shuffle'", []),
            ("conditional_in_property", 3, "concurrent property guard must be a pure integral expression", branches)):
        code, log, _ = simulate(work, f"gap_{name}", [*options, f"docs/notes/tool-gaps/{name}.sv"])
        if code != wanted or message not in log:
            reasons.append(f"{name}: exit code {code}, and not the recorded message; correct docs/notes/tool-gaps.md")
    for name, right in (("part_of_member", "flags 59"), ("mailbox_of_structs", "got 55 3")):  # a crash has no message of its own
        code, log, _ = simulate(work, f"gap_{name}", [f"docs/notes/tool-gaps/{name}.sv"])
        if code == 0 and right in log or "unsupported: " in log:
            reasons.append(f"{name}: exit code {code}, with the right value or a message; correct docs/notes/tool-gaps.md")
    return reasons


def reuse(work: Path) -> list[str]:
    """The register test of a second design. It has the shared parts alone, and runs as dv.py sim runs a test."""
    path = ROOT / "tests/reuse/sim.toml"
    builds, tests = sim.load(path)
    try:
        return sim.run(builds["timer"], tests["t_timer_regs"], 1, work / "reuse", timeout=300).reasons
    except toolchain.NotRun as error:
        raise NotRun(str(error)) from error


SIMS: dict[str, Callable[[Path], list[str]]] = {
    "sync_fifo": sync_fifo, "gaps": gaps, "apb": apb, "apb_rules": apb_rules, "axi4_mem": axi4_mem, "axi4_rules": axi4_rules, "irq": irq, "reuse": reuse}
