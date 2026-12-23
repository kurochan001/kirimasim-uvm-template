# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Generate the register files from a register description (section 7.3 of docs/PLAN.md).

    python3 scripts/gen_regs.py rtl/regs/<name>_regs.toml            write the files of [outputs]
    python3 scripts/gen_regs.py rtl/regs/<name>_regs.toml --check    compare them, write nothing

It writes the RTL register block, the UVM register model, a C header and the register table in
English, and in Japanese where [outputs] names document_ja. docs/manual/REFERENCE.md explains the description. Each file starts with the
lines of [licence] in project.toml.

Exit codes: 0 done, 1 the description is wrong or a file differs, 2 the command line is wrong.
"""

from __future__ import annotations

import argparse
import re
import sys
import tomllib
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Iterator, Sequence

import project

ROOT = Path(__file__).resolve().parent.parent
SCHEMA = "kirimasim-uvm-template.regs/1"
ACCESS = ("RW", "RO", "W1C", "WO")
NAME = re.compile(r"[A-Z][A-Z0-9_]*")


# The headings of the two tables, in the documents and in the specification.
HEADS = {"registers": ("Offset", "Register", "Field", "Bits", "Access", "Reset", "Description"),
         "limits": ("Field", "Values", "When")}
HEADS_JA = {"registers": ("オフセット", "レジスタ", "フィールド", "ビット", "アクセス", "リセット値", "説明"),
            "limits": ("フィールド", "書ける値", "書ける時")}


class DescriptionError(Exception):
    """The register description contradicts itself or lacks something."""


@dataclass(frozen=True)
class Condition:
    name: str
    all_zero: tuple[str, ...]
    any_one: tuple[str, ...]
    text: str
    text_ja: str


@dataclass(frozen=True)
class Field:
    name: str
    msb: int
    lsb: int
    access: str
    reset: int
    constant: bool
    minimum: int | None
    maximum: int | None
    less_than: str | None
    writable: str | None
    set_when: str | None
    rise: bool
    text: str
    text_ja: str

    @property
    def width(self) -> int:
        return self.msb - self.lsb + 1

    @property
    def bits(self) -> str:
        return f"{self.msb}:{self.lsb}" if self.width > 1 else str(self.lsb)

    @property
    def limits_values(self) -> bool:
        return self.minimum is not None or self.maximum is not None or self.less_than is not None


@dataclass(frozen=True)
class Register:
    name: str
    offset: int
    count: str | None  # the parameter that gives the number of copies
    stride: int
    fields: tuple[Field, ...]

    @property
    def bashable(self) -> bool:
        """Whether UVM's bit-bash sequence may write any value to it."""
        return not any(item.access == "WO" or item.limits_values or item.set_when for item in self.fields)

    @property
    def reset(self) -> int:
        return sum(item.reset << item.lsb for item in self.fields)


@dataclass(frozen=True)
class Block:
    name: str
    address_width: int
    outputs: dict[str, str]
    parameters: dict[str, dict[str, int]]
    conditions: dict[str, Condition]
    registers: tuple[Register, ...]

    @property
    def prefix(self) -> str:
        return self.name.removesuffix("_regs")

    def field(self, path: str) -> tuple[Register, Field]:
        register, _, name = path.partition(".")
        for item in self.registers:
            if item.name == register:
                for field in item.fields:
                    if field.name == name:
                        return item, field
        raise DescriptionError(f"there is no field {path}")


# Reading the description ---------------------------------------------------------------------------

REGISTER_KEYS = {"name", "offset", "count", "stride", "field"}
FIELD_KEYS = {"name", "bits", "access", "reset", "constant", "min", "max", "less_than", "writable", "set_when", "rise", "text", "text_ja"}


def _known(entry: dict[str, Any], keys: set[str], where: str) -> None:
    unknown = sorted(set(entry) - keys)
    if unknown:
        raise DescriptionError(f"{where}: unknown key {', '.join(unknown)}")


def _need(entry: dict[str, Any], key: str, kind: type, where: str) -> Any:
    value = entry.get(key)
    if type(value) is not kind:
        raise DescriptionError(f"{where}: {key} is missing or is not {kind.__name__}")
    return value


def _japanese(entry: dict[str, Any], where: str, needed: bool) -> str:
    """The text in Japanese. Without the output document_ja it may be left out."""
    return _need(entry, "text_ja", str, where) if needed or "text_ja" in entry else ""


