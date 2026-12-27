# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Run the trials of M0 and check each result (docs/notes/m0-probes.md).

    python3 docs/notes/m0-probes/run.py --out work/m0 [--only <trial> ...]

The tools are found as scripts/toolchain.py says. A trial whose tool is missing is reported as
not run. Exit codes: 0 every trial that ran met its checks, 1 one did not, 3 a trial was not run.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any, Callable

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / "scripts"))

import toolchain  # noqa: E402
import verdict  # noqa: E402

DPI, NO_DPI = ["--uvm-dpi"], ["-DUVM_NO_DPI"]


class NotRun(Exception):
    """The trial needs a tool that is not here."""


class Trial:
    """One trial: its working directory, the commands it ran and what it checked."""

    def __init__(self, name: str, work: Path) -> None:
        self.name, self.work = name, work
        self.checks: list[tuple[str, bool, str]] = []
        self.notes: list[str] = []
        self.not_run = ""
        work.mkdir(parents=True)
        self.lock = toolchain.load_lock()

    def check(self, what: str, met: bool, detail: str = "") -> None:
        self.checks.append((what, bool(met), detail))

    @property
    def passed(self) -> bool:
        return not self.not_run and bool(self.checks) and all(met for _, met, _ in self.checks)

    def kirimasim(self) -> Path:
        found = toolchain.find_kirimasim()
        if found is None:
            raise NotRun("kirimasim is not found")
        return found

    def uvm(self) -> Path:
        found = toolchain.find_uvm(self.lock)
        if found is None:
            raise NotRun("UVM is not found: run dv.py fetch-uvm")
        return found

    def run(self, label: str, command: list[str], cwd: Path = HERE) -> tuple[int, str]:
        done = subprocess.run(command, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              text=True, errors="replace", timeout=300)
        (self.work / f"{label}.log").write_text(done.stdout, encoding="utf-8")
        return done.returncode, done.stdout

    def simulate(self, label: str, arguments: list[str]) -> tuple[int, str, Any]:
        result = self.work / f"{label}.result.json"
        code, log = self.run(label, [str(self.kirimasim()), *arguments, "--fail-on-error", f"--result={result}"])
        return code, log, verdict.read_result(result)

    def save_sir(self, label: str, arguments: list[str]) -> Path:
        """Save the design with --dump-sir=1. The file holds standard output alone."""
        path = self.work / f"{label}.sir"
        with open(path, "wb") as out:
            done = subprocess.run([str(self.kirimasim()), *arguments, "--dump-sir=1"], cwd=HERE, stdout=out,
                                  stderr=subprocess.PIPE, timeout=300)
        self.check(f"{label}: the SIR is saved", done.returncode == 0, f"exit code {done.returncode}")
        return path


def uvm_sources(trial: Trial, dpi: list[str], design: str) -> list[str]:
    source = trial.uvm() / "src"
    return ["--timescale=1ns/1ps", "--top=tb", f"+incdir+{source}", *dpi, str(source / "uvm_pkg.sv"),
            f"uvm_regs/{design}", "uvm_regs/tb.sv"]


def run_uvm(trial: Trial, label: str, arguments: list[str], test: str) -> verdict.Verdict:
    code, log, result = trial.simulate(
        label, [*arguments, "--max-time=100us", f"+UVM_TESTNAME={test}", "+UVM_NO_RELNOTES"])
    return verdict.judge(log, result, code, test, "register")


def registers(trial: Trial) -> None:
    """The register test passes on the good design, and each faulty design fails for its own reason."""
    good = run_uvm(trial, "good", uvm_sources(trial, DPI, "dut_good.sv"), "t_regs")
    trial.check("the good design passes", good.passed, "; ".join(good.reasons))
    for fault, expected in (("lost_write", ["REG_READBACK"]), ("slverr", ["REG_STATUS"]),
                            ("x_read", ["APB_X", "REG_STATUS"])):
        bad = run_uvm(trial, fault, uvm_sources(trial, DPI, f"dut_{fault}.sv"), "t_regs")
        trial.check(f"{fault} fails with {' and '.join(expected)} alone",
                    not bad.passed and sorted(bad.error_ids) == expected, ", ".join(bad.error_ids) or "no error")


def selection(trial: Trial) -> None:
    """+UVM_TESTNAME chooses the test, with and without UVM's DPI, from source and from saved SIR."""
    for name, dpi in (("dpi", DPI), ("no_dpi", NO_DPI)):
        source = uvm_sources(trial, dpi, "dut_good.sv")
        saved = trial.save_sir(name, source)
        load = [f"--load-sir={saved}", *(DPI if dpi is DPI else [])]
        for test in ("t_regs", "t_other"):
            for origin, arguments in (("source", source), ("sir", load)):
                label = f"{name}_{test}_{origin}"
                found = run_uvm(trial, label, arguments, test)
                log = (trial.work / f"{label}.log").read_text(encoding="utf-8")
                warnings = re.findall(r"^UVM_WARNING :\s*(\d+)", log, re.MULTILINE)
                trial.check(f"{label} passes", found.passed,
                            "; ".join(found.reasons) or f"UVM_WARNING {warnings[0] if warnings else '?'}")


