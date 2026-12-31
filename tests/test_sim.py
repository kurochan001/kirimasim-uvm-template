# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""The list of the testbenches and tests, the names in the sources, the builds, and the runner. No simulator is started."""

import contextlib
import hashlib
import io
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
import unittest
from dataclasses import replace
from pathlib import Path
from unittest import mock
from xml.etree import ElementTree

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "scripts")]

import items  # noqa: E402
import dv  # noqa: E402
import junit  # noqa: E402
import sim  # noqa: E402
from toolchain import ToolError  # noqa: E402

LIST = """schema = "kirimasim-uvm-template.sim/1"
[[build]]
name = "one"
top = "tb"
files = ["tb/common/clk_rst_if.sv"]
include = ["tb/common"]
scope = "tb.u_dut"
[[build]]
name = "two"
base = "one"
defines = ["WIDE=1"]
[[test]]
name = "t_a"
build = "one"
kind = "register"
[[test]]
name = "t_b"
build = "two"
kind = "scoreboard"
max_time = "1ms"
"""


class Base(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name).resolve()

    def load(self, text):
        path = self.work / "sim.toml"
        path.write_text(text, encoding="utf-8")
        return sim.load(path)


class ListTest(Base):
    def test_a_build_takes_what_its_base_has(self):
        builds, tests = self.load(LIST)
        self.assertEqual(builds["two"], sim.Build("two", "tb", (), ("tb/common/clk_rst_if.sv",), ("tb/common",), ("WIDE=1",), (), "tb.u_dut"))
        self.assertEqual(tests["t_a"], sim.Test("t_a", "one", "register", sim.MAX_TIME))
        self.assertEqual(tests["t_b"].max_time, "1ms")

    def test_one_fault_at_a_time(self):
        for old, new, message in (
                ("sim/1", "sim/2", "the schema is"),
                ('top = "tb"', 'top = "tb"\ncolour = "red"', "unknown key colour"),
                ('top = "tb"\n', "", "has no top"),
                ('top = "tb"', "top = 3", "top has the wrong type"),
                ('files = ["tb/common/clk_rst_if.sv"]', 'files = ["tb/common/nothing.sv"]', "there is no file tb/common/nothing.sv"),
                ('include = ["tb/common"]', 'include = ["tb/nothing"]', "there is no directory tb/nothing"),
                ('top = "tb"', 'top = "tb"\ndesign = "no_such_block"', "has no block no_such_block"),
                ('base = "one"', 'base = "three"', "its base three does not come before it"),
                ('name = "two"', 'name = "one"', "two entries of build have the name one"),
                ('name = "t_b"', 'name = "t-b"', "use letters, digits and _"),
                ('build = "two"', 'build = "three"', "there is no build three"),
                ('kind = "scoreboard"', 'kind = "other"', "the kind other is none of"),
                ('kind = "scoreboard"\n', "", "has no kind"),
                ("[[test]]", "[other]\n[[test]]", "unknown: other"),
                ("schema =", "schema", "sim.toml")):
            with self.subTest(message), self.assertRaisesRegex(ToolError, message):
                self.assertIn(old, LIST)
                self.load(LIST.replace(old, new, 1))

    def test_a_name_that_is_not_in_the_list(self):
        _, tests = self.load(LIST)
        with self.assertRaisesRegex(ToolError, r"has no t_c\. It has t_a, t_b"):
            sim.named(self.work / "sim.toml", tests, "t_c")

    def test_the_command_that_repeats_a_run(self):
        _, tests = self.load(LIST)
        self.assertEqual(sim.again(tests["t_a"], 7, sim.SIM_FILE), "python3 scripts/dv.py sim --test t_a --seed 7 --waves")
        self.assertIn("--file tests/reuse/sim.toml", sim.again(tests["t_a"], 7, ROOT / "tests/reuse/sim.toml"))
        self.assertTrue(sim.again(tests["t_a"], 7, sim.SIM_FILE, "two").endswith("--waves --build two"))
        self.assertNotIn("--build", sim.again(tests["t_a"], 7, sim.SIM_FILE, "one"))
        self.assertTrue(sim.again(tests["t_a"], 7, sim.SIM_FILE, timeout=9).endswith("--waves --timeout 9"))

    def test_a_test_on_another_build(self):
        builds, tests = self.load(LIST + '[[build]]\nname = "other"\ntop = "another_top"\n')
        path = self.work / "sim.toml"
        self.assertEqual([sim.chosen(path, builds, tests["t_a"], name).name for name in (None, "two")], ["one", "two"])
        with self.assertRaisesRegex(ToolError, "belongs to the top tb, and the build other has another_top"):
            sim.chosen(path, builds, tests["t_a"], "other")
        self.assertEqual([sim.default_out(tests["t_a"], 3, name).name for name in ("", "one", "two")], ["t_a-3", "t_a-3", "t_a-two-3"])

    def test_no_test_runs_on_a_build_that_has_to_fail(self):
        refused = LIST.replace('defines = ["WIDE=1"]', 'defines = ["WIDE=1"]\nfails = "WIDE is too much"')
        with self.assertRaisesRegex(ToolError, "test t_b: the build two has to fail"):
            self.load(refused)
        builds, _ = self.load(refused.replace('build = "two"', 'build = "one"'))
        with self.assertRaisesRegex(ToolError, "nothing runs on it"), sim.ready(builds["two"], False):
            pass

    def test_the_lists_of_this_repository(self):
        for path in (sim.SIM_FILE, ROOT / "tests/reuse/sim.toml"):
            if path.is_file():
                with self.subTest(path.name):
                    builds, tests = sim.load(path)
                    self.assertLessEqual({test.build for test in tests.values()}, set(builds))


