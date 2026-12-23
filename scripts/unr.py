# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Ask kirimasim-unr about the points of a block that no test reached (section 9 of docs/PLAN.md).

kirimasim-unr reads one simulation of one file, not a regression. So each formal target of docs/strategy/blocks.toml
gets a simulation of its own: a reset and a few idle cycles. A point of the regression and a point of this run are the
same when the file, the line and the label are the same.

* The covers come from the summary of scripts/cov_report.py. Without a summary, every cover is asked.
* The toggles come from unr/<block>/toggles.toml, where a person wrote the condition of each. Such a block has a
  testbench of its own, unr/<block>/tb.sv. With +events it drives the block, and kirimasim-unr compares the
  conditions with what the simulator counts in both runs.
* The covers that the regression did reach are the behaviour that the assumptions must allow. Without a summary, every
  cover of a single cycle is. When a proof fails only because one of these cannot be reached, a second run asks with
  those that a replay reached. Nothing but the replays then speaks for the assumptions, so its proofs are no candidates.

kirimasim-unr says REACHABLE only after a replay on the unchanged block, and UNREACHABLE only with a proof that other
programs have checked. This script adds no judgement and excludes nothing. People decide (docs/reviews/).

The command is `dv.py unr`. It writes unr.json and unr.md.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tomllib
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterable

import assess
import cov_report
import formal
import toolchain
from toolchain import NotRun, ToolError

SCHEMA = "kirimasim-uvm-template.unr/1"
PLAN = "kirimasim-unr.plan/1"
TABLE = "kirimasim-unr.targets/1"
STATEMENT = re.compile(r"^\s*(\w+)\s*:\s*(assume|cover)\s+property\b(.*?);", re.MULTILINE | re.DOTALL)
SIMPLE = re.compile(r"\w+")
PROOF_TOOLS = ("certifaiger/bin/certifaiger", "aiger/aigsim", "aiger/aigsplit", "aiger/aigtocnf", "kissat/build/kissat")
IDLE = 4            # the cycles after the reset
GAPS = {"REPLAY_SIGNAL_MISSING": "G19"}                               # a reason that stands for a known gap of the tool: the point stays open
BROKEN = ("ERROR", "DISAGREEMENT", "INCONSISTENT", "MAPPING_ERROR")     # something has to be repaired before the answer counts
UNGIVEN = "NOT_GIVEN"                                                   # our own word: kirimasim-unr was not asked
MEANING = {
    "REACHABLE": "A stimulus reaches it. Write a test",
    "UNREACHABLE": "No stimulus reaches it, under the assumptions of the block. A person decides about an exclusion",
    "INCONCLUSIVE": "Not decided. It stays a hole",
    "UNSUPPORTED": "kirimasim-unr does not handle this kind of point. It stays a hole",
    "NOT_RUN": "The idle run of the block reaches it already",
    UNGIVEN: "kirimasim-unr was not asked. It stays a hole",
    **dict.fromkeys(BROKEN, "Something is wrong. The answer does not count"),
}


@dataclass(frozen=True)
class Tools:
    kirimasim: Path
    unr: Path                    # the clone of kirimasim-unr
    fork: Path                   # kirimasim-formal, with informal beside it
    native: Path
    proof: Path | None           # the checkers of certificates


@dataclass(frozen=True)
class Limits:
    seconds: int = 120           # for one checker on one block
    proof: int = 60              # for one proof


def find() -> Tools:
    if sys.version_info < (3, 12):
        raise NotRun("kirimasim-unr needs Python 3.12 or later")
    kirimasim, home = toolchain.find_kirimasim(), toolchain.find_repository("kirimasim-unr")
    if kirimasim is None:
        raise NotRun("kirimasim is not found; set KIRIMASIM")
    if home is None:
        raise NotRun("kirimasim-unr is not found; set KIRIMA_TOOLS")
    fork = formal.find("fork").with_name("kirimasim-formal")
    if not fork.is_file():
        raise NotRun("kirimasim-formal is not built; docs/guide/formal-tools.md has the steps")
    return Tools(kirimasim, home, fork, formal.find("native"), find_proof())


def find_proof() -> Path | None:
    """The directory that tools/build-proof-tools.sh of kirimasim-unr made: PROOF_TOOLS, else proof-tools under KIRIMA_TOOLS."""
    named = os.environ.get("PROOF_TOOLS")
    home = Path(named).resolve() if named else toolchain.find_repository("proof-tools")
    return home if home and all((home / tool).is_file() for tool in PROOF_TOOLS) else None


