# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Read two images through one saved UVM build, keeping the test, seed and image path fixed."""

import hashlib
import json
import tempfile
from pathlib import Path

import sim
from harness import ROOT


def inputs(work: Path) -> list[str]:
    reasons, builds_used = [], set()
    # --out may be outside the project, but runtime inputs are project-relative.
    (ROOT / "work").mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=ROOT / "work") as temp:
        image = Path(temp) / "ram.hex"
        path = image.relative_to(ROOT).as_posix()
        plan = Path(temp) / "sim.toml"
        plan.write_text(f"""schema = "{sim.SCHEMA}"
[[build]]
name = "runtime_image"
top = "tb_inputs"
files = ["tests/sims/tb_inputs.sv"]
[[test]]
name = "t_image"
build = "runtime_image"
kind = "uvm"
inputs = {{ image = "{path}" }}
""", encoding="utf-8")
        for word in ("1234abef", "00800001"):
            data = (word + "\n").encode("ascii")
            image.write_bytes(data)
            builds, tests = sim.load(plan)
            build = builds["runtime_image"]
            out = work / "inputs" / word
            outcome = sim.run(build, tests["t_image"], 1, out, timeout=300)
            reasons.extend(outcome.reasons)
            if f"IMAGE {word}" not in (out / "run.log").read_text(encoding="utf-8").splitlines():
                reasons.append(f"the testbench did not read {word}")
            record = json.loads((out / "run.json").read_text(encoding="utf-8"))
            expected = {"image": {"path": path, "sha256": hashlib.sha256(data).hexdigest()}}
            if record.get("inputs") != expected or json.loads((out / "inputs.json").read_text(encoding="utf-8")) != expected:
                reasons.append(f"wrong input record for {word}")
            fingerprint = hashlib.sha256(json.dumps(expected, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
            if record.get("inputs_sha256") != fingerprint:
                reasons.append(f"wrong input digest for {word}")
            builds_used.add((record["digest"], (sim.build_directory(build, False) / "build.json").stat().st_mtime_ns))
    if len(builds_used) != 1:
        reasons.append("the second image did not reuse the saved build")
    return reasons


SIMS = {"inputs": inputs}