class InputTest(Base):
    def test_declarations_are_checked_without_opening_unselected_files(self):
        _, tests = self.load(LIST + 'inputs = { image = "boot image.hex", exp = "data/out" }\n')
        self.assertEqual(tests["t_a"].inputs, ())
        self.assertEqual(tests["t_b"].inputs, (("exp", "data/out"), ("image", "boot image.hex")))
        for entry in ('"bad+arg" = "x"', 'image = 1', 'image = "/x"', 'image = "../x"', 'image = ""',
                      'image = "x", image = "y"', 'UVM_TESTNAME = "x"', 'UVM_NO_RELNOTES = "x"',
                      'DV_SYNC_RANDOM = "x"', 'DV_SYNC_SEED = "x"', 'PERF_FILE = "x"'):
            with self.subTest(entry=entry), self.assertRaises(ToolError):
                self.load(LIST + "inputs = { " + entry + " }\n")

    def test_input_paths_and_replay_are_checked_before_cleanup(self):
        build, test = self.load(LIST + 'inputs = { image = "ram.hex" }\n')
        out = self.work / "out"
        out.mkdir()
        original = out / "run.log"
        original.write_bytes(b"keep")
        image = self.work / "ram.hex"
        with mock.patch.object(sim, "ROOT", self.work), mock.patch.object(sim, "tools", side_effect=AssertionError("unexpected run")):
            with self.assertRaisesRegex(ToolError, "cannot read input"):
                sim.run(build["two"], test["t_b"], 1, out)
            for target in (self.work, ROOT / "README.md", original):
                image.symlink_to(target)
                with self.subTest(target=target), self.assertRaisesRegex(ToolError, "input image"):
                    sim.run(build["two"], test["t_b"], 1, out)
                image.unlink()
            image.write_bytes(b"original")
            manifest = sim.runtime_inputs(test["t_b"], out)
            self.assertEqual(manifest, {"image": {"path": "ram.hex", "sha256": hashlib.sha256(b"original").hexdigest()}})
            fingerprint = sim.input_digest(manifest)
            image.write_bytes(b"replacement")
            for name in ("t_a", "t_b"):
                with self.assertRaisesRegex(ToolError, "runtime inputs changed"):
                    sim.run(build["two"], test[name], 1, out, expect_inputs=fingerprint)
            self.assertEqual(original.read_bytes(), b"keep")

    def test_replay_command_includes_the_first_fingerprint(self):
        _, tests = self.load(LIST + 'inputs = { image = "ram.hex" }\n')
        failed = sim.Outcome(False, ["failed"], self.work, inputs_sha256="a" * 64)
        self.assertIn("--expect-inputs " + "a" * 64, sim.describe(tests["t_b"], 8, failed)[-1])


