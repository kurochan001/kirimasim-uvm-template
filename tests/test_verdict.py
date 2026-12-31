# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/verdict.py, the one implementation of the pass criteria."""

import contextlib
import copy
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))

import verdict  # noqa: E402

GOOD_RESULT = {
    "schema": "kirimasim.result/1",
    "args": ["--top=tb", "--fail-on-error", "--result=r.json", "tb.sv"],
    "stage": "simulation",
    "exit_code": 0,
    "end": {"reason": "finish"},
    "reports": {"info": 0, "warning": 0, "error": 0, "fatal": 0, "assertion_failures": 0},
}
START = "UVM_INFO @ 0: reporter [RNTST] Running test t_copy...\n"
SCOREBOARD = ("UVM_INFO sb.sv(9) @ 90: uvm_test_top.env.sb [SB] "
              "SCOREBOARD: expected 4 completed 4 extra 0 missing 0 duplicate 0\n")
REGISTERS = "UVM_INFO t.sv(9) @ 90: uvm_test_top [REGISTERS] REGISTERS: operations 9 failed 0\n"


def summary(errors=0, fatals=0):
    return ("UVM_INFO uvm_report_server.svh(1009) @ 90: reporter [UVM/REPORT/SERVER] \n"
            "--- UVM Report Summary ---\n\n** Report counts by severity\n"
            f"UVM_INFO :    3\nUVM_WARNING :    0\nUVM_ERROR :    {errors}\nUVM_FATAL :    {fatals}\n"
            "** Report counts by id\n[RNTST]     1\n")


