# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The simulations of the example cmd_dma.

`regs_access` checks the generated register block without UVM.
`regs_model` runs UVM's register sequences with the generated register model. `blocks` gives the formal
targets random inputs, and their own properties are the checks. It also compares the two forms of the
CRC. `dma_1`, `dma_2` and `dma_4` check the whole design with that many submission queues against the
C++ reference model, without UVM. `scoreboard` plays a wrong engine to the scoreboard, without the
design. `learn_apb` and `learn_mirror` are the exercises of chapters 3 and 4 of the course.
"""

from __future__ import annotations

import re
from pathlib import Path
from typing import Callable

import toolchain
import verdict
from harness import ERROR, PART, ROOT, UVM_MESSAGE, NotRun, counted, finished, simulate, sources, uvm, wrong_parts
from sims_common import APB_FILES, AXI4_FILES, IRQ_FILES

REGS = "rtl/regs/cmd_dma_regs.sv"


def learn_apb(work: Path) -> list[str]:
    """The exercise of chapter 3 of the course. Its log has a line for each step of an access."""
    files = [*uvm(), *APB_FILES, REGS, "docs/learn/apb_access/tb_apb_access.sv"]
    code, log, result = simulate(work, "learn_apb", [*files, "+UVM_TESTNAME=t_apb_access", "+UVM_VERBOSITY=UVM_HIGH", "--seed=1"])
    steps = [("SEQUENCE", 6), ("APB_DRIVE", 3), ("APB_SEEN", 3), ("LISTENER", 3)]
    reported = [line.strip() for line in log.splitlines() if UVM_MESSAGE.match(line) or ERROR.search(line)][:5]
    return finished(code, result) + reported + [f"{count} lines of {step} are expected" for step, count in steps
                                             if len(re.findall(rf"^UVM_INFO .*\[{step}\]", log, re.MULTILINE)) != count]


def learn_mirror(work: Path) -> list[str]:
    """The exercise of chapter 4 of the course. The text of the chapter shows these lines."""
    files = [*uvm(), *APB_FILES, REGS, "tb/ral/cmd_dma_reg_pkg.sv", "docs/learn/registers/tb_mirror.sv"]
    code, log, result = simulate(work, "learn_mirror", [*files, "+UVM_TESTNAME=t_mirror", "--seed=1"])
    reported = [line.strip() for line in log.splitlines() if UVM_MESSAGE.match(line) or ERROR.search(line)][:5]
    shown = re.findall(r"\[MIRROR\] (\d) .*(INT_\w+) +wanted (\w)  mirror (\w)  design (\w)", log)
    expected = [("1", "INT_ENABLE", "5", "5", "5"), ("2", "INT_ENABLE", "3", "5", "5"), ("3", "INT_ENABLE", "3", "3", "3"),
                ("4", "INT_STATUS", "0", "0", "2"), ("5", "INT_STATUS", "2", "2", "2"), ("6", "INT_STATUS", "0", "0", "0")]
    return finished(code, result) + reported + ([] if shown == expected else [f"the steps are {shown}"])


def regs_access(work: Path) -> list[str]:
    return counted(work, "regs_access", [REGS, "tests/sims/regs/tb_access.sv"])


def blocks(work: Path) -> list[str]:
    files = [name for block in ("cmd_dma_burst", "cmd_dma_arb", "cmd_dma_irq", "cmd_dma_cq", "cmd_dma_check", "cmd_dma_log", "cmd_dma_stat", "cmd_dma_crc", "crc32c_ref")
             for name in sources(block)]
    return counted(work, "blocks", [*files, "tests/sims/blocks/tb_blocks.sv", "--seed=1"])


def model(work: Path, name: str) -> list[str]:
    """The options for the C++ reference model. Each simulation builds its own, because they run side by side."""
    kirimasim = toolchain.find_kirimasim()
    if kirimasim is None:
        raise NotRun("kirimasim is not found")
    stem = work / f"lib{name}"
    toolchain.build_dpi_library(kirimasim, [ROOT / "tb/refmodel/cmd_dma_model.cpp", ROOT / "tb/refmodel/cmd_dma_dpi.cpp"], stem)
    return ["-sv_lib", str(stem)]


def dma(work: Path, queues: int) -> list[str]:
    name = f"dma_{queues}"
    return counted(work, name, [*sources("cmd_dma_top"), "tb/refmodel/cmd_dma_model_pkg.sv", "tests/sims/dma/tb_dma.sv",
                                f"-DNUM_SQ={queues}", f"--seed={queues}", *model(work, name)])


def scoreboard(work: Path) -> list[str]:
    """The scoreboard reports each fault of a played engine, and nothing else. No message of it goes without a part."""
    files = [*uvm(), "tb/common/clk_rst_if.sv", "tb/common/tb_util_pkg.sv", *APB_FILES, *AXI4_FILES, *IRQ_FILES, "tb/ral/cmd_dma_reg_pkg.sv",
             "tb/refmodel/cmd_dma_model_pkg.sv", "+incdir+tb/env", "tb/env/cmd_dma_env_pkg.sv", "tests/sims/scoreboard/tb_scoreboard.sv"]
    code, log, result = simulate(work, "scoreboard", [*files, "+UVM_TESTNAME=t_scoreboard", "--seed=1", *model(work, "scoreboard")])
    reported = set(re.findall(r'fault\("(\w+)"', (ROOT / "tb/env/cmd_dma_scoreboard.svh").read_text(encoding="utf-8")))
    tried = {label for line in log.splitlines() if (found := PART.match(line)) for label in found[2].split()}
    problems = finished(code, result) + wrong_parts(log) + [f"no part leads to {label}" for label in sorted(reported - tried)]
    if not any("[SCB_ENTRY]" in line and " CID 0xeabe " in line for line in log.splitlines()):
        problems.append("the wrong CRC report must identify the command as CID 0xeabe")
    return problems


def regs_model(work: Path) -> list[str]:
    files = [*uvm(), *APB_FILES, REGS, "tb/ral/cmd_dma_reg_pkg.sv", "tests/sims/regs/tb_model.sv", "+UVM_TESTNAME=t_reg_model"]
    code, log, result = simulate(work, "regs_model", files)
    return verdict.judge(log, result, code, "t_reg_model", "register").reasons


SIMS: dict[str, Callable[[Path], list[str]]] = {
    "regs_access": regs_access, "regs_model": regs_model, "blocks": blocks, "scoreboard": scoreboard, "learn_apb": learn_apb, "learn_mirror": learn_mirror,
    "dma_1": lambda work: dma(work, 1), "dma_2": lambda work: dma(work, 2), "dma_4": lambda work: dma(work, 4)}
