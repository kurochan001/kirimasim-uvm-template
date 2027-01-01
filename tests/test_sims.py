# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Unit tests of tests/sims: how harness.py reads the log of a test that breaks rules on purpose, and how run.py finds the simulations."""

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parent / "sims"))

import harness  # noqa: E402
import run  # noqa: E402
import sims_ahb  # noqa: E402
import sims_apb  # noqa: E402
import sims_axi4  # noqa: E402
import sims_vip  # noqa: E402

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
        self.assertEqual(harness.wrong_parts(LOG), [])

    def test_a_label_that_is_missing_or_not_announced(self):
        self.assertEqual(harness.wrong_parts(LOG.replace("ap_hold BUS_X", "ap_hold ap_known")), ["hold: expected ap_hold, ap_known, reported BUS_X, ap_hold"])
        self.assertEqual(harness.wrong_parts(LOG.replace("PART hold: ap_hold BUS_X\n", "")), ["legal: expected nothing, reported BUS_X, ap_hold"])

    def test_an_error_after_its_part_belongs_to_the_next_one(self):
        moved = LOG.replace("PART end:\n", "").replace("PART legal: \n", "PART legal: \nPART empty: ap_hold\n")
        self.assertEqual(harness.wrong_parts(moved), ["empty: expected ap_hold, reported nothing"])

    def test_an_error_without_a_label_or_before_the_first_part(self):
        self.assertEqual(harness.wrong_parts(LOG + "tb.sv:9: error: null class handle access [tb @ 5ps]\n"), ["end: expected nothing, reported null class handle access [tb @ 5ps]"])
        self.assertEqual(harness.wrong_parts("UVM_FATAL tb.sv(3) @ 0: t [CFG] no cfg\n" + LOG), ["the start: expected nothing, reported CFG"])

    def test_a_log_without_parts(self):
        self.assertEqual(harness.wrong_parts("CHECKS 5\n"), ["the log has no part"])

    def test_only_a_normal_end_counts(self):
        finish, limit = {"end": {"reason": "finish"}}, {"end": {"reason": "time_limit"}}
        self.assertEqual(harness.finished(0, finish) + harness.finished(1, finish), [])
        self.assertTrue(harness.finished(4, limit) and harness.finished(0, limit) and harness.finished(2, None))


class WrongEdges(unittest.TestCase):
    LOG = ("PART route: ap_route\nEDGE 0: \nEDGE 1: ap_route\n"
           "tb.sv:7: error: ap_route: wrong owner\nEDGE 2: \nPART idle: \nEDGE 3: \n")

    def test_each_report_belongs_to_one_edge(self):
        self.assertEqual(sims_ahb.wrong_edges(self.LOG), [])
        error = "tb.sv:7: error: ap_route: wrong owner\n"
        for bad in (self.LOG.replace(error, ""), self.LOG.replace(error, error * 2),
                    self.LOG.replace(error + "EDGE 2: \n", "EDGE 2: \n" + error),
                    self.LOG.replace(error, error.replace("ap_route", "ap_idle"))):
            with self.subTest(bad=bad):
                self.assertIn("edge 1:", sims_ahb.wrong_edges(bad)[0])

    def test_edges_are_numbered_from_zero_without_gaps(self):
        self.assertEqual(sims_ahb.wrong_edges("PART idle:\n"), ["no EDGE records"])
        for index in (1, 3):
            self.assertEqual(sims_ahb.wrong_edges(self.LOG.replace("EDGE 2:", f"EDGE {index}:")),
                             [f"expected edge 2, got {index}"])


