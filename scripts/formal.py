# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Check the properties of the formal targets with both checkers, and compare their answers.

docs/strategy/blocks.toml names the targets: a block with the key `formal`, which is the number of samples to
look at, and each [[equivalence]]. The checkers take one file, so scripts/joined.py joins the sources of a target that has
other blocks inside. kirimasim-formal-native and kirimasim-formal get the same file and the same depth. They share neither
their reader of SystemVerilog nor their solver.

A target passes when every assertion holds up to the depth, every cover is reached, the case of every implication
occurs, and the two checkers do not contradict each other. A bounded result is no proof, except for a pair without
state, where one sample covers every input. A counterexample is replayed in kirimasim (scripts/replay.py).

The command is `dv.py formal`. It writes formal.json, the manifest that kirimasim-regress reads.
"""

from __future__ import annotations

import json
import re
import shlex
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass, field, replace as changed
from pathlib import Path
from typing import Any, Iterable, Sequence

import assess
import joined
import replay
import toolchain
from toolchain import NotRun, ToolError

MANIFEST = "kirimasim-regress.formal/1"
REPOSITORIES = {"native": "kirimasim-formal-native", "fork": "kirimasim-formal"}
CHECKERS = tuple(REPOSITORIES)
# The words of the manifest for what each checker says. A word that is not here is no answer.
NATIVE = {"BOUNDED_SAFE": "bounded", "FAILED": "violated", "COVERED": "reached", "NOT_REACHED": "unreached"}
FORK = {"bounded_proven": "bounded", "cex": "violated", "covered": "reached"}
GOOD = {"assert": "bounded", "cover": "reached"}
UNKNOWN = "unknown"
# kirimasim-formal's command line has fixed limits of time (G5), so its shell gets a script.
SCRIPT = """analyze -sv12 design.sv
elaborate -top {top} -disable_auto_bbox
clock clk
reset -none
set_engines informal-bmc
set_prove_cache off
puts "KF_INFO [get_design_info -json]"
puts "KF_ASSUME [get_property_list -include {{type assume}}]"
puts "KF_LEGAL [check_assumptions -depth {last}]"
prove -all -time_limit {seconds}s -total_time_limit {total}s -bound {last}
"""


@dataclass(frozen=True)
class Limits:
    seconds: int = 20   # for one question to a solver, or one property
    total: int = 240    # for one checker and one target


@dataclass(frozen=True)
class Target:
    name: str
    top: str
    source: Path
    depth: int
    refused_by: tuple[str, ...] = ()
    equivalence: bool = False
    cover_depth: int = 0         # a second run looks this far for the covers that the first does not reach
    joined: joined.Joined | None = None   # for a target with other blocks inside
    reset: str = ""              # the reset input, active low. A joined target that begins in reset is replayed with its inputs alone

    def depth_of(self, kind: str) -> int:
        return max(self.depth, self.cover_depth) if kind == "cover" else self.depth


@dataclass(frozen=True)
class Property:
    kind: str                    # assert or cover
    status: str                  # bounded, violated, reached, unreached or unknown
    sample: int | None = None    # where it fails, or is reached. The first sample is 0
    trigger: str | None = None   # the status of the case of an implication, from kirimasim-formal-native alone
    trace: Path | None = None    # the waveform


@dataclass
class Answer:
    state: str                   # done, refused, inconsistent or error
    detail: str = ""
    seconds: float = 0.0
    properties: dict[str, Property] = field(default_factory=dict)
    assumptions: frozenset[str] = frozenset()
    state_bits: int | None = None
    memory_bits: int | None = None
    report: Path | None = None


@dataclass
class Result:
    target: Target
    answers: dict[str, Answer]
    checks: list[dict[str, Any]] = field(default_factory=list)
    problems: list[str] = field(default_factory=list)
    notes: list[str] = field(default_factory=list)
    shown: list[replay.Shown] = field(default_factory=list)   # the counterexamples that the replay confirms


# The checkers ---------------------------------------------------------------------------------------------

def find(checker: str) -> Path:
    """The executable of a checker, in the clone of its repository under KIRIMA_TOOLS."""
    name = REPOSITORIES[checker]
    home = toolchain.find_repository(name)
    if home is None:
        raise NotRun(f"{name} is not found; set KIRIMA_TOOLS")
    places = sorted(home.glob("build*/kirimasim-formal-native")) if checker == "native" else [home / "target/release/informal"]
    built = [path for path in places if path.is_file()]
    if not built:
        raise NotRun(f"{name} is not built; docs/guide/formal-tools.md has the steps")
    return built[0]


def version(checker: str) -> str:
    home = toolchain.find_repository(REPOSITORIES[checker])
    return toolchain.repository_commit(home)[:12] if home else ""


def _limited(command: Sequence[str], out: Path, seconds: int) -> tuple[subprocess.CompletedProcess[str] | None, float]:
    start = time.monotonic()
    try:
        done = subprocess.run(command, cwd=out, capture_output=True, text=True, errors="replace", timeout=seconds)
    except subprocess.TimeoutExpired:
        return None, time.monotonic() - start
    return done, time.monotonic() - start


def run_native(executable: Path, target: Target, out: Path, limits: Limits) -> Answer:
    out.mkdir(parents=True)
    command = [str(executable), "--details", "--antecedents", "--query-timeout-ms", str(1000 * limits.seconds), "--total-timeout-s", str(limits.total),
               target.top, str(target.depth), str(target.source), "run"]
    done, seconds = _limited(command, out, limits.total + 60)
    if done is None:
        return Answer("error", f"no end within {limits.total + 60} s", seconds)
    (out / "output.log").write_text(done.stdout + done.stderr, encoding="utf-8")
    path = out / "run/report.json"
    if not path.is_file():
        said = next((line for line in reversed((done.stdout + done.stderr).splitlines()) if line.strip()), f"exit code {done.returncode}").strip()
        return Answer("refused" if done.returncode == 2 and said.startswith("invalid or unsupported:") else "error", said, seconds)
    try:
        return read_native(json.loads(path.read_text(encoding="utf-8")), target, seconds, path)
    except (ValueError, KeyError, TypeError) as error:
        return Answer("error", f"the report cannot be read: {error!r}", seconds)


def read_native(data: dict[str, Any], target: Target, seconds: float, path: Path) -> Answer:
    if data["schema"] != "kirimasim-formal/1" or data["top"] != target.top or data["depth"] != target.depth:
        raise ValueError("it is the report of something else")
    found = {}
    for entry in data["properties"]:
        status = NATIVE.get(entry["status"], UNKNOWN)
        if status in ("bounded", "unreached") and entry["checked_samples"] != target.depth:
            status = UNKNOWN
        trigger = entry.get("antecedent", {}).get("status")
        found[entry["id"]] = Property(entry["kind"], status, entry.get("sample"),
                                      {"REACHED": "reached", "NOT_REACHED": "unreached", None: None}.get(trigger, UNKNOWN))
    states = {name: signal["width"] for name, signal in data["signals"].items() if signal["kind"] == "state"}
    memory = sum(width for name, width in states.items() if name.endswith("]"))
    inconsistent = data["status"] == "INCONSISTENT"
    return Answer("inconsistent" if inconsistent else "done", f"no path beyond sample {data.get('first_illegal')}" if inconsistent else "", seconds,
                  found, frozenset(data["assumptions"]), sum(states.values()) - memory, memory, path)


def run_fork(executable: Path, target: Target, out: Path, limits: Limits) -> Answer:
    out.mkdir(parents=True)
    (out / "design.sv").write_bytes(target.source.read_bytes())
    last = target.depth - 1
    (out / "run.tcl").write_text(SCRIPT.format(top=target.top, last=last, seconds=limits.seconds, total=limits.total), encoding="utf-8")
    done, seconds = _limited([str(executable), "shell", "run.tcl", "--workdir", "work", "--report-json", "raw.json"], out, limits.total + 60)
    if done is None:
        return Answer("error", f"no end within {limits.total + 60} s", seconds)
    said = done.stdout + done.stderr
    (out / "output.log").write_text(said, encoding="utf-8")
    raw = out / "raw.json"
    if done.returncode != 0 or not raw.is_file():
        line = next((line.strip() for line in said.splitlines() if re.search(r"\b(?:error|unsupported)\b", line, re.IGNORECASE)), f"exit code {done.returncode}")
        # It says this in the two steps that read the design. Later faults are faults of the run.
        read = "KF_INFO" in said
        return Answer("error" if read else "refused", line.replace(str(out) + "/", ""), seconds)
    try:
        return read_fork(json.loads(raw.read_text(encoding="utf-8")), done.stdout, target, seconds, out)
    except (ValueError, KeyError, TypeError, AttributeError) as error:
        return Answer("error", f"the report cannot be read: {error!r}", seconds)


def read_fork(data: dict[str, Any], log: str, target: Target, seconds: float, out: Path) -> Answer:
    if data["schema"] != "informal.shell/1" or data["top"] != target.top:
        raise ValueError("it is the report of something else")
    prefix, last = target.top + ".", target.depth - 1
    found = {}
    for entry in data["properties"]:
        status, name = FORK.get(entry["status"], UNKNOWN), entry["name"].removeprefix(prefix)
        if status == "bounded" and entry["depth"] != last:
            status = UNKNOWN
        trace = out / f"work/{entry['name']}.vcd"
        shown = status in ("violated", "reached")
        found[name] = Property(entry["kind"], status, entry["depth"] if shown else None, None, trace if shown and trace.is_file() else None)
    legal = int(re.search(r"^KF_LEGAL (-?\d+)$", log, re.MULTILINE)[1])
    assumed = re.search(r"^KF_ASSUME(.*)$", log, re.MULTILINE)[1].split()
    design, _ = json.JSONDecoder().raw_decode(log, log.index("{", log.index("KF_INFO")))
    memory = sum(item["words"] * item["width"] for item in design["design"]["memories"])
    # With assumptions that contradict each other, every assertion would count as bounded.
    inconsistent = legal < last
    return Answer("inconsistent" if inconsistent else "done", f"no path beyond sample {legal}" if inconsistent else "", seconds, found,
                  frozenset(name.removeprefix(prefix) for name in assumed), design["design"]["flop_bits"], memory, out / "raw.json")


RUN = {"native": run_native, "fork": run_fork}


# The targets ----------------------------------------------------------------------------------------------

def miter(name: str, tops: Sequence[str], sources: Sequence[Path], root: Path, kirimasim: Path, out: Path) -> Target:
    """Two modules side by side on the same inputs, with one assertion for each output."""
    ports = []
    for top in tops:
        facts = assess.inspect(kirimasim, {"top": top, "sources": [str(path) for path in sources]}, root, 60)["ports"]
        if facts["state"] != "measured":
            raise ToolError(f"{name}: kirimasim does not read {top}: {facts['detail']}")
        ports.append(facts["value"])
    if ports[0] != ports[1]:
        raise ToolError(f"{name}: {tops[0]} and {tops[1]} have different ports")
    given = [port for port in ports[0] if port["direction"] == "input"]
    made = [port for port in ports[0] if port["direction"] == "output"]
    out.mkdir(parents=True, exist_ok=True)
    lines = [path.read_text(encoding="utf-8").rstrip() + "\n" for path in sources]
    lines += ["module miter (", "  input logic clk,", ",\n".join(f"  input logic [{port['width'] - 1}:0] {port['name']}" for port in given), ");"]
    lines += [f"  wire [{port['width'] - 1}:0] a_{port['name']}, b_{port['name']};" for port in made]
    for side, top in zip("ab", tops):
        pins = [f".{port['name']}({port['name']})" for port in given] + [f".{port['name']}({side}_{port['name']})" for port in made]
        lines.append(f"  {top} u_{side} ({', '.join(pins)});")
    lines += [f"  ap_same_{port['name']}: assert property (@(posedge clk) a_{port['name']} == b_{port['name']});" for port in made]
    path = out / "miter.sv"
    path.write_text("\n".join([*lines, "endmodule", ""]), encoding="utf-8")
    return Target(name, "miter", path, 2, equivalence=True)


def _read(blocks_file: Path) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    try:
        return assess.read_blocks(blocks_file), assess.read_pairs(blocks_file)
    except assess.BlocksError as error:
        raise ToolError(str(error)) from error


def target_of(block: dict[str, Any], blocks: Sequence[dict[str, Any]], root: Path, out: Path, kirimasim: Path | None) -> Target:
    """The target of a block with the key formal. The joined file of a block with other blocks inside goes into `out`."""
    name, refused_by, cover_depth = block["name"], tuple(block.get("refused_by", ())), block.get("formal_covers", 0)
    if not assess.is_joined(block):
        return Target(name, block["top"], (root / block["sources"][0]).resolve(), block["formal"], refused_by, cover_depth=cover_depth)
    if kirimasim is None:
        raise NotRun("kirimasim is not found; it names the instances of a formal target of several files")
    wrapper = block.get("formal_wrapper")
    top, sources = Path(wrapper).stem if wrapper else block["top"], [*block["sources"], *([wrapper] if wrapper else [])]
    absent = [source for source in sources if not (root / source).is_file()]
    if absent:
        raise ToolError(f"{name}: there is no file {', '.join(absent)}")

    def inner(module: str, files: Sequence[str]) -> dict[str, tuple[str, dict[str, str]]]:
        said = assess.inspect(kirimasim, {"top": module, "sources": files}, root, 60, lambda text: {"inner": assess.inner(text), "parameters": assess.from_inspect(text, "")["parameters"]})
        if "inner" not in said:
            raise ToolError(f"{name}: kirimasim does not read {module}: {said['ports']['detail']}")
        defaults[module] = {item["name"]: item["value"] for item in said["parameters"]["value"]}
        return said["inner"]
    defaults: dict[str, dict[str, str]] = {}
    found = inner(top, sources)
    prefix = ""
    if wrapper:
        places = [path for path, (module, _) in found.items() if module == block["top"]]
        if len(places) != 1:
            raise ToolError(f"{name}: {wrapper} has {len(places)} instances of {block['top']}, and a wrapper has one")
        prefix = places[0] + "."
    # What a target shows under the rules of a wrapper holds under these rules alone, so such a target does not count here.
    own = {other["top"]: other for other in blocks if "formal" in other and "formal_wrapper" not in other and other["name"] != name}
    shown = set()
    for module in {module for module, _ in found.values()} & set(own) - {block["top"]}:
        used = [parameters for of, parameters in found.values() if of == module]
        if any(used):
            inner(module, own[module]["sources"])
        if all(parameters == defaults.get(module, {}) for parameters in used):
            shown.add(module)
    try:
        made = joined.join([(source, (root / source).read_text(encoding="utf-8")) for source in sources], top, {path: module for path, (module, _) in found.items()},
                           whole=(block["top"],), shown=shown, assumed=[prefix + path for path in block.get("formal_assumed", ())])
    except ToolError as error:
        raise ToolError(f"{name}: {error}") from error
    out.mkdir(parents=True, exist_ok=True)
    (out / joined.NAME).write_text(made.text, encoding="utf-8")
    return Target(name, top, out / joined.NAME, block["formal"], refused_by, cover_depth=cover_depth, joined=made, reset=block.get("reset", ""))


def names(blocks_file: Path) -> list[str]:
    """Every block with the key formal, and every equivalence."""
    blocks, pairs = _read(blocks_file)
    return [block["name"] for block in blocks if "formal" in block] + [pair["name"] for pair in pairs]


def labels(blocks_file: Path, root: Path) -> tuple[set[str], set[str]]:
    """The assertions and the covers of the formal targets, without the paths of inner blocks. The contract of an inner block
    is an assertion in the block around it, and its case is a cover (scripts/joined.py)."""
    asserts: set[str] = set()
    covers: set[str] = set()
    for block in _read(blocks_file)[0]:
        if "formal" not in block:
            continue
        files = [*block["sources"], *([block["formal_wrapper"]] if "formal_wrapper" in block else [])]
        for name in files:
            for label, kind, body in joined.STATEMENT.findall(joined.bare((root / name).read_text(encoding="utf-8"))):
                if kind == "cover":
                    covers.add(label)
                elif kind == "assert":
                    asserts.add(label)
                elif name != files[-1] and not joined.is_first(joined.case_of(body)):  # the last file has the top
                    asserts.add(label)
                    covers.add(joined.CASE + label)
    return asserts, covers


def targets(blocks_file: Path, wanted: Iterable[str] | None, root: Path, out: Path) -> list[Target]:
    """The targets with these names, or all. A pair of an [[equivalence]] is made here, in `out`."""
    blocks, pairs = _read(blocks_file)
    chosen, wanted = names(blocks_file), list(wanted or ())
    by_name = {block["name"]: block for block in blocks}
    # A block with a twin is compared at its full width only by name: a checker may find a difference there, and no equality.
    known = chosen + [block["name"] for block in blocks if "same_as" in block]
    unknown = [name for name in wanted if name not in known]
    if unknown:
        raise ToolError(f"there is no formal target {', '.join(unknown)}; the targets are {', '.join(known)}")
    kirimasim = toolchain.find_kirimasim()
    found = []
    for name in dict.fromkeys(wanted or chosen):
        if name in by_name and "formal" in by_name[name]:
            found.append(target_of(by_name[name], blocks, root, (out / name / "made").resolve(), kirimasim))
            continue
        if kirimasim is None:
            raise NotRun("kirimasim is not found; it reads the ports of the two modules of an equivalence")
        made = (out / name / "made").resolve()
        if name in by_name:
            both = [by_name[name], by_name[by_name[name]["same_as"]]]
            sources = [root / source for source in dict.fromkeys(source for block in both for source in block["sources"])]
            tops = [block["top"] for block in both]
        else:
            pair = next(pair for pair in pairs if pair["name"] == name)
            script, *arguments = pair["script"]
            done = subprocess.run([sys.executable, str(root / script), *arguments, "--out", str(made)], cwd=root, capture_output=True, text=True, timeout=300)
            if done.returncode != 0:
                raise ToolError(f"{name}: {script} ended with {done.returncode}: {(done.stderr or done.stdout).strip()[-300:]}")
            sources, tops = [made / source for source in pair["sources"]], pair["tops"]
        found.append(miter(name, tops, sources, root, kirimasim, made))
    return found


# The facts for the assessment -----------------------------------------------------------------------------

def probe(block: dict[str, Any], ports: list[dict[str, Any]], root: Path) -> tuple[str, str]:
    """One file with the block and a cover that always holds, and its top. It shows whether a checker takes the block."""
    text = "".join((root / source).read_text(encoding="utf-8").rstrip() + "\n" for source in block["sources"])
    if "clock" in block:
        module = re.search(rf"\bmodule\s+{re.escape(block['top'])}\b.*?\bendmodule\b", text, re.DOTALL)
        if module is None:
            raise ToolError(f"{block['name']}: the sources have no module {block['top']}")
        end = module.end() - len("endmodule")
        return text[:end] + f"  cp_probe: cover property (@(posedge {block['clock']}) 1'b1);\n" + text[end:], block["top"]
    lines = ["module probe_top (", "  input logic clk,", ",\n".join(f"  {port['direction']} wire [{port['width'] - 1}:0] {port['name']}" for port in ports), ");",
             f"  {block['top']} u ({', '.join('.{0}({0})'.format(port['name']) for port in ports)});", "  cp_probe: cover property (@(posedge clk) 1'b1);", "endmodule", ""]
    return text + "\n".join(lines), "probe_top"


def facts(block: dict[str, Any], ports: assess.Fact, root: Path, out: Path, executables: dict[str, Path], seconds: int, max_depth: int | None,
          target: Target | None = None) -> dict[str, assess.Fact]:
    """Which checkers take the block, its bits of state, and the greatest of the depths 4, 8, 16 and so on at which
    each has an answer for every assertion.
    A depth depends on the machine and on what else it does, so it is measured only when a greatest depth is given, for `target`."""
    found: dict[str, assess.Fact] = {}
    if ports["state"] != "measured":
        return found
    out.mkdir(parents=True)
    text, top = probe(block, ports["value"], root)
    (out / "probe.sv").write_text(text, encoding="utf-8")
    limits, sizes = Limits(seconds, seconds), {}
    for checker, executable in executables.items():
        name = REPOSITORIES[checker]
        answer = RUN[checker](executable, Target(block["name"], top, out / "probe.sv", 2), out / checker, limits)
        if answer.state not in ("done", "inconsistent"):
            found[f"accepts.{checker}"] = {"state": answer.state, "tool": name, "detail": answer.detail}
            continue
        found[f"accepts.{checker}"] = assess.measured(True, name)
        sizes[name] = (answer.state_bits, answer.memory_bits)
        if max_depth is None or target is None:
            found[f"depth.{checker}"] = {"state": "not_run", "detail": "no greatest depth was given" if "formal" in block else "the block has no properties for a checker"}
            continue
        depth, reached = 4, 0
        while depth <= max_depth:
            answer = RUN[checker](executable, changed(target, depth=depth), out / f"{checker}_{depth}", limits)
            # Covers say nothing here: kirimasim-formal has one word for a cover that it does not reach and for no answer in time.
            if answer.state != "done" or any(item.status == UNKNOWN for item in answer.properties.values() if item.kind == "assert"):
                break
            depth, reached = 2 * depth, depth
        found[f"depth.{checker}"] = assess.measured(reached, name) if reached else {"state": "timeout", "tool": name, "detail": f"no answer for 4 samples within {seconds} s"}
    if len(set(sizes.values())) == 1:
        bits, memory = next(iter(sizes.values()))
        found |= {"state_bits": assess.measured(bits, " and ".join(sizes)), "memory_bits": assess.measured(memory, " and ".join(sizes))}
    elif sizes:
        said = "; ".join(f"{name}: {bits} and {memory} of memories" for name, (bits, memory) in sizes.items())
        found |= dict.fromkeys(("state_bits", "memory_bits"), {"state": "error", "tool": " and ".join(sizes), "detail": f"the checkers count different bits: {said}"})
    return found


# The judgement --------------------------------------------------------------------------------------------

def combine(known: dict[str, Property]) -> tuple[Property | None, tuple[str, ...], str]:
    """What the checkers together say of one property, the checkers that say it, and a contradiction."""
    answers = {checker: item for checker, item in known.items() if item.status != UNKNOWN}
    if not answers:
        return None, (), ""
    said = {checker: (item.status, item.sample) for checker, item in answers.items()}
    if len(set(said.values())) > 1:
        return None, tuple(answers), "; ".join(f"{REPOSITORIES[checker]}: {status}" + ("" if sample is None else f" at sample {sample}")
                                              for checker, (status, sample) in said.items())
    best = next(iter(answers.values()))
    return best, tuple(answers), ""


def _basis(made: joined.Joined, assumed: Iterable[str]) -> list[str]:
    """What the result of a joined target rests on."""
    lists = {"assumed of the outside": made.outside(assumed), "contracts that stay assumptions, as blocks.toml says": sorted(made.assumed),
             "left to targets of their own": made.left}
    return [f"contracts of inner blocks checked as assertions: {made.contracts()}", *(f"{title}: {', '.join(names)}" for title, names in lists.items() if names)]


def judge(target: Target, answers: dict[str, Answer], out: Path) -> Result:
    """Compare the answers, and say what keeps the target from passing."""
    result = Result(target, answers)
    for checker, answer in answers.items():
        name = REPOSITORIES[checker]
        if checker in target.refused_by:
            if answer.state == "refused":
                result.notes.append(f"{name} refuses the block: {answer.detail}")
            else:
                result.problems.append(f"{name} takes the block now; take it out of refused_by in blocks.toml")
        elif answer.state != "done":
            result.problems.append(f"{name}: {answer.state}: {answer.detail}")
    done = {checker: answer for checker, answer in answers.items() if answer.state == "done"}
    lists = {(frozenset((name, item.kind) for name, item in answer.properties.items()), answer.assumptions) for answer in done.values()}
    if len(lists) > 1:
        result.problems.append("the checkers do not see the same properties and assumptions")
    if target.joined:
        assumed = frozenset(name for answer in done.values() for name in answer.assumptions)
        result.problems += [f"{name}: an assumption of an inner block that hides what breaks it. Name it in formal_assumed of blocks.toml with the reason, or write it "
                            "as a property that scripts/joined.py can read" for name in target.joined.unexpected(assumed)]
        result.notes += _basis(target.joined, assumed)
    if target.equivalence and any(answer.state_bits or answer.memory_bits for answer in done.values()):
        result.problems.append("the pair has state, so a bounded result does not show that both are equal")
    alone, silent, idle = [], [], []
    for name in dict.fromkeys(name for answer in done.values() for name in answer.properties):
        known = {checker: answer.properties[name] for checker, answer in done.items() if name in answer.properties}
        item, by, contradiction = combine(known)
        kind = next(iter(known.values())).kind
        status = "error" if contradiction else item.status if item else UNKNOWN
        check = {"name": f"{target.name}/{name}", "kind": "equivalence" if target.equivalence else kind,
                 "mode": "equivalence" if target.equivalence else "bmc" if kind == "assert" else "cover", "status": status,
                 "depth": target.depth_of(kind) if item is None or item.sample is None else item.sample + 1,
                 "engine": " and ".join(REPOSITORIES[checker] for checker in by) or None}
        traces = [entry.trace for entry in known.values() if entry.trace]
        if status in ("violated", "reached") and traces:
            check["trace"] = traces[0].relative_to(out).as_posix()
        result.checks.append(check)
        if contradiction:
            result.problems.append(f"{name}: the checkers contradict each other: {contradiction}")
        elif status == UNKNOWN and kind == "cover" and "native" not in done:
            # kirimasim-formal has one word for a cover that it does not reach and for no answer in time
            result.problems.append(f"{name}: not reached within {target.depth_of(kind)} samples, or no answer within the limit of time")
        elif status == UNKNOWN:
            result.problems.append(f"{name}: no answer within the limit of time")
        elif status == "unreached" and target.joined and target.joined.is_case(name):
            result.problems.append(f"{name}: the case of a contract does not occur within {target.depth_of(kind)} samples, so the contract says nothing")
        elif status != GOOD[kind]:
            result.problems.append(f"{name}: {status}" + (f" within {target.depth_of(kind)} samples" if item.sample is None else f" at sample {item.sample}"))
        elif len(by) < len(done):
            alone.append(f"{name} ({REPOSITORIES[by[0]]})")
        trigger = next((entry.trigger for entry in known.values() if entry.trigger), None)
        inner = target.joined.find(name) if target.joined and target.joined.instance(name) else None
        if inner and inner.case:
            pass    # the cover of the case answers this, for both checkers
        elif trigger == "unreached" and inner and inner.module not in target.joined.whole:
            idle.append(name)
        elif trigger == "unreached":
            result.problems.append(f"{name}: its case does not occur within {target.depth} samples, so it says nothing")
        elif trigger == UNKNOWN:
            silent.append(name)
    if done and not any(answer.properties for answer in done.values()):
        result.problems.append("there is no property")
    if alone:
        result.notes.append(f"the answer of one checker alone: {', '.join(alone)}")
    if idle:
        result.notes.append(f"the case of these assertions of inner blocks does not occur within {target.depth} samples: {', '.join(idle)}")
    if silent:
        result.notes.append(f"no answer whether the case occurs: {', '.join(silent)}")
    return result


def replay_failures(result: Result, root: Path, out: Path, kirimasim: Path | None) -> None:
    """Replay each counterexample, and add to the problem what the simulation says."""
    tool, made = toolchain.find_repository(REPOSITORIES["native"]), result.target.joined
    for check in result.checks:
        if check["status"] != "violated":
            continue
        label = check["name"].rpartition("/")[2]
        index = next(index for index, text in enumerate(result.problems) if text.startswith(f"{label}: violated"))
        if kirimasim is None or tool is None:
            result.notes.append(f"{label}: not replayed, as kirimasim or kirimasim-formal-native is missing")
            continue
        native = result.answers.get("native")
        place = out / result.target.name / f"replay_{label}"
        try:
            if native and native.state == "done" and native.properties[label].status == "violated":
                report = native.report
            else:
                ports = assess.inspect(kirimasim, {"top": result.target.top, "sources": [str(result.target.source)]}, root, 60)["ports"]
                item = result.answers["fork"].properties[label]
                inputs = {port["name"] for port in ports["value"] if port["direction"] == "input"}
                report = place.with_name(place.name + ".json")
                report.write_text(json.dumps(replay.as_report(item.trace.read_text(encoding="utf-8"), result.target.top, label, item.sample, inputs)), encoding="utf-8")
            good, said = replay.replay(tool, kirimasim, report, label, result.target.source, place, result.target.reset if made else "")
        except (ToolError, KeyError, AttributeError) as error:
            good, said = False, str(error)
        said = made.translate(said) if made else said
        check["replayed"] = good
        result.problems[index] += ", and in the replay with kirimasim too" if good else f". The replay does not confirm it: {said}"
        if good:
            try:
                result.shown.append(replay.show(report, label, place, made))
            except (ToolError, OSError, ValueError, KeyError) as error:
                result.notes.append(f"{label}: no table of the counterexample: {error}")


def deeper(first: Answer, second: Answer) -> Answer:
    """The answer of a target with the covers of a second run, which looks further.

    The assertions keep the answer of the first run. It is the whole proof where a block starts in any sound state, and the
    second run often has no answer for them in time. An assertion that fails there alone is never passed over."""
    seconds = first.seconds + second.seconds
    if first.state != "done":
        return first
    if second.state != "done":
        return changed(second, detail=f"in the run for the covers: {second.detail}", seconds=seconds)
    if any(item.status == "violated" and first.properties[name].status != "violated" for name, item in second.properties.items()):
        return changed(second, seconds=seconds)
    found = {name: second.properties[name] if item.kind == "cover" and item.status != "reached" else item for name, item in first.properties.items()}
    return changed(first, seconds=seconds, properties=found)


def run(chosen: Sequence[Target], checkers: Sequence[str], out: Path, root: Path, limits: Limits, jobs: int) -> list[Result]:
    """Every target on every checker. The results do not depend on the number of jobs, as long as the machine is not overloaded."""
    executables = {checker: find(checker) for checker in checkers}
    kirimasim = toolchain.find_kirimasim()
    with ThreadPoolExecutor(max_workers=jobs) as pool:
        running = {(target.name, checker): pool.submit(RUN[checker], executables[checker], target, out / target.name / checker, limits)
                   for target in chosen for checker in checkers}
        further = {(target.name, checker): pool.submit(RUN[checker], executables[checker], changed(target, depth=target.cover_depth),
                                                       out / target.name / f"{checker}_covers", limits)
                   for target in chosen if target.cover_depth > target.depth for checker in checkers}
        results = []
        for target in chosen:
            answers = {checker: running[target.name, checker].result() for checker in checkers}
            for checker in checkers:
                if (target.name, checker) in further:
                    answers[checker] = deeper(answers[checker], further[target.name, checker].result())
            if target.joined:
                answers = {checker: changed(answer, detail=target.joined.translate(answer.detail)) for checker, answer in answers.items()}
            result = judge(target, answers, out)
            replay_failures(result, root, out, kirimasim)
            results.append(result)
    return results


def manifest(results: Iterable[Result], checkers: Iterable[str]) -> dict[str, Any]:
    """The results in the form that kirimasim-regress reads."""
    checks = [{key: value for key, value in check.items() if value is not None and key != "replayed"} for result in results for check in result.checks]
    for check in checks:  # it takes no brackets in a name, so bursts[2].cp becomes bursts.2.cp
        check["name"] = re.sub(r"\[(\d+)\]", r".\1", check["name"])
    return {"schema": MANIFEST, "tools": [{"name": REPOSITORIES[checker], "version": version(checker)} for checker in checkers], "checks": checks}


def describe(result: Result, base: Path | None = None) -> list[str]:
    """The result of one target for people. Files below `base` are named from there."""
    target, checks = result.target, result.checks
    counts = [f"{sum(check['status'] == GOOD[kind] for check in of)} of {len(of)} {word}" for kind, word in (("assert", "assertions hold"), ("cover", "covers are reached"))
              if (of := [check for check in checks if (check["kind"] == "cover") == (kind == "cover")])]
    if target.equivalence:
        counts = ["equal for every input" if not result.problems else "not shown to be equal"]
    times = ", ".join(f"{REPOSITORIES[checker]} {answer.seconds:.1f} s" for checker, answer in result.answers.items())
    head = f"{'FAIL' if result.problems else 'pass'}  {target.name:<16} {target.depth:>3} samples  {', '.join(counts) or 'no result'}  ({times})"
    lines = [head, *(f"      {text}" for text in result.problems), *(f"      note: {text}" for text in result.notes)]
    # The table of the shortest counterexample, and for each one the way to its waveform. The other tables are in the files.
    ordered = sorted(result.shown, key=lambda one: one.sample)
    for number, one in enumerate(ordered):
        place = one.place.relative_to(base) if base and one.place.is_relative_to(base) else one.place
        lines += ["", *(f"      {text}".rstrip() for text in one.table.splitlines()), ""] if number == 0 else []
        lines += [f"      {one.label}: {place / replay.TABLE}", f"        {shlex.join(['surfer', '-c', str(place / replay.VIEW), str(place / replay.WAVES)])}"]
    return lines