class RetryTest(Base):
    def test_printed_retry_keeps_options_and_first_files(self):
        config = self.work / "a list.toml"
        config.write_text(LIST, encoding="utf-8")
        (self.work / "tb/common").mkdir(parents=True)
        (self.work / "tb/common/clk_rst_if.sv").touch()
        for coverage in (False, True):
            for custom in (False, True):
                with self.subTest(coverage=coverage, custom=custom):
                    first = self.work / "custom" if custom else self.work / "work/sim/t_a-two-kirima-sync-7"
                    args = ["sim", "--test", "t_a", "--seed", "7", "--file", str(config), "--timeout", "17",
                            "--build", "two", "--sync-random", "--uvm", "kirima"]
                    if custom:
                        args += ["--out", str(first)]
                    if coverage:
                        args.append("--cov")
                    calls = []

                    def run(build, test, seed, out, *, waves, **options):
                        out = self.work / out
                        calls.append((build, test, seed, options))
                        out.mkdir(parents=True, exist_ok=True)
                        (out / "run.log").write_text("retry" if waves else "first", encoding="utf-8")
                        if waves:
                            (out / sim.WAVES).touch()
                        return sim.Outcome(False, ["failed"], out, {"sync": 1})

                    with mock.patch.object(sim, "ROOT", self.work), mock.patch.object(sim, "run", side_effect=run), \
                            contextlib.chdir(self.work), contextlib.redirect_stdout(io.StringIO()) as log:
                        self.assertEqual(dv.main(args), 1)
                        retry = shlex.split(log.getvalue().split("again with waveforms: ")[1])
                        self.assertEqual(dv.main(retry[2:]), 1)
                        retry_out = self.work / retry[retry.index("--out") + 1]
                        self.assertNotEqual(sim.wave_out("t_a", 7), retry_out)
                    self.assertEqual(calls[0], calls[1])
                    self.assertEqual(calls[0][-1]["coverage"], coverage)
                    self.assertTrue((retry_out / sim.WAVES).is_file())
                    self.assertEqual((first / "run.log").read_text(encoding="utf-8"), "first")


class SynchronizerTest(Base):
    def test_seed_selection_and_limits(self):
        with mock.patch.object(sim.secrets, "randbits", return_value=123) as draw:
            self.assertEqual(sim.run_seed(None, False), 1)
            self.assertEqual(sim.run_seed(0, True), 0)
            self.assertEqual(sim.run_seed(2**64 - 1, True), 2**64 - 1)
            self.assertEqual(sim.run_seed(None, True), 123)
            draw.assert_called_once_with(32)
        for seed in (-1, 2**64):
            with self.assertRaisesRegex(ToolError, "unsigned 64-bit"):
                sim.run_seed(seed, True)
        self.assertEqual(sim.sync_arguments(0), ["+DV_SYNC_RANDOM", "+DV_SYNC_SEED=0"])

    def test_distinct_keys_same_depth_and_order_independence(self):
        a, b = "DV_SYNC id=tb.g[0].u seed=9 stages=2", "DV_SYNC id=ready seed=9 stages=2"
        for lines in ((a, b), (b, a)):
            self.assertEqual(sim.sync_depths("\n".join(("UVM_INFO", *lines)), 9), {"ready": 2, "tb.g[0].u": 2})
        with self.assertRaisesRegex(ToolError, "duplicate synchronizer ID"):
            sim.sync_depths(a + "\n" + a, 9)
        for line in (a.replace("stages=2", "stages=4"), a.replace("seed=9", "seed=8"), "DV_SYNC id="):
            with self.assertRaisesRegex(ToolError, "invalid synchronizer record"):
                sim.sync_depths(line, 9)

    def test_replay_and_missing_model(self):
        test = sim.Test("t_sync", "sync_bit", "uvm", "1us")
        out = sim.default_out(test, 42, uvm="kirima", sync_random=True)
        self.assertEqual(out.name, "t_sync-kirima-sync-42")
        outcome = sim.Outcome(False, ["failed"], out, {})
        lines = sim.describe(test, 42, outcome, ROOT / "tests/sims/sync.toml", uvm="kirima")
        self.assertIn("no dv_sync_bit", lines[1])
        self.assertIn("--seed 42 --waves --file tests/sims/sync.toml --uvm kirima --sync-random", lines[-1])


