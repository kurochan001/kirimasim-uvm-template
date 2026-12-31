# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""One summary of a regression of dv.py, which has up to three parts: sim, evidence and formal (section 10 of docs/PLAN.md).

kirimasim-regress runs each part and judges it. This module adds the parts up and names what the results rest on:
the commit, the versions of the tools and the seeds. It writes no absolute path, so a summary may leave the machine.

A failed job that ran again for its waveforms (dv.py regress --wave-rerun) counts once, with its first result. The summary
names the second one, with the waveforms, beside the failure.
"""

from __future__ import annotations

import json
import shlex
import subprocess
from collections import Counter
from pathlib import Path
from typing import Any, Iterable
from xml.etree import ElementTree

import cov_report
import progress
import sim
import toolchain
from toolchain import ToolError

SCHEMA = "kirimasim-uvm-template.regression/1"
PARTS = ("sim", "evidence", "formal")


def source_state(root: Path) -> dict[str, Any]:
    """The commit of the sources, and whether a file differs from it. Both are None outside a git work tree."""
    answers = []
    for arguments in (["rev-parse", "HEAD"], ["status", "--porcelain"]):
        try:
            done = subprocess.run(["git", "-C", str(root), *arguments], capture_output=True, text=True, timeout=60)
        except (OSError, subprocess.TimeoutExpired):
            return {"commit": None, "changed": None}
        if done.returncode != 0:
            return {"commit": None, "changed": None}
        answers.append(done.stdout.strip())
    return {"commit": answers[0], "changed": bool(answers[1])}


def gather(out: Path, verdicts: progress.Regression, source: dict[str, Any], tools: dict[str, str]) -> dict[str, Any]:
    """What the parts below `out` found. `verdicts` are those of kirimasim-regress for the items, over all parts."""
    parts, failures, seeds, simulations, formal = {}, [], {}, [], Counter()
    master = None
    sync_runs = sync_active = 0
    for name in PARTS:
        directory = out / name
        if not directory.is_dir():
            continue
        record = _load(directory / "regression.json", progress.REGRESSION)
        rows = cov_report.read_results(directory)
        jobs = [row for row in rows if not row.get("wave")]
        repeated = {(row["item"], row["test"], row["seed"]): row for row in rows if row.get("wave")}
        parts[name] = {"tags": record["selection"]["tags"], "start": record["start"], "end": record["end"], "jobs": len(jobs),
                       "results": dict(Counter(job["class"] for job in jobs))}
        if name == "sim":
            master = record["master_seed"]
        for job in jobs:
            attempt = _attempt(directory, job)
            paths = sorted(attempt.rglob("run.json"))
            runs = [_load(path, sim.RUN_SCHEMA) for path in paths]
            simulations += [run["passed"] for run in runs]
            for run in runs:
                seeds.setdefault(run["test"], set()).add(run["seed"])
                if run.get("sync_random"):
                    sync_runs += 1
                    sync_active += bool(run.get("sync_stages"))
            formal.update((seen["kind"], seen["status"]) for seen in (job.get("formal") or {}).get("observations", []))
            if job["class"] == "pass":
                continue
            failed = [_failed_run(out, path.parent, run) for path, run in zip(paths, runs) if not run["passed"]]
            log = attempt / "output.log"
            failures.append({"part": name, "item": job["item"], "test": job["test"], "seed": job["seed"], "result": job["class"], "known_issue": job.get("known_issue"),
                             "attempt": job.get("attempt", 1), "directory": attempt.relative_to(out).as_posix() if attempt.is_dir() else None,
                             "reason": _plain(_cause(job)), "log": log.relative_to(out).as_posix() if log.is_file() else "", "runs": failed,
                             "rerun": _rerun(directory, repeated.get((job["item"], job["test"], job["seed"])), runs)})
    summary = out / "coverage" / "summary.json"
    return {"schema": SCHEMA, "run": out.name, "date": verdicts.day.isoformat(), "source": source, "tools": tools, "master_seed": master, "parts": parts,
            "partial": verdicts.partial, "items": verdicts.items, "simulations": {"runs": len(simulations), "passed": sum(simulations)},
            "formal": {kind: {status: count for (of, status), count in sorted(formal.items()) if of == kind} for kind in sorted({kind for kind, _ in formal})},
            "coverage": _coverage(cov_report.read_summary(summary)) if summary.is_file() else {}, "groups": [], "failures": failures,
            "sync_random": {"requested": sync_runs, "active": sync_active},
            "seeds": {test: sorted(found) for test, found in sorted(seeds.items())}}


def _attempt(part: Path, job: dict[str, Any]) -> Path:
    relative = Path(job["directory"])
    if relative.is_absolute() or ".." in relative.parts or not (part / relative).resolve().is_relative_to(part.resolve()):
        raise ToolError(f"{part.name}: attempt directory outside the regression")
    return part / relative


def triage(out: Path, failures: list[dict[str, Any]]) -> list[dict[str, Any]]:
    """Ask the pinned reader for the symptoms of each part. A symptom can have several causes."""
    groups = []
    for name in PARTS:
        if not any(failure["part"] == name for failure in failures):
            continue
        done = toolchain.run_regress(["triage", str(out / name), "--json"])
        if done.returncode:
            raise ToolError(f"triage of {name} ended with {done.returncode}: {(done.stderr or done.stdout).strip()[-400:]}")
        try:
            report = json.loads(done.stdout)
            if report["schema"] != "kirimasim-regress.triage/1":
                raise ValueError("unexpected triage schema")
            for group in report["groups"]:
                sample = group["representative"]
                groups.append({"part": name, "id": group["id"], "count": group["count"], "signature": _plain(group["signature"]),
                               "representative": {key: sample[key] for key in ("item", "test", "seed", "attempt")}})
        except (ValueError, TypeError, KeyError) as error:
            raise ToolError(f"invalid triage report for {name}: {error}") from error
    return groups


def _failed_run(out: Path, directory: Path, run: dict[str, Any]) -> dict[str, Any]:
    """Evidence of this simulation only. A stopped run may have no result or waveform."""
    entry = {key: run[key] for key in ("test", "build", "seed")}
    entry.update(run=f"{run['test']}, {run['build']}, seed {run['seed']}", reason=_plain(_telling(run["reasons"])), again=again(run))
    for key, name in (("log", "run.log"), ("result", "result.json"), ("waves", sim.WAVES)):
        path = directory / name
        if path.is_file():
            entry[key] = path.relative_to(out).as_posix()
    return entry


def again(run: dict[str, Any]) -> str:
    command = " ".join(["python3 scripts/dv.py sim", "--test", run["test"], "--build", run["build"], "--seed", str(run["seed"]), "--waves"])
    command += sim.mode_args(run.get("uvm", "accellera"), run.get("sync_random", False))
    if run.get("coverage"):
        command += " --cov"
    if run.get("file"):
        command += f" --file {shlex.quote(run['file'])}"
    if run.get("inputs_sha256"):
        command += f" --expect-inputs {shlex.quote(run['inputs_sha256'])}"
    if "coverage" in run:
        command += " --out " + sim.wave_out(run["test"], run["seed"]).relative_to(sim.ROOT).as_posix()
    return command


def _rerun(part: Path, row: dict[str, Any] | None, first: list[dict[str, Any]]) -> dict[str, Any] | None:
    """The result of the second attempt of a failed job, and its waveforms. None when the job ran once.

    A job with several tests has a waveform of each. Those of the simulations that passed both times are left out. A
    simulation that was stopped has no record, but it may have begun its waveform.
    """
    if row is None:
        return None
    passed, waves = {run["test"] for run in first if run["passed"]}, []
    for path in sorted(_attempt(part, row).rglob(sim.WAVES)):
        record = path.with_name("run.json")
        run = _load(record, sim.RUN_SCHEMA) if record.is_file() else None
        if run is None or not run["passed"] or run["test"] not in passed:
            waves.append(path.relative_to(part.parent).as_posix())
    return {"result": row["class"], "waves": waves}


def _cause(job: dict[str, Any]) -> str:
    """The reason of kirimasim-regress. For an exit code, which says little, the first error of the runner, without the list of labels before it."""
    reason, first = job.get("reason") or "", job.get("first_error") or ""
    return reason if reason and not (first and reason.startswith("exit code")) else first.partition(": ")[2] or first


def _telling(reasons: list[str]) -> str:
    """The first reason that says what went wrong. An exit code and a count say only that something did."""
    return next((reason for reason in reasons if not reason.startswith(("the exit code", "the result file counts", "the UVM summary counts"))), reasons[0] if reasons else "")


def _plain(text: str) -> str:
    """The first line of a reason, with the last part alone of each absolute path."""
    line = text.strip().splitlines()[0] if text.strip() else ""
    return " ".join(word if not word.lstrip("'\"(").startswith("/") else word.rsplit("/", 1)[-1] for word in line.split(" "))


def _coverage(data: dict[str, Any]) -> dict[str, Any]:
    """Points reached and all points, for each build."""
    return {name: {"runs": build["runs"], "covergroups": [sum(group["hit"] for group in build["groups"].values()), sum(group["bins"] for group in build["groups"].values())],
                   "covers": [sum(count > 0 for count in build["covers"].values()), len(build["covers"])], **build["code"]["design"]}
            for name, build in data["builds"].items()}


def _load(path: Path, schema: str) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        raise ToolError(f"{path.name}: {error}") from error
    if not isinstance(data, dict) or data.get("schema") != schema:
        raise ToolError(f"{path.name}: the schema is not {schema}")
    return data


def read(path: Path) -> dict[str, Any]:
    return _load(path, SCHEMA)


def count(verdicts: Iterable[str]) -> dict[str, int]:
    """The items by their verdict, the passes first."""
    found = Counter(verdicts)
    return {name: found[name] for name in sorted(found, key=lambda name: (name != "pass", name))}


def markdown(data: dict[str, Any]) -> str:
    source = data["source"]
    where = f"the commit {source['commit'][:12]}{', with changes that are not committed' if source['changed'] else ''}" if source["commit"] else "sources that are not in git"
    lines = [f"# Regression {data['run']}", "", f"{data['date']}, on {where}.", ""]
    if data["master_seed"] is not None:
        lines += [f"The seeds are new. The master seed {data['master_seed']} gives them again: `--master-seed {data['master_seed']}`.", ""]
    sync = data.get("sync_random", {})
    if sync.get("requested"):
        lines += [f"With `--sync-random`, {sync['active']} of {sync['requested']} simulations reported synchronizer depths. See `sync_stages` in each `run.json`.", ""]
    if data["partial"]:
        lines += ["This regression is partial: it did not run every test of the item table.", ""]
    lines += ["| Items | Count |", "| --- | --- |", *(f"| {name} | {number} |" for name, number in count(data["items"].values()).items()), ""]
    lines += ["| Part | Jobs | Results |", "| --- | --- | --- |"]
    lines += [f"| {name} | {part['jobs']} | {', '.join(f'{number} {result}' for result, number in part['results'].items())} |" for name, part in data["parts"].items()]
    lines += ["", f"{data['simulations']['passed']} of {data['simulations']['runs']} simulations passed.", ""]
    if data["formal"]:
        lines += ["| Formal | Answers |", "| --- | --- |", *(f"| {kind} | {', '.join(f'{number} {status}' for status, number in found.items())} |" for kind, found in data["formal"].items()), ""]
    if data["coverage"]:
        kinds = ["covergroups", "covers", "line", "branch", "toggle"]
        lines += [f"| Build | Runs | {' | '.join(kinds)} |", f"| --- | --- |{' --- |' * len(kinds)}"]
        lines += [f"| {name} | {build['runs']} | {' | '.join(cov_report.share(*build[kind]) if kind in build else '' for kind in kinds)} |" for name, build in data["coverage"].items()] + [""]
    if data.get("groups"):
        lines += ["## Failure groups", "", "Each group shares a symptom. Check the cause in the runs below.", ""]
        for group in data["groups"]:
            sample = group["representative"]
            seed = "unseeded" if sample["seed"] is None else f"seed {sample['seed']}"
            lines.append(f"- {group['part']}, {group['count']} affected. Start with {sample['item']}, {sample['test']}, {seed}, "
                         f"attempt {sample['attempt']}. `{group['signature']}`")
        lines.append("")
    lines += ["## Failures, and tests that did not run", ""]
    if not data["failures"]:
        lines += ["None.", ""]
    for failure in data["failures"]:
        log = f". Log: `{failure['log']}`" if failure.get("log") else ""
        lines.append(f"- {failure['item']}, {failure['test']}{'' if failure['seed'] is None else ', seed ' + str(failure['seed'])}: {failure['result']}"
                     f"{', known issue ' + failure['known_issue'] if failure['known_issue'] else ''}. {failure['reason']}{log}")
        lines += [f"  - {run['run']}: {run['reason']}. Again: `{run['again']}`" for run in failure["runs"]]
        if rerun := failure.get("rerun"):  # a summary of an earlier version has no such key
            lines.append(f"  - Run again with waveforms: {rerun['result']}{', so the failure does not come every time' if rerun['result'] == 'pass' else ''}. "
                         + (", ".join(f"`{path}`" for path in rerun["waves"]) or "No waveform was written"))
    lines += [""] if data["failures"] else []
    lines += ["## Tools", "", *(f"- {name}: {version}" for name, version in data["tools"].items()), ""]
    return "\n".join(lines)


def write(out: Path, data: dict[str, Any]) -> list[Path]:
    """summary.json, summary.md, and one junit.xml with the suites of every part."""
    (out / "summary.json").write_text(json.dumps(data, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    (out / "summary.md").write_text(markdown(data), encoding="utf-8")
    whole = ElementTree.Element("testsuites", name=data["run"])
    for name in data["parts"]:
        root = ElementTree.parse(out / name / "junit.xml").getroot()
        for suite in [root] if root.tag == "testsuite" else list(root):
            suite.set("name", f"{name}.{suite.get('name', '')}".rstrip("."))
            whole.append(suite)
    ElementTree.ElementTree(whole).write(out / "junit.xml", encoding="utf-8", xml_declaration=True)
    return [out / "summary.json", out / "summary.md", out / "junit.xml"]
