# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Unit tests of tests/sims/run.py: how it reads the log of a test that breaks rules on purpose."""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "sims"))

import run  # noqa: E402

LOG = """\
UVM_INFO @ 0: reporter [RNTST] Running test t_bus...
PART legal: 
PART hold: ap_hold BUS_X
tb/bus_if.sv:7: error: ap_hold: the address changed [tb.v @ 35000ps]
tb/bus_if.sv:7: error: ap_hold: the address changed [tb.v @ 45000ps]
UVM_ERROR tb/bus.svh(5) @ 45000: uvm_test_top.agent [BUS_X] X on the bus
PART end:
UVM_ERROR :    1
"""


class WrongParts(unittest.TestCase):
    def test_each_part_reports_what_it_announces(self):
        self.assertEqual(run.wrong_parts(LOG), [])

    def test_a_label_that_is_missing_or_not_announced(self):
        self.assertEqual(run.wrong_parts(LOG.replace("ap_hold BUS_X", "ap_hold ap_known")), ["hold: expected ap_hold, ap_known, reported BUS_X, ap_hold"])
        self.assertEqual(run.wrong_parts(LOG.replace("PART hold: ap_hold BUS_X\n", "")), ["legal: expected nothing, reported BUS_X, ap_hold"])

    def test_an_error_after_its_part_belongs_to_the_next_one(self):
        moved = LOG.replace("PART end:\n", "").replace("PART legal: \n", "PART legal: \nPART empty: ap_hold\n")
        self.assertEqual(run.wrong_parts(moved), ["empty: expected ap_hold, reported nothing"])

    def test_an_error_without_a_label_or_before_the_first_part(self):
        self.assertEqual(run.wrong_parts(LOG + "tb.sv:9: error: null class handle access [tb @ 5ps]\n"), ["end: expected nothing, reported null class handle access [tb @ 5ps]"])
        self.assertEqual(run.wrong_parts("UVM_FATAL tb.sv(3) @ 0: t [CFG] no cfg\n" + LOG), ["the start: expected nothing, reported CFG"])

    def test_a_log_without_parts(self):
        self.assertEqual(run.wrong_parts("CHECKS 5\n"), ["the log has no part"])

    def test_only_a_normal_end_counts(self):
        finish, limit = {"end": {"reason": "finish"}}, {"end": {"reason": "time_limit"}}
        self.assertEqual(run.finished(0, finish) + run.finished(1, finish), [])
        self.assertTrue(run.finished(4, limit) and run.finished(0, limit) and run.finished(2, None))


if __name__ == "__main__":
    unittest.main()