class NotInCoverage(ToolError):
    """No run that passed had the block."""


# What the regression missed -------------------------------------------------------------------------------

def read_summary(directory: Path) -> dict[str, Any]:
    """The coverage summary of dv.py cov-report, or that inside a whole dv.py regress, whose own summary.json is another file."""
    for path in (directory / "coverage" / "summary.json", directory / "summary.json"):
        if path.is_file():
            return cov_report._read(path, cov_report.SCHEMA)
    raise ToolError(f"{directory} has no summary.json; dv.py cov-report writes one")


def missed_covers(summary: dict[str, Any], source: str) -> tuple[dict[str, list[str]], set[str]]:
    """The labels of a file that no run reached, each with the points of the regression, and the labels that a run reached.

    A block may be there several times. A label counts as missed when one of its places was never reached.
    """
    missed: dict[str, list[str]] = {}
    reached: set[str] = set()
    for cover in summary["covers"]:
        if cover["file"] == source and cover["successes"]:
            reached.add(_label(cover["name"]))
        elif cover["file"] == source:
            missed.setdefault(_label(cover["name"]), []).append(cover["name"])
    return missed, reached


def _label(name: str) -> str:
    """The name of a cover below its block. The label in a generate block has the block before it: bursts[7].cp"""
    head, _, label = name.rpartition(".")
    outer = head.rpartition(".")[2]
    return f"{outer}.{label}" if "[" in outer else label


def missed_toggles(summary: dict[str, Any], source: str) -> set[tuple[int, int, str]]:
    return {(point["line"], point["column"], point["arm"]) for point in summary["never"]["code"] if point["kind"] == "toggle" and point["file"] == source}


# The simulation of the block ------------------------------------------------------------------------------

def testbench(block: dict[str, Any], ports: list[dict[str, Any]]) -> str:
    """A reset, and then nothing: what the search finds comes from the checkers and not from here."""
    lines = ["// Written by scripts/unr.py: a reset, and a few cycles without a stimulus", "module tb;"]
    lines += [f"  {port['type']} {port['name']}" + (" = '0" if port["direction"] == "input" else "") + ";" for port in ports]
    lines += [f"  {block['top']} dut (.*);", f"  always #5 {block['clock']} = !{block['clock']};", "  initial begin"]
    if "reset" in block:
        lines += [f"    repeat (2) @(negedge {block['clock']});", f"    {block['reset']} = 1'b1;"]
    return "\n".join([*lines, f"    repeat ({IDLE}) @(negedge {block['clock']});", "    $finish;", "  end", "endmodule", ""])


def read_ports(kirimasim: Path, block: dict[str, Any], root: Path) -> list[dict[str, Any]]:
    done = subprocess.run([str(kirimasim), "inspect", f"--top={block['top']}", *block["sources"], "--format=json"],
                          cwd=root, capture_output=True, text=True, timeout=60)
    if done.returncode != 0:
        raise ToolError(f"{block['name']}: kirimasim inspect ended with {done.returncode}: {done.stderr.strip()[-300:]}")
    top = json.loads(done.stdout)["instances"][0]
    return [{"name": port["name"], "direction": port["direction"], "width": port["size"], "type": port["type"]["text"]} for port in top["ports"]]


def simulate(tools: Tools, source: str, out: Path, name: str, options: Iterable[str]) -> dict[str, Any]:
    """One run in `out`, with the options that kirimasim-unr allows. Return its coverage."""
    command = [str(tools.kirimasim), "--top=tb", source, "tb.sv", f"--coverage={name}.cov.json", f"--result={name}.json", "--fail-on-error", *options]
    done = subprocess.run(command, cwd=out, capture_output=True, text=True, timeout=300)
    (out / f"{name}.log").write_text(done.stdout + done.stderr, encoding="utf-8")
    if done.returncode != 0:
        raise ToolError(f"the simulation of the block ended with {done.returncode}; see {out / (name + '.log')}")
    return cov_report._read(out / f"{name}.cov.json", "kirimasim.coverage/1")


# The plan for kirimasim-unr -------------------------------------------------------------------------------

