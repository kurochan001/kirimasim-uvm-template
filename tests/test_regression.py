# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Tests of scripts/regression.py and of what `dv.py regress` hands to kirimasim-regress."""

import contextlib
import importlib.util
import io
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from datetime import date
from pathlib import Path
from unittest import mock
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import cov_report  # noqa: E402
import dv  # noqa: E402
import items  # noqa: E402
import progress  # noqa: E402
import regression  # noqa: E402
import sim  # noqa: E402
import toolchain  # noqa: E402
from schema_check import Invalid, validate  # noqa: E402
from toolchain import NotRun, ToolError  # noqa: E402

SOURCE = {"commit": "0123456789abcdef", "changed": False}

HOME = "/".join(["", "home", "one"])          # put together here, because no file may hold a path of one machine


class Case(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.out = Path(work.name).resolve() / "night"

    def part(self, name, jobs, master=None):
        """A saved part. Each job is (item, test, class, simulations, more keys), and each simulation (passed, reason) and the test, when it has another name."""
        directory = self.out / name
        directory.mkdir(parents=True)
        (directory / "regression.json").write_text(json.dumps({"schema": progress.REGRESSION, "finished": True, "selection": {"tags": ["functional"]}, "master_seed": master,
                                                               "start": "2026-12-23T00:00:00Z", "end": "2026-12-23T00:01:00Z"}), encoding="utf-8")
        lines = []
        for item, test, verdict, runs, more in jobs:
            place = directory / more.get("directory", f"runs/{test}")
            place.mkdir(parents=True, exist_ok=True)
            (place / "output.log").touch()
            for number, (passed, reason, *name) in enumerate(runs):
                (place / f"out{number}").mkdir(parents=True)
                record = {"schema": sim.RUN_SCHEMA, "test": name[0] if name else test, "build": "one", "seed": 7 + number, "passed": passed, "reasons": [reason] if reason else []}
                (place / f"out{number}/run.json").write_text(json.dumps(record), encoding="utf-8")
                if more.get("wave"):
                    (place / f"out{number}" / sim.WAVES).touch()
            lines.append(json.dumps({"schema": cov_report.RESULTS, "item": item, "test": test, "seed": 7, "class": verdict, "reason": "", "first_error": "", "directory": f"runs/{test}", **more}))
        (directory / "results.jsonl").write_text("\n".join(lines) + "\n", encoding="utf-8")
        (directory / "junit.xml").write_text(f'<testsuite name="x" tests="{len(jobs)}" failures="0"/>', encoding="utf-8")

    def gather(self, items, partial=False, source=SOURCE):
        return regression.gather(self.out, progress.Regression(date(2026, 12, 23), partial, items, 0), source, {"kirimasim": "9.9.9 abc"})


class SummaryTest(Case):
    def test_relative_evidence_after_moving_the_regression(self):
        schema = json.loads((ROOT / "schemas/regression-1.schema.json").read_text(encoding="utf-8"))
        example = json.loads((ROOT / "schemas/examples/regression-1/failures.json").read_text(encoding="utf-8"))
        validate(example, schema)
        self.part("sim", [("A", "t_a", "fail", [(True, ""), (False, "mismatch", "t_b")], {"attempt": 2, "directory": "runs/t_a/7/attempt-2"})])
        self.part("evidence", [("B", "e_b", "fail", [], {"seed": None, "attempt": 1})])
        for name in ("run.log", "result.json", "waves.fst"):
            (self.out / "sim/runs/t_a/7/attempt-2/out1" / name).touch()
        original = self.gather({"A": "fail", "B": "fail"})
        regression.write(self.out, original)
        moved = self.out.rename(self.out.with_name("relocated"))
        saved = regression.read(moved / "summary.json")
        validate(saved, schema)
        self.assertEqual([f["attempt"] for f in saved["failures"]], [2, 1])
        for entry in saved["failures"]:
            self.assertTrue((moved / entry["directory"]).is_dir())
            self.assertTrue((moved / entry["log"]).is_file())
        run, = saved["failures"][0]["runs"]
        self.assertEqual((run["test"], run["build"], run["seed"]), ("t_b", "one", 8))
        for field in ("log", "result", "waves"):
            self.assertTrue((moved / run[field]).is_file())
        for path in ("../outside", "a/../outside", str(moved / "bad")):
            with self.subTest(path=path), self.assertRaises(Invalid):
                run["log"] = path
                validate(saved, schema)
        for key in ("log", "result", "waves", "test", "build", "seed"):
            del run[key]
        for entry in saved["failures"]:
            for key in ("directory", "attempt", "rerun"):
                del entry[key]
        del saved["groups"]
        validate(saved, schema)
        self.assertIn("mismatch", regression.markdown(saved))

    def test_groups_precede_the_failures_and_keep_their_part(self):
        def report(words):
            part = Path(words[1]).name
            self.assertEqual((words[0], words[2]), ("triage", "--json"))
            group = {"id": "abc", "count": 2, "signature": "assert " + part,
                     "representative": {"test": "t", "item": "A", "seed": 1, "attempt": 1, "log": HOME}}
            return subprocess.CompletedProcess(words, 0, json.dumps({"schema": "kirimasim-regress.triage/1", "groups": [group]}), "")

        for part in regression.PARTS:
            self.part(part, [("A", "t", "fail", [], {}), ("B", "u", "fail", [], {})])
        data = self.gather({"A": "fail", "B": "fail"})
        with mock.patch.object(toolchain, "run_regress", side_effect=report):
            data["groups"] = regression.triage(self.out, data["failures"])
        self.assertEqual([group["part"] for group in data["groups"]], list(regression.PARTS))
        self.assertNotIn(HOME, json.dumps(data))
        text = regression.markdown(data)
        self.assertLess(text.index("## Failure groups"), text.index("## Failures,"))
        self.assertIn("sim, 2 affected. Start with A, t, seed 1, attempt 1", text)
        self.assertEqual(len(data["failures"]), 6)

    def test_replay_keeps_runtime_inputs_and_coverage(self):
        record = {"test": "t_a", "build": "one", "seed": 2, "coverage": True, "inputs_sha256": "b" * 64, "file": "tb/sim test.toml"}
        command = regression.again(record)
        self.assertIn("--expect-inputs " + "b" * 64, command)
        self.assertIn("--file 'tb/sim test.toml'", command)
        self.assertIn("--cov", command)
        self.assertIn("--out work/waves/t_a-2", command)

    def test_a_regression_without_a_failure(self):
        self.part("sim", [("A", "t_a", "pass", [(True, ""), (True, "")], {})], master=99)
        self.part("formal", [("B", "f_b", "pass", [], {"formal": {"observations": [{"kind": "assert", "status": "proven"}, {"kind": "assert", "status": "bounded"},
                                                                                 {"kind": "cover", "status": "reached"}]}})])
        found = self.gather({"A": "pass", "B": "pass", "C": "not run"})
        self.assertEqual((found["simulations"], found["seeds"], found["master_seed"]), ({"runs": 2, "passed": 2}, {"t_a": [7, 8]}, 99))
        self.assertEqual(found["formal"], {"assert": {"bounded": 1, "proven": 1}, "cover": {"reached": 1}})
        self.assertEqual((found["failures"], list(found["parts"])), ([], ["sim", "formal"]))
        text = regression.markdown(found)
        for wanted in ("the commit 0123456789ab.", "`--master-seed 99`", "| pass | 2 |\n| not run | 1 |", "2 of 2 simulations passed.", "None."):
            self.assertIn(wanted, text)

    def test_sync_summary_distinguishes_a_run_without_a_model(self):
        self.part("sim", [("A", "t_a", "pass", [(True, ""), (True, "")], {})])
        for n, stages in enumerate(({"req": 1, "ack": 3}, {})):
            path = self.out / f"sim/runs/t_a/out{n}/run.json"
            run = json.loads(path.read_text(encoding="utf-8"))
            path.write_text(json.dumps({**run, "sync_random": True, "sync_stages": stages}), encoding="utf-8")
        data = self.gather({"A": "pass"})
        self.assertEqual(data["sync_random"], {"requested": 2, "active": 1})
        self.assertIn("1 of 2 simulations reported synchronizer depths", regression.markdown(data))

    def test_a_failure_names_its_simulation_and_no_absolute_path(self):
        self.part("sim", [("A", "t_a", "fail", [(True, ""), (False, f"rtl {HOME}/rtl/a.sv(3): wrong\nmore")], {"reason": f"exit code 1 in {HOME}/out"})])
        found = self.gather({"A": "fail"}, partial=True, source={"commit": None, "changed": None})
        self.assertEqual(found["failures"][0]["runs"], [{"run": "t_a, one, seed 8", "test": "t_a", "build": "one", "seed": 8,
                                                         "reason": "rtl a.sv(3): wrong",
                                                         "again": "python3 scripts/dv.py sim --test t_a --build one --seed 8 --waves"}])
        self.assertNotIn(HOME, json.dumps(found))
        text = regression.markdown(found)
        for wanted in ("sources that are not in git", "This regression is partial", "- A, t_a, seed 7: fail. exit code 1 in out"):
            self.assertIn(wanted, text)

    def test_a_failure_without_a_simulation_names_the_error_and_the_log(self):
        self.part("sim", [("A", "t_a", "pass", [(True, "")], {})])
        self.part("evidence", [("B", "e_b", "fail", [], {"seed": None, "reason": "exit code 1", "first_error": "ap_a cp_a: cp_a never matched"})])
        found = self.gather({"A": "pass", "B": "fail"})["failures"][0]
        self.assertEqual((found["reason"], found["log"].startswith("evidence/"), found["log"].endswith("/output.log")), ("cp_a never matched", True, True))
        self.assertEqual([regression._cause(job) for job in ({"reason": "exit code 1"}, {"reason": "timeout", "first_error": "x: y"}, {"first_error": "y"}, {})], ["exit code 1", "timeout", "y", ""])

    def test_a_rerun_with_waveforms_changes_no_number(self):
        failed, passed, again = ("A", "t_a", "fail", [(False, "wrong")], {}), ("B", "t_b", "pass", [(True, "")], {}), {"wave": True, "directory": "runs/t_a-2"}
        found = []
        for jobs in ([failed, passed], [failed, ("A", "t_a", "fail", [(False, "wrong")], again), passed]):
            self.part("sim", jobs)
            found.append(self.gather({"A": "fail", "B": "pass"}))
            shutil.rmtree(self.out)
        self.assertEqual([summary["failures"][0].pop("rerun") for summary in found], [None, {"result": "fail", "waves": ["sim/runs/t_a-2/out0/waves.fst"]}])
        self.assertEqual(found[0], found[1])
        self.assertEqual(len(found[1]["failures"]), 1)

    def test_a_failure_stays_one_when_its_rerun_passes(self):
        self.part("sim", [("A", "t_a", "fail", [(False, "wrong")], {}), ("A", "t_a", "pass", [(True, "")], {"wave": True, "directory": "runs/t_a-2"})])
        found = self.gather({"A": "fail"})
        self.assertEqual((found["parts"]["sim"]["results"], found["simulations"]), ({"fail": 1}, {"runs": 1, "passed": 0}))
        self.assertIn("  - Run again with waveforms: pass, so the failure does not come every time. `sim/runs/t_a-2/out0/waves.fst`\n", regression.markdown(found))
        del found["failures"][0]["rerun"]           # as in a summary of an earlier version
        self.assertNotIn("Run again", regression.markdown(found))

    def test_the_waveforms_that_a_failure_names(self):
        """Of a job with several tests, not those that passed both times. A simulation that was stopped has no record."""
        first = [(True, "", "t_good"), (False, "wrong", "t_bad"), (True, "", "t_late")]
        self.part("sim", [("A", "s_a", "fail", first, {}), ("A", "s_a", "timeout", [(True, "", "t_good"), (True, "", "t_bad"), (True, "", "t_late")], {"wave": True, "directory": "runs/s_a-2"})])
        (self.out / "sim/runs/s_a-2/out2/run.json").unlink()
        found = self.gather({"A": "fail"})["failures"][0]["rerun"]
        self.assertEqual(found, {"result": "timeout", "waves": ["sim/runs/s_a-2/out1/waves.fst", "sim/runs/s_a-2/out2/waves.fst"]})

    def test_the_reason_says_what_went_wrong(self):
        counts = ["the exit code is 1", "the result file counts 40 of assertion_failures"]
        self.assertEqual(regression._telling([*counts, "1 UVM_ERROR or UVM_FATAL message(s), the first: x"]), "1 UVM_ERROR or UVM_FATAL message(s), the first: x")
        self.assertEqual((regression._telling(counts), regression._telling([])), (counts[0], ""))

    def test_the_files(self):
        self.part("sim", [("A", "t_a", "pass", [(True, "")], {})])
        self.part("evidence", [("B", "e_b", "pass", [], {"seed": None})])
        found = self.gather({"A": "pass", "B": "pass"})
        regression.write(self.out, found)
        self.assertEqual(regression.read(self.out / "summary.json"), found)
        self.assertEqual([suite.get("name") for suite in ElementTree.parse(self.out / "junit.xml").getroot()], ["sim.x", "evidence.x"])

    def test_a_file_of_another_kind(self):
        self.part("sim", [("A", "t_a", "pass", [], {"schema": "other/1"})])
        with self.assertRaisesRegex(ToolError, "the schema is 'other/1'"):
            self.gather({"A": "pass"})

    def test_the_state_of_the_sources(self):
        self.out.mkdir()
        self.assertEqual(regression.source_state(self.out), {"commit": None, "changed": None})
        for arguments in (["init", "-q"], ["-c", "user.name=x", "-c", "user.email=x@example.invalid", "commit", "-q", "--allow-empty", "-m", "x"]):
            subprocess.run(["git", "-C", str(self.out), *arguments], check=True)
        self.assertIs(regression.source_state(self.out)["changed"], False)
        (self.out / "new").touch()
        self.assertIs(regression.source_state(self.out)["changed"], True)


class CommandTest(Case):
    """The arguments that kirimasim-regress gets, without a run of it."""

    def regress(self, *arguments, missing=False, openpyxl=True, goals=False):
        calls = []
        self.environments = []

        def run(words, shown=False, environment=None):
            calls.append(words)
            if words[0] == "run":
                self.environments.append(environment)
                (Path(words[words.index("--out") + 1]) / "x").mkdir(parents=True)
                (Path(words[words.index("--out") + 1]) / "x/run.json").touch()
            return subprocess.CompletedProcess(words, 0, "", "")

        find = mock.Mock(side_effect=NotRun("kirimasim-formal is not found")) if missing else mock.Mock()
        package = mock.Mock() if openpyxl else None  # None: an import of it fails
        with mock.patch.object(dv.toolchain, "run_regress", run), mock.patch.object(dv, "run_build"), mock.patch.object(dv, "_builds_for"), mock.patch.object(dv, "_known_tags", return_value=goals), \
                mock.patch.object(dv, "_known_waves"), mock.patch.object(dv, "run_cov_report"), \
                mock.patch.object(dv, "_summarize"), mock.patch.object(dv.formal, "find", find), mock.patch.object(dv.items, "find_workbook", return_value=Path("vplan/x.xlsx")), \
                mock.patch.dict(sys.modules, {"openpyxl": package}), \
                contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            code = dv.main(["regress", *arguments, "--out", str(self.out)])
        return code, [words for words in calls if words[0] == "run"]

    def test_nightly_is_every_row_with_new_seeds(self):
        code, runs = self.regress("--tag", "nightly")
        self.assertEqual(code, 0)
        self.assertEqual([Path(words[words.index("--out") + 1]).name for words in runs], ["sim", "evidence", "formal"])
        self.assertEqual(["--random-seeds" in words for words in runs], [True, False, False])
        self.assertNotIn("--master-seed", runs[0])
        self.assertEqual(runs[0][-2:], ["--tag", "functional"])

    def test_uvm_mode_reaches_only_the_simulations_and_their_replays(self):
        self.assertEqual(self.regress("--uvm", "kirima-fix", "--evidence", "--formal")[0], 0)
        self.assertEqual(self.environments[0]["DV_UVM"], "kirima-fix")
        self.assertNotIn("DV_UVM", self.environments[1])
        self.assertIsNone(self.environments[2])
        record = {"test": "t_a", "build": "one", "seed": 0, "uvm": "kirima-fix"}
        self.assertIn("--uvm kirima-fix", regression.again(record))

    def test_a_master_seed(self):
        runs = self.regress("--tag", "smoke", "--master-seed", "0")[1]
        self.assertEqual(len(runs), 1)
        self.assertEqual(runs[0][runs[0].index("--random-seeds"):], ["--random-seeds", "--master-seed", "0", "--tag", "smoke"])

    def test_only_the_simulations_run_again_with_waveforms(self):
        runs = self.regress("--tag", "smoke", "--evidence", "--formal", "--wave-rerun")[1]
        self.assertEqual(["--wave-rerun" in words for words in runs], [True, False, False])

    def test_a_rerun_needs_an_item_table_that_asks_for_waveforms(self):
        copy = self.out.with_suffix(".toml")
        for text in ('[defaults]\nwave_arg = ["--waves"]\n', '[[item]]\ntest = [{ name = "t_a", wave_arg = ["--waves"] }]\n'):
            copy.write_text(text, encoding="utf-8")
            dv._known_waves(copy)
        copy.write_text('[defaults]\nout_arg = "--out"\n[[item]]\ntest = [{ name = "t_a" }]\n', encoding="utf-8")
        with self.assertRaisesRegex(dv.ToolError, "has no field wave_arg"):
            dv._known_waves(copy)

    def test_random_sync_uses_the_regression_seed_schedule_and_replay_flags(self):
        code, runs = self.regress("--sync-random", "--uvm", "kirima", "--wave-rerun")
        self.assertEqual(code, 0)
        self.assertIn("--random-seeds", runs[0])
        master = runs[0][runs[0].index("--master-seed") + 1]
        self.assertTrue(0 <= int(master) < 2**32)
        self.assertEqual(self.environments, [{"DV_SYNC_RANDOM": "1", "DV_UVM": "kirima", "DV_SYNC_MASTER_SEED": master}])
        record = {"test": "t_a", "build": "one", "seed": 42, "uvm": "kirima", "sync_random": True}
        self.assertIn("--seed 42 --waves --uvm kirima --sync-random", regression.again(record))

    def test_without_openpyxl_nothing_starts(self):
        self.assertEqual(self.regress("--tag", "smoke", openpyxl=False), (3, []))

    def test_the_name_of_a_snapshot(self):
        for places, name in ((["night/sim"], "night"), (["night/sim", "night/evidence"], "night"), (["one", "two"], Path.cwd().name), (["one"], "one"), (["a/sim", "b/sim"], "sim + sim")):
            with self.subTest(places):
                self.assertEqual(dv._run_name([Path(place) for place in places]), name)

    def test_the_builds_of_the_selected_rows(self):
        self.out.with_suffix(".toml").write_text("""
[[item]]
test = [{ args = ["--test", "t_a", "t_b"], tags = ["short", "long"] }, { args = ["--test", "t_a", "--build", "three"], tags = ["long"] }]
[[item]]
test = [{ args = ["--build", "refused"], tags = ["long"] }, { args = ["--cover", "cp_a"], tags = ["evidence"] }]
""", encoding="utf-8")
        tests = {name: mock.Mock(build=build) for name, build in (("t_a", "one"), ("t_b", "two"))}
        with mock.patch.object(dv.sim, "load", return_value=({}, tests)):
            for tag, builds in (("short", ["one", "two"]), ("long", ["one", "two", "three"]), ("evidence", None)):
                with self.subTest(tag):
                    self.assertEqual(dv._builds_for(self.out.with_suffix(".toml"), [tag]), builds)

    def test_a_tag_that_no_row_carries(self):
        copy = self.out.with_suffix(".toml")
        copy.write_text('[[item]]\ntest = [{ args = [], tags = ["short", "long"] }]\n', encoding="utf-8")
        dv._known_tags(copy, ["long"])
        with self.assertRaisesRegex(dv.ToolError, "no row of the item table has the tag shrt. It has: long, short"):
            dv._known_tags(copy, ["long", "shrt"])

    def test_the_seeds_of_the_table_and_no_rerun(self):
        words = self.regress("--tag", "functional")[1][0]
        self.assertEqual([option for option in ("--random-seeds", "--wave-rerun") if option in words], [])

    def test_only_a_plan_with_goals_asks_for_coverage(self):
        copy = self.out.with_suffix(".toml")
        for goals in (False, True):
            copy.write_text('[[item]]\ntest = [{ tags = ["smoke"] }]\n' +
                            ('coverage.goals = [{ group = "tb.cg", percent = 100 }]\n' if goals else ''), encoding="utf-8")
            self.assertEqual(dv._known_tags(copy, ["smoke"]), goals)
            _, calls = self.regress("--tag", "smoke", "--evidence", goals=goals)
            self.assertEqual(["--coverage" in call for call in calls], [goals, False])
            shutil.rmtree(self.out)

    def test_nightly_with_another_tag_and_without_a_checker(self):
        self.assertEqual(self.regress("--tag", "nightly", "smoke"), (1, []))
        self.assertEqual(self.regress("--tag", "nightly", missing=True), (3, []))


# A runner without a simulator. Both seeds of t_bad fail, and the second one passes when it runs again
RUNNER = """
import argparse, json, sys
from pathlib import Path
sys.path.insert(0, {scripts!r})
import junit, sim
parser = argparse.ArgumentParser()
parser.add_argument("--test")
parser.add_argument("--seed", type=int)
parser.add_argument("--out", type=Path)
parser.add_argument("--waves", action="store_true")
options = parser.parse_args()
passed = options.test == "t_good" or options.waves and options.seed == 2
junit.write(options.out, "one", options.test, [] if passed else ["wrong"])
(options.out / "run.json").write_text(json.dumps({{"schema": sim.RUN_SCHEMA, "test": options.test, "build": "one", "seed": options.seed, "passed": passed,
                                                  "reasons": [] if passed else ["wrong"], "coverage": True}}))
if options.waves:
    (options.out / sim.WAVES).touch()
sys.exit(0 if passed else 1)
"""


@unittest.skipUnless(toolchain.find_repository("kirimasim-regress") and importlib.util.find_spec("openpyxl"), "kirimasim-regress or openpyxl is not here")
class RerunTest(Case):
    """--wave-rerun of the real kirimasim-regress, with the defaults that a new item table has."""

    def test_the_rerun_of_a_failed_job(self):
        self.out.mkdir()
        (self.out / "runner.py").write_text(RUNNER.format(scripts=str(ROOT / "scripts")), encoding="utf-8")
        rows = ", ".join(f'{{ name = "{name}", script = "runner.py", args = ["--test", "{name}"], seeds = {seeds} }}' for name, seeds in (("t_bad", 2), ("t_good", 1)))
        defaults = "\n".join(f"{field} = {json.dumps([value] if field == 'wave_arg' else value)}" for field, value in items.DEFAULTS)
        (self.out / "toy.toml").write_text(f'[plan]\nname = "toy"\n[defaults]\n{defaults}\n[[item]]\nid = "A-01"\ntest = [{rows}]\n', encoding="utf-8")
        done = toolchain.run_regress(["run", str(self.out / "toy.toml"), "--root", str(self.out), "--wave-rerun", "--out", str(self.out / "sim")])
        self.assertEqual(done.returncode, 1, done.stderr)
        found = regression.gather(self.out, dv._read_regression(self.out / "sim"), SOURCE, {})
        self.assertEqual((found["items"], found["parts"]["sim"]["jobs"], found["parts"]["sim"]["results"]), ({"A-01": "fail"}, 3, {"fail": 2, "pass": 1}))
        self.assertEqual((found["simulations"], found["seeds"]), ({"runs": 3, "passed": 1}, {"t_bad": [1, 2], "t_good": [1]}))
        self.assertEqual({failure["seed"]: failure["rerun"] for failure in found["failures"]},
                         {seed: {"result": result, "waves": [f"sim/runs/t_bad/{seed}/attempt-2/out/waves.fst"]} for seed, result in ((1, "fail"), (2, "pass"))})
        self.assertEqual(len(cov_report.find_runs([self.out])), 3)
        self.assertEqual(len(list(self.out.rglob(sim.WAVES))), 2)


if __name__ == "__main__":
    unittest.main()
