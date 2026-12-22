# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The junit.xml that a runner leaves for kirimasim-regress: its test cases, each with the reasons when it failed."""

from __future__ import annotations

from pathlib import Path
from xml.etree import ElementTree


def write(out: Path, group: str, name: str, reasons: list[str]) -> Path:
    return write_cases(out, group, {name: reasons})


def write_cases(out: Path, group: str, cases: dict[str, list[str]]) -> Path:
    """The reasons of each case by its name. A case without a reason has passed."""
    out.mkdir(parents=True, exist_ok=True)
    suite = ElementTree.Element("testsuite", name=group, tests=str(len(cases)), failures=str(sum(map(bool, cases.values()))), errors="0", skipped="0")
    for name, reasons in cases.items():
        case = ElementTree.SubElement(suite, "testcase", classname=group, name=name)
        if reasons:
            ElementTree.SubElement(case, "failure", message=_plain(reasons[0])).text = _plain("\n".join(reasons))
    path = out / "junit.xml"
    ElementTree.ElementTree(suite).write(path, encoding="utf-8", xml_declaration=True)
    return path


def _plain(text: str) -> str:
    """XML 1.0 has no place for most control characters, and a log may hold any."""
    return "".join(char if char in "\t\n" or char >= " " and char not in "\ufffe\uffff" else "?" for char in text)
