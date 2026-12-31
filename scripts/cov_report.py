# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Merges the coverage of the passing runs and summarizes it (section 7.5 of docs/PLAN.md).

The runs are found by the run.json that scripts/sim.py writes. kirimasim's tools/merge_coverage.py adds their counts.
It matches covergroups by their type and the order in which they were constructed, so runs whose lists of instances
differ are refused here. The points of the design are counted apart from those of the checkers that are bound into
it, and from the properties that stand in its modules: the property statements, and everything below the line
`// Properties ---`, where the registers that only a property reads are.

The key `covers` of the summary has every cover statement with its place, counted over all the builds, and the key `never`
the points that no run of any build reached. dv.py unr starts from them.
"""

from __future__ import annotations

import json
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path
from typing import Any, Iterable, Iterator

import sim
import toolchain
from toolchain import ROOT, NotRun, ToolError

SCHEMA = "kirimasim-uvm-template.coverage-summary/1"
RESULTS = "kirimasim-regress.results/1"
PROPERTY = re.compile(r"^\s*\w+\s*:\s*(assert|assume|cover)\b")
SECTION = re.compile(r"^\s*// Properties -+\s*$")     # what follows in the file serves its properties alone
MOST_MISSED = 40                # points of one instance that the Markdown report names


def read_results(regression: Path) -> list[dict[str, Any]]:
    """The attempts that kirimasim-regress recorded in the directory of a regression. A failed job has two after a rerun with waveforms."""
    path = regression / "results.jsonl"
    try:
        rows = [json.loads(line) for line in path.read_text(encoding="utf-8").splitlines() if line]
    except (OSError, ValueError) as error:
        raise ToolError(f"{regression.name}/{path.name}: {error}") from error
    if wrong := [row.get("schema") for row in rows if row.get("schema") != RESULTS]:
        raise ToolError(f"{regression.name}/{path.name}: the schema is {wrong[0]!r}, not {RESULTS!r}")
    return rows


def reruns(directory: Path) -> set[Path]:
    """The attempts below a directory that repeated a failed job for its waveforms (dv.py regress --wave-rerun). They are no further
    simulations. When the directory itself lies in such an attempt, somebody asks for this one."""
    whole = directory.resolve()
    regressions = [path.parent for path in whole.rglob("regression.json")] + [parent for parent in whole.parents if (parent / "regression.json").is_file()]
    found = {place / row["directory"] for place in regressions if (place / "results.jsonl").is_file() for row in read_results(place) if row.get("wave")}
    return found - {whole, *whole.parents}


def find_runs(directories: Iterable[Path]) -> list[tuple[Path, dict[str, Any]]]:
    """Every run with coverage below the directories, with its record, but for the reruns with waveforms."""
    found = []
    for directory in directories:
        if not directory.is_dir():
            raise ToolError(f"there is no directory {directory}")
        left_out = reruns(directory)
        for path in sorted(directory.rglob("run.json")):
            if not left_out.isdisjoint(path.resolve().parents):
                continue
            record = _read(path, sim.RUN_SCHEMA)
            if record["coverage"]:
                found.append((path.parent, record))
    if not found:
        raise ToolError(f"no run with coverage in {', '.join(map(str, directories))}")
    return found


def _read(path: Path, schema: str) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        raise ToolError(f"{path}: {error}") from error
    if not isinstance(data, dict) or data.get("schema") != schema:
        raise ToolError(f"{path}: the schema is not {schema}")
    return data


def read_summary(path: Path) -> dict[str, Any]:
    return _read(path, SCHEMA)


def merge_tool() -> Path:
    """tools/merge_coverage.py of kirimasim. The release archive does not hold it, so it comes from a clone. The clone fits at the commit
    of tools.lock.json, and at that of the simulator in use: kirimasim-main.yml builds the latest one, whose files may have a newer form."""
    home = toolchain.find_repository("kirimasim")
    if home is None:
        raise NotRun("the sources of kirimasim are not found. Clone them at the commit of tools.lock.json into the directory of KIRIMA_TOOLS")
    commit, pinned = toolchain.repository_commit(home), toolchain.load_lock()["kirimasim"]["commit"]
    executable = toolchain.find_kirimasim()
    used = toolchain.kirimasim_version(executable)[1] if executable else pinned
    if commit != pinned and not commit.startswith(used):
        other = "" if pinned.startswith(used) else f", and not at {used} of the simulator in use"
        raise NotRun(f"the sources of kirimasim are at {commit[:12]}, not at {pinned[:12]} of tools.lock.json{other}")
    return home / "tools" / "merge_coverage.py"


def merge(files: list[Path], out: Path) -> dict[str, Any]:
    """Add the counts of coverage files of one build, after a check that they list the same covergroups."""
    first: list[Any] | None = None
    for path in files:
        listed = [[item["id"], item["type"], item["items"]] for item in _read(path, "kirimasim.coverage/1")["instances"]]
        if first is None:
            first = listed
        elif listed != first:
            raise ToolError(f"{path} and {files[0]} list different covergroups. Every test of a build has to construct the same ones in the same order")
    # A test may have hundreds of runs, so the list of files goes through a chain of merges of 100
    done, rest = None, list(files)
    while rest:
        part, rest = rest[:100], rest[100:]
        command = [sys.executable, str(merge_tool()), "-o", str(out), *(map(str, [done] if done else [])), *map(str, part)]
        result = subprocess.run(command, capture_output=True, text=True, errors="replace")
        if result.returncode != 0:
            raise ToolError(f"merge_coverage.py ended with {result.returncode}: {result.stderr.strip()[-400:]}")
        done = out
    return _read(out, "kirimasim.coverage/1")


# The summary -------------------------------------------------------------------------------------------------------


def summarize(data: dict[str, Any], hierarchy: dict[str, str], design: set[str]) -> dict[str, Any]:
    """The counts of one merged file. `hierarchy` gives the file of each instance, `design` the files of the design."""
    groups: dict[str, dict[str, Any]] = {}
    for name, text, hit in _bins(data):
        group = groups.setdefault(name, {"hit": 0, "bins": 0, "missed": []})
        group["bins"] += 1
        if hit:
            group["hit"] += 1
        else:
            group["missed"].append(text)
    covers = {item["name"]: item["successes"] for item in data["directives"]}
    code: dict[str, dict[str, list[int]]] = {"design": {}, "properties": {}, "checkers": {}}
    missed: dict[str, list[str]] = {}
    for part, point, text in _code(data, hierarchy, design):
        hit = point["count"] > 0
        count = code[part].setdefault(point["kind"], [0, 0])
        count[0] += hit
        count[1] += 1
        if part == "design" and not hit:
            missed.setdefault(point["instance"], []).append(text)
    return {"groups": groups, "covers": covers, "code": code, "missed": missed}


def counted_bins(data: dict[str, Any]) -> Iterator[dict[str, Any]]:
    """Each bin that contributes to functional coverage, once per bin regardless of positive weight."""
    for point in data["points"]:
        if point.get("kind") != "coverpoint-default-bin" and point.get("weight", 1) != 0:
            yield point


def _bins(data: dict[str, Any]) -> Iterator[tuple[str, str, bool]]:
    """Each counted bin with the name of its covergroup, and whether it has reached its threshold."""
    names = {}
    seen: Counter[str] = Counter()
    for item in data["instances"]:
        seen[item["type"]] += 1
        short = item["type"].rpartition("::")[2].rpartition(".")[2]          # of a class in a package, or of a module
        names[json.dumps(item["id"])] = short if seen[item["type"]] == 1 else f"{short}#{seen[item['type']]}"
    for point in counted_bins(data):
        yield names[json.dumps(point["instance"])], f"{point['label']}[{point['bin']}]", point["hits"] >= point["at_least"]


def _code(data: dict[str, Any], hierarchy: dict[str, str], design: set[str]) -> Iterator[tuple[str, dict[str, Any], str]]:
    """Every point of the code with the part that it belongs to (design, properties or checkers) and its name for people."""
    sources: dict[str, tuple[list[str], int]] = {}
    for point in data.get("code", {}).get("points", []):
        file, line = _file_of(point["instance"], hierarchy), point["source"][1]
        part = "design" if file in design else "checkers"
        if part == "design":
            if file not in sources:
                text = (ROOT / file).read_text(encoding="utf-8").splitlines()
                sources[file] = text, next((number for number, content in enumerate(text, 1) if SECTION.match(content)), len(text) + 1)
            text, section = sources[file]
            if line > section or (point["kind"] == "line" and line <= len(text) and PROPERTY.match(text[line - 1])):
                part = "properties"
        yield part, point, f"{point['kind']} {file}:{line}" + (f" {point['arm']}" if point["arm"] else "")


def together(merged: Iterable[tuple[dict[str, Any], dict[str, str], set[str]]]) -> dict[str, Any]:
    """The cover statements of all the builds with their places and counts, and what no run of any build reached.
    A point that only some builds have counts for those."""
    covers: dict[str, dict[str, Any]] = {}
    code: dict[tuple[Any, ...], dict[str, Any]] = {}
    bins: dict[tuple[str, str], bool] = {}
    reached: set[tuple[Any, ...]] = set()
    for data, hierarchy, design in merged:
        files = data.get("sources", [])
        for item in data["directives"]:
            number, line, column = item.get("source", (len(files), 0, 0))
            cover = covers.setdefault(item["name"], {"name": item["name"], "file": files[number] if number < len(files) else "", "line": line, "column": column, "successes": 0})
            cover["successes"] += item["successes"]
        for group, text, hit in _bins(data):
            bins[group, text] = hit or bins.get((group, text), False)
        for part, point, _ in _code(data, hierarchy, design):
            if part == "design":
                # Two branches may stand on one line, so the place has the column and the number too
                line, column, *_ = *point["source"][1:], 0
                place = {"instance": point["instance"], "kind": point["kind"], "file": _file_of(point["instance"], hierarchy), "line": line, "column": column,
                         "ordinal": point.get("ordinal", 0), "arm": point["arm"] or ""}
                code[tuple(place.values())] = place
                if point["count"]:
                    reached.add(tuple(place.values()))
    missed: dict[str, list[str]] = {}
    for (group, text), hit in bins.items():
        if not hit:
            missed.setdefault(group, []).append(text)
    return {"covers": list(covers.values()),
            "never": {"bins": missed, "covers": [cover for cover in covers.values() if cover["successes"] == 0],
                      "code": [place for key, place in code.items() if key not in reached]}}


def _file_of(instance: str, hierarchy: dict[str, str]) -> str:
    """A generate block is not an instance of its own, so the nearest instance above it counts."""
    while instance and instance not in hierarchy:
        instance = instance.rpartition(".")[0]
    return hierarchy.get(instance, "")


def report(directories: list[Path], out: Path, path: Path = sim.SIM_FILE) -> dict[str, Any]:
    """Write summary.json, coverage.md and one merged file for each build. Return the summary."""
    runs = find_runs(directories)
    builds, _ = sim.load(path)
    out.mkdir(parents=True, exist_ok=True)
    result: dict[str, Any] = {"schema": SCHEMA, "runs": [], "builds": {}}
    by_build: dict[str, list[tuple[Path, dict[str, Any]]]] = {}
    for directory, record in runs:
        result["runs"].append({key: record[key] for key in ("test", "seed", "build", "passed")}
                              | {"assertions": [] if record["passed"] else sorted(sim.failed_assertions((directory / "run.log").read_text(encoding="utf-8", errors="replace")))})
        if record["passed"]:
            by_build.setdefault(record["build"], []).append((directory, record))
    merged = []
    if unknown := sorted(set(by_build) - set(builds)):
        raise ToolError(f"{path.name} has no build {', '.join(unknown)}. Pass the same --file as for the simulations")
    for name in (name for name in builds if name in by_build):
        passed = by_build[name]
        digests = {record["digest"] for _, record in passed}
        if len(digests) > 1:
            raise ToolError(f"the runs of {name} come from {len(digests)} different builds. Run the regression again")
        build = sim.with_uvm(builds[name], passed[0][1].get("uvm", "accellera"))
        with sim.ready(build, True) as (directory, digest, _):
            hierarchy = json.loads((directory / "hierarchy.json").read_text(encoding="utf-8"))
        if digest not in digests:
            raise ToolError(f"the sources of {name} have changed since its runs. Run the regression again")
        data = merge([directory / "coverage.json" for directory, _ in passed], out / f"{name}.json")
        result["builds"][name] = {"runs": len(passed), "merged": f"{name}.json", **summarize(data, hierarchy, set(builds[name].design))}
        merged.append((data, hierarchy, set(builds[name].design)))
    result |= together(merged)
    (out / "summary.json").write_text(json.dumps(result, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    (out / "coverage.md").write_text(markdown(result), encoding="utf-8")
    return result


def share(hit: int, whole: int) -> str:
    """Rounded down, so that 100.0 % means every one."""
    return f"{hit * 1000 // whole / 10:.1f} % ({hit} of {whole})" if whole else "nothing to count"


def markdown(result: dict[str, Any]) -> str:
    failed = [run for run in result["runs"] if not run["passed"]]
    lines = ["# Coverage", "", f"{len(result['runs']) - len(failed)} runs passed and are counted. {len(failed)} failed and are not.", ""]
    lines += [f"- left out: {run['test']}, seed {run['seed']}" for run in failed] + ([""] if failed else [])
    for name, build in result["builds"].items():
        covers = build["covers"]
        lines += [f"## {name}", "", f"{build['runs']} runs", "", "| Covergroup | Bins hit | Missed |", "| --- | --- | --- |"]
        lines += [f"| {group} | {share(entry['hit'], entry['bins'])} | {_some(entry['missed'], 12)} |" for group, entry in build["groups"].items()]
        lines += ["", f"Cover statements that matched: {share(sum(count > 0 for count in covers.values()), len(covers))}", ""]
        lines += [f"- never: {cover}" for cover, count in covers.items() if count == 0]
        lines += ["", "| Code of the design | Reached |", "| --- | --- |"]
        lines += [f"| {kind} | {share(*count)} |" for kind, count in build["code"]["design"].items()]
        apart = {part: sum(whole for _, whole in build["code"][part].values()) for part in ("properties", "checkers")}
        lines += ["", f"Not in these counts: {apart['properties']} points of the properties in the design, and {apart['checkers']} of the checkers bound to it."]
        lines += ["", "### Points of the design that no run reached", "", "summary.json names every toggle.", ""]
        lines += [f"- {instance}: {_missed(points)}" for instance, points in build["missed"].items()] or ["None."]
        lines.append("")
    if any(result["never"].values()):
        lines += ["## Points that no run of any build reached", "", "Look at these first: a stimulus is missing, or the point cannot be reached. `dv.py unr` looks for a way to the covers of a formal target.", ""]
        lines += [f"- {group}: {', '.join(texts)}" for group, texts in result["never"]["bins"].items()]
        lines += [f"- {cover['name']} ({cover['file']}:{cover['line']})" for cover in result["never"]["covers"]]
        code: dict[str, list[str]] = {}
        for place in result["never"]["code"]:
            code.setdefault(place["instance"], []).append(f"{place['kind']} {place['file']}:{place['line']} {place['arm']}".rstrip())
        lines += [f"- {instance}: {_missed(points)}" for instance, points in code.items()] + [""]
    return "\n".join(lines)


def _missed(points: list[str]) -> str:
    named = [point for point in points if not point.startswith("toggle ")]
    toggles = len(points) - len(named)
    return "; ".join([text for text in (_some(named, MOST_MISSED), f"{toggles} toggles" if toggles else "") if text])


def _some(entries: list[str], most: int) -> str:
    more = len(entries) - most
    return ", ".join(entries[:most]) + (f" and {more} more" if more > 0 else "")


def outline(result: dict[str, Any]) -> list[str]:
    """A few lines for the terminal."""
    lines = []
    for name, build in result["builds"].items():
        hit, bins = (sum(group[key] for group in build["groups"].values()) for key in ("hit", "bins"))
        covers = build["covers"].values()
        code = ", ".join(f"{kind} {share(*count)}" for kind, count in build["code"]["design"].items())
        lines.append(f"{name}: {build['runs']} runs; covergroups {share(hit, bins)}; covers {share(sum(count > 0 for count in covers), len(covers))}; {code}")
    failed = sum(not run["passed"] for run in result["runs"])
    return lines + ([f"{failed} runs failed and are left out"] if failed else [])
