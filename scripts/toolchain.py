# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Find the tools that tools.lock.json pins, and build what the runs need.

Every script of this repository finds its tools here, so that they agree:

* kirimasim: the environment variable KIRIMASIM, else `kirimasim` on PATH.
* Accellera UVM: UVM_HOME, else third_party/uvm/<version>.
* Kirima UVM: KIRIMA_UVM_HOME, else third_party/uvm/kirima-uvm-<version>.
* The other repositories of the series: directories of the same name under KIRIMA_TOOLS.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
LOCK_FILE = ROOT / "tools.lock.json"
LOCK_SCHEMA = "kirimasim-uvm-template.tools/1"
UVM_MODES = ("accellera", "kirima", "kirima-fix")
VERSION_LINE = re.compile(r"^kirimasim (\S+) \(commit ([0-9a-f]+)\)", re.MULTILINE)


class ToolError(Exception):
    """A tool is missing or does not do what the caller needs."""


class NotRun(ToolError):
    """A part was not run, because a tool that only this part needs is missing."""


def load_lock(path: Path = LOCK_FILE) -> dict[str, Any]:
    data = json.loads(path.read_text(encoding="utf-8"))
    if data.get("schema") != LOCK_SCHEMA:
        raise ToolError(f"{path.name}: the schema is {data.get('schema')!r}, not {LOCK_SCHEMA!r}")
    return data["tools"]


def sha256_file(path: Path) -> str:
    with open(path, "rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def sha256_tree(directory: Path) -> str:
    """One hash over the relative path and the content of every file, whatever the order on disk.

    The Finder of macOS leaves a .DS_Store in each directory that it shows. It is not part of a release.
    """
    lines = []
    for path in directory.rglob("*"):
        if path.is_file() and path.name != ".DS_Store":
            lines.append(f"{path.relative_to(directory).as_posix()}\0{sha256_file(path)}\n")
    return hashlib.sha256("".join(sorted(lines)).encode("utf-8")).hexdigest()


def find_kirimasim() -> Path | None:
    named = os.environ.get("KIRIMASIM")
    found = shutil.which(named) if named else shutil.which("kirimasim")
    return Path(found).resolve() if found else None


def kirimasim_version(executable: Path) -> tuple[str, str]:
    """The release and the commit that the executable reports."""
    try:
        done = subprocess.run([str(executable), "--version"], capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired) as error:
        raise ToolError(f"{executable.name} --version did not run: {error}") from error
    match = VERSION_LINE.search(done.stdout + done.stderr)
    if done.returncode != 0 or not match:
        raise ToolError(f"{executable.name} --version gave no version (exit code {done.returncode})")
    return match[1], match[2]


def uvm_release(lock: dict[str, Any], uvm: str = "accellera") -> dict[str, Any]:
    """Both Kirima modes use the same archive. Only the compilation differs."""
    if uvm not in UVM_MODES:
        raise ToolError(f"unknown UVM mode {uvm!r}")
    return lock["uvm"] if uvm == "accellera" else lock["uvm"]["kirima"]


def uvm_directory(lock: dict[str, Any], uvm: str = "accellera") -> Path:
    """Where the UVM release lives once it is fetched. The directory may not exist yet."""
    entry = uvm_release(lock, uvm)
    return ROOT / "third_party" / "uvm" / (entry["version"] if uvm == "accellera" else entry["archive_root"])


def find_uvm(lock: dict[str, Any], uvm: str = "accellera") -> Path | None:
    named = os.environ.get("UVM_HOME" if uvm == "accellera" else "KIRIMA_UVM_HOME")
    home = Path(named).resolve() if named else uvm_directory(lock, uvm)
    if not (home / "src" / "uvm_pkg.sv").is_file():
        return None
    # The two libraries have the same file names. A fix macro on Accellera would have no effect.
    if uvm != "accellera" and sha256_tree(home) != uvm_release(lock, uvm)["tree_sha256"]:
        raise ToolError(f"{home} differs from the pinned Kirima UVM release")
    return home


def no_uvm(uvm: str = "accellera") -> str:
    """What to do when find_uvm finds nothing."""
    variable = "UVM_HOME" if uvm == "accellera" else "KIRIMA_UVM_HOME"
    if named := os.environ.get(variable):
        return f"{variable} names {named}, which has no src/uvm_pkg.sv. Correct it, or unset it"
    return "run dv.py fetch-uvm" + ("" if uvm == "accellera" else " --uvm kirima")


def find_repository(name: str) -> Path | None:
    tools = os.environ.get("KIRIMA_TOOLS")
    path = Path(tools).resolve() / name if tools else None
    return path if path and path.is_dir() else None


def repository_commit(path: Path) -> str:
    try:
        done = subprocess.run(["git", "-C", str(path), "rev-parse", "HEAD"], capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.TimeoutExpired) as error:
        raise ToolError(f"git did not run in {path.name}: {error}") from error
    if done.returncode != 0:
        raise ToolError(f"{path.name} is not a git repository")
    return done.stdout.strip()


def library_file(stem: Path) -> Path:
    """The file that kirimasim opens for `-sv_lib <stem>`."""
    return stem.with_name(stem.name + (".dylib" if sys.platform == "darwin" else ".so"))


def build_dpi_library(kirimasim: Path, sources: list[Path], stem: Path) -> list[str]:
    """Compile C++ sources into a DPI-C library and return the command that did it.

    The sv* functions of svdpi.h are in the kirimasim executable, so they stay undefined in the
    library. Linux accepts that in a shared library; the linker of macOS has to be told.
    """
    compiler = shutil.which(os.environ.get("CXX", "c++"))
    if not compiler:
        raise NotRun("no C++ compiler: set CXX, or install one named c++")
    include = kirimasim.parent.parent / "include"
    if not (include / "svdpi.h").is_file():
        raise ToolError("svdpi.h is not beside the kirimasim executable (include/ of the release archive)")
    command = [compiler, "-std=c++17", "-O2", "-Wall", "-Wextra", "-fPIC", "-shared", f"-I{include}"]
    if sys.platform == "darwin":
        command += ["-undefined", "dynamic_lookup"]
    command += ["-o", str(library_file(stem)), *map(str, sources)]
    done = subprocess.run(command, capture_output=True, text=True, timeout=300)
    if done.returncode != 0:
        raise ToolError(f"the DPI-C library did not build:\n{done.stderr}")
    return command


def run_regress(arguments: list[str], shown: bool = False, environment: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
    """Run kirimasim-regress from its clone, with this Python. With `shown` its output goes to the terminal, without a limit of time."""
    home = find_repository("kirimasim-regress")
    if home is None:
        raise NotRun("kirimasim-regress is not found; set KIRIMA_TOOLS")
    variables = {**os.environ, "PYTHONPATH": str(home / "src"), "PYTHONDONTWRITEBYTECODE": "1", **(environment or {})}
    command = [sys.executable, "-m", "kirimasim_regress", *arguments]
    if shown:
        return subprocess.run(command, text=True, env=variables)
    return subprocess.run(command, capture_output=True, text=True, errors="replace", timeout=300, env=variables)
