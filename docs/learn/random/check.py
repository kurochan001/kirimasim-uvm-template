# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Compare the commands and coverage in step 9 of the tutorial."""

import argparse
import json
from collections import Counter
from pathlib import Path


def read_run(directory: Path, seed: int, focused: bool):
    def read(name):
        return json.loads((directory / name).read_text(encoding="utf-8"))

    run = read("run.json")
    if not run["passed"] or run["test"] != "t_backpressure" or run["seed"] != seed:
        raise ValueError(f"{directory}: expected a passing t_backpressure with seed {seed}")
    commands = read("perf.json")["commands"]
    if len(commands) != 40 or any(c["status"] != 0 for c in commands):
        raise ValueError(f"{directory}: expected 40 successful completions")
    lengths = Counter(c["len"] for c in commands if c["opcode"] == 1)  # COPY
    coverage = read("coverage.json")
    [group] = [g["id"] for g in coverage["instances"] if g["type"].endswith("::cg_cmd")]
    points = [p for p in coverage["points"] if p["instance"] == group]
    hits = {(p["label"], p["bin"]): p["hits"] for p in points}
    src, dst = hits["cp_src_crosses", 1], hits["cp_dst_crosses", 1]
    covered = sum(p["hits"] >= p["at_least"] for p in points)
    print(f"{directory.name:8} {lengths.total():4} {lengths[7]:3} {lengths[8]:3} {lengths[9]:3}"
          f" {src:5} {dst:5} {covered:4}/{len(points)}")
    generated = []
    if focused:
        log = (directory / "run.log").read_text(encoding="utf-8")
        generated = [line.split("[BOUNDARY] ", 1)[1] for line in log.splitlines() if "[BOUNDARY] SQ " in line]
        if len(generated) != 40:
            raise ValueError(f"{directory}: expected 40 BOUNDARY records in run.log")
        if lengths.total() != 40 or set(lengths) - {7, 8, 9}:
            raise ValueError(f"{directory}: expected only 7-, 8- or 9-byte copies")
        if src + hits["cp_src_crosses", 0] != 40 or dst + hits["cp_dst_crosses", 0] != 40:
            raise ValueError(f"{directory}: expected one source and one destination sample per COPY")
        if src != lengths[9] or dst != 0:
            raise ValueError(f"{directory}: only the 9-byte sources should cross a 4 KiB boundary")
    return run["digest"], generated, commands


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("lab", type=Path, help="the directory containing base, seed1, seed2 and repeat")
    lab = parser.parse_args().lab
    print("Run      COPY   7   8   9   SRC   DST   cg_cmd")
    try:
        read_run(lab / "base", 1, False)
        first = read_run(lab / "seed1", 1, True)
        second = read_run(lab / "seed2", 2, True)
        repeat = read_run(lab / "repeat", 1, True)
        if first[0] != second[0] or first != repeat:
            raise ValueError("check the build digests and the repeated seed 1 command records")
    except (OSError, ValueError, KeyError) as error:
        parser.error(str(error))
    print("Seed 1 repeated: the build digest, 40 BOUNDARY lines and 40 perf.json commands match.")


if __name__ == "__main__":
    main()