def _field(entry: dict[str, Any], where: str, japanese: bool) -> Field:
    name = _need(entry, "name", str, where)
    where = f"{where}.{name}"
    _known(entry, FIELD_KEYS, where)
    if not NAME.fullmatch(name):
        raise DescriptionError(f"{where}: a name has upper-case letters, digits and underscores")
    found = re.fullmatch(r"(\d+)(?::(\d+))?", _need(entry, "bits", str, where))
    if not found:
        raise DescriptionError(f"{where}: bits is neither \"7\" nor \"7:0\"")
    msb = int(found[1])
    lsb = int(found[2]) if found[2] else msb
    if not 31 >= msb >= lsb:
        raise DescriptionError(f"{where}: bits {entry['bits']} do not fit in 32 bits, the higher one first")
    access = entry.get("access")
    if access not in ACCESS:
        raise DescriptionError(f"{where}: access is not one of {', '.join(ACCESS)}")
    largest = (1 << (msb - lsb + 1)) - 1
    if access == "WO":
        if "reset" in entry:
            raise DescriptionError(f"{where}: a WO field stores nothing, so it has no reset")
        reset = 0
    else:
        reset = _need(entry, "reset", int, where)
    minimum, maximum = entry.get("min"), entry.get("max")
    for key, value in (("reset", reset), ("min", minimum), ("max", maximum)):
        if value is not None and not (type(value) is int and 0 <= value <= largest):
            raise DescriptionError(f"{where}: {key} does not fit in {msb - lsb + 1} bit(s)")
    if access in ("RO", "W1C") and {"min", "max", "less_than", "writable", "set_when"} & set(entry):
        raise DescriptionError(f"{where}: only RW and WO fields have limits on writes")
    if entry.get("constant") and access != "RO":
        raise DescriptionError(f"{where}: only an RO field is constant")
    if access == "W1C" and msb != lsb:
        raise DescriptionError(f"{where}: a W1C field has one bit")
    if "set_when" in entry and (access != "RW" or msb != lsb):
        raise DescriptionError(f"{where}: set_when is for an RW field of one bit")
    if "rise" in entry and (entry["rise"] is not True or access != "RW" or msb != lsb):
        raise DescriptionError(f"{where}: rise is true, for an RW field of one bit")
    if minimum is not None and maximum is not None and minimum > maximum:
        raise DescriptionError(f"{where}: min is greater than max")
    if access == "RW" and not (minimum or 0) <= reset <= (largest if maximum is None else maximum):
        raise DescriptionError(f"{where}: the reset value is outside min and max")
    return Field(name, msb, lsb, access, reset, bool(entry.get("constant")), minimum, maximum, entry.get("less_than"),
                 entry.get("writable"), entry.get("set_when"), "rise" in entry, _need(entry, "text", str, where),
                 _japanese(entry, where, japanese))


def _register(entry: dict[str, Any], parameters: dict[str, dict[str, int]], japanese: bool) -> Register:
    name = _need(entry, "name", str, "a register")
    _known(entry, REGISTER_KEYS, name)
    if not NAME.fullmatch(name):
        raise DescriptionError(f"{name}: a name has upper-case letters, digits and underscores")
    offset = _need(entry, "offset", int, name)
    count, stride = entry.get("count"), entry.get("stride", 0)
    if (count is None) != ("stride" not in entry):
        raise DescriptionError(f"{name}: count and stride come together")
    if count is not None and count not in parameters:
        raise DescriptionError(f"{name}: there is no parameter {count}")
    if offset % 4 or stride % 4 or (count is not None and stride <= 0):
        raise DescriptionError(f"{name}: the offset and the stride are multiples of 4")
    fields = tuple(_field(item, name, japanese) for item in _need(entry, "field", list, name))
    taken = 0
    for field in fields:
        mask = ((1 << field.width) - 1) << field.lsb
        if taken & mask:
            raise DescriptionError(f"{name}.{field.name}: its bits overlap another field")
        taken |= mask
    if not fields or len({field.name for field in fields}) != len(fields):
        raise DescriptionError(f"{name}: no field, or two fields of one name")
    return Register(name, offset, count, stride, fields)


def copies(block: Block, register: Register, key: str = "max") -> int:
    return block.parameters[register.count][key] if register.count else 1