def toggle_targets(table: Path, text: str, source_hash: str, block: dict[str, Any], coverage: dict[str, Any]) -> tuple[dict[str, Any], dict[str, dict[str, Any]]]:
    """The table of kirimasim-unr from toggles.toml, and the target of the plan for each entry."""
    written = tomllib.loads(table.read_text(encoding="utf-8"))
    points = {}
    lines = text.splitlines()
    for point in coverage["code"]["points"]:
        _, line, column = point["source"]
        if point["kind"] == "toggle" and point["instance"] == "tb.dut":
            points[SIMPLE.match(lines[line - 1].encode()[column - 1:].decode())[0], point["arm"]] = point
    entries, targets = [], {}
    for item in written["toggle"]:
        for bit in item["bits"]:
            for way in ("rise", "fall"):
                if way not in item:
                    continue
                arm, name = f"{way}@{bit}", f"{item['signal']}_{bit}_{way}"
                if (item["signal"], arm) not in points:
                    raise ToolError(f"{table.name}: the simulator counts no {arm} of {item['signal']}")
                point = points[item["signal"], arm]
                _, line, column = point["source"]
                entries.append({"id": name, "kind": "toggle", "signal": item["signal"], "instance": "", "line": line, "column": column,
                                "ordinal": point["ordinal"], "arm": arm, "condition": item[way].replace("{n}", str(bit))})
                targets[name] = {"id": name, "kind": "toggle", "name": "tb.dut", "source": point["source"], "ordinal": point["ordinal"], "arm": arm}
    return {"schema": TABLE, "generator": {"name": "hand-written", "version": f"unr/{block['name']}/{table.name}"}, "definitions": coverage["code"]["definitions"],
            "top": block["top"], "source_sha256": source_hash, "clock": block["clock"], "targets": entries}, targets


def make_plan(block: dict[str, Any], source: str, ports: list[dict[str, Any]], assumptions: dict[str, str], targets: list[dict[str, Any]],
              required: list[str], backends: list[str], limits: Limits, proof: bool) -> dict[str, Any]:
    plan = {
        "schema": PLAN,
        "simulation": {"result": "idle.json", "coverage": "idle.cov.json", "top": "tb", "instance": "tb.dut", "sources": [source, "tb.sv"]},
        "formal": {
            "top": block["top"], "source": source, "clock": block["clock"], "edge": "posedge", "initial": "declared_or_free",
            "inputs": [{"name": port["name"], "width": port["width"]} for port in ports if port["direction"] == "input" and port["name"] != block["clock"]],
            "assumptions": list(assumptions), "assumption_roles": assumptions, "required": required, "parameter_overrides": {},
            "depth": max(block["formal"], block.get("formal_covers", 0), 2),
            "backends": backends,
            "timeout_s": limits.seconds},
        "targets": targets}
    if proof:
        plan["proof"] = {"routes": ["certificate"], "timeout_s": limits.proof}
    return plan


# One block ------------------------------------------------------------------------------------------------

