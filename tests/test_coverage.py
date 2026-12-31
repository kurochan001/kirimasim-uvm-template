# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The summary of the coverage, and the items that rest on it. The coverage files here are written by hand."""

import contextlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts"), str(ROOT / "regress/runners")]

import cov_report  # noqa: E402
import evidence  # noqa: E402
import progress  # noqa: E402
import sim  # noqa: E402
from toolchain import NotRun, ToolError  # noqa: E402

MERGED = {
    "schema": "kirimasim.coverage/1",
    "instances": [{"id": 0, "type": "p::cg_len", "items": ["len"]}, {"id": 1, "type": "p::cg_len", "items": ["len"]}],
    "points": [{"instance": 0, "label": "len", "bin": "one", "hits": 2, "at_least": 1}, {"instance": 0, "label": "len", "bin": "most", "hits": 1, "at_least": 2},
               {"instance": 1, "label": "len", "bin": "one", "hits": 0, "at_least": 1}],
    "directives": [{"name": "tb.u_dut.cp_a", "successes": 3}, {"name": "tb.u_check.cp_b", "successes": 0}],
    "code": {"points": [
        {"instance": "tb.u_dut", "source": [1, 1], "kind": "line", "count": 4, "arm": None},
        {"instance": "tb.u_dut.g_one", "source": [1, 2], "kind": "branch", "count": 0, "arm": "else"},
        {"instance": "tb.u_dut", "source": [1, 3], "kind": "line", "count": 0, "arm": None},
        {"instance": "tb.u_dut.u_check", "source": [2, 1], "kind": "toggle", "count": 0, "arm": None}]}}
HIERARCHY = {"tb.u_dut": "rtl/a.sv", "tb.u_dut.u_check": "tb/check.sv"}


def record(test, passed=True, coverage=True, digest="d"):
    return {"schema": sim.RUN_SCHEMA, "test": test, "build": "one", "seed": 1, "passed": passed, "reasons": [], "error_ids": [], "coverage": coverage, "digest": digest}


class Base(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name).resolve()
        (self.work / "rtl").mkdir()
        (self.work / "rtl/a.sv").write_text("assign a = b;\nif (c) d = e;\nap_x: assert property (@(posedge clk) a);\n", encoding="utf-8")
        for module in (sim, cov_report):
            patch = mock.patch.object(module, "ROOT", self.work)
            patch.start()
            self.addCleanup(patch.stop)

    def run_of(self, name, log="", data=MERGED, **changes):
        directory = self.work / "runs" / name
        directory.mkdir(parents=True)
        (directory / "run.json").write_text(json.dumps(record(name, **changes)), encoding="utf-8")
        (directory / "run.log").write_text(log, encoding="utf-8")
        (directory / "coverage.json").write_text(json.dumps(data), encoding="utf-8")


