# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The sign-off record: one document with everything that a person needs for the decision (section 10 of docs/PLAN.md).

Every figure comes from a file that a tool wrote. The record says what is open, and it never says that something is
accepted: the cells Met, Decision, By and Date stay empty for the person.
"""

from __future__ import annotations

import json
import re
from collections import Counter
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable

import cov_report
import items
import mutate
import plan
import regression
from toolchain import ToolError

ID = re.compile(r"\b[A-Z][A-Z0-9]*-[A-Z0-9]+\b")
# The names at the head of a message: an item, a requirement such as RQ-REG-INT_STATUS, or a block such as sync_fifo
NAMED = re.compile(r"[A-Z][A-Z0-9_]*(?:-[A-Z0-9_]+)+|[a-z0-9]+(?:_[a-z0-9]+)+")
RANGE = re.compile(r"\b([A-Z][A-Z0-9]*-)(\d+) to \1(\d+)\b")
SEPARATOR = re.compile(r"^\|(\s*:?-+:?\s*\|)+\s*$")
DECISION = ("Decision", "By", "Date")


@dataclass
class Inputs:
    table: items.Book
    book: plan.Plan | None
    final: dict[str, Any]                          # the summary of the regression that is signed off
    nightly: list[dict[str, Any]] = field(default_factory=list)       # the summaries of the last nightly runs, the oldest first
    mutants: dict[str, Any] | None = None
    reviews: dict[str, tuple[int, int]] = field(default_factory=dict)  # rows with a decision and all rows, by the file
    problems: list[str] = field(default_factory=list)                  # the errors of dv.py vplan check --signoff
    commit: str | None = None                                          # the sources that are signed off
    planted: int = 0                                                   # the patches in mutants/, or 0 when nobody counted


def read_mutants(path: Path) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        raise ToolError(f"{path.name}: {error}") from error
    if not isinstance(data, dict) or data.get("schema") != mutate.SCHEMA:
        raise ToolError(f"{path.name}: the schema is not {mutate.SCHEMA}")
    return data


def read_reviews(directory: Path) -> dict[str, tuple[int, int]]:
    """The rows of the tables with the columns Decision, By and Date, in each review in English."""
    found = {}
    for path in sorted(directory.glob("*.md")):
        if path.name.endswith(".ja.md"):
            continue
        columns, rows = [], []
        lines = path.read_text(encoding="utf-8").splitlines()
        for number, line in enumerate(lines):
            if not line.startswith("|"):
                columns = []
            elif number + 1 < len(lines) and SEPARATOR.match(lines[number + 1]):
                heading = _cells(line)
                columns = [heading.index(name) for name in DECISION] if set(DECISION) <= set(heading) else []
            elif columns and not SEPARATOR.match(line):
                cells = _cells(line)
                rows.append(all(place < len(cells) and cells[place] for place in columns))
        if rows:
            found[path.name] = (sum(rows), len(rows))
    return found


def _cells(line: str) -> list[str]:
    return [cell.strip() for cell in re.split(r"(?<!\\)\|", line.strip().strip("|"))]


def named_items(text: str, known: Iterable[str]) -> list[str]:
    """The items that a criterion names, with those inside a range such as PERF-01 to PERF-03."""
    known, found = set(known), []
    for match in RANGE.finditer(text):
        found += [f"{match[1]}{number:0{len(match[2])}d}" for number in range(int(match[2]), int(match[3]) + 1)]
    return [name for name in dict.fromkeys([*found, *ID.findall(text)]) if name in known]


def verdicts(inputs: Inputs) -> dict[str, str]:
    """The verdict of each item in scope. An item with the method review has none from a tool."""
    found = {}
    for item in inputs.table.items()[0]:
        if item.row.get("status") == "out of scope":
            continue
        name = item.row.get("id")
        found[name] = "review" if item.row.get("method") == "review" else inputs.final["items"].get(name, "not run")
    return found


def of_requirement(states: list[str]) -> str:
    """pass needs every item to pass. A review by a person is named when nothing else is open."""
    others = [state for state in states if state not in ("pass", "review")]
    return others[0] if others else "review" if "review" in states else "pass" if states else "no item"


def in_a_row(summaries: list[dict[str, Any]], commit: str | None) -> int:
    """The last runs one after the other that had new seeds and no failure, on the sources that are signed off."""
    count = 0
    for data in reversed(summaries):
        if data["failures"] or data["partial"] or data["master_seed"] is None or data["source"]["changed"] or data["source"]["commit"] != commit:
            break
        count += 1
    return count


def open_points(inputs: Inputs, japanese: bool = False) -> list[str]:
    """What still stands against a sign-off, as far as a script can see it."""
    say = lambda english, translated: translated if japanese else english  # noqa: E731
    final, found = inputs.final, []
    source = final["source"]
    if source["commit"] is None or source["changed"]:
        found.append(say("The regression ran on sources that are not a commit", "回帰は、コミットされていないソースで実行された"))
    elif source["commit"] != inputs.commit:
        found.append(say(f"The regression ran on {source['commit'][:12]}, and the sources are now at {(inputs.commit or 'no commit')[:12]}",
                         f"回帰は {source['commit'][:12]} で実行された。今のソースは {(inputs.commit or 'コミットなし')[:12]}"))
    if final["partial"]:
        found.append(say("The regression did not run every test of the item table", "回帰は、検証項目表のテストをすべては実行していない"))
    states = verdicts(inputs)
    for state in sorted(set(states.values()) - {"pass", "review"}):
        names = [name for name, of in states.items() if of == state]
        found.append(say(f"{len(names)} items: {state} ({_some(names)})", f"{len(names)} 項目が {state}（{_some(names)}）"))
    if inputs.mutants is None:
        found.append(say("No result of the mutants was given", "ミュータントの結果が渡されていない"))
    elif missed := [mutant["name"] for mutant in inputs.mutants["mutants"] if mutant["state"] != "detected"]:
        found.append(say(f"{len(missed)} mutants are not detected ({_some(missed)})", f"{len(missed)} 個のミュータントが見つかっていない（{_some(missed)}）"))
    if inputs.mutants is not None and len(inputs.mutants["mutants"]) < inputs.planted:
        found.append(say(f"Only {len(inputs.mutants['mutants'])} of the {inputs.planted} mutants ran", f"{inputs.planted} 個のミュータントのうち {len(inputs.mutants['mutants'])} 個しか実行していない"))
    for name, (decided, rows) in inputs.reviews.items():
        if decided < rows:
            found.append(say(f"{rows - decided} rows of {name} have no decision", f"{name} の {rows - decided} 行に判断がない"))
    found += [say(f"dv.py vplan check --signoff: {text}", f"dv.py vplan check --signoff：{text}") for text in _grouped(inputs.problems)]
    return found


def _grouped(problems: list[str]) -> list[str]:
    """Messages that differ in the name at their head alone, as one line."""
    groups: dict[str, list[str]] = {}
    for text in problems:
        first, _, rest = text.partition(" ")
        key, name = (rest, first) if NAMED.fullmatch(first) else (text, "")
        groups.setdefault(key, []).append(name)
    return [f"{len(names)} × {key} ({_some(names)})" if names[0] else key + (f" ({len(names)} ×)" if len(names) > 1 else "") for key, names in groups.items()]


def _some(names: list[str], most: int = 8) -> str:
    return ", ".join(names[:most]) + (f", +{len(names) - most}" if len(names) > most else "")


def found_for(measure: str, inputs: Inputs, japanese: bool) -> str:
    """The figures that a tool gives for a measure of the sheet criteria."""
    say = lambda english, translated: translated if japanese else english  # noqa: E731
    final, states = inputs.final, verdicts(inputs)
    passed = sum(state == "pass" for state in states.values())
    builds = final["coverage"]
    if measure == "regression":
        runs = in_a_row(inputs.nightly, inputs.commit)
        return say(f"{passed} of {len(states)} items pass; {len(final['failures'])} failures; {runs} nightly runs in a row without a failure",
                   f"{len(states)} 項目のうち {passed} 項目が合格。失敗 {len(final['failures'])} 件。失敗のない夜間回帰の連続 {runs} 回")
    if measure == "functional coverage":
        return "; ".join(f"{name} {cov_report.share(*build['covergroups'])}" for name, build in builds.items())
    if measure == "code coverage":
        return "; ".join(f"{name}: " + ", ".join(f"{kind} {cov_report.share(*build[kind])}" for kind in ("line", "branch", "toggle") if kind in build) for name, build in builds.items())
    if measure == "formal":
        return "; ".join(f"{kind}: " + ", ".join(f"{number} {status}" for status, number in answers.items()) for kind, answers in final["formal"].items())
    if measure == "mutants":
        if inputs.mutants is None:
            return say("not given", "渡されていない")
        found = sum(mutant["state"] == "detected" for mutant in inputs.mutants["mutants"])
        return say(f"{found} of {len(inputs.mutants['mutants'])} detected", f"{len(inputs.mutants['mutants'])} 個のうち {found} 個を検出")
    if measure in ("review", "UNR"):  # a review of missed points has a name that begins with unr
        chosen = {name: rows for name, rows in inputs.reviews.items() if name.startswith("unr") == (measure == "UNR")}
        return "; ".join(say(f"{name}: {decided} of {rows} rows decided", f"{name}：{rows} 行のうち {decided} 行に判断あり") for name, (decided, rows) in chosen.items())
    if measure == "questions":
        rows = inputs.table.rows["questions"]
        unanswered = sum(not row.get("answer") for row in rows)
        return say(f"{unanswered} of {len(rows)} open", f"{len(rows)} 件のうち {unanswered} 件が未回答")
    return ""


def record(inputs: Inputs, name: str, language: str = "en", both: bool = True) -> str:
    """The text of the record in one language. Both have the same headings, tables and figures. `both` says that the other one is there."""
    japanese = language == "ja"
    say = lambda english, translated: translated if japanese else english  # noqa: E731
    final, states, about = inputs.final, verdicts(inputs), inputs.table.about
    commit = final["source"]["commit"]
    waiting = open_points(inputs, japanese)
    none = say("None.", "なし。")
    lines = [f"# {say('Sign-off record of', 'サインオフ記録：')} {about.get('name', '')}".replace("： ", "："), "",
             *([say(f"[日本語]({name}.ja.md) · This English text is the main version; where the two differ, this text holds.",
                    f"[English]({name}.md) · 英語版が正本です。日英が食い違うときは英語版に従います。"), ""] if both else []),
             say("`dv.py signoff` wrote this record from the outputs of the tools. The cells Met, Decision, By and Date are for the person who decides.",
                 "この記録は、`dv.py signoff` がツールの出力から書きました。「達成」「判断」「判断した人」「日付」の欄は、判断する人が書きます。"), "",
             f"## {say('State', '状態')}", ""]
    lines += [say(f"{len(waiting)} points are open:", f"{len(waiting)} 点が開いたままです。"), "", *(f"- {point}" for point in waiting), ""] if waiting else [
        say("No script sees an open point. The decision is still open.", "スクリプトから見て、開いたままの点はありません。判断はまだです。"), ""]
    lines += [f"## {say('What is signed off', '対象')}", "", f"| {say('What', '対象')} | {say('Version', '版')} |", "| --- | --- |",
              f"| {say('Specification', '仕様書')} | {about.get('source.spec', '')}, SHA-256 `{about.get('source.spec_sha256', '')[:16]}` |",
              f"| {say('Sources', 'ソース')} | {f'`{commit[:12]}`' if commit else say('no commit', 'コミットなし')}{say(', changed', '、変更あり') if final['source']['changed'] else ''} |",
              f"| {say('Regression', '回帰')} | {final['run']}, {final['date']}{'' if final['master_seed'] is None else say(', master seed ', '、マスターシード ') + str(final['master_seed'])} |",
              *(f"| {tool} | {version} |" for tool, version in final["tools"].items()), ""]
    lines += [f"## {say('Results', '結果')}", "", f"| {say('Items', '項目')} | {say('Count', '数')} |", "| --- | --- |",
              *(f"| {state} | {number} |" for state, number in regression.count(states.values()).items()), "",
              say(f"{final['simulations']['passed']} of {final['simulations']['runs']} simulations passed.", f"{final['simulations']['runs']} 回のシミュレーションのうち {final['simulations']['passed']} 回が合格しました。"), "",
              f"| {say('Measure', '測るもの')} | {say('Found', '結果')} |", "| --- | --- |",
              *(f"| {measure} | {text} |" for measure in plan.MEASURES if measure != "regression" and (text := found_for(measure, inputs, japanese))), ""]
    if inputs.nightly:
        lines += [f"| {say('Nightly run', '夜間回帰')} | {say('Sources', 'ソース')} | {say('Master seed', 'マスターシード')} | {say('Simulations', 'シミュレーション')} | {say('Failures', '失敗')} |", "| --- | --- | --- | --- | --- |"]
        lines += [f"| {data['run']}, {data['date']} | `{(data['source']['commit'] or '-')[:12]}`{say(', changed', '、変更あり') if data['source']['changed'] else ''} | {data['master_seed']} | {data['simulations']['runs']} | {len(data['failures'])} |" for data in inputs.nightly] + [""]
    lines += [f"## {say('Completion criteria', '完了基準')}", ""]
    if inputs.book is None:
        lines += [say("There is no plan workbook.", "計画ブックがありません。"), ""]
    else:
        lines += [f"| ID | {say('Criterion', '基準')} | {say('Target', '目標')} | {say('Found', '結果')} | {say('Met', '達成')} | {say('By', '判断した人')} | {say('Date', '日付')} |", "| --- | --- | --- | --- | --- | --- | --- |"]
        for row in inputs.book.rows["criteria"]:
            named = [f"{item} {states[item]}" for item in named_items(row.get("criterion"), states)]
            found = "; ".join([*named, *([text] if (text := found_for(row.get("measure"), inputs, japanese)) and not (named and row.get("measure") == "regression") else [])])
            lines.append(f"| {row.get('id')} | {_cell(row.get('criterion'))} | {_cell(row.get('target'))} | {found or say('No tool reports it', 'ツールは報告しない')} | | | |")
        lines.append("")
    lines += [f"## {say('Known failures', '既知の失敗')}", ""]
    known = [f"- {failure['item']}, {failure['test']}: {failure['known_issue']}. {failure['reason']}" for failure in final["failures"] if failure["known_issue"]]
    lines += [*(known or [none]), "", f"## {say('Requirements', '要求')}", "",
              say("A requirement passes when each of its items passes. `review` stands for an item that a person decides.", "要求は、その項目がすべて合格したときに合格です。`review` は、人が判断する項目です。"), "",
              f"| {say('Requirement', '要求')} | {say('Section', '節')} | {say('Items', '項目')} | {say('Result', '結果')} |", "| --- | --- | --- | --- |"]
    by_requirement: dict[str, list[str]] = {}
    for item in inputs.table.items()[0]:
        for ref in items.split_list(item.row.get("refs")):
            if item.row.get("id") in states:
                by_requirement.setdefault(ref.casefold(), []).append(item.row.get("id"))
    results = Counter()
    for row in inputs.table.rows["requirements"]:
        if row.get("status") == "out of scope":
            continue
        verifying = by_requirement.get(row.get("id").casefold(), [])
        result = of_requirement([states[item] for item in verifying])
        results[result] += 1
        lines.append(f"| {row.get('id')} | {_cell(row.get('section'))} | {', '.join(f'{item} {states[item]}' for item in verifying)} | {result} |")
    lines += ["", ", ".join(f"{number} {result}" for result, number in regression.count(results.elements()).items()) + say(".", "。"), "",
              f"## {say('Decision', '判断')}", "", f"| {say('Decision', '判断')} | {say('Conditions', '条件')} | {say('By', '判断した人')} | {say('Date', '日付')} |", "| --- | --- | --- | --- |", "| | | | |", ""]
    return "\n".join(lines)


def _cell(text: str) -> str:
    return " ".join(text.split()).replace("|", "\\|")