def ask(block: dict[str, Any], summary: dict[str, Any] | None, tools: Tools, out: Path, root: Path, limits: Limits) -> dict[str, Any]:
    """The answers of kirimasim-unr about one block."""
    path = root / block["sources"][0]
    text = path.read_text(encoding="utf-8")
    statements = {match[1]: (match[2], match[3]) for match in STATEMENT.finditer(text)}
    entry: dict[str, Any] = {"name": block["name"], "source": block["sources"][0], "state": "done", "detail": "", "missed": None, "proof": "", "points": []}
    if assess.is_joined(block):
        return entry | {"state": "left out", "detail": "kirimasim-unr reads the file of one block, and this one has others inside or a wrapper"}
    missed, reached = missed_covers(summary, block["sources"][0]) if summary else ({}, set())
    entry["missed"] = list(missed) if summary else None
    if summary and not missed and not reached and any(kind == "cover" for kind, _ in statements.values()):
        # Only runs that passed count, so this is no sign that everything was reached
        raise NotInCoverage(f"the coverage names no cover of {block['sources'][0]}: no run passed, or the block is not in the design")
    table = root / "unr" / block["name"] / "toggles.toml"
    if summary and not missed and not table.is_file():
        return entry | {"state": "nothing", "detail": "the regression reached every cover of the block"}
    out.mkdir(parents=True)
    shutil.copy(path, out / path.name)
    ports = read_ports(tools.kirimasim, block, root)
    own = table.with_name("tb.sv")
    (out / "tb.sv").write_text(own.read_text(encoding="utf-8") if own.is_file() else testbench(block, ports), encoding="utf-8")
    options = ["--code-coverage=toggle", "--coverage-scope=tb.dut"] if table.is_file() else []
    coverage = simulate(tools, path.name, out, "idle", options)
    asked: list[dict[str, Any]] = []
    # Neither the command of kirimasim-formal nor kirimasim-unr takes the name of a property in a generate block (G21 of
    # docs/notes/tool-gaps.md), and one such name makes them refuse the whole block
    generated = not all(SIMPLE.fullmatch(item["name"].removeprefix("tb.dut.")) for item in coverage["directives"])
    for item in coverage["directives"]:
        label = item["name"].removeprefix("tb.dut.")
        if summary and label not in missed:
            continue
        point = {"id": label, "kind": "cover", "place": f"{entry['source']}:{item['source'][1]}", "regression": missed.get(label, [])}
        entry["points"].append(point)
        if generated:
            point |= {"verdict": UNGIVEN, "reason": "PROPERTY_IN_GENERATE_BLOCK"}
        else:
            asked.append({"id": label, "kind": "cover-property", "name": item["name"], "source": item["source"], "label": label})
    more = {}
    if table.is_file() and not generated:
        made, targets = toggle_targets(table, text, toolchain.sha256_file(path), block, coverage)
        simulate(tools, path.name, out, "events", [*options, "+events"])
        (out / "targets.json").write_text(json.dumps(made, indent=1) + "\n", encoding="utf-8")
        more = {"code_targets": "targets.json", "code_target_runs": [{"result": "events.json", "coverage": "events.cov.json"}]}
        # The summary counts no point below the line of the properties as code of the design, so those are always asked
        wanted = missed_toggles(summary, block["sources"][0]) if summary else None
        section = next((number for number, content in enumerate(text.splitlines(), 1) if cov_report.SECTION.match(content)), sys.maxsize)
        for name, target in targets.items():
            _, line, column = target["source"]
            if wanted is None or line > section or (line, column, target["arm"]) in wanted:
                asked.append(target)
                entry["points"].append({"id": name, "kind": "toggle", "place": f"{entry['source']}:{line}", "regression": []})
    backends = [name for name, key in (("informal", "fork"), ("native", "native")) if key not in block.get("refused_by", ())]
    if not asked:
        return entry
    assumptions = {label: "reset" if "!started_q" in body else "environment" for label, (kind, body) in statements.items() if kind == "assume"}
    # What has to stay possible under the assumptions, so that a proof is not one about nothing
    plain = {item["name"].removeprefix("tb.dut.") for item in coverage["directives"]} & {label for label, (kind, body) in statements.items() if kind == "cover" and "##" not in body}
    required = sorted(plain & (reached - set(missed) if summary else plain))
    entry["proof"] = "tried" if tools.proof and (required or not assumptions) else \
        "not tried: the checkers of certificates are not found" if not tools.proof else "not tried: no cover that a test reached shows what the assumptions must allow"
    plan = make_plan(block, path.name, ports, assumptions, asked, required, backends, limits, entry["proof"] == "tried")
    (out / "plan.json").write_text(json.dumps(plan | more, indent=1) + "\n", encoding="utf-8")
    analysis, done = analyze(tools, out, "plan.json", "analysis", entry["proof"] == "tried")
    results = _results(analysis)
    if results and not summary and any(item["reason"] == "OVERCONSTRAINED" for item in results.values()):
        plan["formal"]["required"] = [label for label in required if results[label]["verdict"] == "REACHABLE"]
        entry["proof"] = "tried, but no regression says what the assumptions must allow. Ask again with --coverage before a review"
        (out / "plan2.json").write_text(json.dumps(plan | more, indent=1) + "\n", encoding="utf-8")
        analysis, done = analyze(tools, out, "plan2.json", "analysis2", True)
        results = _results(analysis)
    if results is None:
        # 2 is the exit code for a plan or an input that kirimasim-unr does not take
        return entry | {"state": "refused" if done.returncode == 2 else "error", "detail": (done.stderr or done.stdout).strip()[-300:]}
    review = json.loads((analysis / "review-candidates.json").read_text(encoding="utf-8"))
    candidates = {item["id"] for item in review["candidates"]} if entry["proof"] == "tried" else set()
    inputs = [item["name"] for item in plan["formal"]["inputs"]]
    for point in entry["points"]:
        if point["id"] in results:
            point |= _answer(results[point["id"]], analysis, inputs) | {"candidate": point["id"] in candidates}
    return entry