class SummaryTest(Base):
    def test_only_contributing_bins_count_in_the_report_and_progress(self):
        def point(kind, number, hits, weight=1):
            return {"instance": 0, "label": "len", "kind": kind, "bin": number, "hits": hits, "at_least": 2, "weight": weight}

        excluded = [point("coverpoint-default-bin", 2, 0), point("coverpoint-default-bin", 3, 2),
                    point("coverpoint-bin", 4, 0, 0), point("cross-bin", 5, 2, 0)]
        raw = self.work / "coverage.json"
        summary = self.work / "summary.json"
        for regular in ([point("coverpoint-bin", 0, 2), point("cross-bin", 1, 1, 3)], []):
            with self.subTest(regular=regular):
                data = {**MERGED, "points": regular + excluded, "code": {"kinds": [], "points": []}}
                build = cov_report.summarize(data, {}, set())
                self.assertEqual(build["groups"], {"cg_len": {"hit": 1, "bins": 2, "missed": ["len[1]"]}} if regular else {})
                combined = cov_report.together([(data, {}, set())])
                self.assertEqual(combined["never"]["bins"], {"cg_len": ["len[1]"]} if regular else {})
                raw.write_text(json.dumps(data), encoding="utf-8")
                summary.write_text(json.dumps({"schema": cov_report.SCHEMA, "builds": {"one": build}}), encoding="utf-8")
                for path in (raw, summary):
                    self.assertEqual(progress.read_coverage(path), {"functional": "50.0 %"} if regular else {})

    def test_the_counts(self):
        found = cov_report.summarize(MERGED, HIERARCHY, {"rtl/a.sv"})
        self.assertEqual(found["groups"], {"cg_len": {"hit": 1, "bins": 2, "missed": ["len[most]"]}, "cg_len#2": {"hit": 0, "bins": 1, "missed": ["len[one]"]}})
        self.assertEqual(found["covers"], {"tb.u_dut.cp_a": 3, "tb.u_check.cp_b": 0})
        # A property statement and a checker are no code of the design, and a generate block belongs to its instance
        self.assertEqual(found["code"], {"design": {"line": [1, 1], "branch": [0, 1]}, "properties": {"line": [0, 1]}, "checkers": {"toggle": [0, 1]}})
        self.assertEqual(found["missed"], {"tb.u_dut.g_one": ["branch rtl/a.sv:2 else"]})

    def test_what_stands_below_the_line_of_the_properties(self):
        (self.work / "rtl/a.sv").write_text("assign a = b;\n  // Properties ------\nlogic only_for_a_property;\n", encoding="utf-8")
        points = [{"instance": "tb.u_dut", "source": [1, line, 1], "kind": "toggle", "count": 0, "arm": "rise@0"} for line in (1, 3)]
        found = cov_report.summarize({**MERGED, "code": {"points": points}}, HIERARCHY, {"rtl/a.sv"})
        self.assertEqual(found["code"], {"design": {"toggle": [0, 1]}, "properties": {"toggle": [0, 1]}, "checkers": {}})
        self.assertEqual(found["missed"], {"tb.u_dut": ["toggle rtl/a.sv:1 rise@0"]})

    def test_what_no_build_reached(self):
        def data(covers, branches, bins=((0, "one", 0), (1, "one", 0))):
            return {"instances": MERGED["instances"], "points": [{"instance": group, "label": "len", "bin": name, "hits": hits, "at_least": 1} for group, name, hits in bins],
                    "sources": ["rtl/a.sv"], "directives": [{"name": name, "source": [0, 7, 3], "successes": count} for name, count in covers.items()],
                    "code": {"points": [{"instance": "tb.u_dut", "source": [0, 2, column], "kind": "branch", "ordinal": 0, "arm": "true", "count": count}
                                        for column, count in branches.items()]}}

        # The two branches share a line. One is reached by the second build, and the other by none
        builds = [(data({"tb.a": 0, "tb.b": 0}, {1: 0, 9: 0}), HIERARCHY, {"rtl/a.sv"}), (data({"tb.a": 2, "tb.b": 0, "tb.c": 0}, {1: 5, 9: 0}, ((0, "one", 1), (0, "two", 0))), HIERARCHY, {"rtl/a.sv"})]
        found = cov_report.together(builds)
        self.assertEqual([(cover["name"], cover["successes"]) for cover in found["covers"]], [("tb.a", 2), ("tb.b", 0), ("tb.c", 0)])
        self.assertEqual(found["never"]["bins"], {"cg_len": ["len[two]"], "cg_len#2": ["len[one]"]})
        self.assertEqual(found["never"]["covers"], [{"name": name, "file": "rtl/a.sv", "line": 7, "column": 3, "successes": 0} for name in ("tb.b", "tb.c")])
        self.assertEqual(found["never"]["code"], [{"instance": "tb.u_dut", "kind": "branch", "file": "rtl/a.sv", "line": 2, "column": 9, "ordinal": 0, "arm": "true"}])

    def test_a_share_is_rounded_down(self):
        self.assertEqual((cov_report.share(1999, 2000), cov_report.share(0, 0)), ("99.9 % (1999 of 2000)", "nothing to count"))

    def test_runs_that_cannot_be_merged(self):
        self.run_of("a")
        other = {**MERGED, "instances": MERGED["instances"][:1]}
        self.run_of("b", data=other)
        files = [self.work / "runs" / name / "coverage.json" for name in "ab"]
        with self.assertRaisesRegex(ToolError, "list different covergroups"):
            cov_report.merge(files, self.work / "merged.json")

    def test_directories_without_a_run(self):
        with self.assertRaisesRegex(ToolError, "there is no directory"):
            cov_report.find_runs([self.work / "nothing"])
        self.run_of("a", coverage=False)
        with self.assertRaisesRegex(ToolError, "no run with coverage"):
            cov_report.find_runs([self.work / "runs"])


    def test_a_rerun_with_waveforms_is_no_further_run(self):
        """kirimasim-regress repeats a failed job in a directory beside the first one, and says so in its results."""
        for number in (1, 2):
            self.run_of(f"t_a/attempt-{number}", passed=False)
        (self.work / "runs/regression.json").touch()
        rows = [json.dumps({"schema": cov_report.RESULTS, "directory": f"t_a/attempt-{number}", "wave": number == 2}) for number in (1, 2)]
        (self.work / "runs/results.jsonl").write_text("\n".join(rows) + "\n", encoding="utf-8")
        for place in (".", "runs", "runs/t_a"):
            with self.subTest(place):
                self.assertEqual([path.name for path, _ in cov_report.find_runs([self.work / place])], ["attempt-1"])
        # Somebody who names the rerun itself gets it
        self.assertEqual(len(cov_report.find_runs([self.work / "runs/t_a/attempt-2"])), 1)
        (self.work / "runs/results.jsonl").write_text('{"schema": "other/1"}\n', encoding="utf-8")
        with self.assertRaisesRegex(ToolError, "runs/results.jsonl: the schema is 'other/1'"):
            cov_report.find_runs([self.work / "runs"])