def _check_references(block: Block) -> None:
    for condition in block.conditions.values():
        if bool(condition.all_zero) == bool(condition.any_one):
            raise DescriptionError(f"condition {condition.name}: give all_zero or any_one, not both")
        for path in condition.all_zero + condition.any_one:
            register, field = block.field(path)
            if register.count or field.width != 1 or field.access == "WO" or field.constant:
                raise DescriptionError(f"condition {condition.name}: {path} is not a single bit that the block can look at")
    for register in block.registers:
        for field in register.fields:
            where = f"{register.name}.{field.name}"
            for name in (field.writable, field.set_when):
                if name is not None and name not in block.conditions:
                    raise DescriptionError(f"{where}: there is no condition {name}")
            if field.less_than:
                other, limit = block.field(field.less_than)
                if limit.access != "RW" or (other.count and other.count != register.count):
                    raise DescriptionError(f"{where}: less_than names no RW field of the same copy")
    taken: dict[int, str] = {}
    for register in block.registers:
        for index in range(copies(block, register)):
            address = register.offset + index * register.stride
            if address >= 1 << block.address_width:
                raise DescriptionError(f"{register.name}: offset {address:#x} does not fit in {block.address_width} bits")
            if address in taken:
                raise DescriptionError(f"{register.name}: offset {address:#x} is also that of {taken[address]}")
            taken[address] = register.name


def read_description(text: str) -> Block:
    try:
        data = tomllib.loads(text)
    except tomllib.TOMLDecodeError as error:
        raise DescriptionError(f"not TOML: {error}") from error
    if data.get("schema") != SCHEMA:
        raise DescriptionError(f"the schema is {data.get('schema')!r}, not {SCHEMA!r}")
    _known(data, {"schema", "block", "outputs", "parameters", "conditions", "register"}, "the description")
    head = _need(data, "block", dict, "the description")
    name, width = _need(head, "name", str, "block"), _need(head, "address_width", int, "block")
    if not re.fullmatch(r"[a-z][a-z0-9_]*", name) or not 3 <= width <= 32:
        raise DescriptionError("block: the name has lower-case letters, digits and underscores, and the address 3 to 32 bits")
    parameters, japanese = data.get("parameters", {}), "document_ja" in data.get("outputs", {})
    for key, value in parameters.items():
        if not all(type(value.get(item)) is int for item in ("default", "min", "max")) or \
                not 1 <= value["min"] <= value["default"] <= value["max"]:
            raise DescriptionError(f"parameter {key}: needs 1 <= min <= default <= max")
    conditions = {}
    for key, value in data.get("conditions", {}).items():
        _known(value, {"all_zero", "any_one", "text", "text_ja"}, f"condition {key}")
        conditions[key] = Condition(key, tuple(value.get("all_zero", ())), tuple(value.get("any_one", ())),
                                    _need(value, "text", str, f"condition {key}"), _japanese(value, f"condition {key}", japanese))
    registers = tuple(_register(entry, parameters, japanese) for entry in _need(data, "register", list, "the description"))
    if not registers or len({item.name for item in registers}) != len(registers):
        raise DescriptionError("no register, or two registers of one name")
    block = Block(name, width, data.get("outputs", {}), parameters, conditions, registers)
    _check_references(block)
    return block


# RTL -----------------------------------------------------------------------------------------------

def _signal(register: Register, field: Field) -> str:
    return f"{register.name}_{field.name}".lower()


def _range(width: int) -> str:
    return f"[{width - 1}:0] " if width > 1 else ""


def _ports(register: Register, field: Field) -> Iterator[tuple[str, str, str]]:
    """The ports of a field toward the hardware: direction, type and name."""
    signal, width = _signal(register, field), _range(field.width)
    copied = f"[{register.count}-1:0]" if register.count else ""
    kind = f"logic {copied}{width}" if copied and width else f"logic {copied} " if copied else f"logic {width}"
    strobe = f"logic {copied} " if copied else "logic "
    if field.access == "RW":
        yield "output", kind, f"{signal}_o"
        if field.rise:
            yield "output", strobe, f"{signal}_rise_o"
    elif field.access == "RO" and not field.constant:
        yield "input ", kind, f"{signal}_i"
    elif field.access == "W1C":
        yield "input ", kind, f"{signal}_set_i"
        yield "output", kind, f"{signal}_o"
        yield "output", kind, f"{signal}_clear_o"
    elif field.access == "WO":
        yield "output", f"logic {width}", f"{signal}_o"
        yield "output", strobe, f"{signal}_we_o"