def analyze(tools: Tools, out: Path, plan: str, name: str, proof: bool) -> tuple[Path, subprocess.CompletedProcess[str]]:
    command = [sys.executable, "-m", "kirimasim_unr", "analyze", plan, "--out", name, "--rerun-baseline", "--kirimasim", str(tools.kirimasim),
               "--informal", str(tools.fork), "--native", str(tools.native), *(["--proof-tools", str(tools.proof)] if proof else [])]
    done = subprocess.run(command, cwd=out, capture_output=True, text=True, env={**os.environ, "PYTHONPATH": str(tools.unr)})
    (out / f"{name}.log").write_text(done.stdout + done.stderr, encoding="utf-8")
    return out / name, done


def _results(analysis: Path) -> dict[str, dict[str, Any]] | None:
    report = analysis / "report.json"
    return {item["id"]: item for item in json.loads(report.read_text(encoding="utf-8"))["results"]} if report.is_file() else None


def _answer(result: dict[str, Any], analysis: Path, inputs: list[str]) -> dict[str, Any]:
    answer = {"verdict": result["verdict"], "reason": result["reason"], "said": result.get("message", "")}
    if result["verdict"] == "REACHABLE":
        backend = next(item for item in result["backends"].values() if item.get("witness") == "REPLAYED")
        witness = json.loads((analysis / backend["check"] / "check.json").read_text(encoding="utf-8"))["witness"]
        answer |= {"sample": backend["sample"], "way": [{name: sample[name] for name in inputs} for sample in witness["samples"]]}
    if result["reason"] == "SHELL_COVERED":
        answer["reason"] += f", {result['proof']['depth'] + 1} samples"        # a way that was not replayed, longer than the depth
    if result.get("proof", {}).get("status") == "unreachable" or result["verdict"] == "UNREACHABLE":
        answer["withheld"] = sorted({item["code"] for item in result.get("withheld") or []})
        answer["needs"] = result.get("proof", {}).get("without_each", {}).get("leans_on", [])
    return answer


