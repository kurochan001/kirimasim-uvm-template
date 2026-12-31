# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The pass criteria of a simulation test (section 10 of docs/PLAN.md), in one place.

A run passes only when every criterion is met. Evidence that is missing, cut off or unreadable is a
reason to fail, never a pass. Both `dv.py sim` and the runner of kirimasim-regress call judge().

    python3 scripts/verdict.py --test t_regs --kind register --log run.log --result result.json --exit-code 0

Exit codes: 0 the test passed, 1 it failed, 2 the command line is wrong.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Sequence

RESULT_SCHEMA = "kirimasim.result/1"
KINDS = ("uvm", "scoreboard", "register")

RUNNING = re.compile(r"\[RNTST\] Running test (\S+?)\.\.\.")
SUMMARY = re.compile(r"^--- UVM Report Summary ---\s*$", re.MULTILINE)
SUMMARY_COUNT = re.compile(r"^(UVM_ERROR|UVM_FATAL) :\s*(\d+)\s*$", re.MULTILINE)
# A message line. The count lines of the summary start with the same words.
MESSAGE = re.compile(r"^\s*(?:UVM_ERROR|UVM_FATAL)\b(?!\s*:\s*\d+\s*$).*$", re.MULTILINE)
MESSAGE_ID = re.compile(r"\[([^\]\s]+)\]")
SCOREBOARD = re.compile(
    r"SCOREBOARD: expected (\d+) completed (\d+) extra (\d+) missing (\d+) duplicate (\d+)\s*$", re.MULTILINE)
REGISTERS = re.compile(r"REGISTERS: operations (\d+) failed (\d+)\s*$", re.MULTILINE)


@dataclass
class Verdict:
    reasons: list[str] = field(default_factory=list)
    error_ids: list[str] = field(default_factory=list)  # IDs of the UVM_ERROR and UVM_FATAL messages, in order

    @property
    def passed(self) -> bool:
        return not self.reasons


def judge(log: str, result: Any, exit_code: int, test: str, kind: str = "uvm") -> Verdict:
    """Judge one run from its log, its result file (parsed, or None when there is none) and its exit code."""
    if kind not in KINDS:
        raise ValueError(f"unknown kind of test: {kind}")
    verdict = Verdict()
    _judge_result(verdict.reasons, result, exit_code, test)
    _judge_uvm(verdict, log, test)
    if kind == "scoreboard":
        _judge_scoreboard(verdict.reasons, log)
    elif kind == "register":
        _judge_registers(verdict.reasons, log)
    return verdict


def _judge_result(reasons: list[str], result: Any, exit_code: int, test: str) -> None:
    if exit_code != 0:
        reasons.append(f"the exit code is {exit_code}")
    if result is None:
        reasons.append("there is no result file: kirimasim did not finish the run")
        return
    if not isinstance(result, dict) or result.get("schema") != RESULT_SCHEMA:
        reasons.append(f"the result file is not {RESULT_SCHEMA}")
        return
    recorded = result.get("exit_code")
    if type(recorded) is not int:
        reasons.append("the result file has no integer exit code")
    elif recorded != exit_code:
        reasons.append(f"the result file gives exit code {recorded}, the process gave {exit_code}")
    arguments = result.get("args")
    if not isinstance(arguments, list) or not all(isinstance(arg, str) for arg in arguments):
        reasons.append("the result file has no valid argument list")
    else:
        if "--fail-on-error" not in arguments:
            reasons.append("the run did not use --fail-on-error")
        for arg in arguments:
            name, _, value = arg.partition("=")
            if name == "+UVM_TESTNAME" and value != test:
                reasons.append(f"the result file gives +UVM_TESTNAME={value!r}, expected {test!r}")
    if result.get("stage") != "simulation":
        reasons.append(f"the run ended in stage {result.get('stage')}, before the end of simulation")
        return
    end = result.get("end")
    reason = end.get("reason") if isinstance(end, dict) else None
    if reason != "finish":
        reasons.append(f"the simulation ended with {reason}, not with $finish")
    reports = result.get("reports")
    for name in ("error", "fatal", "assertion_failures"):
        count = reports.get(name) if isinstance(reports, dict) else None
        if type(count) is not int:
            reasons.append(f"the result file has no count of {name}")
        elif count:
            reasons.append(f"the result file counts {count} of {name}")
    # Preserve the verdict and all counts. Give JUnit the actual diagnostic before the exit code.
    first = result.get("first_error")
    if reasons and isinstance(first, dict) and isinstance(first.get("message"), str) and first["message"].strip():
        location = f"{first['file']}:{first['line']}: " if first.get("file") and first.get("line") else ""
        scope = f"{first['scope']}: " if first.get("scope") else ""
        reasons.insert(0, location + scope + first["message"].strip().splitlines()[0])