def _literal(width: int, value: int) -> str:
    return f"{width}'h{value:x}"


def _value(register: Register, field: Field) -> str:
    """The expression that a read and a condition see."""
    index = "[n]" if register.count else ""
    if field.constant:
        return _literal(field.width, field.reset)
    return f"{_signal(register, field)}_{'i' if field.access == 'RO' else 'q'}{index}"


def _data(field: Field) -> str:
    return f"pwdata[{field.bits}]"


def _refusals(block: Block, register: Register) -> list[str]:
    """The expressions, one of which is 1 when a write of the register is refused."""
    found = []
    for name in dict.fromkeys(field.writable for field in register.fields if field.writable):
        found.append(f"!cond_{name}")
    for field in register.fields:
        data = f"32'({_data(field)})"
        if field.minimum:
            found.append(f"{data} < 32'd{field.minimum}")
        if field.maximum is not None and field.maximum < (1 << field.width) - 1:
            found.append(f"{data} > 32'd{field.maximum}")
        if field.less_than:
            found.append(f"{data} >= 32'({_value(*block.field(field.less_than))})")
        if field.set_when:
            found.append(f"({_data(field)} && !{_value(register, field)} && !cond_{field.set_when})")
    return found


def _each(register: Register, indent: str, lines: Sequence[str]) -> list[str]:
    """The lines, inside a loop over the copies when the register has copies."""
    if not register.count:
        return [indent + line for line in lines]
    return [f"{indent}for (int n = 0; n < {register.count}; n++) begin", *(f"{indent}  {line}" for line in lines), f"{indent}end"]


def _merge_loops(lines: Sequence[str]) -> list[str]:
    """Join loops over the same range that follow each other."""
    out: list[str] = []
    head = ""
    for line in lines:
        if line.lstrip().startswith("for (int n"):
            if line == head and out[-1] == line[:len(line) - len(line.lstrip())] + "end":
                out.pop()
                continue
            head = line
        out.append(line)
    return out


def _properties(block: Block) -> list[str]:
    """What a bit that software clears with a 1 has to do, in the words of the bus and not of the logic above. A register
    with copies gets none: a formal checker asks for one label for each, and the number of copies is a parameter."""
    found = [(register, [field for field in register.fields if field.access == "W1C"]) for register in block.registers if not register.count]
    found = [(register, fields) for register, fields in found if fields]
    if not found:
        return []
    out = ["", "  // Properties -------------------------------------------------------------------------------------", "",
           "  // The writes that take effect on the bits that a 1 clears. A set wins over a clear in the same cycle."]
    for register, _ in found:
        place = f"{block.address_width}'h{register.offset:03x}"
        out += [f"  logic to_{register.name.lower()};",
                f"  assign to_{register.name.lower()} = psel && penable && pwrite && !pslverr && paddr == {place};"]
    for register, fields in found:
        out.append("")
        for field in fields:
            name = _signal(register, field)
            write = f"to_{register.name.lower()} && {_data(field)}"
            out += [f"  ap_{name}_set: assert property (@(posedge clk) rst_n && {name}_set_i |=> !rst_n || {name}_o);",
                    f"  ap_{name}_clear: assert property (@(posedge clk) rst_n && !{name}_set_i && {write} |=> !rst_n || !{name}_o);",
                    f"  ap_{name}_kept: assert property (@(posedge clk) rst_n && !{name}_set_i && !({write}) |=> !rst_n || {name}_o == $past({name}_o));",
                    f"  cp_{name}_both: cover property (@(posedge clk) rst_n && {name}_set_i && {write});"]
    out += ["", "  // A formal checker starts from any state, so the first sample has to be in reset.", "  logic started_q = 1'b0;",
            "  always_ff @(posedge clk) started_q <= 1'b1;", "  am_reset: assume property (@(posedge clk) !started_q |-> !rst_n);"]
    return out