class ReportTest(Base):
    def report(self, digest="d"):
        (self.work / "build").mkdir(exist_ok=True)
        (self.work / "build/hierarchy.json").write_text(json.dumps(HIERARCHY), encoding="utf-8")

        @contextlib.contextmanager
        def ready(build, coverage):
            yield self.work / "build", digest, False

        builds = {"one": sim.Build("one", "tb", ("rtl/a.sv",), ("rtl/a.sv",), (), (), (), "tb.u_dut")}
        with mock.patch.object(sim, "load", return_value=(builds, {})), mock.patch.object(sim, "ready", ready), \
                mock.patch.object(cov_report, "merge", side_effect=lambda files, out: self.merged.append(files) or MERGED):
            self.merged = []
            return cov_report.report([self.work / "runs"], self.work / "out")

    def test_only_passing_runs_count_and_a_failure_names_its_assertion(self):
        self.run_of("a")
        self.run_of("b", passed=False, log="rtl/a.sv:3: error: Assertion failed [tb.u_dut @ 5ps]\n")
        found = self.report()
        self.assertEqual([len(files) for files in self.merged], [1])
        self.assertEqual([(run["test"], run["passed"], run["assertions"]) for run in found["runs"]], [("a", True, []), ("b", False, ["ap_x"])])
        text = (self.work / "out/coverage.md").read_text(encoding="utf-8")
        for part in ("1 runs passed and are counted. 1 failed and are not.", "- left out: b, seed 1", "| cg_len | 50.0 % (1 of 2) | len[most] |",
                     "- never: tb.u_check.cp_b", "| branch | 0.0 % (0 of 1) |", "1 points of the properties in the design, and 1 of the checkers",
                     "## Points that no run of any build reached"):
            self.assertIn(part, text)
        self.assertEqual(json.loads((self.work / "out/summary.json").read_text(encoding="utf-8")), found)

    def test_an_unknown_build_cannot_count_as_merged(self):
        self.run_of("x")
        path = self.work / "custom.toml"
        path.write_text(f'schema = "{sim.SCHEMA}"\n', encoding="utf-8")
        with self.assertRaisesRegex(ToolError, "has no build one.*--file"):
            cov_report.report([self.work / "runs"], self.work / "out", path)

    def test_runs_of_other_sources(self):
        self.run_of("a")
        with self.assertRaisesRegex(ToolError, "have changed since its runs"):
            self.report(digest="e")
        self.run_of("b", digest="e")
        with self.assertRaisesRegex(ToolError, "come from 2 different builds"):
            self.report()