def _judge_uvm(verdict: Verdict, log: str, test: str) -> None:
    reasons = verdict.reasons
    started = RUNNING.findall(log)
    if started != [test]:
        reasons.append(f"the log names the test {', '.join(started) or '(none)'}, not {test}")
    messages = MESSAGE.findall(log)
    for line in messages:
        found = MESSAGE_ID.search(line)
        verdict.error_ids.append(found[1] if found else "?")
    if messages:
        reasons.append(f"{len(messages)} UVM_ERROR or UVM_FATAL message(s), the first: {messages[0].strip()}")
    summaries = list(SUMMARY.finditer(log))
    if len(summaries) != 1:
        reasons.append(f"the log has {len(summaries)} UVM summaries instead of 1")
        return
    counts = SUMMARY_COUNT.findall(log, summaries[0].end())
    for severity in ("UVM_ERROR", "UVM_FATAL"):
        found = [int(number) for name, number in counts if name == severity]
        if len(found) != 1:
            reasons.append(f"the UVM summary has {len(found)} counts of {severity} instead of 1")
        elif found[0]:
            reasons.append(f"the UVM summary counts {found[0]} {severity}")


def _judge_scoreboard(reasons: list[str], log: str) -> None:
    lines = SCOREBOARD.findall(log)
    if len(lines) != 1:
        reasons.append(f"the log has {len(lines)} scoreboard lines instead of 1")
        return
    expected, completed, extra, missing, duplicate = map(int, lines[0])
    if expected == 0:
        reasons.append("the scoreboard expected nothing")
    if completed != expected:
        reasons.append(f"the scoreboard expected {expected}, and {completed} completed")
    for name, count in (("extra", extra), ("missing", missing), ("duplicate", duplicate)):
        if count:
            reasons.append(f"the scoreboard counts {count} {name}")


def _judge_registers(reasons: list[str], log: str) -> None:
    lines = REGISTERS.findall(log)
    if len(lines) != 1:
        reasons.append(f"the log has {len(lines)} register lines instead of 1")
        return
    operations, failed = map(int, lines[0])
    if operations == 0:
        reasons.append("no register operation ran")
    if failed:
        reasons.append(f"{failed} register operation(s) had a failed status")


def read_result(path: Path) -> Any:
    """The parsed result file, None when there is none, or a value that judge() refuses."""
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return None
    except (OSError, ValueError):
        return "unreadable"


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Judge one simulation run by the pass criteria of the plan.")
    parser.add_argument("--test", required=True, help="the name of the test that was asked for")
    parser.add_argument("--kind", choices=KINDS, default="uvm", help="the criteria added for the kind of test")
    parser.add_argument("--log", required=True, type=Path, help="the output of kirimasim, stdout and stderr")
    parser.add_argument("--result", required=True, type=Path, help="the file of --result")
    parser.add_argument("--exit-code", required=True, type=int, help="the exit code of kirimasim")
    options = parser.parse_args(argv)
    try:
        log = options.log.read_text(encoding="utf-8", errors="replace")
    except OSError as error:
        parser.error(f"cannot read the log: {error.strerror}")
    verdict = judge(log, read_result(options.result), options.exit_code, options.test, options.kind)
    print(f"{'PASS' if verdict.passed else 'FAIL'} {options.test}")
    for reason in verdict.reasons:
        print(f"  {reason}")
    return 0 if verdict.passed else 1


if __name__ == "__main__":
    sys.exit(main())