def rtl(block: Block, source: str) -> str:
    out = [*(f"// {line}" for line in project.load().header),
           f"// Generated from {source} by scripts/gen_regs.py. Do not edit.",
           "//",
           "// An APB4 completer without wait states. A write takes effect at the rising edge that ends the",
           "// access phase. A refused access gives PSLVERR and changes nothing.", ""]
    ports = [("input ", "logic ", "clk"), ("input ", "logic ", "rst_n"),
             ("input ", f"logic [{block.address_width - 1}:0] ", "paddr"), ("input ", "logic ", "psel"),
             ("input ", "logic ", "penable"), ("input ", "logic ", "pwrite"), ("input ", "logic [31:0] ", "pwdata"),
             ("input ", "logic [3:0] ", "pstrb"), ("output", "logic ", "pready"), ("output", "logic [31:0] ", "prdata"),
             ("output", "logic ", "pslverr")]
    for register in block.registers:
        for field in register.fields:
            ports += _ports(register, field)
    parameters = ",\n".join(f"  parameter int unsigned {name} = {value['default']}" for name, value in block.parameters.items())
    out.append(f"module {block.name}" + (f" #(\n{parameters}\n) (" if parameters else " ("))
    widest = max(len(kind.rstrip()) for _, kind, _ in ports)
    out += [f"  {direction} {kind.rstrip():<{widest}} {name}{',' if index < len(ports) - 1 else ''}"
            for index, (direction, kind, name) in enumerate(ports)]
    out += [");", ""]
    out += ["  logic access, known, refused, write;", "  logic [31:0] rdata;"]
    for register in block.registers:
        out.append(f"  logic {f'[{register.count}-1:0] ' if register.count else ''}sel_{register.name.lower()};")
    for register in block.registers:
        for field in register.fields:
            if field.access in ("RW", "W1C"):
                copied = f"[{register.count}-1:0]" if register.count else ""
                width = _range(field.width).strip()
                out.append(f"  logic {copied}{width}{' ' if copied or width else ''}{_signal(register, field)}_q;")
    for condition in block.conditions.values():
        terms = [_value(*block.field(path)) for path in condition.all_zero or condition.any_one]
        joined = " | ".join(terms)
        out += ["", f"  // {condition.text}", f"  wire cond_{condition.name} = {f'~({joined})' if condition.all_zero else joined};"]
    out += ["", "  always_comb begin"]
    address = f"{block.address_width}'"
    for register in block.registers:
        place = f"{address}({register.offset} + {register.stride} * n)" if register.count else f"{address}h{register.offset:03x}"
        out += _each(register, "    ", [f"sel_{register.name.lower()}{'[n]' if register.count else ''} = paddr == {place};"])
    out += ["  end", ""]
    selects = [f"(|sel_{item.name.lower()})" if item.count else f"sel_{item.name.lower()}" for item in block.registers]
    out += ["  assign access = psel & penable;", "  assign known = " + "\n               | ".join(selects) + ";", ""]
    out += ["  // Every byte of a register is written at once.", "  always_comb begin", "    refused = !known || (pwrite && pstrb != 4'hf);"]
    for register in block.registers:
        refusals = _refusals(block, register)
        if refusals:
            index = "[n]" if register.count else ""
            out += _each(register, "    ", [f"if (pwrite && sel_{register.name.lower()}{index} && ({' || '.join(refusals)})) refused = 1'b1;"])
    out += ["  end", "", "  assign write   = access & pwrite & ~refused;", "  assign pready  = 1'b1;", "  assign pslverr = access & refused;",
            "  assign prdata  = (access & ~pwrite & known) ? rdata : 32'h0;", "", "  // Reserved bits and WO fields read as 0.",
            "  always_comb begin", "    rdata = 32'h0;"]
    for register in block.registers:
        index = "[n]" if register.count else ""
        reads = [f"if (sel_{register.name.lower()}{index}) rdata[{field.bits}] = {_value(register, field)};"
                 for field in register.fields if field.access != "WO"]
        if reads:
            out += _each(register, "    ", reads)
    out += ["  end", "", "  always_ff @(posedge clk) begin", "    if (!rst_n) begin"]
    for register in block.registers:
        resets = [f"{_signal(register, field)}_q{'[n]' if register.count else ''} <= {_literal(field.width, field.reset)};"
                  for field in register.fields if field.access in ("RW", "W1C")]
        if resets:
            out += _each(register, "      ", resets)
    out.append("    end else begin")
    for register in block.registers:
        index, updates = "[n]" if register.count else "", []
        for field in register.fields:
            name, select = _signal(register, field), f"write && sel_{register.name.lower()}{index}"
            if field.access == "RW":
                updates.append(f"if ({select}) {name}_q{index} <= {_data(field)};")
            elif field.access == "W1C":
                updates += [f"if ({name}_set_i{index}) {name}_q{index} <= 1'b1;",
                            f"else if ({select} && {_data(field)}) {name}_q{index} <= 1'b0;"]
        if updates:
            out += _each(register, "      ", updates)
    out += ["    end", "  end", ""]
    for register in block.registers:
        for field in register.fields:
            name = _signal(register, field)
            strobe = f"{{{register.count}{{write}}}} & sel_{register.name.lower()}" if register.count else f"write & sel_{register.name.lower()}"
            if field.access in ("RW", "W1C"):
                out.append(f"  assign {name}_o = {name}_q;")
            data = f"{{{register.count}{{{_data(field)}}}}}" if register.count else _data(field)
            if field.rise:
                # 1 in the cycle that ends with the change from 0 to 1
                out.append(f"  assign {name}_rise_o = {strobe} & {data} & ~{name}_q;")
            if field.access == "W1C":
                # 1 in the cycle that ends with a write of 1, also when a set wins over it
                out.append(f"  assign {name}_clear_o = {strobe} & {data};")
            elif field.access == "WO":
                out += [f"  assign {name}_o = {_data(field)};", f"  assign {name}_we_o = {strobe};"]
    out += [*_properties(block), "endmodule"]
    return "\n".join(_merge_loops(out)) + "\n"


