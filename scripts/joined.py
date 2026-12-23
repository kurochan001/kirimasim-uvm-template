# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Join the sources of a formal target into one file, with the contracts of its inner blocks as assertions.

The checkers take one file (docs/notes/formal-files-proposal.md). The assumptions of a module on its inputs are its
contract. A checker takes an assumption as given wherever it stands, so a parent that breaks the contract of an inner
block would look right. In the joined file, below the top:

* a contract is an assertion, and a cover named case_<label> asks whether its case occurs. The assumptions on the first
  sample, which begin with !started_q, stay. So does a contract that blocks.toml names: only the outside can keep it;
* the covers are left out. They ask what the block can do, and the target of the block answers this;
* the assertions are left out where the module is a target itself with the same parameters.

A line stays a line, so a place in the joined file leads back to the source. scripts/formal.py calls this module.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Iterable, Mapping, Sequence

from toolchain import ToolError

NAME = "design.sv"           # the joined file. The checkers and the replay use the same name for their copies
CASE = "case_"
HIDDEN = re.compile(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\\n])*"|`define\b(?:\\\n|[^\n])*', re.DOTALL)
MODULE = re.compile(r"\bmodule\s+(?:(?:automatic|static)\s+)?(\w+)\b.*?\bendmodule\b", re.DOTALL)
STATEMENT = re.compile(r"(?:(?<![\w$.'])(\w+)\s*:\s*)?\b(assert|assume|cover)\s+property\b([^;]*);")
FIRST_SAMPLE = "!started_q"


@dataclass(frozen=True)
class Statement:
    """A property in a source."""
    module: str
    label: str
    kind: str                # assert, assume or cover
    place: str               # the source and the line
    text: str                # without comments, on one line
    first: bool = False      # an assumption on the first sample alone
    contract: bool = False   # an assumption that is an assertion in the joined file
    case: str = ""           # the label of the cover for the case of the contract


@dataclass(frozen=True)
class Joined:
    text: str
    parts: tuple[tuple[int, str, int], ...]      # for each source: its first line in the joined file, its name, its lines
    top: str
    instances: Mapping[str, str]                 # the module of each instance below the top, by its path
    statements: tuple[Statement, ...]
    assumed: frozenset[str] = frozenset()        # the contracts that stay assumptions, with their paths from the top
    left: tuple[str, ...] = ()                   # the modules whose assertions are left to their own targets
    whole: frozenset[str] = frozenset()          # the block inside a wrapper, whose properties are those of the target

    def instance(self, name: str) -> str:
        """The path of the instance that a property or a signal is in. It is empty for the top."""
        parts = name.split(".")[:-1]
        while parts and ".".join(parts) not in self.instances:
            parts.pop()     # the name of a generate block
        return ".".join(parts)

    def find(self, name: str) -> Statement | None:
        """The property with this path. A cover of a case leads to its contract."""
        module, label = self.instances.get(self.instance(name), self.top), name.rpartition(".")[2]
        return next((one for one in self.statements if one.module == module and label in (one.label, one.case)), None)

    def is_case(self, name: str) -> bool:
        found = self.find(name)
        return found is not None and bool(found.case) and name.rpartition(".")[2] == found.case

    def unexpected(self, names: Iterable[str]) -> list[str]:
        """The assumptions of inner blocks that nobody has allowed. A checker names every assumption that it uses."""
        wrong = []
        for name in names:
            found = self.find(name)
            if self.instance(name) and name not in self.assumed and not (found and found.first):
                wrong.append(name)
        return sorted(wrong)

    def outside(self, names: Iterable[str]) -> list[str]:
        """The assumptions of the top on its own inputs."""
        return sorted(name for name in names if not self.instance(name) and not ((found := self.find(name)) and found.first))

    def contracts(self) -> int:
        """How many contracts of the instances are assertions here. One in a generate loop counts once."""
        return sum(one.contract for module in self.instances.values() for one in self.statements if one.module == module)

    def translate(self, said: str) -> str:
        """The message of a tool, with the places in the joined file as places in the sources."""
        def source(match: re.Match[str]) -> str:
            line = int(match[1])
            return next((f"{name}:{line - first + 1}" for first, name, count in self.parts if first <= line < first + count), match[0])
        return re.sub(rf"(?:[^\s:'\"]*/)?{re.escape(NAME)}:(\d+)", source, said)