class NamesTest(Base):
    SOURCE = ("  ap_one: assert property (@(posedge clk) a);\n  ap_two: assert property (@(posedge clk) a\n    |-> b)\n"
              "    else $error(\"ap_two: b\");\n  cp_x: cover property (@(posedge clk) a);\n  am_y: assume property (@(posedge clk) a);\n  covergroup cg_z;\n")

    def test_the_labels_of_the_sources(self):
        (self.work / "inc").mkdir()
        (self.work / "a.sv").write_text(self.SOURCE, encoding="utf-8")
        (self.work / "inc/b.svh").write_text("covergroup cg_included;\n", encoding="utf-8")
        with mock.patch.object(sim, "ROOT", self.work):
            found = sim.labels([sim.Build("x", "tb", (), ("a.sv",), ("inc",), (), (), "tb")])
        self.assertEqual(found, sim.Labels(frozenset({"ap_one", "ap_two"}), frozenset({"cp_x"}), frozenset({"cg_z", "cg_included"})))

    def test_a_failed_assertion_is_found_with_and_without_a_message(self):
        (self.work / "a.sv").write_text(self.SOURCE, encoding="utf-8")
        for log, wanted in (("a.sv:1: error: Assertion failed [tb.u @ 5ps]", {"ap_one"}), ("a.sv:3: error: Assertion failed [tb.u @ 5ps]", {"ap_two"}),
                            ("a.sv:4: error: ap_two: b [tb.u @ 5ps]", {"ap_two"}), ("a.sv:5: error: Assertion failed [tb.u @ 5ps]", set()),
                            ("UVM_ERROR a.sv(3) @ 5: reporter [X] text", set()), ("a.sv:1: warning: ap_one: text", set())):
            with self.subTest(log), mock.patch.object(sim, "ROOT", self.work):
                self.assertEqual(sim.failed_assertions(f"first line\n{log}\nlast line\n"), wanted)


class BuildTest(Base):
    """`_compile` is replaced, so these tests see when a build is made, and not how."""

    def setUp(self):
        super().setUp()
        (self.work / "uvm/src").mkdir(parents=True)
        (self.work / "a.sv").write_text("module tb; endmodule\n", encoding="utf-8")
        self.build = sim.Build("x", "tb", (), ("a.sv",), (), (), (), "tb")
        self.made = []
        for name, value in (("ROOT", self.work), ("BUILDS", self.work / "builds"), ("tools", lambda mode: (Path("kirimasim"), self.work / "uvm")), ("_compile", self.compile)):
            patch = mock.patch.object(sim, name, value)
            patch.start()
            self.addCleanup(patch.stop)
        version = mock.patch.object(sim.toolchain, "kirimasim_version", lambda path: ("0.7.0", "abc"))
        version.start()
        self.addCleanup(version.stop)

    def compile(self, build, coverage, directory, wanted, kirimasim, uvm):
        self.made.append(directory.name)
        (directory / "build.json").write_text(json.dumps({"digest": wanted}), encoding="utf-8")

    def ready(self, coverage=False):
        with sim.ready(self.build, coverage) as (_, digest, made):
            return digest, made

    def test_a_build_is_made_once_and_again_after_a_change(self):
        first, made = self.ready()
        self.assertTrue(made)
        self.assertEqual(self.ready(), (first, False))
        (self.work / "a.sv").write_text("module tb; logic a; endmodule\n", encoding="utf-8")
        second, made = self.ready()
        self.assertTrue(made)
        self.assertNotEqual(first, second)
        self.ready(coverage=True)
        self.assertEqual(self.made, ["x", "x", "x-cov"])

    def test_recursive_inputs_cannot_include_the_build_cache(self):
        (self.work / "ref.cpp").touch()
        (self.work / "alias").symlink_to(self.work, target_is_directory=True)
        for field, name, kind in (("include", ".", "include"), ("include", "alias", "include"),
                                  ("dpi", "ref.cpp", "DPI source"), ("dpi", "alias/ref.cpp", "DPI source")):
            self.build = replace(self.build, include=(), dpi=())
            self.build = replace(self.build, **{field: (name,)})
            with self.subTest(name=name), mock.patch.object(sim, "_compile", side_effect=AssertionError("unexpected compile")), \
                    self.assertRaisesRegex(ToolError, f"{kind} directory .* overlaps"):
                self.ready()

    def test_headers_still_invalidate_the_build(self):
        self.build = replace(self.build, include=("rtl",), dpi=("dpi/ref.cpp",))
        for directory in ("rtl", "dpi"):
            (self.work / directory).mkdir()
        (self.work / "dpi/ref.cpp").touch()
        for header in ("rtl/map.svh", "dpi/map.h"):
            path = self.work / header
            path.touch()
            first, _ = self.ready()
            self.assertEqual(self.ready(), (first, False))
            path.write_text("// changed\n", encoding="utf-8")
            second, made = self.ready()
            self.assertTrue(made)
            self.assertNotEqual(first, second)
            self.assertEqual(self.ready(), (second, False))

    def test_continuously_changing_inputs_do_not_loop(self):
        with mock.patch.object(sim, "digest", side_effect=["first", "next"]), self.assertRaisesRegex(ToolError, "changed during compilation"):
            self.ready()
        self.assertEqual(self.made, ["x"])

    def test_uvm_modes_are_separate_even_with_the_same_sources(self):
        test = sim.Test("t_a", "x", "uvm", "1ms")
        digests = set()
        for mode in ("accellera", "kirima", "kirima-fix"):
            self.build = sim.with_uvm(self.build, mode)
            self.assertEqual("-DKIRIMA_UVM_FIX_ALL" in sim.arguments(self.build, Path("uvm")), mode == "kirima-fix")
            digest, made = self.ready()
            self.assertTrue(made)
            self.assertEqual(self.ready(), (digest, False))
            digests.add(digest)
            if mode != "accellera":
                self.assertIn(f"--uvm {mode}", sim.again(test, 42, sim.SIM_FILE, uvm=mode))
                self.assertEqual(sim.default_out(test, 42, uvm=mode).name, f"t_a-{mode}-42")
        self.assertEqual(len(digests), 3)
        self.assertEqual(self.made, ["x", "x-kirima", "x-kirima-fix"])
        with self.assertRaisesRegex(ToolError, "unknown UVM mode"):
            sim.with_uvm(self.build, "unknown")

    def test_a_new_simulator_rebuilds_the_saved_sir(self):
        old, _ = self.ready()
        with mock.patch.object(sim.toolchain, "kirimasim_version", return_value=("0.7.1", "def")):
            new, made = self.ready()
            self.assertTrue(made)
            self.assertNotEqual(new, old)
            self.assertEqual(self.ready(), (new, False))

    def test_a_build_that_was_cut_off_is_made_again(self):
        self.ready()
        (self.work / "builds/x/build.json").write_text("{", encoding="utf-8")
        self.assertTrue(self.ready()[1])