# The register model of UVM ---------------------------------------------------------------------------

def uvm(block: Block, source: str) -> str:
    prefix = block.prefix
    out = [*(f"// {line}" for line in project.load().header),
           f"// Generated from {source} by scripts/gen_regs.py. Do not edit.", f"package {prefix}_reg_pkg;",
           "  import uvm_pkg::*;", "  `include \"uvm_macros.svh\"", ""]
    for register in block.registers:
        kind = f"{prefix}_{register.name.lower()}_reg"
        names = [field.name for field in register.fields]
        out += [f"  class {kind} extends uvm_reg;", f"    `uvm_object_utils({kind})", f"    rand uvm_reg_field {', '.join(names)};"]
        for field in register.fields:
            low, high = field.minimum, field.maximum
            if field.access == "RW" and (low is not None or high is not None):
                top = (1 << field.width) - 1 if high is None else high
                out.append(f"    constraint legal_{field.name.lower()} {{ {field.name}.value inside {{[{low or 0}:{top}]}}; }}")
        out += [f"    function new(string name = \"{kind}\");", "      super.new(name, 32, UVM_NO_COVERAGE);", "    endfunction",
                "    virtual function void build();"]
        for field in register.fields:
            # Hardware changes the fields that are volatile, so a mirror does not compare them.
            volatile = int(field.access == "W1C" or (field.access == "RO" and not field.constant))
            has_reset, is_rand = int(field.access != "WO"), int(field.access in ("RW", "WO"))
            out += [f"      {field.name} = uvm_reg_field::type_id::create(\"{field.name}\");",
                    f"      {field.name}.configure(this, {field.width}, {field.lsb}, \"{field.access}\", {volatile}, "
                    f"{_literal(field.width, field.reset)}, {has_reset}, {is_rand}, 0);"]
        out += ["    endfunction", "  endclass", ""]
    kind = f"{prefix}_reg_block"
    out += [f"  class {kind} extends uvm_reg_block;", f"    `uvm_object_utils({kind})"]
    for name, value in block.parameters.items():
        out.append(f"    int unsigned {name.lower()} = {value['default']};  // set it before build()")
    for register in block.registers:
        out.append(f"    rand {prefix}_{register.name.lower()}_reg {register.name}{'[]' if register.count else ''};")
    out += [f"    function new(string name = \"{kind}\");", "      super.new(name, UVM_NO_COVERAGE);", "    endfunction", "",
            "    virtual function void build();"]
    out.append("      default_map = create_map(\"map\", 0, 4, UVM_LITTLE_ENDIAN);")
    for register in block.registers:
        kind_of = f"{prefix}_{register.name.lower()}_reg"
        rights = {field.access for field in register.fields}
        access = "RO" if rights == {"RO"} else "WO" if rights == {"WO"} else "RW"
        if register.count:
            count = register.count.lower()
            out += [f"      {register.name} = new[{count}];", f"      foreach ({register.name}[n]) begin",
                    f"        {register.name}[n] = {kind_of}::type_id::create($sformatf(\"{register.name}[%0d]\", n));",
                    f"        {register.name}[n].configure(this);", f"        {register.name}[n].build();",
                    f"        default_map.add_reg({register.name}[n], 'h{register.offset:x} + 'h{register.stride:x} * n, \"{access}\");", "      end"]
        else:
            out += [f"      {register.name} = {kind_of}::type_id::create(\"{register.name}\");", f"      {register.name}.configure(this);",
                    f"      {register.name}.build();", f"      default_map.add_reg({register.name}, 'h{register.offset:x}, \"{access}\");"]
    out += ["      lock_model();", "    endfunction", "",
            "    // UVM's bit-bash sequence writes any value, and these registers do not accept every value or",
            "    // act on it. Call this after build(), when the model has its full name.",
            "    virtual function void exclude_from_bit_bash();"]
    for register in block.registers:
        if not register.bashable:
            line = f"exclude({register.name}{'[n]' if register.count else ''});"
            out.append(f"      foreach ({register.name}[n]) {line}" if register.count else f"      {line}")
    out += ["    endfunction", "", "    local function void exclude(uvm_reg rg);",
            "      uvm_resource_db#(bit)::set({\"REG::\", rg.get_full_name()}, \"NO_REG_BIT_BASH_TEST\", 1, this);", "    endfunction",
            "  endclass", "endpackage"]
    return "\n".join(out) + "\n"