class ApbCoverage(unittest.TestCase):
    def test_an_unhit_or_missing_bin_fails_the_profile(self):
        groups = [{"id": [0], "type": "transfers"}, {"id": [1], "type": "endings"}]
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "bins.json"
            points = [{"instance": [0], "label": "cp_write", "bin": 0, "hits": 2, "at_least": 1}]
            points += [{"instance": [1], "label": "cp_end", "bin": i, "hits": 1, "at_least": 1}
                       for i in range(5)]

            def check():
                path.write_text(json.dumps({"schema": "kirimasim.coverage/1", "instances": groups, "points": points}))
                return sims_apb.profile_coverage(path, 5, 1)

            self.assertEqual(check(), [])
            points[0]["at_least"] = 3
            self.assertIn("was not covered", check()[0])
            points[0]["at_least"] = 1
            points.pop()
            self.assertTrue(check())

    def test_mixing_port_counts_fails_even_with_the_same_total(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "samples.json"
            groups, points = [], []
            for group, label in (("transfers", "cp_write"), ("endings", "cp_end")):
                for count in (2, 6, 8):
                    key = [len(groups)]
                    groups.append({"id": key, "type": f"agent::{group}"})
                    points.append({"instance": key, "label": label, "hits": count})

            def check(watching):
                path.write_text(json.dumps({"schema": "kirimasim.coverage/1", "instances": groups, "points": points}))
                return sims_apb.instance_samples(path, watching)

            self.assertEqual(check(False), [])
            self.assertTrue(check(True))
            points[0]["hits"], points[1]["hits"] = 3, 5
            self.assertIn("cp_write", check(False)[0])


class AhbCoverage(unittest.TestCase):
    def test_counts_must_match_for_each_instance_and_cross(self):
        bins = {"cp_write": 2, "cp_size": 3, "cp_waits": 3, "cp_end": 3,
                "direction_size": 6, "direction_end": 6}
        groups = [{"id": [i], "type": "ahb_coverage::transfers"} for i in (0, 1)]
        points = []
        for agent, samples in enumerate((6, 12)):
            for label, count in bins.items():
                points.extend({"instance": [agent], "bin": i, "label": label,
                               "hits": samples // count, "at_least": 1} for i in range(count))
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "samples.json"

            def check(samples=(6, 12), bursts=False):
                data = {"schema": "kirimasim.coverage/1", "instances": groups, "points": points}
                path.write_text(json.dumps(data))
                return sims_ahb.instance_coverage(path, 32, list(samples), bursts)

            self.assertEqual(check(), [])
            self.assertIn("by instance", check((9, 9))[0])
            self.assertIn("beats", check(bursts=True)[0])
            points[-1]["hits"] -= 1
            self.assertIn("inconsistent", check()[0])
            points[-2]["hits"] += 1
            self.assertEqual(check(), [])
            points[-1]["at_least"] = 2
            self.assertIn("was not covered", check()[0])
            points.pop()
            self.assertIn("inconsistent", check()[0])


class AxiDiagnostics(unittest.TestCase):
    def test_boundary_counts_and_neighbor(self):
        legal = "PART ar_4k_legal: \n"
        bad = "PART ar_4k: ap_ar_4k\n"
        error = "axi4_if.sv:96: error: ap_ar_4k: crossing\n"
        self.assertEqual(sims_axi4.exact_reports(legal + bad + error), [])
        self.assertTrue(sims_axi4.exact_reports(legal + error + bad + error))
        self.assertTrue(sims_axi4.exact_reports(legal + bad + error * 2))
        self.assertTrue(sims_axi4.exact_reports(legal + bad))

    def test_count_the_reports_from_both_monitors(self):
        part = "PART bad response: AXI4_STRAY\n"
        messages = [f"UVM_ERROR @ 5: {name}.monitor [AXI4_STRAY] bad id\n" for name in ("agent", "watcher")]
        self.assertEqual(sims_axi4.exact_reports(part + "".join(messages), monitors=2), [])
        self.assertTrue(sims_axi4.exact_reports(part + messages[0], monitors=2))

    def test_two_monitors_share_one_pin_assertion(self):
        part = "PART unknown ARID: ap_ar_known AXI4_UNKNOWN\n"
        pin = "axi4_if.sv:78: error: ap_ar_known: bad id\n"
        reports = "".join(f"UVM_ERROR @ 5: {name}.monitor [AXI4_UNKNOWN] bad id\n" for name in ("agent", "watcher"))
        self.assertEqual(sims_axi4.exact_reports(part + reports + pin, monitors=2), [])
        self.assertTrue(sims_axi4.exact_reports(part + reports + pin * 2, monitors=2))
        self.assertTrue(sims_axi4.exact_reports(part + reports, monitors=2))

    def test_missing_coverage_does_not_pass(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "width.json"
            self.assertTrue(sims_axi4.width_coverage(path, 23))
            path.write_text(json.dumps({"schema": "kirimasim.coverage/1", "instances": [], "points": []}))
            self.assertTrue(sims_axi4.width_coverage(path, 23))
            self.assertTrue(sims_axi4.burst_coverage(path))

    def test_each_observer_must_get_all_completions(self):
        with tempfile.TemporaryDirectory() as work:
            path = Path(work) / "reuse.json"
            instances, points = [], []
            for group in ("cg_burst", "cg_time") * 2:
                key = [len(instances)]
                instances.append({"type": f"axi4_mem_coverage::{group}", "id": key})
                points.append({"instance": key, "label": "cp_write", "hits": 21})

            def check():
                data = {"schema": "kirimasim.coverage/1", "instances": instances, "points": points}
                path.write_text(json.dumps(data))
                return sims_axi4.reuse_samples(path, True)

            self.assertEqual(check(), [])
            points[0]["hits"], points[2]["hits"] = 20, 22
            self.assertTrue(check())


class Together(unittest.TestCase):
    def test_each_bus_keeps_its_own_bytes_after_reset(self):
        first = "apb=00000023 ahb=aabbccdd axi4=10203040"
        second = "apb=000000dc ahb=55443322 axi4=efdfcfbf"
        log = "".join(f"TRAFFIC write={wr} {values}\n" for values in (first, second) for wr in (1, 0))
        self.assertEqual(sims_vip.traffic(log, 8, 32, 32), [])
        self.assertTrue(sims_vip.traffic(log.replace("ahb=55443322", "ahb=efdfcfbf"), 8, 32, 32))
        self.assertTrue(sims_vip.traffic(log.replace("write=0", "write=1"), 8, 32, 32))
        self.assertTrue(sims_vip.traffic(log + log, 8, 32, 32))


class FindTest(unittest.TestCase):
    def test_the_simulations_of_every_file(self):
        self.assertLessEqual({"sync_bit", "sync_fifo", "gaps", "apb", "apb_rules", "apb_shared", "apb_ral",
                              "apb_profiles", "apb_memory", "apb_reuse",
                              "ahb", "ahb_rules", "ahb_memory", "ahb_manager", "ahb_ral", "ahb_width",
                              "axi4_mem", "axi4_rules", "axi4_matrix", "axi4_order", "axi4_width",
                              "axi4_manager", "axi4_reuse", "vip_together", "irq"}, set(run.SIMS))

    def test_a_design_adds_a_file_and_no_name_twice(self):
        with tempfile.TemporaryDirectory() as work, mock.patch.object(sys, "path", [work, *sys.path]):
            for name, sims in (("sims_toy_a", "{'toy': print}"), ("sims_toy_b", "{'other': print}")):
                (Path(work) / f"{name}.py").write_text(f"SIMS = {sims}\n")
            self.assertEqual(list(run.simulations(Path(work))), ["toy", "other"])
            (Path(work) / "sims_toy_c.py").write_text("SIMS = {'toy': print}\n")
            with self.assertRaisesRegex(SystemExit, "sims_toy_c.py: another file has a simulation toy"):
                run.simulations(Path(work))


if __name__ == "__main__":
    unittest.main()