class EvidenceTest(unittest.TestCase):
    LABELS = sim.Labels(frozenset({"ap_x", "ap_y"}), frozenset({"cp_a", "cp_b"}), frozenset({"cg_len"}))
    SUMMARY = {"schema": cov_report.SCHEMA, "runs": [{"test": "t", "seed": 1, "build": "one", "passed": True, "assertions": []},
                                                     {"test": "u", "seed": 2, "build": "one", "passed": False, "assertions": ["ap_y"]}],
               "builds": {"one": {"covers": {"tb.cp_a": 0, "tb.cp_b": 0}, "groups": {"cg_len": {"hit": 1, "bins": 2, "missed": ["len[most]"]}}},
                          "two": {"covers": {"tb.cp_a": 4, "tb.cp_b": 0}, "groups": {"cg_len": {"hit": 2, "bins": 2, "missed": []}}}}}

    def judge(self, asserts=(), covers=(), groups=(), **changes):
        return evidence.judge({**self.SUMMARY, **changes}, self.LABELS, asserts, covers, groups)

    def test_what_passes(self):
        # Every cover matched in one build, and one build alone reached every bin
        self.assertEqual(self.judge(["ap_x"], ["cp_a"], ["cg_len"]), [])
        # In a generate loop the name has the scope, and only this one counts
        builds = {"one": {"covers": {"tb.loop[1].cp": 3, "tb.loop[2].cp": 0}, "groups": {}}}
        self.assertEqual(self.judge(covers=["loop[1].cp"], builds=builds), [])
        self.assertEqual(self.judge(covers=["loop[2].cp"], builds=builds), ["loop[2].cp never matched"])

    def test_what_fails(self):
        for arguments, wanted in (((["ap_y"], ["cp_a"]), "ap_y failed in u, seed 2"), ((["ap_z"], ["cp_a"]), "there is no assertion ap_z in the sources"),
                                  (([], ["cp_b"]), "cp_b never matched"), (([], ["cp_c"]), "there is no cover cp_c in the coverage"),
                                  (([], [], ["cg_other"]), "there is no covergroup cg_other in the coverage")):
            with self.subTest(wanted):
                self.assertEqual(self.judge(*arguments), [wanted])
        one = {"one": self.SUMMARY["builds"]["one"]}
        self.assertEqual(self.judge(groups=["cg_len"], builds=one), ["cg_len has 1 bins without a hit: len[most]"])
        self.assertEqual(self.judge(covers=["cp_a"], runs=[]), ["no run passed"])

    def test_the_command_line(self):
        with tempfile.TemporaryDirectory() as name, mock.patch.dict("os.environ"), contextlib.redirect_stderr(io.StringIO()) as said:
            evidence.os.environ.pop("DV_COVERAGE", None)
            for arguments, wanted in (([], "name something"), (["--assert", "ap_x"], "needs a --cover"), (["--cover", "cp_a"], "name the summary")):
                with self.subTest(wanted), self.assertRaises(SystemExit) as end:
                    evidence.main([*arguments, "--out", name])
                self.assertEqual(end.exception.code, 2)
                self.assertIn(wanted, said.getvalue())
            with contextlib.redirect_stdout(io.StringIO()) as text:
                self.assertEqual(evidence.main(["--cover", "cp_a", "--summary", str(Path(name) / "none.json"), "--out", name]), 1)
            self.assertIn("the summary cannot be used", text.getvalue())
            self.assertTrue((Path(name) / "junit.xml").is_file())


class ToolTest(unittest.TestCase):
    PINNED = cov_report.toolchain.load_lock()["kirimasim"]["commit"]
    NEWER, OTHER = "5" * 40, "0" * 40

    def merge_tool(self, sources, simulator):
        """The program from a clone at one commit, for a simulator of another one. None stands for what is not there."""
        with mock.patch.multiple(cov_report.toolchain, find_repository=lambda name: Path("/clone") if sources else None, repository_commit=lambda path: sources,
                                 find_kirimasim=lambda: Path("/bin/kirimasim") if simulator else None, kirimasim_version=lambda path: ("0.0.0", simulator[:12])):
            return cov_report.merge_tool()

    def test_the_clone_is_at_the_pinned_commit_or_at_that_of_the_simulator(self):
        for sources, simulator in ((self.PINNED, self.PINNED), (self.NEWER, self.NEWER), (self.PINNED, self.NEWER), (self.PINNED, None)):
            with self.subTest(sources=sources, simulator=simulator):
                self.assertEqual(self.merge_tool(sources, simulator), Path("/clone/tools/merge_coverage.py"))

    def test_any_other_clone_is_refused(self):
        pinned = f"^the sources of kirimasim are at 000000000000, not at {self.PINNED[:12]} of tools.lock.json"
        for simulator, more in ((self.PINNED, ""), (None, ""), (self.NEWER, ", and not at 555555555555 of the simulator in use")):
            with self.subTest(simulator=simulator), self.assertRaisesRegex(NotRun, pinned + more + "$"):
                self.merge_tool(self.OTHER, simulator)
        with self.assertRaisesRegex(NotRun, "are not found"):
            self.merge_tool(None, self.PINNED)


if __name__ == "__main__":
    unittest.main()