# The C header ----------------------------------------------------------------------------------------

def header(block: Block, source: str) -> str:
    prefix, guard = block.prefix.upper(), f"{block.name.upper()}_H"
    out = [*(f"// {line}" for line in project.load().header),
           f"// Generated from {source} by scripts/gen_regs.py. Do not edit.", f"#ifndef {guard}", f"#define {guard}"]
    for name, value in block.parameters.items():
        out += ["", f"#define {prefix}_{name}_MAX {value['max']}u"]
    for register in block.registers:
        name = f"{prefix}_{register.name}"
        out.append("")
        if register.count:
            out.append(f"#define {name}_OFFSET(n) (0x{register.offset:03x}u + 0x{register.stride:02x}u * (n))")
        else:
            out.append(f"#define {name}_OFFSET 0x{register.offset:03x}u")
        if any(field.access != "WO" for field in register.fields):
            out.append(f"#define {name}_RESET 0x{register.reset:08x}u")
        for field in register.fields:
            mask = ((1 << field.width) - 1) << field.lsb
            out += [f"#define {name}_{field.name}_SHIFT {field.lsb}u", f"#define {name}_{field.name}_MASK 0x{mask:08x}u"]
    out += ["", f"#endif  // {guard}"]
    return "\n".join(out) + "\n"


# The register table of the documents -------------------------------------------------------------------

def offset_text(register: Register) -> str:
    return f"0x{register.offset:03X} + 0x{register.stride:02X} × n" if register.count else f"0x{register.offset:03X}"


def reset_text(field: Field) -> str:
    return "-" if field.access == "WO" else f"0x{field.reset:X}"


def register_rows(block: Block, japanese: bool = False) -> list[tuple[str, ...]]:
    """Offset, Register, Field, Bits, Access, Reset, Description: the columns of the specification."""
    if japanese and any(not field.text_ja for register in block.registers for field in register.fields):
        raise DescriptionError("text_ja is missing. A table in Japanese needs it for every field: name the output document_ja, and add the texts")
    return [(offset_text(register), register.name + ("[n]" if register.count else ""), field.name, field.bits, field.access,
             reset_text(field), field.text_ja if japanese else field.text)
            for register in block.registers for field in register.fields]


def limit_rows(block: Block, japanese: bool = False) -> list[tuple[str, str, str]]:
    """The field, the values that a write may have, and when a write is accepted."""
    rows = []
    for register in block.registers:
        index = "[n]" if register.count else ""
        for field in register.fields:
            if not (field.limits_values or field.writable or field.set_when):
                continue
            largest = (1 << field.width) - 1
            if field.less_than:
                other, _, name = field.less_than.partition(".")
                limit = f"{other}{'[n]' if block.field(field.less_than)[0].count else ''}.{name}"
                values = f"0 以上 {limit} 未満" if japanese else f"0 to {limit} - 1"
            elif field.limits_values:
                low, high = field.minimum or 0, largest if field.maximum is None else field.maximum
                values = f"{low} から {high}" if japanese else f"{low} to {high}"
            else:
                values = "すべての値" if japanese else "Any"
            times = []
            if field.writable:
                condition = block.conditions[field.writable]
                times.append(condition.text_ja if japanese else condition.text[0].upper() + condition.text[1:])
            if field.set_when:
                condition = block.conditions[field.set_when]
                times.append(f"0 から 1 への変化は、{condition.text_ja}" if japanese else f"A change from 0 to 1: {condition.text}")
            always = "いつでも" if japanese else "Always"
            rows.append((f"{register.name}{index}.{field.name}", values, "。".join(times) if japanese else ". ".join(times) or always))
            if japanese and not times:
                rows[-1] = (*rows[-1][:2], always)
    return rows