def bare(text: str) -> str:
    """The text with spaces in place of comments, strings and definitions of macros, so that every character keeps its place."""
    return HIDDEN.sub(lambda match: re.sub(r"[^\n]", " ", match[0]), text)


def case_of(body: str) -> str | None:
    """What stands before the implication of a property, with its clock, or None when there is no implication."""
    begin = body.find("(")
    depth = 0
    for place in range(begin, len(body)):
        depth += {"(": 1, "[": 1, "{": 1, ")": -1, "]": -1, "}": -1}.get(body[place], 0)
        if depth == 1 and body.startswith(("|->", "|=>"), place):
            return " ".join(body[begin + 1:place].split())
        if depth == 0:
            return None
    return None


def is_first(case: str | None) -> bool:
    """Whether the case is the first sample. A disable iff may stand between the clock and the case."""
    return case is not None and re.sub(r"^@\s*\([^)]*\)\s*(?:disable\s+iff\s*\([^)]*\)\s*)?", "", case) == FIRST_SAMPLE


def join(sources: Sequence[tuple[str, str]], top: str, instances: Mapping[str, str], *, whole: Iterable[str] = (), shown: Iterable[str] = (),
         assumed: Iterable[str] = ()) -> Joined:
    """`sources` are names and texts in the order of compilation. The module of the top stays as it is. A module of `whole`
    keeps its assertions and its covers: the block inside a wrapper. One of `shown` loses its assertions. `assumed` has the
    paths of the contracts that stay assumptions."""
    whole, shown, assumed = frozenset(whole), frozenset(shown), frozenset(assumed)
    base = Joined("", (), top, dict(instances), ())
    stay = {(base.instances.get(base.instance(path), top), path.rpartition(".")[2]) for path in assumed}
    lines, parts, statements, modules = 1, [], [], set()
    out: list[str] = []
    for name, text in sources:
        text = text.rstrip() + "\n"
        seen = bare(text)
        if re.search(r"`include\b", seen):
            raise ToolError(f"{name}: a formal target of several files takes no `include; list the file as a source")
        pieces, last = [], 0
        for module in MODULE.finditer(seen):
            modules.add(module[1])
            for match in STATEMENT.finditer(seen, module.start(), module.end()):
                label, kind, body = match[1] or "", match[2], match[3]
                place = f"{name}:{seen.count(chr(10), 0, match.start(1) if label else match.start(2)) + 1}"
                case = case_of(body)
                first = kind == "assume" and is_first(case)
                below = module[1] != top
                contract = below and kind == "assume" and not first and (module[1], label) not in stay
                if below and kind == "assume" and not label:
                    raise ToolError(f"{place}: an assumption of an inner block needs a label, so that a report can name it")
                asks = f"{CASE}{label}" if contract and case is not None else ""
                statements.append(Statement(module[1], label, kind, place, " ".join(match[0].split()), first, contract, asks))
                if contract:
                    pieces += [text[last:match.start(2)], "assert", text[match.end(2):match.end()], f" {asks}: cover property ({case});" if asks else ""]
                elif below and module[1] not in whole and (kind == "cover" or kind == "assert" and module[1] in shown):
                    pieces += [text[last:match.start()], "\n" * match[0].count("\n")]
                else:
                    continue
                last = match.end()
        out += [f"// {name}\n", *pieces, text[last:]]
        count = text.count("\n")
        parts.append((lines + 1, name, count))
        lines += count + 1
    if top not in modules:
        raise ToolError(f"the sources have no module {top}")
    known = {(one.module, one.label) for one in statements if one.kind == "assume" and not one.first}
    for path in sorted(assumed):
        module, label = base.instances.get(base.instance(path), top), path.rpartition(".")[2]
        if not base.instance(path) or (module, label) not in known:
            raise ToolError(f"there is no contract {path} to leave as an assumption")
        # The instances of a module share its text, so a contract is an assumption in all of them or in none.
        others = sorted(where for where, of in base.instances.items() if of == module and not any(base.instance(one) == where and one.endswith(f".{label}") for one in assumed))
        if others:
            raise ToolError(f"{path} cannot stay an assumption alone: {', '.join(others)} has the same module {module}. Write the rule of the outside "
                            "as an assumption of the top, or name the contract for every instance")
    left = tuple(sorted(module for module in shown if module in base.instances.values() and any(one.module == module and one.kind == "assert" for one in statements)))
    return Joined("".join(out), tuple(parts), top, base.instances, tuple(statements), assumed, left, whole)
