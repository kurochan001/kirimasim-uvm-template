# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The simulations of the example cmd_dma.

`regs_access` checks the generated register block without UVM.
`regs_model` runs UVM's register sequences with the generated register model. `blocks` gives the formal
targets random inputs, and their own properties are the checks. It also compares the two forms of the
CRC. `dma_1`, `dma_2` and `dma_4` check the whole design with that many submission queues against the
C++ reference model, without UVM. `learn_apb` is the exercise of chapter 3 of the course.
"""

from __future__ import annotations

import re
from pathlib import Path
from typing import Callable

import toolchain
import verdict
from harness import ERROR, ROOT, UVM_MESSAGE, NotRun, counted, finished, simulate, sources, uvm
from sims_common import APB_FILES

REGS = "rtl/regs/cmd_dma_regs.sv"


def learn_apb(work: Path) -> list[str]:
    """The exercise of chapter 3 of the course. Its log has a line for each step of an access."""
    files = [*uvm(), *APB_FILES, REGS, "docs/learn/apb_access/tb_apb_access.sv"]
    code, log, result = simulate(work, "learn_apb", [*files, "+UVM_TESTNAME=t_apb_access", "+UVM_VERBOSITY=UVM_HIGH", "--seed=1"])
    steps = [("SEQUENCE", 6), ("APB_DRIVE", 3), ("APB_SEEN", 3), ("LISTENER", 3)]
    reported = [line.strip() for line in log.splitlines() if UVM_MESSAGE.match(line) or ERROR.search(line)][:5]
    return finished(code, result) + reported + [f"{count} lines of {step} are expected" for step, count in steps
                                             if len(re.findall(rf"^UVM_INFO .*\[{step}\]", log, re.MULTILINE)) != count]


def regs_access(work: Path) -> list[str]:
    return counted(work, "regs_access", [REGS, "tests/sims/regs/tb_access.sv"])


def blocks(work: Path) -> list[str]:
    files = [name for block in ("cmd_dma_burst", "cmd_dma_arb", "cmd_dma_irq", "cmd_dma_cq", "crc32c_x64", "crc32c_ref")
             for name in sources(block)]
    return counted(work, "blocks", [*files, "tests/sims/blocks/tb_blocks.sv", "--seed=1"])


def dma(work: Path, queues: int) -> list[str]:
    kirimasim = toolchain.find_kirimasim()
    if kirimasim is None:
        raise NotRun("kirimasim is not found")
    name, model = f"dma_{queues}", ROOT / "tb" / "refmodel"
    stem = work / f"lib{name}"
    toolchain.build_dpi_library(kirimasim, [model / "cmd_dma_model.cpp", model / "cmd_dma_dpi.cpp"], stem)
    return counted(work, name, [*sources("cmd_dma_top"), "tb/refmodel/cmd_dma_model_pkg.sv", "tests/sims/dma/tb_dma.sv",
                                f"-DNUM_SQ={queues}", f"--seed={queues}", "-sv_lib", str(stem)])


def regs_model(work: Path) -> list[str]:
    files = [*uvm(), *APB_FILES, REGS, "tb/ral/cmd_dma_reg_pkg.sv", "tests/sims/regs/tb_model.sv", "+UVM_TESTNAME=t_reg_model"]
    code, log, result = simulate(work, "regs_model", files)
    return verdict.judge(log, result, code, "t_reg_model", "register").reasons


SIMS: dict[str, Callable[[Path], list[str]]] = {
    "regs_access": regs_access, "regs_model": regs_model, "blocks": blocks, "learn_apb": learn_apb,
    "dma_1": lambda work: dma(work, 1), "dma_2": lambda work: dma(work, 2), "dma_4": lambda work: dma(work, 4)}