class CompileTest(Base):
    def test_compile_error_starts_with_the_source_location(self):
        def broken(command, **kwargs):
            kwargs["stderr"].write(b"note: compilation started\nrtl/a.sv:4:18: error: expected expression\n")
            return mock.Mock(returncode=2)

        with mock.patch.object(sim.subprocess, "run", side_effect=broken), self.assertRaises(ToolError) as caught:
            sim._compile(self.load(LIST)[0]["one"], False, self.work, "digest", Path("kirimasim"), Path("uvm"))
        self.assertIn("rtl/a.sv:4:18", str(caught.exception).splitlines()[0])
        self.assertIn("build.log", str(caught.exception))


class RefusalTest(Base):
    """A build that has to fail, with a simulator that writes what the test wants."""

    def refusal(self, code, stage, errors):
        def simulate(command, stdout, **_):
            stdout.write("\n".join(f"tb/a.sv:1: error: {text}" for text in errors).encode())
            result = next(word.partition("=")[2] for word in command if word.startswith("--result="))
            Path(result).write_text(json.dumps({"schema": "kirimasim.result/1", "stage": stage, "exit_code": code}), encoding="utf-8")
            return mock.Mock(returncode=code)
        build = sim.Build("two", "tb", (), (), (), (), (), "tb", "WIDE is too much")
        with mock.patch.object(sim, "tools", return_value=(Path("kirimasim"), Path("uvm"))), mock.patch.object(sim.subprocess, "run", side_effect=simulate):
            return sim.refusal(build, self.work / "out")

    def test_the_error_may_stand_behind_others(self):
        self.assertEqual(self.refusal(2, "elaboration", ["another one", "top: WIDE is too much [tb.u_dut]"]), [])

    def test_what_is_not_a_refusal(self):
        self.assertIn("the build did not fail", self.refusal(0, "simulation", []))
        self.assertEqual(self.refusal(2, "elaboration", ["another one"]), ["none of its 1 errors is 'WIDE is too much'"])
        self.assertEqual(self.refusal(1, "simulation", ["WIDE is too much"]), ["it ended in the stage simulation, and not in the elaboration"])