def run(names: Iterable[str] | None, summary: dict[str, Any] | None, tools: Tools, out: Path, blocks_file: Path, root: Path, limits: Limits, jobs: int) -> dict[str, Any]:
    known = {block["name"]: block for block in assess.read_blocks(blocks_file) if "formal" in block}
    unknown = [name for name in names or () if name not in known]
    if unknown:
        raise ToolError(f"there is no formal target {', '.join(unknown)}; the targets are {', '.join(known)}")
    chosen = [known[name] for name in dict.fromkeys(names or known)]

    # A part that the design does not use is no error when nobody named it, and when the coverage has another block
    seen = {cover["file"] for cover in summary["covers"]} if summary else set()
    quiet = not names and any(block["sources"][0] in seen for block in chosen)

    def one(block: dict[str, Any]) -> dict[str, Any]:
        try:
            return ask(block, summary, tools, out / block["name"], root, limits)
        except (ToolError, OSError, subprocess.TimeoutExpired) as error:
            state = "left out" if isinstance(error, NotInCoverage) and quiet else "error"
            return {"name": block["name"], "source": block["sources"][0], "state": state, "detail": str(error), "missed": None, "proof": "", "points": []}

    with ThreadPoolExecutor(max_workers=max(1, jobs)) as pool:
        entries = list(pool.map(one, chosen))
    versions = {"kirimasim-unr": toolchain.repository_commit(tools.unr)[:12], **{formal.REPOSITORIES[checker]: formal.version(checker) for checker in formal.CHECKERS}}
    result = {"schema": SCHEMA, "tools": versions, "asked": "what the regression missed" if summary else "every cover", "blocks": entries}
    (out / "unr.json").write_text(json.dumps(result, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    (out / "unr.md").write_text(markdown(result), encoding="utf-8")
    return result


def facts(directory: Path) -> dict[str, dict[str, assess.Fact]]:
    """The facts accepts.unr, missed_covers and unr of scripts/assess.py for each block of unr.json."""
    data = cov_report._read(directory / "unr.json", SCHEMA)
    tool = f"kirimasim-unr {data['tools']['kirimasim-unr']}"
    found = {}
    for entry in data["blocks"]:
        verdicts = Counter(point["verdict"] for point in entry["points"] if "verdict" in point)
        answers = {verdict for verdict in verdicts if verdict not in (UNGIVEN, "UNSUPPORTED")}
        mine: dict[str, assess.Fact] = {}
        if entry["missed"] is not None:
            mine["missed_covers"] = assess.measured(entry["missed"], "kirimasim")
        if entry["state"] == "refused":
            mine["accepts.unr"] = {"state": "refused", "tool": tool, "detail": entry["detail"]}
        elif entry["state"] == "error":
            mine["accepts.unr"] = {"state": "error", "tool": tool, "detail": entry["detail"]}
        elif verdicts:
            # A block of which it takes no point is a block that it does not take
            mine["accepts.unr"] = assess.measured(bool(answers), tool)
            mine["unr"] = assess.measured(dict(sorted(verdicts.items())), tool)
        found[entry["name"]] = mine
    return found


# The report -----------------------------------------------------------------------------------------------

def broken(result: dict[str, Any]) -> list[str]:
    """The blocks and points whose answer does not count."""
    return [f"{entry['name']}: {entry['state']}: {entry['detail']}" for entry in result["blocks"] if entry["state"] in ("refused", "error")] \
        + [f"{entry['name']}.{point['id']}: {point['verdict']} ({point['reason']})" for entry in result["blocks"] for point in entry["points"] if point.get("verdict") in BROKEN and point["reason"] not in GAPS]


def outline(result: dict[str, Any]) -> list[str]:
    lines = []
    for entry in result["blocks"]:
        counts = Counter(point.get("verdict", "no answer") for point in entry["points"])
        said = ", ".join(f"{count} {verdict}" for verdict, count in counts.items())
        lines.append(f"{entry['name']:<16} {said or entry['detail'] or entry['state']}")
    candidates = [f"{entry['name']}.{point['id']}" for entry in result["blocks"] for point in entry["points"] if point.get("candidate")]
    lines += [f"for a person to review: {', '.join(candidates)}"] if candidates else []
    for reason, gap in GAPS.items():
        if open_points := [f"{entry['name']}.{point['id']}" for entry in result["blocks"] for point in entry["points"] if point.get("verdict") in BROKEN and point["reason"] == reason]:
            lines.append(f"no answer because of the tool gap {gap} (docs/notes/tool-gaps.md), so still open: {', '.join(open_points)}")
    return lines


def _review(point: dict[str, Any]) -> str:
    """What a person has to know about a point that nothing reaches: whether it is a candidate, and which assumptions the proof needs."""
    if point.get("verdict") != "UNREACHABLE":
        return ""
    said = "to be reviewed" if point.get("candidate") else "no candidate" + (f": {', '.join(point['withheld'])}" if point.get("withheld") else "")
    return said + (f"; the proof needs {', '.join(point['needs'])}" if point.get("needs") else "")


def _steps(way: list[dict[str, Any]]) -> str:
    """Only what changes from one sample to the next, so that people see the stimulus."""
    steps, before = [], {}
    for number, sample in enumerate(way):
        changed = {name: value for name, value in sample.items() if before.get(name) != value and (number or int(str(value), 2))}
        steps.append(f"{number}: " + (", ".join(f"{name}={hex(int(str(value), 2))}" for name, value in changed.items()) or "nothing changes"))
        before = sample
    return "; ".join(steps)


def markdown(result: dict[str, Any]) -> str:
    lines = ["# Points that no test reached", "", f"Asked: {result['asked']}. Tools: " + ", ".join(f"{name} {version}" for name, version in result["tools"].items()) + ".", "",
             "kirimasim-unr excludes nothing. A person decides about each candidate.", "", "| Answer | Points | What it means |", "| --- | --- | --- |"]
    counts = Counter(point.get("verdict", "ERROR") for entry in result["blocks"] for point in entry["points"])
    lines += [f"| {verdict} | {count} | {MEANING.get(verdict, '')} |" for verdict, count in sorted(counts.items())]
    for entry in result["blocks"]:
        lines += ["", f"## {entry['name']}", ""]
        lines += [f"{entry['state']}: {entry['detail']}", ""] if entry["detail"] else []
        lines += [f"Proof: {entry['proof']}.", ""] if entry["proof"] else []
        if entry["points"]:
            lines += ["| Point | Place | Answer | Reason | Review |", "| --- | --- | --- | --- | --- |"]
            lines += [f"| {point['id']} | {point['place']} | {point.get('verdict', 'no answer')} | {point.get('reason', '')} | {_review(point)} |"
                      for point in entry["points"]]
            ways = [point for point in entry["points"] if "way" in point]
            lines += ["", "The inputs at each sample, where they change:", ""] if ways else []
            lines += [f"- {point['id']}: {_steps(point['way'])}" for point in ways]
    return "\n".join(lines) + "\n"