def _table(head: Sequence[str], rows: Sequence[Sequence[str]]) -> list[str]:
    return [f"| {' | '.join(head)} |", "|" + " --- |" * len(head), *(f"| {' | '.join(row)} |" for row in rows)]


def document(block: Block, source: str, japanese: bool = False) -> str:
    english, translated = (Path(block.outputs.get(key, "")).name for key in ("document", "document_ja"))
    ranges = [f"{name} {'は' if japanese else 'is'} {value['min']} {'から' if japanese else 'to'} {value['max']}"
              + (f"、既定は {value['default']}" if japanese else f", {value['default']} by default") for name, value in block.parameters.items()]
    if japanese:
        out = [f"# {block.prefix} のレジスタ", "", f"[English]({english}) · 英語版が正本です。違いがあるときは英語版に従います。", "",
               f"`{source}` から `scripts/gen_regs.py` が生成したファイルです。手で編集しません。意味と動作は仕様書に書いてあります。"]
        if ranges:
            out += ["", f"n は 0 から始まる番号です。{'、'.join(ranges)}。"]
        out += ["", "## レジスタとフィールド", "", *_table(HEADS_JA["registers"], register_rows(block, True)),
                "", "## 書き込みの制限", "", "制限に合わない書き込みは PSLVERR で終わり、何も変えません。", "",
                *_table(HEADS_JA["limits"], limit_rows(block, True))]
    else:
        other = [f"[日本語]({translated}) · This English text is the main version; where the two differ, this text holds.", ""] if translated else []
        out = [f"# Registers of {block.prefix}", "", *other,
               f"Generated from `{source}` by `scripts/gen_regs.py`. Do not edit. The specification has the meaning and the behaviour."]
        if ranges:
            out += ["", f"n is a number from 0. {'. '.join(ranges)}."]
        out += ["", "## Registers and fields", "", *_table(HEADS["registers"], register_rows(block)),
                "", "## Limits on writes", "", "A write outside these limits completes with PSLVERR and changes nothing.", "",
                *_table(HEADS["limits"], limit_rows(block))]
    return "\n".join(out) + "\n"


# The command line ----------------------------------------------------------------------------------------

def generate(block: Block, source: str) -> dict[str, str]:
    """The path of each output and its text."""
    makers = {"rtl": rtl, "uvm": uvm, "header": header, "document": document,
              "document_ja": lambda block, source: document(block, source, japanese=True)}
    missing = sorted((set(makers) ^ set(block.outputs)) - {"document_ja"})
    if missing:
        raise DescriptionError(f"outputs: {', '.join(missing)} missing or unknown")
    return {block.outputs[kind]: make(block, source) for kind, make in makers.items() if kind in block.outputs}


def main(argv: Sequence[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Generate the register files from a register description.")
    parser.add_argument("description", type=Path, help="the register description, a TOML file of this repository")
    parser.add_argument("--check", action="store_true", help="compare the files with the description and write nothing")
    options = parser.parse_args(argv)
    path = options.description.resolve()
    if not path.is_file() or not path.is_relative_to(ROOT):
        parser.error(f"{options.description} is not a file of this repository")
    try:
        files = generate(read_description(path.read_text(encoding="utf-8")), path.relative_to(ROOT).as_posix())
    except DescriptionError as error:
        print(f"gen_regs.py: {options.description}: {error}", file=sys.stderr)
        return 1
    differing = []
    for name, text in files.items():
        target = ROOT / name
        if target.is_file() and target.read_text(encoding="utf-8") == text:
            continue
        differing.append(name)
        if not options.check:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(text, encoding="utf-8")
    for name in differing:
        print(f"differs from the description: {name}" if options.check else f"wrote {name}")
    print(f"{len(files)} files, {len(differing)} {'differ' if options.check else 'written'}")
    return 1 if options.check and differing else 0


if __name__ == "__main__":
    sys.exit(main())