def randomize(trial: Trial) -> None:
    """The constraints hold, the impossible bins are excluded, and directed values reach the possible ones."""
    coverage = trial.work / "coverage.json"
    code, log, _ = trial.simulate("seed7", ["--top=tb", "randomize/t.sv", "--seed=7", f"--coverage={coverage}"])
    trial.check("every value meets the constraints", code == 0, f"exit code {code}")
    trial.notes += re.findall(r"^(?:BINS|COVERAGE) .*$", log, re.MULTILINE)
    points = json.loads(coverage.read_text(encoding="utf-8"))["points"] if coverage.is_file() else []
    cross = [point["hits"] for point in points if point["kind"] == "cross-bin"]
    trial.check("the cross has the 5 possible bins and each is hit", len(cross) == 5 and all(cross), f"hits {cross}")
    trial.check("the coverage is 100% after the directed values", "COVERAGE directed 100.0" in log)


def from_source_and_sir(trial: Trial, source: list[str], load: list[str], stem: Path) -> dict[str, tuple[int, str]]:
    """Run a design with a DPI-C library from source, then from its saved SIR."""
    saved = trial.save_sir("design", source)
    runs = {}
    for origin, arguments in (("source", source), ("sir", [f"--load-sir={saved}", *load])):
        coverage = f"--coverage={trial.work / f'{origin}.coverage.json'}"
        code, log, _ = trial.simulate(origin, [*arguments, "-sv_lib", str(stem), coverage])
        runs[origin] = code, log
    return runs


def bind_dpi(trial: Trial) -> None:
    """bind, SVA, coverage and a scalar DPI-C function, from source and from saved SIR."""
    stem = trial.work / "libref"
    toolchain.build_dpi_library(trial.kirimasim(), [HERE / "bind_dpi" / "ref.cpp"], stem)
    scope = ["--code-coverage=line,branch,toggle", "--coverage-scope=tb.dut"]
    source = ["--top=tb", "bind_dpi/dut.sv", "bind_dpi/chk.sv", "bind_dpi/tb.sv", *scope]
    for origin, (code, log) in from_source_and_sir(trial, source, scope, stem).items():
        trial.check(f"{origin}: the scalar function gives the CRC-32C check value",
                    code == 0 and "crc=e3069283" in log, f"exit code {code}")
        coverage = trial.work / f"{origin}.coverage.json"
        data = json.loads(coverage.read_text(encoding="utf-8")) if coverage.is_file() else {}
        covers = {item["name"]: item["successes"] for item in data.get("directives", [])}
        trial.check(f"{origin}: the covers of the bound checker are counted",
                    covers.get("tb.dut.u_chk.c_grant", 0) > 0 and covers.get("tb.dut.u_chk.c_all_never") == 0, str(covers))
        trial.check(f"{origin}: code coverage is written", bool(data.get("code")))


def dpi_arrays(trial: Trial) -> None:
    """DPI-C with open arrays, from source and from saved SIR. The gaps are in docs/notes/tool-gaps.md."""
    code, log, _ = trial.simulate("gap_slice", ["--top=tb", "dpi_arrays/gap_slice.sv"])
    trial.check("gap G1 is as recorded: a slice is refused",
                code == 2 and "DPI-C open array actual without fixed unpacked storage" in log, f"exit code {code}")
    stem = trial.work / "libref"
    toolchain.build_dpi_library(trial.kirimasim(), [HERE / "dpi_arrays" / "ref.cpp"], stem)
    runs = from_source_and_sir(trial, ["--top=tb", "dpi_arrays/tb.sv"], [], stem)
    if all(code == 2 and re.search(r"cannot load DPI library .*'?_sv\w+", log, re.DOTALL) for code, log in runs.values()):
        raise NotRun("gap G2: this kirimasim executable does not export the functions of svdpi.h")
    for kind, name in (("dynamic", "dynamic array"), ("queue", "queue")):
        code, log, _ = trial.simulate(f"gap_{kind}", ["--top=tb", f"dpi_arrays/gap_{kind}.sv", "-sv_lib", str(stem)])
        trial.check(f"a {name} goes in", code == 0 and log.splitlines().count("f130f21e") == 1, f"exit code {code}")
    expected = ["crc_up=e3069283", "crc_down=e3069283", "fill_wrong=00000000"]
    for origin, (code, log) in runs.items():
        printed = re.findall(r"^(?:crc|fill)\w*=\w+$", log, re.MULTILINE)
        trial.check(f"{origin}: fixed-size arrays go in and come out", code == 0 and printed == expected,
                    f"exit code {code}: {' '.join(printed)}")