class VerdictTest(unittest.TestCase):
    def test_first_error_precedes_the_exit_code_and_counts(self):
        error = {"file": "rtl/block.sv", "line": 7, "scope": "tb.dut", "message": "Assertion failed"}
        result = self.result(exit_code=1, first_error=error, reports={**GOOD_RESULT["reports"], "assertion_failures": 1})
        seen = self.judge(START + SCOREBOARD + summary(), result=result, exit_code=1)
        self.assertEqual(seen.reasons[0], "rtl/block.sv:7: tb.dut: Assertion failed")
        self.assertFails(seen, "exit code is 1", "1 of assertion_failures")

    def judge(self, log, kind="scoreboard", result=GOOD_RESULT, exit_code=0, test="t_copy"):
        return verdict.judge(log, result, exit_code, test, kind)

    def assertFails(self, found, *fragments):
        self.assertFalse(found.passed)
        for fragment in fragments:
            self.assertTrue(any(fragment in reason for reason in found.reasons), f"{fragment!r} not in {found.reasons}")

    def result(self, **changes):
        changed = copy.deepcopy(GOOD_RESULT)
        changed.update(changes)
        return changed

    def test_good_runs_pass(self):
        self.assertEqual(self.judge(START + SCOREBOARD + summary()).reasons, [])
        self.assertEqual(self.judge(START + REGISTERS + summary(), "register").reasons, [])
        self.assertEqual(self.judge(START + summary(), "uvm").reasons, [])

    # The two made-up logs of the review of plan 0.2, which an earlier rule passed.
    def test_log_cut_off_after_the_scoreboard_line(self):
        self.assertFails(self.judge(START + SCOREBOARD), "0 UVM summaries")

    def test_error_counted_only_in_the_summary(self):
        found = self.judge(START + SCOREBOARD + summary(errors=1))
        self.assertFails(found, "the UVM summary counts 1 UVM_ERROR")
        self.assertEqual(found.error_ids, [])

    def test_summary_cut_off_before_its_counts(self):
        self.assertFails(self.judge(START + SCOREBOARD + "--- UVM Report Summary ---\n"), "0 counts of UVM_ERROR")

    def test_message_lines(self):
        line = "UVM_ERROR tb.sv(7) @ 50: uvm_test_top [REG_STATUS] write of thr ended with UVM_NOT_OK\n"
        found = self.judge(START + line + SCOREBOARD + summary(errors=1))
        self.assertFails(found, "1 UVM_ERROR or UVM_FATAL message")
        self.assertEqual(found.error_ids, ["REG_STATUS"])
        self.assertFails(self.judge(START + "UVM_FATAL @ 0: reporter [CFG] x\n" + SCOREBOARD + summary(fatals=1)),
                         "counts 1 UVM_FATAL")

    def test_test_name(self):
        good = SCOREBOARD + summary()
        self.assertFails(self.judge(good), "(none)")
        self.assertFails(self.judge(START + good, test="t_other"), "t_copy, not t_other")
        self.assertFails(self.judge(START + START + good), "t_copy, t_copy")

    def test_test_names_in_result_arguments(self):
        log = START + SCOREBOARD + summary()
        matching, other = "+UVM_TESTNAME=t_copy", "+UVM_TESTNAME=t_other"
        for names in ([], [matching], [matching, matching], ["+UVM_TESTNAME_SUFFIX=t_other"]):
            with self.subTest(names=names):
                result = self.result(args=[*GOOD_RESULT["args"], *names])
                self.assertTrue(self.judge(log, result=result).passed)
        for names in ([other], [matching, other], [other, matching]):
            with self.subTest(names=names):
                result = self.result(args=[*GOOD_RESULT["args"], *names])
                self.assertFails(self.judge(log, result=result), "t_copy", "t_other")
        for arg in ("+UVM_TESTNAME=", "+UVM_TESTNAME", None):
            with self.subTest(arg=arg):
                result = self.result(args=[*GOOD_RESULT["args"], arg])
                self.assertFails(self.judge(log, result=result), "result file")

    def test_scoreboard(self):
        for old, new, expected in (("missing 0", "missing 1", "1 missing"), ("extra 0", "extra 2", "2 extra"),
                                   ("duplicate 0", "duplicate 3", "3 duplicate"),
                                   ("completed 4", "completed 3", "3 completed"),
                                   ("expected 4 completed 4", "expected 0 completed 0", "the scoreboard expected nothing")):
            self.assertFails(self.judge(START + SCOREBOARD.replace(old, new) + summary()), expected)
        self.assertFails(self.judge(START + summary()), "0 scoreboard lines")
        self.assertFails(self.judge(START + SCOREBOARD * 2 + summary()), "2 scoreboard lines")

    def test_registers(self):
        for old, new, expected in (("failed 0", "failed 1", "1 register operation"),
                                   ("operations 9", "operations 0", "no register operation ran")):
            self.assertFails(self.judge(START + REGISTERS.replace(old, new) + summary(), "register"), expected)
        self.assertFails(self.judge(START + summary(), "register"), "0 register lines")

    def test_result_file(self):
        log = START + SCOREBOARD + summary()
        self.assertFails(self.judge(log, result=None), "no result file")
        self.assertFails(self.judge(log, result="unreadable"), "not kirimasim.result/1")
        self.assertFails(self.judge(log, result=self.result(schema="kirimasim.result/2")), "not kirimasim.result/1")
        self.assertFails(self.judge(log, result=self.result(stage="elaboration")), "stage elaboration")
        self.assertFails(self.judge(log, result=self.result(args=["--top=tb"])), "--fail-on-error")
        for reason in ("time_limit", "quiescent", "stop"):
            self.assertFails(self.judge(log, result=self.result(end={"reason": reason})), reason)

    def test_exit_codes(self):
        log = START + SCOREBOARD + summary()
        self.assertFails(self.judge(log, exit_code=4, result=self.result(exit_code=4, end={"reason": "time_limit"})),
                         "exit code is 4", "time_limit")
        self.assertFails(self.judge(log, exit_code=137), "the process gave 137")

    def test_result_exit_code_requires_an_integer(self):
        log = START + SCOREBOARD + summary()
        for value in (False, 0.0, "0", None):
            with self.subTest(value=value):
                self.assertFails(self.judge(log, result=self.result(exit_code=value)), "integer exit code")
        missing = self.result()
        del missing["exit_code"]
        self.assertFails(self.judge(log, result=missing), "integer exit code")

    def test_report_counts(self):
        log = START + SCOREBOARD + summary()
        for name in ("error", "fatal", "assertion_failures"):
            for value, expected in ((1, "counts 1"), (None, "no count"), (False, "no count")):
                reports = {**GOOD_RESULT["reports"], name: value}
                self.assertFails(self.judge(log, result=self.result(reports=reports)), expected)
        self.assertFails(self.judge(log, result=self.result(reports=None)), "no count")

    def test_unknown_kind(self):
        with self.assertRaises(ValueError):
            self.judge(START, kind="other")

    def test_command_line(self):
        with tempfile.TemporaryDirectory() as work:
            log, result = Path(work, "run.log"), Path(work, "r.json")
            log.write_text(START + REGISTERS + summary(), encoding="utf-8")
            arguments = ["--test", "t_copy", "--kind", "register", "--log", str(log), "--result", str(result), "--exit-code", "0"]
            for content, code in ((None, 1), ("{", 1), (json.dumps(GOOD_RESULT), 0)):
                if content is not None:
                    result.write_text(content, encoding="utf-8")
                with contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(verdict.main(arguments), code)

    def test_command_line_checks_paired_evidence(self):
        with tempfile.TemporaryDirectory() as work:
            log, result = Path(work, "run.log"), Path(work, "result.json")
            pairs = [("t_copy", "t_copy", 0, 0), ("t_other", "t_other", 0, 0),
                     ("t_copy", "t_other", 0, 1), ("t_copy", "t_copy", False, 1)]
            for test, recorded, status, code in pairs:
                with self.subTest(test=test, recorded=recorded, status=status):
                    log.write_text(START.replace("t_copy", test) + SCOREBOARD + summary(), encoding="utf-8")
                    data = self.result(args=["--fail-on-error", f"+UVM_TESTNAME={recorded}"], exit_code=status)
                    result.write_text(json.dumps(data), encoding="utf-8")
                    with contextlib.redirect_stdout(io.StringIO()):
                        self.assertEqual(verdict.main(["--test", test, "--kind", "scoreboard", "--log", str(log),
                                                       "--result", str(result), "--exit-code", "0"]), code)


if __name__ == "__main__":
    unittest.main()
