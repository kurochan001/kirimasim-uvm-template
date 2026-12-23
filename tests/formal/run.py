# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Try the formal targets of several files on the small design in this directory, with both checkers.

    python3 tests/formal/run.py --out <new directory>

The design without a bug passes: the block slot, the block pair around two of them, and pair inside a wrapper. Then each
change of CHANGES is planted in a copy, and `dv.py formal` has to say what it says there. A wrong connection has to break
the contract of the inner block, and the replay in kirimasim has to confirm it. An assumption that scripts/joined.py
cannot read has to stop the target.
Exit codes: 0 as expected, 1 not, 2 the command line is wrong, 3 a tool is missing.
"""

from __future__ import annotations

import argparse
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path
from typing import Sequence

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))

import formal  # noqa: E402
from toolchain import NotRun, ToolError  # noqa: E402

HERE = Path(__file__).resolve().parent.relative_to(ROOT)


@dataclass(frozen=True)
class Change:
    name: str
    file: str
    edits: tuple[tuple[str, str], ...]      # each text to replace, which stands in the file once
    target: str
    problems: tuple[str, ...]        # what the target has to say, each in a line of its own
    table: tuple[str, ...] = ()      # what the table of a counterexample has to show
    checkers: tuple[str, ...] = formal.CHECKERS


CONFIRMED = ", and in the replay with kirimasim too"
CHANGES = (
    # The word in the second slot is lost
    Change("no_wait", "pair.sv", ((" && (!out_valid || take)", ""),), "pair", ("u_second.am_push: violated at sample 3" + CONFIRMED,),
           ("slot.sv:27: am_push: assume property", "This is a contract of slot: the block around u_second has to keep it.", "  u_second.push", "  u_second.full")),
    # The same from the waveform of kirimasim-formal, which has another form than the report of the other checker
    Change("no_wait_env", "pair.sv", ((" && (!out_valid || take)", ""),), "pair_env", ("u_dut.u_second.am_push: violated at sample 3" + CONFIRMED,),
           ("  u_dut.u_second.push",), ("fork",)),
    # The sender may push while the word is dropped. The property has two lines
    Change("push_and_drop", "pair.sv", (("(!first_full || move) && !cancel;", "!first_full || move;"),), "pair", ("u_first.am_drop: violated at sample 1" + CONFIRMED,)),
    # The model of the receiver breaks a rule that the block asks of the outside
    Change("wrong_model", "pair_env.sv", (("!cancel && (!wait_one || waited_q);", "!wait_one || waited_q;"),), "pair_env", ("u_dut.am_cancel: violated at sample 1" + CONFIRMED,)),
    # Nothing is ever dropped, so the contract about it says nothing
    Change("never_dropped", "pair.sv", ((".drop(cancel), .rdata(out_data)", ".drop(1'b0), .rdata(out_data)"),), "pair", ("u_second.case_am_drop: the case of a contract does not occur",)),
    # An assumption that a macro writes stays an assumption
    Change("macro", "slot.sv", (("module slot #(", "`define RULE assume property\nmodule slot #("), ("am_pop: assume property", "am_pop: `RULE")), "pair", ("u_first.am_pop: an assumption of an inner block that hides",)),
)


def look(name: str, target: str, root: Path, out: Path, checkers: Sequence[str] = formal.CHECKERS) -> formal.Result:
    chosen = formal.targets(root / HERE / "blocks.toml", [target], root, out / name)
    return formal.run(chosen, checkers, out / name, root, formal.Limits(), 2)[0]


def plant(change: Change, out: Path) -> Path:
    root = out / f"{change.name}_copy"
    shutil.copytree(ROOT / HERE, root / HERE, ignore=shutil.ignore_patterns("__pycache__"))
    path = root / HERE / change.file
    text = path.read_text(encoding="utf-8")
    for old, new in change.edits:
        if text.count(old) != 1:
            raise ToolError(f"{change.name}: {change.file} has {text.count(old)} places with {old!r}, not one")
        text = text.replace(old, new)
    path.write_text(text, encoding="utf-8")
    return root


def missing(change: Change, result: formal.Result) -> list[str]:
    """What the answer lacks of what the change asks for."""
    tables = "\n".join((one.place / "counterexample.txt").read_text(encoding="utf-8") for one in result.shown)
    return [text for text in change.problems if not any(problem.startswith(text) for problem in result.problems)] + [text for text in change.table if text not in tables]


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="run.py", description="Try the formal targets of several files on a small design.")
    parser.add_argument("--out", type=Path, required=True, help="a new directory for the files of the checkers")
    out = parser.parse_args(argv).out.resolve()
    if out.exists():
        parser.error(f"{out} exists already; name a new directory")
    failed = 0
    try:
        good = formal.names(ROOT / HERE / "blocks.toml")
        with ThreadPoolExecutor(max_workers=4) as pool:
            plain = [pool.submit(look, "good", name, ROOT, out) for name in good]
            planted = [pool.submit(look, change.name, change.target, plant(change, out), out, change.checkers) for change in CHANGES]
            for name, future in zip(good, plain):
                problems = future.result().problems
                failed += bool(problems)
                print(f"{'FAIL' if problems else 'pass'}  {name}" + "".join(f"\n      {problem}" for problem in problems))
            for change, future in zip(CHANGES, planted):
                result = future.result()
                lacks = missing(change, result)
                failed += bool(lacks)
                print("\n".join([f"{'FAIL' if lacks else 'pass'}  {change.name}: {change.problems[0]}", *(f"      not said: {text}" for text in lacks),
                                 *(f"      said: {problem}" for problem in result.problems if lacks)]))
    except NotRun as error:
        print(f"not run: {error}")
        return 3
    except ToolError as error:
        print(f"run.py: {error}", file=sys.stderr)
        return 1
    print(f"{len(good) + len(CHANGES) - failed} of {len(good) + len(CHANGES)} as expected")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
