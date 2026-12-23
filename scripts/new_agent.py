# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Write the skeleton of a UVM agent for a new protocol, with its tests.

    python3 scripts/new_agent.py stream --payload data:8 last:1

It writes the agent into tb/agents/<name>/, its self-test and its rule test into tests/sims/agents/, and
tests/sims/sims_<name>.py, which adds both to tests/sims/run.py. The skeleton speaks a handshake with valid
and ready, as a source and as a sink, and both tests pass before you change anything. The lines with
CHANGE say what your protocol replaces.

The files are yours from then on. The command never writes over a file: it stops when one is there.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path
from typing import NamedTuple, Sequence

import project

ROOT = Path(__file__).resolve().parent.parent
SKELETON = Path(__file__).resolve().parent / "agent_skeleton"
AGENT_FILES = ("if.sv", "agent_pkg.sv", "cfg.svh", "item.svh", "sequencer.svh", "driver.svh", "sink.svh", "monitor.svh",
               "coverage.svh", "agent.svh", "base_seq.svh", "send_seq.svh", "random_seq.svh")
NAME = re.compile(r"[a-z][a-z0-9]*(_[a-z0-9]+)*")
WIDEST = 64   # of a random variable in kirimasim 0.7.1
SIGNAL = re.compile(r"([a-z][a-z0-9]*(?:_[a-z0-9]+)*):([1-9][0-9]{0,3})")
# What the skeleton itself calls something, in the interface, in the item or in a class of UVM that it extends
TAKEN = frozenset("""valid ready clk rst_n payload checks_on cycle cb live idle waits was_reset timed_out has_unknown start_cycle
    end_cycle completed tr count max_idle body copy clone compare print record pack unpack sprint convert2string
    s req rsp start lock unlock grab ungrab kill""".split())
# Words of SystemVerilog that somebody could want as a name. The compiler refuses the others.
WORDS = frozenset("""alias always and assert assign assume automatic before begin bind bins bit break buf byte case cell chandle
    checker class clocking config const constraint context continue cover cross deassign default defparam design disable dist do
    edge else end enum event expect export extends extern final first_match for force foreach forever fork function generate
    global highz if iff implies import incdir include initial inout input inside instance int integer interface intersect join
    large let library local logic longint matches medium modport module nand negedge new nor not null or output package packed
    parameter posedge primitive priority program property protected pull0 pull1 pulldown pullup pure rand randc randcase real
    realtime ref reg release repeat restrict return scalared sequence shortint shortreal signed small solve specify static
    string strong struct super supply table tagged task this throughout time timeprecision timeunit tran tri trireg type
    typedef union unique unsigned until use uwire var vectored virtual void wait wand weak while wildcard wire with within
    wor xnor xor""".split())


class Signal(NamedTuple):
    name: str
    width: int


def signals(texts: Sequence[str]) -> list[Signal]:
    """The signals of --payload. A wrong one is a ValueError that says why."""
    found: list[Signal] = []
    for text in texts:
        match = SIGNAL.fullmatch(text)
        if match is None:
            raise ValueError(f"{text!r} is not a signal: write its name in small letters and its width, as in data:8")
        name = match[1]
        if name in TAKEN | WORDS:
            raise ValueError(f"the name {name} is taken: choose another one for this signal")
        if int(match[2]) > WIDEST:
            raise ValueError(f"{text}: kirimasim takes random variables of at most {WIDEST} bits. Split the signal, or add it by hand")
        if name in {signal.name for signal in found}:
            raise ValueError(f"the signal {name} is there twice")
        found.append(Signal(name, int(match[2])))
    if not found:
        raise ValueError("the payload needs a signal")
    return found


def _random(width: int) -> str:
    """An expression for a random value of this width."""
    words = (width + 31) // 32
    return f"{width}'({{{', '.join(['$urandom'] * words)}}})" if words > 1 else f"{width}'($urandom)"


def _bins(width: int) -> str:
    """Every value of a narrow signal, and the two ends of a wide one."""
    return ";" if width <= 3 else f" {{ bins zero = {{0}}; bins ones = {{{{{width}{{1'b1}}}}}}; bins others = default; }}"


