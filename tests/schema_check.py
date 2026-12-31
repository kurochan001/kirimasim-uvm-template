# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Shared checks of the JSON Schema keywords used by the contracts."""

import re


class Invalid(Exception):
    """A document does not fit the schema."""


def validate(value, schema, root=None, at="$"):
    """Check a value against the part of JSON Schema 2020-12 that the contract uses. A keyword that is not here is an error."""
    if root is None:
        root = schema
    kinds = {"boolean": bool, "object": dict, "array": list, "string": str, "null": type(None), "integer": int}

    def need(condition, what):
        if not condition:
            raise Invalid(f"{at}: {what}")
    for word, rule in schema.items():
        if word in ("$schema", "$id", "$defs", "title", "description"):
            pass
        elif word == "$ref":
            part = root
            for name in rule.removeprefix("#/").split("/"):
                part = part[name]
            validate(value, part, root, at)
        elif word == "oneOf":
            fits, problems = 0, []
            for choice in rule:
                try:
                    validate(value, choice, root, at)
                    fits += 1
                except Invalid as error:
                    problems.append(str(error))
            need(fits == 1, f"{fits} choices fit: {problems}")
        elif word == "type":
            names = rule if isinstance(rule, list) else [rule]
            need(any(type(value) is kinds[name] for name in names), f"{value!r} is no {rule}")
        elif word == "const":
            need(value == rule, f"{value!r} is not {rule!r}")
        elif word == "enum":
            need(value in rule, f"{value!r} is not one of {rule}")
        elif word == "required":
            need(not set(rule) - set(value), f"{set(rule) - set(value)} is missing")
        elif word == "properties":
            for name in set(rule) & set(value):
                validate(value[name], rule[name], root, f"{at}.{name}")
        elif word == "additionalProperties":
            for name in set(value) - set(schema.get("properties", {})):
                validate(value[name], rule, root, f"{at}.{name}")
        elif word == "items":
            for number, item in enumerate(value):
                validate(item, rule, root, f"{at}[{number}]")
        elif word == "pattern":
            need(value is None or re.search(rule, value), f"{value!r} does not fit {rule}")
        elif word in ("minItems", "minLength"):
            need(len(value) >= rule, f"it is shorter than {rule}")
        elif word == "maxItems":
            need(len(value) <= rule, f"it is longer than {rule}")
        elif word == "minimum":
            need(value >= rule, f"{value} is less than {rule}")
        else:
            raise AssertionError(f"the tests do not know the keyword {word}")
