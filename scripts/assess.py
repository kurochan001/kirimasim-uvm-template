# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Gather facts about each block, and draft candidates for its verification methods.

docs/strategy/assessment-rules.md has the facts, the rules and the format of the output. The script
decides nothing: people read the draft and choose. A fact that was not measured stays what it is
(refused, timeout, error, not_reported or not_run), and no rule turns it into an answer.

It uses the standard library and the executables of the kirimasim series alone (section 5.1 of
docs/PLAN.md).
"""

from __future__ import annotations

import hashlib
import json
import platform
import subprocess
import tomllib
from pathlib import Path
from typing import Any, Callable, Iterable

SCHEMA = "kirimasim-assess/1"
BLOCKS_SCHEMA = "kirimasim-uvm-template.blocks/1"
INSPECT_SCHEMA = "kirimasim.introspect/1"
BLOCK_KEYS = {"name", "top", "sources", "clock", "reset", "same_as", "formal", "formal_covers", "formal_wrapper", "formal_assumed", "refused_by"}
PAIR_KEYS = {"name", "script", "sources", "tops"}
STATES = ("measured", "refused", "timeout", "error", "not_reported", "not_run")
FACTS = ("ports", "parameters", "instances", "state_bits", "memory_bits", "accepts.native", "accepts.fork", "accepts.unr",
         "depth.native", "depth.fork", "missed_covers", "unr")
# Why a fact is not there: a tool that is missing, or the milestone that adds it.
CHECKER = "needs the two formal checkers; docs/guide/formal-tools.md has the steps to build them"
LATER = {**dict.fromkeys(("state_bits", "memory_bits", "accepts.native", "accepts.fork", "depth.native", "depth.fork"), CHECKER),
         **dict.fromkeys(("accepts.unr", "missed_covers", "unr"), "needs the option --unr with the results of dv.py unr --coverage")}

Fact = dict[str, Any]


class BlocksError(Exception):
    """The block list contradicts itself or lacks something."""


def read_blocks(path: Path) -> list[dict[str, Any]]:
    try:
        data = tomllib.loads(path.read_text(encoding="utf-8"))
    except (OSError, tomllib.TOMLDecodeError) as error:
        raise BlocksError(f"{path.name} cannot be read: {error}") from error
    if data.get("schema") != BLOCKS_SCHEMA:
        raise BlocksError(f"{path.name}: the schema is {data.get('schema')!r}, not {BLOCKS_SCHEMA!r}")
    blocks = data.get("block", [])
    names = [block.get("name") for block in blocks]
    for block in blocks:
        where = f"{path.name}: {block.get('name')}"
        if set(block) - BLOCK_KEYS or not all(isinstance(block.get(key), str) for key in ("name", "top")) or not block.get("sources"):
            raise BlocksError(f"{where}: a block has name, top and sources, and may have clock, reset, same_as, formal, formal_covers, formal_wrapper, formal_assumed and refused_by")
        if "formal" in block and not (type(block["formal"]) is int and 2 <= block["formal"] <= 256 and "clock" in block):
            raise BlocksError(f"{where}: formal is a number of samples from 2 to 256, for a block with a clock")
        if "formal_covers" in block and not ("formal" in block and type(block["formal_covers"]) is int and block["formal"] < block["formal_covers"] <= 256):
            raise BlocksError(f"{where}: formal_covers is a number of samples greater than formal, and at most 256")
        if "formal_wrapper" in block and not ("formal" in block and isinstance(block["formal_wrapper"], str) and block["formal_wrapper"]):
            raise BlocksError(f"{where}: formal_wrapper is a file with a module of the same name, beside formal")
        assumed = block.get("formal_assumed", ["-"])
        if not (isinstance(assumed, list) and assumed and all(isinstance(path, str) for path in assumed)) or "formal_assumed" in block and not is_joined(block):
            raise BlocksError(f"{where}: formal_assumed is a list of contracts of inner blocks, for a formal target with several sources or a wrapper")
        if "refused_by" in block and ("formal" not in block or block["refused_by"] not in (["native"], ["fork"])):
            raise BlocksError(f"{where}: refused_by is [\"native\"] or [\"fork\"], beside formal")
        if block.get("same_as", block["name"]) not in names:
            raise BlocksError(f"{where}: there is no block {block['same_as']}")
    if not blocks or len(set(names)) != len(names):
        raise BlocksError(f"{path.name}: no block, or two blocks of one name")
    return blocks


def is_joined(block: dict[str, Any]) -> bool:
    """Whether a formal target has blocks inside, so that scripts/joined.py makes its file."""
    return "formal" in block and (len(block["sources"]) > 1 or "formal_wrapper" in block)


def read_pairs(path: Path) -> list[dict[str, Any]]:
    """Each [[equivalence]]: two modules that a script makes, for a checker to compare."""
    pairs = tomllib.loads(path.read_text(encoding="utf-8")).get("equivalence", [])
    taken = {block["name"] for block in read_blocks(path)}
    for pair in pairs:
        if set(pair) != PAIR_KEYS or len(pair["tops"]) != 2 or not pair["script"] or not pair["sources"] or pair["name"] in taken:
            raise BlocksError(f"{path.name}: {pair.get('name')}: an equivalence has a name of its own, script, sources and two tops")
        taken.add(pair["name"])
    return pairs


def measured(value: Any, tool: str) -> Fact:
    return {"state": "measured", "value": value, "tool": tool}


def from_inspect(text: str, tool: str) -> dict[str, Fact]:
    """The ports, the parameters and the instances, from the JSON of `kirimasim inspect --depth=all`."""
    data = json.loads(text)
    if data.get("schema") != INSPECT_SCHEMA or not data.get("instances"):
        raise ValueError(f"the schema is {data.get('schema')!r}, or there is no instance")
    top, *below = data["instances"]
    ports = [{"name": port["name"], "direction": port["direction"], "width": port["size"]} for port in top["ports"]]
    parameters = [{"name": item["name"], "value": item["value"]["dec"]} for item in top["parameters"] if not item["local"]]
    prefix = top["path"] + "."
    instances = [{"path": item["path"].removeprefix(prefix), "module": item["definition"]} for item in below]
    return {"ports": measured(ports, tool), "parameters": measured(parameters, tool), "instances": measured(instances, tool)}


def inner(text: str) -> dict[str, tuple[str, dict[str, str]]]:
    """The module and the parameters of each instance below the top, by its path, from the same JSON."""
    top, *below = json.loads(text)["instances"]
    return {item["path"].removeprefix(top["path"] + "."): (item["definition"], {one["name"]: one["value"]["dec"] for one in item["parameters"] if not one["local"]})
            for item in below}


def inspect(kirimasim: Path, block: dict[str, Any], root: Path, seconds: int, read: Callable[[str], dict[str, Any]] | None = None) -> dict[str, Any]:
    """What kirimasim says of the block: the facts, or what `read` makes of its JSON."""
    command = [str(kirimasim), "inspect", f"--top={block['top']}", *block["sources"], "--depth=all", "--format=json"]
    names = ("ports", "parameters", "instances")
    try:
        done = subprocess.run(command, cwd=root, capture_output=True, text=True, errors="replace", timeout=seconds)
    except subprocess.TimeoutExpired:
        return {name: {"state": "timeout", "tool": "kirimasim", "detail": f"no answer within {seconds} s"} for name in names}
    except OSError as error:
        return {name: {"state": "error", "tool": "kirimasim", "detail": str(error)} for name in names}
    said = next((line for line in done.stderr.splitlines() if "error" in line), done.stderr.strip()[:200])
    if done.returncode != 0:
        # 2 is the exit code for a source that kirimasim does not take
        state = "refused" if done.returncode == 2 else "error"
        return {name: {"state": state, "tool": "kirimasim", "detail": said or f"exit code {done.returncode}"} for name in names}
    try:
        return read(done.stdout) if read else from_inspect(done.stdout, "kirimasim")
    except (ValueError, KeyError, TypeError) as error:
        return {name: {"state": "error", "tool": "kirimasim", "detail": f"the output cannot be read: {error}"} for name in names}


# The rules ------------------------------------------------------------------------------------------------

def _is(facts: dict[str, Fact], name: str, test: Callable[[Any], bool] = bool) -> bool:
    return facts[name]["state"] == "measured" and test(facts[name]["value"])


def _refused(facts: dict[str, Fact], name: str) -> bool:
    return facts[name]["state"] == "refused" or _is(facts, name, lambda value: value is False)


def _open(facts: dict[str, Fact], names: Iterable[str]) -> list[str]:
    """The facts that nobody has an answer for. A refusal is an answer of the tool."""
    return [name for name in names if facts[name]["state"] not in ("measured", "refused")]


def candidates(block: dict[str, Any], facts: dict[str, Fact], reference: dict[str, Fact] | None) -> tuple[list[dict[str, Any]], list[str]]:
    """The candidates of the rules of docs/strategy/assessment-rules.md, and the facts that a rule lacked."""
    found = [{"rule": "S1", "method": "simulation", "facts": []}]
    missing: list[str] = []
    both = ["accepts.native", "accepts.fork"]

    def add(rule: str, method: str, names: list[str]) -> None:
        found.append({"rule": rule, "method": method, "facts": names})

    if "clock" in block:
        missing += _open(facts, both)
        if not missing:
            taken = [name for name in both if _is(facts, name)]
            if len(taken) == 2:
                add("P1", "formal_property", both)
            elif len(taken) == 1:
                add("P2", "formal_property", both)
            elif all(_refused(facts, name) for name in both):
                add("A1", "simulation_assertion", both)
    if reference is not None:
        # no refusal is an answer here: equal ports have to be seen
        needed = ["ports", "state_bits"]
        lacking = [name for name in needed if not _is(facts, name, lambda value: True)]
        lacking += [f"{name} of {block['same_as']}" for name in needed if not _is(reference, name, lambda value: True)]
        missing += lacking
        if not lacking and facts["ports"]["value"] == reference["ports"]["value"] and \
                all(_is(side, "state_bits", lambda value: value == 0) for side in (facts, reference)):
            add("E1", "equivalence", needed)
    # Whether kirimasim-unr takes the block matters only where a cover was missed
    nothing_missed = _is(facts, "missed_covers", lambda value: value == [])
    lacking = [] if nothing_missed else _open(facts, ["accepts.unr", "missed_covers"])
    missing += lacking
    if not lacking and _is(facts, "accepts.unr") and _is(facts, "missed_covers"):
        add("U1", "unr", ["accepts.unr", "missed_covers"])
    return found, missing


def assess(blocks: list[dict[str, Any]], chosen: list[str], root: Path, kirimasim: Path, tools: dict[str, str], seconds: int,
           checked: Callable[[dict[str, Any], dict[str, Fact]], dict[str, Fact]] | None = None, max_depth: int | None = None) -> dict[str, Any]:
    """The whole assessment, as docs/strategy/assessment-rules.md describes it. `checked` gives the facts of the formal checkers."""
    by_name = {block["name"]: block for block in blocks}
    wanted = dict.fromkeys(name for pick in chosen for name in (pick, by_name[pick].get("same_as")) if name)
    facts = {}
    for name in wanted:
        gathered = inspect(kirimasim, by_name[name], root, seconds)
        if checked:
            gathered |= checked(by_name[name], gathered)
        facts[name] = {fact: gathered.get(fact) or {"state": "not_run", "detail": LATER[fact]} for fact in FACTS}
    entries = []
    for name in chosen:
        block = by_name[name]
        found, missing = candidates(block, facts[name], facts.get(block.get("same_as", "")))
        sources = [{"path": source, "sha256": hashlib.sha256((root / source).read_bytes()).hexdigest()} for source in block["sources"]]
        entries.append({**{key: block[key] for key in ("name", "top", "clock", "reset", "same_as") if key in block},
                        "sources": sources, "facts": facts[name], "candidates": found, "open": missing})
    return {"schema": SCHEMA, "tools": tools, "machine": {"system": platform.system(), "processor": platform.machine()},
            "limits": {"seconds": seconds, "max_depth": max_depth}, "blocks": entries}


def _short(fact: Fact, name: str) -> str:
    if fact["state"] != "measured":
        return fact["state"]
    value = fact["value"]
    if name == "ports":
        return f"{len(value)} ports, {sum(port['width'] for port in value)} bits"
    if name == "parameters":
        return ", ".join(f"{item['name']} = {item['value']}" for item in value) or "none"
    if name in ("instances", "missed_covers"):
        return str(len(value))
    if name == "unr":
        return ", ".join(f"{count} {verdict}" for verdict, count in value.items()) or "none"
    return str(value)


def markdown(data: dict[str, Any]) -> str:
    """The same data as a table for people."""
    out = ["# Block assessment", "",
           "A draft for the strategy sheet, written by `dv.py assess`. It decides nothing. A fact that was not measured shows its state.", "",
           "Tools: " + ", ".join(f"{name} {version}" for name, version in data["tools"].items())
           + f". Machine: {data['machine']['system']}, {data['machine']['processor']}.", "",
           "| Block | Ports | Parameters | Instances | State bits | Memory bits | Depth, native | Depth, fork | Missed covers | UNR | Candidates | Open facts |", "|" + " --- |" * 12]
    for block in data["blocks"]:
        facts = block["facts"]
        out.append("| " + " | ".join([
            f"`{block['name']}`", *(_short(facts[name], name) for name in ("ports", "parameters", "instances", "state_bits", "memory_bits", "depth.native", "depth.fork", "missed_covers", "unr")),
            ", ".join(f"{item['method']} ({item['rule']})" for item in block["candidates"]), ", ".join(block["open"]) or "none"]) + " |")
    details = [(block["name"], name, fact) for block in data["blocks"] for name, fact in block["facts"].items()
               if fact["state"] in ("refused", "timeout", "error")]
    if details:
        out += ["", "## What the tools said", "", *(f"- `{block}`, {name}, {fact['state']}: {fact.get('detail', '')}" for block, name, fact in details)]
    return "\n".join(out) + "\n"