def fill(text: str, name: str, payload: Sequence[Signal]) -> str:
    """The text of one file. The lines from {{each}} to {{end}} come once for each signal."""
    longest = max(len(f"[{signal.width - 1}:0]") if signal.width > 1 else 0 for signal in payload)
    names = [signal.name for signal in payload]
    common = {"name": name, "NAME": name.upper(), "msb": str(sum(signal.width for signal in payload) - 1), "count": str(len(payload)),
              "signals": ", ".join(names), "bus_signals": ", ".join(f"bus.{one}" for one in names), "tr_signals": ", ".join(f"tr.{one}" for one in names)}

    def replace(part: str, values: dict[str, str]) -> str:
        return re.sub(r"\{\{(\w+)\}\}", lambda found: values[found[1]] if found[1] in values else found[0], part)

    def repeat(found: re.Match[str]) -> str:
        out = []
        for index, signal in enumerate(payload):
            bits = f"[{signal.width - 1}:0]" if signal.width > 1 else ""
            out.append(replace(found[1], {"signal": signal.name, "index": str(index), "range": f"{bits:<{longest}} " if longest else "",
                                          "random": _random(signal.width), "bins": _bins(signal.width)}))
        return "".join(out)

    done = replace(re.sub(r"^\{\{each\}\}\n(.*?)^\{\{end\}\}\n", repeat, text, flags=re.DOTALL | re.MULTILINE), common)
    if left := re.search(r"\{\{[A-Za-z_]+\}\}", done):
        raise ValueError(f"the skeleton has an unknown place {left[0]}")
    return done


def files(name: str, payload: Sequence[Signal], header: Sequence[str]) -> dict[str, str]:
    """Every file of the skeleton, by its path in the repository."""
    if NAME.fullmatch(name) is None or name in WORDS:
        raise ValueError(f"{name!r} is not a name for an agent: use small letters, digits and single underscores")
    places = {f"tb/agents/{name}/{name}_{kind}": kind for kind in AGENT_FILES}
    places |= {f"tests/sims/agents/tb_{name}.sv": "tb_agent.sv", f"tests/sims/agents/tb_{name}_rules.sv": "tb_rules.sv",
               f"tests/sims/sims_{name}.py": "sims.py"}
    written = {}
    for place, kind in places.items():
        comment = "#" if place.endswith(".py") else "//"
        lines = "".join(f"{comment} {line}\n" for line in header)
        written[place] = lines + fill((SKELETON / f"{kind}.tmpl").read_text(encoding="utf-8"), name, payload)
    return written


def write(root: Path, texts: dict[str, str]) -> None:
    """Write all of the files, or none when one of them is there."""
    if there := [place for place in texts if (root / place).exists()]:
        raise ValueError(f"nothing is written, because this is there: {', '.join(there)}")
    for place, text in texts.items():
        (root / place).parent.mkdir(parents=True, exist_ok=True)
        (root / place).write_text(text, encoding="utf-8")


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Write the skeleton of a UVM agent for a new protocol, with its tests.")
    parser.add_argument("name", help="the name of the agent, such as stream")
    parser.add_argument("--payload", nargs="+", default=["data:32"], metavar="SIGNAL:WIDTH", help="what a transfer carries (default: data:32). Not a word of SystemVerilog, and none of the names that the agent uses itself: "
                        + ", ".join(sorted(TAKEN)))
    options = parser.parse_args(argv)
    try:
        texts = files(options.name, signals(options.payload), project.load().header)
        write(ROOT, texts)
    except (ValueError, project.ProjectError) as error:
        print(f"new_agent: {error}", file=sys.stderr)
        return 2
    for place in texts:
        print(f"wrote {place}")
    print(f"\nNext:\n  1. python3 tests/sims/run.py --out work/sims --only {options.name} {options.name}_rules\n"
          "  2. Look for CHANGE in the files, and make the protocol yours, one step at a time. Run both tests after each step.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
