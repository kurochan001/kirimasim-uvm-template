# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The runner for an item that rests on a formal target of docs/strategy/blocks.toml.

    python3 regress/runners/formal.py --block cmd_dma_arb --assert ap_turn --cover cp_wrr_turn --depth 16 --out work/one

Both checkers look at the target, as `dv.py formal` does. The item passes when the target has no problem at all, when
every named assertion holds and every named cover is reached, and when the target is at least --depth samples deep. A
pair of an [[equivalence]] needs no names. formal.json goes to kirimasim-regress, which lists each check in its report.
Exit codes: 0 passed, 1 failed, 2 the command line is wrong, 3 a tool is missing.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import Sequence

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))

import formal  # noqa: E402
import junit  # noqa: E402
import toolchain  # noqa: E402
from toolchain import NotRun, ToolError  # noqa: E402


def judge(results: Sequence[formal.Result], asserts: Sequence[str], covers: Sequence[str], depth: int) -> list[str]:
    """What keeps the item from passing, one line for each."""
    reasons = [f"{result.target.name}: {problem}" for result in results for problem in result.problems]
    reasons += [f"{result.target.name}: {result.target.depth} samples, and the item asks for {depth}"
                for result in results if not result.target.equivalence and result.target.depth < depth]
    found = {check["name"].rpartition("/")[2]: check for result in results for check in result.checks}
    for kind, labels in (("assert", asserts), ("cover", covers)):
        reasons += [f"there is no {'assertion' if kind == 'assert' else 'cover'} {label} in the target" for label in labels
                    if label not in found or found[label]["kind"] != kind]
    return reasons


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="formal.py", description="Judge an item by the properties of a formal target.")
    parser.add_argument("--block", nargs="+", required=True, metavar="TARGET", help="the targets: a block with the key formal, or an equivalence")
    parser.add_argument("--assert", dest="asserts", nargs="+", default=[], metavar="LABEL", help="assertions that must hold")
    parser.add_argument("--cover", nargs="+", default=[], metavar="LABEL", help="covers that must be reached")
    parser.add_argument("--depth", type=int, default=0, help="the least number of samples that the item asks for")
    parser.add_argument("--jobs", type=int, default=2, help="the number of checkers at a time (default: 2)")
    parser.add_argument("--out", type=Path, required=True, help="the directory for the result")
    parser.add_argument("--waves", action="store_true", help="for the second run of a failed job. It changes nothing here")
    options = parser.parse_args(argv)
    if options.asserts and not options.cover:
        parser.error("an assertion needs a --cover, which shows that its case occurs")
    out = options.out.resolve()
    try:
        chosen = formal.targets(toolchain.ROOT / "docs/strategy/blocks.toml", options.block, toolchain.ROOT, out / "targets")
        if not options.asserts and any(not target.equivalence for target in chosen):
            parser.error("name the assertions of a block with --assert")
        results = formal.run(chosen, formal.CHECKERS, out / "targets", toolchain.ROOT, formal.Limits(), options.jobs)
    except NotRun as error:
        print(f"formal.py: not run: {error}", file=sys.stderr)
        return 3
    except ToolError as error:
        print(f"formal.py: {error}", file=sys.stderr)
        return 1
    data = formal.manifest(results, formal.CHECKERS)
    for check in data["checks"]:
        if "trace" in check:
            check["trace"] = f"targets/{check['trace']}"
    (out / "formal.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    reasons = judge(results, options.asserts, options.cover, options.depth)
    junit.write(out, "formal", " ".join(options.block), reasons)
    print("\n".join([*(line for result in results for line in formal.describe(result)), *reasons]))
    return 1 if reasons else 0


if __name__ == "__main__":
    sys.exit(main())