class JunitTest(Base):
    def test_a_pass_and_a_failure(self):
        case = ElementTree.parse(junit.write(self.work / "good", "one", "t_a seed 1", [])).getroot()
        self.assertEqual((case.get("failures"), case.find("testcase/failure")), ("0", None))
        case = ElementTree.parse(junit.write(self.work / "bad", "one", "t_a seed 1", ["first \x1b[31m<&", "second"])).getroot()
        self.assertEqual((case.get("failures"), case.find("testcase/failure").get("message")), ("1", "first ?[31m<&"))
        self.assertEqual(case.find("testcase/failure").text, "first ?[31m<&\nsecond")

    def test_several_cases(self):
        suite = ElementTree.parse(junit.write_cases(self.work / "two", "one", {"t_a": [], "t_b": ["late"]})).getroot()
        self.assertEqual((suite.get("tests"), suite.get("failures"), [case.get("name") for case in suite]), ("2", "1", ["t_a", "t_b"]))


class RunnerTest(Base):
    def test_coverage_cases_and_experiment(self):
        self.load(LIST)
        common = ("--file", self.work / "sim.toml", "--out", self.work / "out")
        manifest = self.work / "out/coverage-cases.json"
        experiment = self.work / "out/experiment.json"
        digests = {"one": "a" * 64, "two": "b" * 64}

        def simulate(build, test, seed, out, **kwargs):
            out.mkdir(exist_ok=True)
            tool = {"name": "kirimasim", "version": "1.0", "commit": "abc"}
            (out / "result.json").write_text(json.dumps({"tool": tool}), encoding="utf-8")
            good = test.name == "t_a"
            return sim.Outcome(good, [] if good else ["failure"], out, digest=digests[build.name])

        def fingerprint():
            return json.loads(experiment.read_text())["design_fingerprint"]

        with mock.patch.object(sim, "run", side_effect=simulate):
            self.assertEqual(self.run_it(*common, "--test", "t_a")[0], 0)
            self.assertEqual(json.loads(manifest.read_text()), {"schema": "kirimasim-regress.kirimasim-cases/1",
                "cases": [{"configuration": "one", "case": "t_a", "kind": "functional", "result": "pass", "run": "result.json"}]})
            self.assertEqual(json.loads(experiment.read_text()), {"schema": "kirimasim-regress.experiment/1", "simulator": "kirimasim",
                "simulator_version": "1.0 (abc)", "design_fingerprint": digests["one"]})
            self.assertEqual(self.run_it(*common, "--test", "t_a", "t_b")[0], 1)
            cases = json.loads(manifest.read_text())["cases"]
            self.assertEqual([(row["configuration"], row["result"], row["run"]) for row in cases],
                             [("one", "pass", "t_a/result.json"), ("two", "fail", "t_b/result.json")])
            both = fingerprint()
            self.assertNotIn(both, digests.values())
            self.run_it(*common, "--test", "t_b", "t_a")
            self.assertEqual(fingerprint(), both)
            digests["two"] = "c" * 64
            self.run_it(*common, "--test", "t_a", "t_b", "--no-cov")
            self.assertFalse(manifest.exists())
            self.assertNotEqual(fingerprint(), both)

    def test_wave_job_checks_run_or_timeout_manifest_per_test(self):
        config = self.work / "sim.toml"
        config.write_text(LIST + 'inputs = { image = "data.hex" }\n', encoding="utf-8")
        first = self.work / "attempt-1/out/t_b"
        first.mkdir(parents=True)
        retry = self.work / "attempt-2/out"
        original = {"image": {"path": "data.hex", "sha256": "b" * 64}}
        fingerprint = sim.input_digest(original)
        args = ("--test", "t_a", "t_b", "--waves", "--file", config, "--out", retry)
        with mock.patch.dict(os.environ, {"KIRIMASIM_REGRESS_JOB": "wave"}), \
                mock.patch.object(sim, "run", return_value=sim.Outcome(True, [], retry)) as run:
            code, text = self.run_it(*args)
            self.assertEqual(code, 4)
            self.assertIn("cannot verify", text)
            (first / "inputs.json").write_text(json.dumps(original), encoding="utf-8")
            self.assertEqual(self.run_it(*args)[0], 0)
            self.assertEqual(run.call_args.kwargs["expect_inputs"], fingerprint)
            record = {"test": "t_b", "inputs": original, "inputs_sha256": fingerprint}
            (first / "run.json").write_text(json.dumps(record), encoding="utf-8")
            (first / "inputs.json").unlink()
            self.assertEqual(self.run_it(*args)[0], 0)
            self.assertEqual(run.call_args.kwargs["expect_inputs"], fingerprint)
            record["inputs_sha256"] = "a" * 64
            (first / "run.json").write_text(json.dumps(record), encoding="utf-8")
            self.assertIn("inconsistent", self.run_it(*args)[1])

    def run_it(self, *arguments):
        sys.path.insert(0, str(ROOT / "regress/runners"))
        self.addCleanup(sys.path.remove, str(ROOT / "regress/runners"))
        with mock.patch.dict(sys.modules):
            # The runner has the name of the module that it uses, so it is loaded under another one
            import importlib.util
            spec = importlib.util.spec_from_file_location("sim_runner", ROOT / "regress/runners/sim.py")
            runner = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(runner)
            with contextlib.redirect_stdout(io.StringIO()) as said, contextlib.redirect_stderr(said):
                return runner.main([*map(str, arguments)]), said.getvalue()

    def test_regression_uses_the_job_limit_unless_given_a_simulator_limit(self):
        (self.work / "sim.toml").write_text(LIST, encoding="utf-8")
        common = ("--file", self.work / "sim.toml", "--test", "t_b", "--out", self.work / "out")
        for job, args, expected in (("", (), 600), ("job1", (), None), ("job1", ("--timeout", 90), 90)):
            with mock.patch.dict(os.environ, {"KIRIMASIM_REGRESS_JOB": job}):
                with mock.patch.object(sim, "run", return_value=sim.Outcome(True, [], self.work / "out")) as run:
                    self.assertEqual(self.run_it(*common, *args)[0], 0)
                    self.assertEqual(run.call_args.kwargs["timeout"], expected)

    def test_regression_passes_the_library_and_sync_seed_on_a_wave_rerun(self):
        with mock.patch.dict(os.environ, {"DV_UVM": "kirima-fix", "DV_SYNC_RANDOM": "1"}), \
                mock.patch.object(sim, "run", return_value=sim.Outcome(True, [], self.work, {"a": 2})) as run:
            code, _ = self.run_it("--file", ROOT / "tests/sims/sync.toml", "--test", "t_sync", "--out", self.work, "--seed", "0", "--waves")
        self.assertEqual(code, 0)
        self.assertEqual((run.call_args.args[0].uvm, run.call_args.args[2]), ("kirima-fix", 0))
        self.assertTrue(run.call_args.kwargs["waves"] and run.call_args.kwargs["sync_random"])

    def test_blank_seed_column_replays_from_the_master(self):
        (self.work / "sim.toml").write_text(LIST, encoding="utf-8")
        def chosen(master, *args):
            env = {"KIRIMASIM_REGRESS_JOB": "another" if args else "first", "DV_SYNC_RANDOM": "1", "DV_SYNC_MASTER_SEED": master}
            with mock.patch.dict(os.environ, env), mock.patch.object(sim, "run", return_value=sim.Outcome(True, [], self.work, {"a": 2})) as run:
                code, _ = self.run_it("--file", self.work / "sim.toml", "--test", "t_a", "t_b", "--out", self.work, *args)
                self.assertEqual(code, 0)
                return [call.args[2] for call in run.call_args_list]
        first = chosen("0")
        self.assertNotEqual(first[0], first[1])
        self.assertEqual(first, chosen("0", "--waves"))
        self.assertNotEqual(first, chosen("1"))
        self.assertEqual(chosen("1", "--seed", "0"), [0, 0])

    def test_waveforms_are_written_when_they_are_asked_for(self):
        (self.work / "sim.toml").write_text(LIST, encoding="utf-8")
        for arguments in ((), ("--waves",)):
            with mock.patch.object(sim, "run", return_value=sim.Outcome(True, [], self.work / "out")) as run:
                self.assertEqual(self.run_it("--file", self.work / "sim.toml", "--test", "t_b", "--out", self.work / "out", *arguments)[0], 0)
            self.assertIs(run.call_args.kwargs["waves"], bool(arguments))

    def test_every_runner_takes_what_the_defaults_of_the_item_table_give(self):
        """A failed job of any runner can run again with wave_arg, and a runner that refuses it would fail for that alone."""
        given = [value for field, value in items.DEFAULTS if field in ("out_arg", "wave_arg")]
        self.assertEqual(given, ["--out", "--waves"])
        for path in sorted((ROOT / "regress/runners").glob("*.py")):
            said = subprocess.run([sys.executable, str(path), "--help"], capture_output=True, text=True).stdout
            for option in given:
                with self.subTest(path.name, option=option):
                    self.assertRegex(said, re.escape(option) + r"\b")

    def test_exit_codes_and_the_result(self):
        (self.work / "sim.toml").write_text(LIST, encoding="utf-8")
        common = ("--file", self.work / "sim.toml", "--out", self.work / "out", "--seed", 3)
        for reasons, wanted in (([], 0), (["a reason"], 1)):
            with mock.patch.object(sim, "run", return_value=sim.Outcome(not reasons, reasons, self.work / "out")) as run:
                code, said = self.run_it("--test", "t_b", *common)
            self.assertEqual((code, run.call_args.args[2], run.call_args.kwargs["coverage"]), (wanted, 3, True))
            self.assertIn("pass  t_b  seed 3" if not reasons else "a reason", said)
            self.assertEqual(ElementTree.parse(self.work / "out/junit.xml").getroot().get("failures"), str(wanted))
        self.assertEqual(self.run_it("--test", "t_c", *common)[0], 4)
        # Several tests: each has a directory of its own, and one failure is enough
        outcomes = [sim.Outcome(True, [], self.work / "out/t_a"), sim.Outcome(False, ["a reason"], self.work / "out/t_b")]
        with mock.patch.object(sim, "run", side_effect=outcomes) as run:
            code, said = self.run_it("--test", "t_a", "t_b", "--build", "two", *common)
        self.assertEqual((code, [call.args[0].name for call in run.call_args_list], [call.args[3].name for call in run.call_args_list]), (1, ["two", "two"], ["t_a", "t_b"]))
        self.assertIn("pass  t_a  two  seed 3", said)
        self.assertEqual(ElementTree.parse(self.work / "out/junit.xml").getroot().get("failures"), "1")
        with mock.patch.object(sim, "run", side_effect=sim.NotRun("kirimasim is not found")):
            self.assertEqual(self.run_it("--test", "t_a", *common)[0], 3)

    def test_setup_errors_reach_junit(self):
        self.load(LIST)
        for error, code in ((sim.NotRun("the UVM release is not here"), 3),
                            (ToolError("rtl/a.sv:4:18: error: expected <expression>\nmore details"), 4)):
            with self.subTest(error=error), mock.patch.object(sim, "run", side_effect=error):
                status, text = self.run_it("--test", "t_a", "--file", self.work / "sim.toml", "--out", self.work)
                self.assertEqual(status, code)
                self.assertIn(str(error), text)
                suite = ElementTree.parse(self.work / "junit.xml").getroot()
                self.assertEqual([suite.get(key) for key in ("tests", "failures", "errors")], ["1", "0", "1"])
                self.assertIsNone(suite.find("testcase/failure"))
                issue = suite.find("testcase/error")
                self.assertEqual(issue.get("message"), str(error).splitlines()[0])
                self.assertEqual(issue.text, str(error))

    def test_setup_error_keeps_an_earlier_result(self):
        self.load(LIST)
        outcomes = [sim.Outcome(False, ["wrong value"], self.work / "t_a"), ToolError("bad input")]
        with mock.patch.object(sim, "run", side_effect=outcomes):
            code, _ = self.run_it("--test", "t_a", "t_b", "--file", self.work / "sim.toml", "--out", self.work)
        self.assertEqual(code, 4)
        suite = ElementTree.parse(self.work / "junit.xml").getroot()
        self.assertEqual([suite.get(key) for key in ("tests", "failures", "errors")], ["2", "1", "1"])
        self.assertEqual(suite.find("testcase/failure").get("message"), "wrong value")
        self.assertEqual(suite.find("testcase/error").get("message"), "bad input")


if __name__ == "__main__":
    unittest.main()
