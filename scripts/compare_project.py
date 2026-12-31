# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Compare the files planned by dv.py create with an existing directory, without writing either tree."""

from __future__ import annotations

import argparse
import os
import stat
import sys
from collections import Counter
from contextlib import ExitStack
from pathlib import Path

if __name__ == "__main__":
    sys.dont_write_bytecode = True

import create
import init


def directory(stack: ExitStack, parent: int | None, part: str) -> int:
    """Open one component at a time, without following even a link substituted after the check."""
    fd = os.open(part, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW, dir_fd=parent)
    stack.callback(os.close, fd)
    return fd


def compare(root: int, name: str, content: bytes) -> tuple[str, str]:
    """One ordinary file in the plan. A conflict higher up calls for review of the whole path."""
    parts = name.split("/")
    with ExitStack() as stack:
        parent = root
        for index, part in enumerate(parts):
            try:
                mode = os.stat(part, dir_fd=parent, follow_symlinks=False).st_mode
            except FileNotFoundError:
                return "new", ""
            if stat.S_ISLNK(mode):
                return "review", "symlink at " + "/".join(parts[:index + 1])
            if index < len(parts) - 1:
                if not stat.S_ISDIR(mode):
                    return "review", "expected a directory at " + "/".join(parts[:index + 1])
                parent = directory(stack, parent, part)
        if stat.S_ISDIR(mode):
            return "review", "directory in place of a file"
        if not stat.S_ISREG(mode):
            return "review", "not a regular file"
        fd = os.open(part, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=parent)
        with os.fdopen(fd, "rb") as stream:
            if stream.read(len(content) + 1) == content:
                return "identical", ""
        return "review", "different contents"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--name", required=True, type=init.check_name, help="the project name for dv.py create")
    parser.add_argument("--copyright", type=init.check_copyright, help="the same copyright line as for dv.py create")
    parser.add_argument("existing", type=Path, help="the existing project directory")
    args = parser.parse_args()
    if not create.POSIX:
        parser.error("use Linux, macOS or WSL")
    try:
        with ExitStack() as stack:
            existing = args.existing.absolute()
            root = directory(stack, None, existing.anchor)
            for part in existing.parts[1:]:
                if stat.S_ISLNK(os.stat(part, dir_fd=root, follow_symlinks=False).st_mode):
                    parser.error(f"the existing directory path contains a symlink at {part!r}")
                root = directory(stack, root, part)
            template = Path(__file__).resolve().parent.parent
            plan = create.make_plan(template, args.name, existing, args.copyright, False, create.Report())
            print(f"Template HEAD {plan.revision} (committed files only)")
            counts = Counter()
            for name, file in sorted(plan.files.items()):
                kind, reason = compare(root, name, file.content)
                counts[kind] += 1
                print(f"{kind:<10} {name}" + (f" ({reason})" if reason else ""))
            print(f"{counts['new']} new, {counts['identical']} identical, {counts['review']} review")
    except (create.CreateError, OSError) as error:
        print(f"compare_project.py: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
