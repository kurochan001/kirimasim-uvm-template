# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Read project.toml: what this repository is, and which of its own rules the checks enforce.

The template has rules that a project made from it need not have, such as a Japanese version of each
document. They are the keys of [checks], and they are the only checks that a setting switches off.
Whether the design is right is never a setting: verdicts, simulations, mutants, the checks of the
workbooks, links and paths of one machine have no key here.

A file that is missing, that lacks a key or has an unknown one is an error. Nothing falls back to the
weaker side in silence.
"""

from __future__ import annotations

import tomllib
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from toolchain import ToolError

ROOT = Path(__file__).resolve().parent.parent
FILE = ROOT / "project.toml"
SCHEMA = "kirimasim-uvm-template.project/1"
TEMPLATE, PROJECT = "template", "project"
CHECKS = ("licence_lines", "office_names", "noreply_address", "commit_messages", "language_pairs", "no_bold")
# The files that come from the template keep these lines and this author, also in a project.
TEMPLATE_HEADER = ("Copyright (c) 2026 The kirimasim-uvm-template Authors", "SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception")
TEMPLATE_AUTHORS = "The kirimasim-uvm-template Authors"


class ProjectError(ToolError):
    """project.toml is missing, or it is not as this file describes it."""


@dataclass(frozen=True)
class Project:
    name: str
    role: str
    authors: str
    repository: str
    header: tuple[str, ...]
    checks: dict[str, bool]

    @property
    def is_template(self) -> bool:
        return self.role == TEMPLATE


def _table(data: dict[str, Any], where: str, keys: dict[str, type]) -> dict[str, Any]:
    """The table with exactly these keys, each of its type."""
    place = f"[{where}]" if where else "the top"
    wrong = [f"{key} is missing" for key in keys if key not in data] + [f"{key} is not known" for key in data if key not in keys]
    wrong += [f"{key} is not a {kind.__name__}" for key, kind in keys.items() if key in data and type(data[key]) is not kind]
    if wrong:
        raise ProjectError(f"project.toml: {place}: {', '.join(wrong)}")
    return data


def read(text: str) -> Project:
    try:
        data = tomllib.loads(text)
    except tomllib.TOMLDecodeError as error:
        raise ProjectError(f"project.toml cannot be read: {error}") from error
    _table(data, "", {"schema": str, "name": str, "role": str, "authors": str, "template": dict, "licence": dict, "checks": dict})
    if data["schema"] != SCHEMA:
        raise ProjectError(f"project.toml: the schema is {data['schema']!r}, not {SCHEMA!r}")
    repository = _table(data["template"], "template", {"repository": str})["repository"]
    header = _table(data["licence"], "licence", {"header": list})["header"]
    checks = _table(data["checks"], "checks", dict.fromkeys(CHECKS, bool))
    if data["role"] not in (TEMPLATE, PROJECT):
        raise ProjectError(f"project.toml: role is {data['role']!r}, not {TEMPLATE!r} or {PROJECT!r}")
    if not all(value.strip() for value in (data["name"], data["authors"], repository)):
        raise ProjectError("project.toml: name, authors and repository must not be empty")
    if not all(isinstance(line, str) and line.strip() and line.isprintable() for line in header):
        raise ProjectError("project.toml: [licence]: header is a list of lines, none of them empty")
    if checks["licence_lines"] and not header:
        raise ProjectError("project.toml: licence_lines needs a header in [licence]")
    off = [name for name, on in checks.items() if not on]
    if data["role"] == TEMPLATE and off:
        raise ProjectError(f"project.toml: the template keeps all of its rules, and {', '.join(off)} is false. "
                           "In a copy of the template, run dv.py init")
    return Project(data["name"], data["role"], data["authors"], repository, tuple(header), checks)


def load(path: Path = FILE) -> Project:
    if not path.is_file():
        raise ProjectError("there is no project.toml")
    return read(path.read_text(encoding="utf-8"))
