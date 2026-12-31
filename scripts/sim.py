# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Builds the testbenches of tb/sim.toml and runs their tests on kirimasim (section 10 of docs/PLAN.md).

A build is saved once, and every run loads it instead of the sources. A digest of everything that went into it is
kept beside it, so a build whose sources, options or tools have changed is made again and never used by mistake.
`dv.py build`, `dv.py sim` and regress/runners/sim.py call this module.
"""

from __future__ import annotations

import contextlib
import fcntl
import hashlib
import json
import re
import secrets
import shlex
import subprocess
import tomllib
from dataclasses import dataclass, replace
from pathlib import Path
from typing import Any, Iterable, Iterator

import perf
import toolchain
import verdict
from toolchain import ROOT, NotRun, ToolError

SCHEMA = "kirimasim-uvm-template.sim/1"
RUN_SCHEMA = "kirimasim-uvm-template.run/1"
SIM_FILE = ROOT / "tb" / "sim.toml"
BLOCKS_FILE = ROOT / "docs" / "strategy" / "blocks.toml"
BUILDS = ROOT / "work" / "build"
CODE_COVERAGE = "--code-coverage=line,branch,toggle"
MAX_TIME = "50ms"               # of simulated time, for a test that names no other limit
NAME = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
TIMEOUT = 600                   # seconds for a run by itself
RECIPE = 2                      # raise it when the way of building changes, so that older builds are made again
STATEMENT = re.compile(r"^\s*(\w+)\s*:\s*(assert|assume|cover)\b")
LABELS = re.compile(r"^\s*(\w+)\s*:\s*(assert|cover)\b", re.MULTILINE)
# kirimasim names the place of a failed assertion. Its message stands there too when the assertion has one
FAILED_PLACE = re.compile(r"^(\S+?):(\d+)(?::\d+)?: error: Assertion failed", re.MULTILINE)
FAILED_MESSAGE = re.compile(r": error: (?:\S+: )?(\w+): ")
COVERGROUPS = re.compile(r"^\s*covergroup\s+(\w+)", re.MULTILINE)

BUILD_KEYS = {"name": str, "base": str, "top": str, "design": str, "files": list, "include": list, "defines": list, "dpi": list, "scope": str, "fails": str}
TEST_KEYS = {"name": str, "build": str, "kind": str, "max_time": str, "inputs": dict}
RESERVED_INPUTS = {"PERF_FILE", "DV_SYNC_RANDOM", "DV_SYNC_SEED"}
WAVES = "waves.fst"
# What a run writes. They are taken away before it, so that an old file can never pass for a new one
OUTPUTS = ("run.log", "result.json", "run.json", "inputs.json", "coverage.json", WAVES, perf.PERF_FILE, perf.MEASUREMENTS_FILE)


@dataclass(frozen=True)
class Build:
    name: str
    top: str
    design: tuple[str, ...]       # the files of the design
    files: tuple[str, ...]        # the same, then those of the testbench
    include: tuple[str, ...]
    defines: tuple[str, ...]
    dpi: tuple[str, ...]
    scope: str
    fails: str = ""               # the error with which it has to stop, for a value that the design refuses
    uvm: str = "accellera"


@dataclass(frozen=True)
class Test:
    name: str
    build: str
    kind: str
    max_time: str
    inputs: tuple[tuple[str, str], ...] = ()


@dataclass(frozen=True)
class Labels:
    """The names that a plan may refer to."""
    asserts: frozenset[str]
    covers: frozenset[str]
    groups: frozenset[str]


@dataclass(frozen=True)
class Outcome:
    passed: bool
    reasons: list[str]
    out: Path
    sync_stages: dict[str, int] | None = None
    inputs_sha256: str | None = None
    digest: str = ""


# The list of the builds and the tests ------------------------------------------------------------------------


def load(path: Path = SIM_FILE, blocks: Path = BLOCKS_FILE, *, uvm: str = "accellera") -> tuple[dict[str, Build], dict[str, Test]]:
    """Read tb/sim.toml. Anything that is unknown, missing or named twice is an error."""
    try:
        with open(path, "rb") as file:
            data = tomllib.load(file)
    except (OSError, tomllib.TOMLDecodeError) as error:
        raise ToolError(f"{path.name}: {error}") from error
    if data.get("schema") != SCHEMA:
        raise ToolError(f"{path.name}: the schema is {data.get('schema')!r}, not {SCHEMA!r}")
    unknown = set(data) - {"schema", "build", "test"}
    if unknown:
        raise ToolError(f"{path.name}: unknown: {', '.join(sorted(unknown))}")
    rows: dict[str, dict[str, Any]] = {}
    for entry in data.get("build", []):
        name = _checked(path, "build", entry, BUILD_KEYS, rows)
        if "base" in entry:
            if entry["base"] not in rows:
                raise ToolError(f"{path.name}: build {name}: its base {entry['base']} does not come before it")
            entry = {**rows[entry["base"]], **entry}
        rows[name] = entry
    builds = {name: with_uvm(_build(path, entry, blocks), uvm) for name, entry in rows.items()}
    tests: dict[str, Test] = {}
    for entry in data.get("test", []):
        name = _checked(path, "test", entry, TEST_KEYS, tests)
        for key in ("build", "kind"):
            if key not in entry:
                raise ToolError(f"{path.name}: test {name} has no {key}")
        if entry["build"] not in builds:
            raise ToolError(f"{path.name}: test {name}: there is no build {entry['build']}")
        if builds[entry["build"]].fails:
            raise ToolError(f"{path.name}: test {name}: the build {entry['build']} has to fail, so no test runs on it")
        if entry["kind"] not in verdict.KINDS:
            raise ToolError(f"{path.name}: test {name}: the kind {entry['kind']} is none of {', '.join(verdict.KINDS)}")
        declared = []
        for key, value in sorted(entry.get("inputs", {}).items()):
            if not NAME.fullmatch(key) or key.startswith("UVM_") or key in RESERVED_INPUTS:
                raise ToolError(f"{path.name}: test {name}: invalid or reserved input name {key!r}")
            if (not isinstance(value, str) or not value.isprintable() or not value or Path(value).is_absolute()
                    or ".." in Path(value).parts or "\\" in value):
                raise ToolError(f"{path.name}: test {name}: input {key} needs a project-relative file name")
            declared.append((key, Path(value).as_posix()))
        tests[name] = Test(name, entry["build"], entry["kind"], entry.get("max_time", MAX_TIME), tuple(declared))
    return builds, tests


def _checked(path: Path, what: str, entry: dict[str, Any], keys: dict[str, type], seen: dict[str, Any]) -> str:
    name = entry.get("name")
    if not isinstance(name, str) or not NAME.fullmatch(name):
        raise ToolError(f"{path.name}: a {what} has the name {name!r}; use letters, digits and _")
    if name in seen:
        raise ToolError(f"{path.name}: two entries of {what} have the name {name}")
    for key, value in entry.items():
        if key not in keys:
            raise ToolError(f"{path.name}: {what} {name}: unknown key {key}")
        if not isinstance(value, keys[key]) or isinstance(value, list) and not all(isinstance(item, str) for item in value):
            raise ToolError(f"{path.name}: {what} {name}: {key} has the wrong type")
    return name


def _build(path: Path, entry: dict[str, Any], blocks: Path) -> Build:
    name = entry["name"]
    if "top" not in entry:
        raise ToolError(f"{path.name}: build {name} has no top")
    design = _design(entry["design"], blocks) if "design" in entry else []
    files = [*design, *entry.get("files", [])]
    for file in (*files, *entry.get("dpi", [])):
        if not (ROOT / file).is_file():
            raise ToolError(f"{path.name}: build {name}: there is no file {file}")
    for directory in entry.get("include", []):
        if not (ROOT / directory).is_dir():
            raise ToolError(f"{path.name}: build {name}: there is no directory {directory}")
    return Build(name, entry["top"], tuple(design), tuple(files), tuple(entry.get("include", [])), tuple(entry.get("defines", [])), tuple(entry.get("dpi", [])), entry.get("scope", entry["top"]), entry.get("fails", ""))


def _design(name: str, blocks: Path) -> list[str]:
    with open(blocks, "rb") as file:
        for block in tomllib.load(file)["block"]:
            if block["name"] == name:
                return list(block["sources"])
    raise ToolError(f"{blocks.name} has no block {name}")


def labels(builds: Iterable[Build]) -> Labels:
    """The labels of the assertions and covers, and the covergroups, in the sources of the builds."""
    files = {ROOT / name for build in builds for name in build.files}
    files |= {path for build in builds for name in build.include for path in (ROOT / name).rglob("*.sv*")}
    found: dict[str, set[str]] = {"assert": set(), "cover": set()}
    groups: set[str] = set()
    for path in sorted(files):
        text = path.read_text(encoding="utf-8")
        for label, kind in LABELS.findall(text):
            found[kind].add(label)
        groups |= set(COVERGROUPS.findall(text))
    return Labels(frozenset(found["assert"]), frozenset(found["cover"]), frozenset(groups))


def failed_assertions(log: str) -> set[str]:
    """The labels of the assertions that a log reports: those that start a message, and those at the places it names."""
    return set(FAILED_MESSAGE.findall(log)) | labels_at_places(log, ROOT)


def labels_at_places(log: str, root: Path) -> set[str]:
    """The labels of the failed assertions without a message. The log gives their lines in the sources below `root`."""
    found = set()
    for name, number in set(FAILED_PLACE.findall(log)):
        lines = (root / name).read_text(encoding="utf-8").splitlines()
        # A property may go over several lines, and its label stands on the first one
        for line in reversed(lines[max(0, int(number) - 4):int(number)]):
            if label := STATEMENT.match(line):
                if label[2] != "cover":
                    found.add(label[1])
                break
    return found


# Builds --------------------------------------------------------------------------------------------------------


def with_uvm(build: Build, mode: str) -> Build:
    if mode not in toolchain.UVM_MODES:
        raise ToolError(f"unknown UVM mode {mode!r}")
    return replace(build, uvm=mode)


def tools(mode: str) -> tuple[Path, Path]:
    kirimasim = toolchain.find_kirimasim()
    if kirimasim is None:
        raise NotRun("kirimasim is not found. Put it on PATH or name it in KIRIMASIM")
    uvm = toolchain.find_uvm(toolchain.load_lock(), mode)
    if uvm is None:
        raise NotRun(f"the UVM release is not here: {toolchain.no_uvm(mode)}")
    return kirimasim, uvm


def coverage_options(build: Build) -> list[str]:
    """The same for the build and for the run: kirimasim refuses a saved design with another selection."""
    return [CODE_COVERAGE, f"--coverage-scope={build.scope}"]


def arguments(build: Build, uvm: Path) -> list[str]:
    fixes = ["-DKIRIMA_UVM_FIX_ALL"] if build.uvm == "kirima-fix" else []
    return ["--timescale=1ns/1ps", f"--top={build.top}", *fixes, *(f"-D{define}" for define in build.defines), f"+incdir+{uvm / 'src'}", "--uvm-dpi",
            *(f"+incdir+{directory}" for directory in build.include), str(uvm / "src" / "uvm_pkg.sv"), *build.files]


def _source_tree(directory: str, kind: str) -> str:
    """A recursive input must never include the cache that stores its own digest."""
    path = (ROOT / directory).resolve()
    cache = BUILDS.resolve()
    if cache.is_relative_to(path) or path.is_relative_to(cache):
        raise ToolError(f"{kind} directory {directory!r} overlaps {_shown(cache)}. "
                        "Keep include files and DPI sources in separate source directories such as rtl/ and dpi/")
    return toolchain.sha256_tree(path)


def digest(build: Build, coverage: bool, kirimasim: Path, uvm: Path) -> str:
    """One hash over the options, the tools and the content of every file that the build may read."""
    parts: list[Any] = [RECIPE, *([build.uvm] if build.uvm != "accellera" else []), arguments(build, Path("uvm")), coverage_options(build) if coverage else [], list(toolchain.kirimasim_version(kirimasim)), toolchain.sha256_tree(uvm / "src")]
    parts += [[name, toolchain.sha256_file(ROOT / name)] for name in (*build.files, *build.dpi)]
    parts += [[name, _source_tree(name, "include")] for name in build.include]
    # A C++ source may include a header that stands beside it
    parts += [[str(directory), _source_tree(str(directory), "DPI source")] for directory in sorted({Path(name).parent for name in build.dpi})]
    return hashlib.sha256(json.dumps(parts).encode()).hexdigest()


def build_directory(build: Build, coverage: bool) -> Path:
    suffix = "" if build.uvm == "accellera" else f"-{build.uvm}"
    return BUILDS / (build.name + suffix + ("-cov" if coverage else ""))


@contextlib.contextmanager
def ready(build: Build, coverage: bool) -> Iterator[tuple[Path, str, bool]]:
    """The directory of a build that fits the sources, its digest, and whether it was made just now.

    The build does not change inside the `with`: any number of runs share it, and a process that has to build
    waits until they have ended.
    """
    if build.fails:
        raise ToolError(f"the build {build.name} has to fail, so nothing runs on it")
    kirimasim, uvm = tools(build.uvm)
    directory = build_directory(build, coverage)
    directory.mkdir(parents=True, exist_ok=True)
    made = False
    with open(directory.with_name(directory.name + ".lock"), "w", encoding="utf-8") as lock:
        while True:
            fcntl.flock(lock, fcntl.LOCK_SH)
            wanted = digest(build, coverage, kirimasim, uvm)
            if _digest_of(directory) == wanted:
                break
            fcntl.flock(lock, fcntl.LOCK_UN)
            fcntl.flock(lock, fcntl.LOCK_EX)
            if _digest_of(directory) != wanted:       # another process may have built it in the meantime
                if made:
                    raise ToolError(f"the inputs of build {build.name} changed during compilation. Check the source directories and retry")
                _compile(build, coverage, directory, wanted, kirimasim, uvm)
                made = True
        yield directory, wanted, made


def refusal(build: Build, out: Path | None = None) -> list[str]:
    """What is wrong with a build that has to fail: nothing when it stops in the elaboration with its error."""
    kirimasim, uvm = tools(build.uvm)
    out = (out or build_directory(build, False)).resolve()
    out.mkdir(parents=True, exist_ok=True)
    (out / "result.json").unlink(missing_ok=True)
    # Not --dump-sir: without the error this command would simulate, and the result would say so
    with open(out / "build.log", "wb") as log:
        code = subprocess.run([str(kirimasim), *arguments(build, uvm), f"--max-time={MAX_TIME}", f"--result={out / 'result.json'}"], cwd=ROOT, stdout=log, stderr=subprocess.STDOUT).returncode
    result = verdict.read_result(out / "result.json") or {}
    errors = [line for line in (out / "build.log").read_text(encoding="utf-8", errors="replace").splitlines() if " error: " in line]
    reasons = [] if code != 0 else ["the build did not fail"]
    if result.get("stage") != "elaboration":
        reasons.append(f"it ended in the stage {result.get('stage')}, and not in the elaboration")
    if not any(build.fails in line for line in errors):       # a tool may report other errors of the same value before it
        reasons.append(f"none of its {len(errors)} errors is {build.fails!r}")
    return reasons


def _compile(build: Build, coverage: bool, directory: Path, wanted: str, kirimasim: Path, uvm: Path) -> None:
    (directory / "build.json").unlink(missing_ok=True)
    command = [str(kirimasim), *arguments(build, uvm), *(coverage_options(build) if coverage else []), "--dump-sir=1"]
    if build.dpi:
        toolchain.build_dpi_library(kirimasim, [ROOT / name for name in build.dpi], directory / "libdpi")
        command += ["-sv_lib", str(directory / "libdpi")]
    with open(directory / "design.sir", "wb") as out, open(directory / "build.log", "wb") as log:
        done = subprocess.run(command, cwd=ROOT, stdout=out, stderr=log)
    if done.returncode != 0:
        lines = (directory / "build.log").read_text(encoding="utf-8", errors="replace").splitlines()
        first = [line for line in lines if "error:" in line][:5] or [line for line in lines[-5:] if line.strip()]
        detail = f"the build {build.name} failed with exit code {done.returncode}; its log is {_shown(directory / 'build.log')}"
        raise ToolError("\n  ".join([*first, detail]))
    if coverage:
        _write_hierarchy(build, directory, kirimasim, uvm)
    # Last, so that a build that was cut off has no digest
    (directory / "build.json").write_text(json.dumps({"build": build.name, "uvm": build.uvm, "coverage": coverage, "digest": wanted}, indent=2) + "\n", encoding="utf-8")


def _write_hierarchy(build: Build, directory: Path, kirimasim: Path, uvm: Path) -> None:
    """The file of each instance in the scope of the code coverage, which names its sources by number only."""
    command = [str(kirimasim), "inspect", *(word for word in arguments(build, uvm) if word != "--uvm-dpi"), f"--instance={build.scope}", "--depth=all", "--format=json"]
    done = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, errors="replace")
    if done.returncode != 0:
        raise ToolError(f"kirimasim inspect ended with {done.returncode}: {done.stderr.strip()[-400:]}")
    files = {item["path"]: item["location"]["file"] for item in json.loads(done.stdout)["instances"]}
    (directory / "hierarchy.json").write_text(json.dumps(files, indent=1) + "\n", encoding="utf-8")


def _digest_of(directory: Path) -> str | None:
    try:
        return json.loads((directory / "build.json").read_text(encoding="utf-8")).get("digest")
    except (OSError, json.JSONDecodeError, AttributeError):
        return None


def _shown(path: Path) -> str:
    return str(path.relative_to(ROOT)) if path.is_relative_to(ROOT) else str(path)


# Runs ------------------------------------------------------------------------------------------------------------


def run_seed(seed: int | None, sync_random: bool) -> int:
    """Only an opt-in run without an explicit seed draws a new simulation seed."""
    if seed is None:
        return secrets.randbits(32) if sync_random else 1
    if not 0 <= seed < 2**64:
        raise ToolError("the seed must be an unsigned 64-bit integer")
    return seed


def sync_arguments(seed: int) -> list[str]:
    return ["+DV_SYNC_RANDOM", f"+DV_SYNC_SEED={seed}"]


def sync_depths(log: str, seed: int) -> dict[str, int]:
    """Keep the choices made by dv_sync_bit, independently of initial block order."""
    stages = {}
    for line in log.splitlines():
        if not line.startswith("DV_SYNC "):
            continue
        found = re.fullmatch(r"DV_SYNC id=(.+) seed=([0-9]+) stages=([123])", line)
        if not found or found[2] != str(seed):
            raise ToolError(f"invalid synchronizer record for seed {seed}: {line}")
        if found[1] in stages:
            raise ToolError(f"duplicate synchronizer ID {found[1]}. Use a unique SYNC_ID or leave it empty for the instance path")
        stages[found[1]] = int(found[3])
    return dict(sorted(stages.items()))


def runtime_inputs(test: Test, out: Path) -> dict[str, dict[str, str]]:
    """Check and hash files for the selected test independently of the build cache."""
    inputs = {}
    for key, name in test.inputs:
        try:
            path = (ROOT / name).resolve(strict=True)
            if not path.is_relative_to(ROOT) or not path.is_file():
                raise ToolError(f"{test.name}: input {key} must be a regular file inside the project: {name}")
            if path.parent == out and path.name in OUTPUTS:
                raise ToolError(f"{test.name}: input {key} would be overwritten by the run: {name}")
            inputs[key] = {"path": name, "sha256": toolchain.sha256_file(path)}
        except (OSError, RuntimeError) as error:
            raise ToolError(f"{test.name}: cannot read input {key} from {name}: {error}") from error
    return inputs


def input_digest(inputs: dict[str, dict[str, str]]) -> str:
    return hashlib.sha256(json.dumps(inputs, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def run(build: Build, test: Test, seed: int, out: Path, *, coverage: bool = False, waves: bool = False, timeout: int | None = TIMEOUT,
        sync_random: bool = False, expect_inputs: str | None = None, config: Path = SIM_FILE) -> Outcome:
    """Run one test with one seed and judge it. The directory `out` gets the log, the results and the coverage."""
    out = out.resolve()
    inputs = runtime_inputs(test, out)
    fingerprint = input_digest(inputs) if inputs else None
    if expect_inputs is not None and expect_inputs != fingerprint:
        raise ToolError(f"{test.name}: runtime inputs changed since the original run. Check the names, paths and SHA-256 values")
    kirimasim, _ = tools(build.uvm)
    out.mkdir(parents=True, exist_ok=True)
    for name in OUTPUTS:
        (out / name).unlink(missing_ok=True)
    if inputs:
        # A regression job may time out before it can write run.json.
        (out / "inputs.json").write_text(json.dumps(inputs, indent=2) + "\n", encoding="utf-8")
    with ready(build, coverage) as (directory, build_digest, _):
        command = [str(kirimasim), f"--load-sir={directory / 'design.sir'}", "--uvm-dpi", f"+UVM_TESTNAME={test.name}", "+UVM_NO_RELNOTES", f"--seed={seed}",
                   "--fail-on-error", f"--max-time={test.max_time}", f"--result={out / 'result.json'}", f"+PERF_FILE={out / perf.PERF_FILE}"]
        if sync_random:
            command += sync_arguments(seed)
        command += [f"+{key}={entry['path']}" for key, entry in inputs.items()]
        if build.dpi:
            command += ["-sv_lib", str(directory / "libdpi")]
        if coverage:
            command += [*coverage_options(build), f"--coverage={out / 'coverage.json'}"]
        if waves:
            command.append(f"--wave={out / WAVES}")
        late = False
        with open(out / "run.log", "wb") as log:
            try:
                code = subprocess.run(command, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, timeout=timeout).returncode
            except subprocess.TimeoutExpired:
                code, late = -1, True
    text = (out / "run.log").read_text(encoding="utf-8", errors="replace")
    judged = verdict.judge(text, verdict.read_result(out / "result.json"), code, test.name, test.kind)
    reasons = [*([f"the run was stopped after {timeout} s"] if late else []), *judged.reasons]
    if inputs:
        try:
            if runtime_inputs(test, out) != inputs:
                reasons.append("runtime inputs changed during the run")
        except ToolError as error:
            reasons.append(str(error))
    if coverage and not (out / "coverage.json").is_file():
        reasons.append("the run wrote no coverage file")
    stages = {}
    if sync_random:
        try:
            stages = sync_depths(text, seed)
        except ToolError as error:
            reasons.append(str(error))
    try:
        perf.hand_over(out)
    except ToolError as error:
        reasons.append(str(error))
    record = {"schema": RUN_SCHEMA, "test": test.name, "build": build.name, "uvm": build.uvm, "seed": seed, "passed": not reasons, "reasons": reasons,
              "sync_random": sync_random, "sync_stages": stages,
              "error_ids": judged.error_ids, "coverage": coverage, "digest": build_digest}
    if inputs:
        record.update(inputs=inputs, inputs_sha256=fingerprint)
        if config.resolve() != SIM_FILE and config.resolve().is_relative_to(ROOT):
            record["file"] = config.resolve().relative_to(ROOT).as_posix()
    (out / "run.json").write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return Outcome(not reasons, reasons, out, stages if sync_random else None, fingerprint, build_digest)


def named(path: Path, entries: dict[str, Any], name: str) -> Any:
    """The build or the test of this name."""
    if name not in entries:
        raise ToolError(f"{_shown(path)} has no {name}. It has {', '.join(entries) or 'none'}")
    return entries[name]


def chosen(path: Path, builds: dict[str, Build], test: Test, name: str | None) -> Build:
    """The build on which a test runs: its own one, or another one with the same top."""
    build = named(path, builds, name or test.build)
    if build.top != builds[test.build].top:
        raise ToolError(f"the test {test.name} belongs to the top {builds[test.build].top}, and the build {build.name} has {build.top}")
    return build


def mode_args(uvm: str, sync_random: bool = False) -> str:
    return ("" if uvm == "accellera" else f" --uvm {uvm}") + (" --sync-random" if sync_random else "")


def again(test: Test, seed: int, path: Path, build: str = "", timeout: int = TIMEOUT, *, uvm: str = "accellera",
          sync_random: bool = False, coverage: bool = False, out: Path | None = None) -> str:
    """The command that repeats a run with waveforms."""
    return (f"python3 scripts/dv.py sim --test {test.name} --seed {seed} --waves" + (f" --build {build}" if build not in ("", test.build) else "")
            + ("" if path.resolve() == SIM_FILE else f" --file {shlex.quote(_shown(path.resolve()))}")
            + ("" if timeout == TIMEOUT else f" --timeout {timeout}") + mode_args(uvm, sync_random)
            + (" --cov" if coverage else "") + (f" --out {shlex.quote(_shown(out))}" if out else ""))


def wave_out(test: str, seed: int) -> Path:
    """Suggest a fresh directory outside the results of both standalone and regression runs."""
    base = ROOT / "work" / "waves" / f"{test}-{seed}"
    out = base
    number = 1
    while out.exists() or out.is_symlink():
        number += 1
        out = base.with_name(f"{base.name}-{number}")
    return out


def describe(test: Test, seed: int, outcome: Outcome, path: Path = SIM_FILE, build: str = "", timeout: int = TIMEOUT, *,
             uvm: str = "accellera", coverage: bool = False) -> list[str]:
    place = f"  {build}" if build not in ("", test.build) else ""
    lines = [f"{'pass' if outcome.passed else 'FAIL'}  {test.name}{place}  seed {seed}  {_shown(outcome.out)}"]
    randomized = outcome.sync_stages is not None
    if randomized:
        if outcome.sync_stages:
            lines.append(f"  {len(outcome.sync_stages)} synchronizers: see sync_stages in run.json")
        else:
            lines.append("  warning: no dv_sync_bit instances reported a depth. No synchronization delay was verified")
    if not outcome.passed:
        repeat = again(test, seed, path, build, timeout, uvm=uvm, sync_random=randomized, coverage=coverage, out=wave_out(test.name, seed))
        if outcome.inputs_sha256:
            repeat += f" --expect-inputs {outcome.inputs_sha256}"
        lines += [f"  {reason}" for reason in outcome.reasons] + [f"  again with waveforms: {repeat}"]
    return lines


def default_out(test: Test, seed: int, build: str = "", *, uvm: str = "accellera", sync_random: bool = False) -> Path:
    name = test.name if build in ("", test.build) else f"{test.name}-{build}"
    mode = "" if uvm == "accellera" else f"-{uvm}"
    sync = "-sync" if sync_random else ""
    return ROOT / "work" / "sim" / f"{name}{mode}{sync}-{seed}"