def unr_scan(trial: Trial) -> None:
    """The input form of kirimasim-unr: scan sorts hit and missed covers, and refuses an option it does not know."""
    home = toolchain.find_repository("kirimasim-unr")
    if home is None:
        raise NotRun("kirimasim-unr is not found: set KIRIMA_TOOLS")
    trial.check("kirimasim-unr is at the pinned commit",
                toolchain.repository_commit(home) == trial.lock["kirimasim-unr"]["commit"])
    # --result is an absolute path here, and then UNR accepts only absolute paths of the sources.
    sources = [str(HERE / "unr_toy" / name) for name in ("toy.sv", "tb.sv")]
    for label, extra, expected, said in (("plain", [], 0, "scan"), ("timescale", ["--timescale=1ns/1ps"], 2, "--timescale")):
        coverage = trial.work / f"{label}.coverage.json"
        code, _, _ = trial.simulate(label, [*extra, "--top=tb", *sources, f"--coverage={coverage}"])
        trial.check(f"{label}: the simulation ends with 0", code == 0, f"exit code {code}")
        plan = trial.work / f"{label}.plan.json"
        plan.write_text(json.dumps(unr_plan(label, coverage, sources), indent=2), encoding="utf-8")
        out = trial.work / f"{label}.scan"
        code, log = trial.run(f"{label}.unr", [sys.executable, "-m", "kirimasim_unr", "scan", str(plan), "--out", str(out)], home)
        trial.check(f"{label}: scan ends with {expected}", code == expected and said in log, f"exit code {code}")
        if expected == 0 and (out / "report.json").is_file():
            counts = json.loads((out / "report.json").read_text(encoding="utf-8"))["scan_counts"]
            trial.check("1 cover is hit and 3 are missed", counts.get("HIT") == 1 and counts.get("MISS") == 3, str(counts))


def unr_plan(label: str, coverage: Path, sources: list[str]) -> dict[str, Any]:
    covers = json.loads(coverage.read_text(encoding="utf-8"))["directives"]
    return {
        "schema": "kirimasim-unr.plan/1",
        "simulation": {"result": f"{label}.result.json", "coverage": coverage.name, "top": "tb", "instance": "tb.dut",
                       "sources": sources},
        "formal": {"top": "toy", "source": sources[0], "clock": "clk", "edge": "posedge", "initial": "declared_or_free",
                   "inputs": [{"name": "rst_n", "width": 1}, {"name": "start", "width": 1}], "assumptions": [],
                   "depth": 8, "backends": ["informal", "native"], "timeout_s": 60},
        "targets": [{"id": item["name"].rsplit(".", 1)[1], "kind": item["kind"], "name": item["name"],
                     "source": item["source"], "label": item["name"].rsplit(".", 1)[1]} for item in covers],
    }


TRIALS: dict[str, Callable[[Trial], None]] = {
    "registers": registers, "selection": selection, "randomize": randomize, "bind_dpi": bind_dpi,
    "dpi_arrays": dpi_arrays, "unr_scan": unr_scan}


def perform(name: str, work: Path) -> Trial:
    trial = Trial(name, work)
    try:
        TRIALS[name](trial)
    except (NotRun, toolchain.NotRun) as missing:
        trial.not_run = str(missing)
    except (toolchain.ToolError, subprocess.TimeoutExpired, OSError, ValueError, KeyError) as error:
        trial.check("the trial runs to its end", False, f"{type(error).__name__}: {error}")
    return trial


def main() -> int:
    parser = argparse.ArgumentParser(description="Run the trials of M0 and check each result.")
    parser.add_argument("--out", type=Path, required=True, help="a new directory for logs and results")
    parser.add_argument("--only", nargs="+", choices=list(TRIALS), default=list(TRIALS), help="the trials to run")
    options = parser.parse_args()
    out = options.out.resolve()
    if out.exists():
        parser.error(f"{options.out} exists already; name a new directory")
    with ThreadPoolExecutor(max_workers=4) as pool:
        trials = list(pool.map(lambda name: perform(name, out / name), options.only))
    for trial in trials:
        state = "not run" if trial.not_run else "pass" if trial.passed else "FAIL"
        print(f"{state:<8} {trial.name}{': ' + trial.not_run if trial.not_run else ''}")
        for what, met, detail in trial.checks:
            print(f"    {'ok  ' if met else 'FAIL'} {what}{' (' + detail + ')' if detail else ''}")
        for note in trial.notes:
            print(f"         {note}")
    if any(not trial.passed and not trial.not_run for trial in trials):
        return 1
    return 3 if any(trial.not_run for trial in trials) else 0


if __name__ == "__main__":
    sys.exit(main())
