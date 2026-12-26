"""Tests for scripts/ui_test_plan.py and for how build.yml uses its plan: a small repository with an
app, UI tests and their lists, and a stand-in for gh that serves earlier runs and their results.
Nothing reaches GitHub.

    python3 -I scripts/test_ui_test_plan.py
"""

import base64
import contextlib
import datetime
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
import zipfile

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import ui_test_plan  # noqa: E402

NOW = datetime.datetime(2026, 12, 25, 12, tzinfo=datetime.timezone.utc)
REPO = "Photivra/nope-camera"
WORKFLOW = """name: build
# A comment.
env:
  DEVELOPER_DIR: /Applications/Xcode_27.2.app

jobs:
  scope:
    runs-on: ubuntu-latest
  ui-build:
    runs-on: xcode-27
    # A comment.
    steps:
      - run: xcodebuild build-for-testing
  ui-tests-shard:
    timeout-minutes: 150
  ui-build-watch:
    runs-on: xcode-27
"""
RULES = """none docs/*
none scripts/ui-test-shards.txt
full App/NopeAppUITests/Support.swift
tests App/NopeUI/Level* Level*
tests App/NopeWatch/* @watch
tests App/NopeAppUITests/* @self
tests App/NopeWatchUITests/* @watch
full *
"""
SHARDS = """# <iPhone shard> <iPad shard> Class/test <seconds> <seconds>
1 1 SmokeUITests/testLaunch 10 10
1 1 LevelUITests/testLevel 4000 100
1 - LevelUITests/testOnPhone 4000 -
1 1 OtherUITests/testOther 30 30
"""
IPHONE = {"SmokeUITests/testLaunch", "LevelUITests/testLevel", "LevelUITests/testOnPhone", "OtherUITests/testOther"}
IPAD = IPHONE - {"LevelUITests/testOnPhone"}
WATCH = {"WatchUITests/testOne", "WatchUITests/testTwo"}


def suite(name, *tests):
    return f"final class {name}: XCTestCase {{\n" + "".join(f"    func {test}() {{}}\n" for test in tests) + "}\n"


class Case(unittest.TestCase):
    def setUp(self):
        self.work = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.work)
        self.root = os.path.join(self.work, "repo")
        os.makedirs(self.root)
        for path, text in {
            ".github/workflows/build.yml": WORKFLOW,
            "docs/a.md": "one\n",
            "scripts/affected-tests-rules.txt": RULES,
            "scripts/ui-test-shards.txt": SHARDS,
            "scripts/ui-smoke-tests.txt": "# smoke\nSmokeUITests/testLaunch\n",
            "scripts/watch-ui-test-shards.txt": "1 WatchUITests/testOne 5\n1 WatchUITests/testTwo 5\n",
            "App/NopeUI/LevelView.swift": "one\n",
            "App/NopeUI/Camera.swift": "one\n",
            "App/NopeWatch/Row.swift": "one\n",
            "App/NopeAppUITests/Support.swift": "func shared() {}\n",
            "App/NopeAppUITests/SmokeUITests.swift": suite("SmokeUITests", "testLaunch"),
            "App/NopeAppUITests/LevelUITests.swift": suite("LevelUITests", "testLevel", "testOnPhone"),
            "App/NopeAppUITests/OtherUITests.swift": suite("OtherUITests", "testOther"),
            "App/NopeWatchUITests/WatchUITests.swift": suite("WatchUITests", "testOne", "testTwo"),
        }.items():
            self.write(path, text)
        for script in ("ui-content-key.sh", "check-owner-mac-proof.sh"):
            shutil.copy(os.path.join(HERE, script), os.path.join(self.root, "scripts"))
        self.git("init", "-q")
        self.base = self.commit()
        # The stand-in for gh: it prints the file named after the call, and fails without one.
        self.api = os.path.join(self.work, "api")
        os.makedirs(self.api)
        self.gh = os.path.join(self.work, "gh")
        with open(self.gh, "w", encoding="utf-8") as handle:
            handle.write('#!/bin/sh\n[ "$2" != -H ] || shift 2\nname=$(printf %s "$2" | tr "/?&=" "____")\nexec cat "$FAKE_API/$name"\n')
        os.chmod(self.gh, 0o755)
        self.runs, self.on_branch, self.next_id, self.read = [], [], 100, {}

    def write(self, path, text):
        full = os.path.join(self.root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w", encoding="utf-8") as handle:
            handle.write(text)

    def git(self, *args):
        return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "core.hooksPath=/dev/null",
                               "-C", self.root, *args], check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, **files):
        for path, text in files.items():
            self.write(path, text)
        self.git("add", "-A")
        self.git("commit", "-q", "--allow-empty", "-m", "change")
        return self.git("rev-parse", "HEAD")

    def change(self, *paths):
        for path in paths:
            with open(os.path.join(self.root, path), "a", encoding="utf-8") as handle:
                handle.write("// changed\n")
        return self.commit()

    def serve(self, path, content):
        name = re.sub(r"[/?&=]", "_", path)
        with open(os.path.join(self.api, name), "wb") as handle:
            handle.write(content if isinstance(content, bytes) else json.dumps(content).encode())

    def artifact(self, run, name, members, created="2026-12-25T00:00:00Z", expired=False, fork=False):
        self.next_id += 1
        packed = io.BytesIO()
        with zipfile.ZipFile(packed, "w") as archive:
            for member, text in members.items():
                archive.writestr(member, text)
        self.serve(f"repos/{REPO}/actions/artifacts/{self.next_id}/zip", packed.getvalue())
        return {"id": self.next_id, "name": name, "expired": expired, "created_at": created,
                "workflow_run": {"id": run, "repository_id": 1, "head_repository_id": 2 if fork else 1}}

    def row(self, test, result, device="iPhone 18 Pro", job="ui-tests 1/9", attempt=1, mode="once"):
        return {"test": test, "result": result, "device": device, "job": job, "run_attempt": str(attempt), "mode": mode}

    def rows(self, result="passed", iphone=IPHONE, ipad=IPAD, watch=WATCH):
        return ([self.row(test, result) for test in sorted(iphone)]
                + [self.row(test, result, "iPad Air 11-inch (M4)", "ui-tests-ipad 1/7") for test in sorted(ipad)]
                + [self.row(test, result, "Apple Watch Series 12 (46mm)", "ui-tests-watch") for test in sorted(watch)])

    def inputs(self):
        """ui_test_plan.inputs, read once per commit: it takes a few dozen git calls."""
        head = self.git("rev-parse", "HEAD")
        if head not in self.read:
            self.read[head] = ui_test_plan.inputs(self.root)
        return self.read[head]

    def run_with(self, *results, inputs=None, path=".github/workflows/build.yml", event="push", **artifact):
        """Records a run of the checked-out commit; each of `results` is one results artifact's rows."""
        run = len(self.runs) + 1
        self.on_branch.append({"id": run, "head_sha": self.git("rev-parse", "HEAD")})
        found = inputs if inputs is not None else [json.dumps(self.inputs())]
        key = self.inputs()["app"][:16]
        members = {f"{number}.json": text for number, text in enumerate(found)}
        self.runs.append((key, self.artifact(run, f"ui-tests-inputs-{key}", {**members, "note.txt": "x"}, **artifact)))
        self.serve(f"repos/{REPO}/actions/runs/{run}", {"path": path, "event": event})
        listed = [self.artifact(run, f"test-results-ui-tests-{number}",
                                {"ui-tests-results.jsonl": "\n".join(map(json.dumps, rows)) + "\n\n"})
                  for number, rows in enumerate(results, 1)] + [self.artifact(run, "ui-tests-build", {"a.jsonl": "not json"})]
        self.serve(f"repos/{REPO}/actions/runs/{run}/artifacts?per_page=100&page=1", {"total_count": len(listed), "artifacts": listed})
        return run, listed

    def plan(self, draft=False, event="pull_request", full="false", serve=True, base=None):
        """The outputs and the summary of a plan for the checked-out commit."""
        if serve:
            for key in {self.inputs()["app"][:16], *(each for each, _ in self.runs)}:
                listed = [artifact for each, artifact in self.runs if each == key]
                self.serve(f"repos/{REPO}/actions/artifacts?name=ui-tests-inputs-{key}&per_page=100&page=1",
                           {"total_count": len(listed), "artifacts": listed})
            self.serve(f"repos/{REPO}/actions/workflows/build.yml/runs?branch=release%2F1&event=pull_request&per_page=100",
                       {"workflow_runs": self.on_branch})
        head = os.path.join(self.work, "inputs.json")
        with open(head, "w", encoding="utf-8") as handle:
            json.dump(self.inputs(), handle)
        summary = os.path.join(self.work, "summary")
        with open(summary, "w", encoding="utf-8"):
            pass
        environment = {"NOPE_CI_EVENT": event, "NOPE_CI_DRAFT": "true" if draft else "false", "NOPE_CI_FULL_LABEL": full,
                       "BASE_SHA": base or self.base, "NOPE_HEAD_SHA": self.git("rev-parse", "HEAD"), "NOPE_CI_HEAD_REF": "release/1",
                       "GITHUB_REPOSITORY": REPO, "NOPE_GH": self.gh, "FAKE_API": self.api, "GITHUB_STEP_SUMMARY": summary}
        printed = io.StringIO()
        with unittest.mock.patch.dict(os.environ, environment), contextlib.redirect_stdout(printed):
            self.assertEqual(ui_test_plan.main(["plan", head, "--root", self.root], NOW), 0)
        out = dict(line.split("=", 1) for line in printed.getvalue().splitlines())
        with open(summary, encoding="utf-8") as handle:
            self.summary = handle.read()
        return out

    def ran(self, out):
        """{device: tests} the plan's jobs run."""
        found = {}
        for job in json.loads(out["plan_matrix"])["include"]:
            found.setdefault(job["device"], set()).update(each.split("/", 1)[1] for each in job["ids"].split(","))
        return found

    def assertFull(self, out, why):
        self.assertEqual(out, {"planned": "false"})
        self.assertIn(why, self.summary)


class Inputs(Case):
    def test_the_key_covers_the_app_and_the_build_but_not_tests_comments_or_other_jobs(self):
        first = ui_test_plan.inputs(self.root)
        self.assertIn("App/NopeAppUITests/LevelUITests.swift", first["tests"])
        self.assertNotIn("App/NopeUI/LevelView.swift", first["tests"])
        self.change("App/NopeAppUITests/LevelUITests.swift", "docs/a.md")
        second = ui_test_plan.inputs(self.root)
        self.assertEqual(first["app"], second["app"])
        self.assertNotEqual(first["tests"], second["tests"])
        self.commit(**{".github/workflows/build.yml": WORKFLOW.replace("A comment", "Another").replace("150", "180")})
        self.assertEqual(ui_test_plan.inputs(self.root)["app"], first["app"])
        for old, new in (("27.2", "27.3"), ("build-for-testing", "build-for-testing -quiet")):
            self.commit(**{".github/workflows/build.yml": WORKFLOW.replace(old, new)})
            self.assertNotEqual(ui_test_plan.inputs(self.root)["app"], first["app"])
        self.commit(**{".github/workflows/build.yml": WORKFLOW})
        self.change("App/NopeUI/Camera.swift")
        self.assertNotEqual(ui_test_plan.inputs(self.root)["app"], first["app"])

    def test_a_workflow_without_a_part_is_refused(self):
        with self.assertRaisesRegex(ui_test_plan.NoPlan, "has no ui-build-watch"):
            ui_test_plan.workflow_parts(WORKFLOW.replace("ui-build-watch", "other"))

    def test_the_command_line(self):
        printed = io.StringIO()
        with contextlib.redirect_stdout(printed):
            self.assertEqual(ui_test_plan.main(["inputs", "--root", self.root]), 0)
        self.assertEqual(json.loads(printed.getvalue()), ui_test_plan.inputs(self.root))
        with contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(ui_test_plan.main([]), 2)
            self.assertEqual(ui_test_plan.main(["plan"]), 2)
        script = subprocess.run([sys.executable, "-I", ui_test_plan.__file__], capture_output=True, check=False)
        self.assertEqual(script.returncode, 2)


class Reuse(Case):
    def test_no_earlier_run_is_the_full_suite(self):
        self.assertFull(self.plan(), "no earlier run has a result")

    def test_a_full_pass_on_the_same_app_and_tests_leaves_nothing_to_run(self):
        self.run_with(self.rows())
        self.change("docs/a.md")
        out = self.plan(event="push")
        self.assertEqual((out["planned"], out["plan_run"], out["plan_watch"]), ("true", "false", "false"))
        self.assertEqual([out[f"plan_failed_{each}"] for each in ui_test_plan.KINDS], ["", "", ""])
        self.assertIn("4 of 4 UI tests are needed; 0 run now. 4 already passed on the same app and tests (runs 1).", out["plan_note_iphone"])
        self.assertIn(out["plan_note_watch"], self.summary)

    def test_an_app_change_runs_everything(self):
        self.run_with(self.rows())
        self.change("App/NopeUI/LevelView.swift")
        self.assertFull(self.plan(), "no earlier run has a result")

    def test_tests_without_a_result_run_and_long_ones_are_split(self):
        self.run_with(self.rows(iphone={"SmokeUITests/testLaunch"}, ipad=IPAD - {"OtherUITests/testOther"}, watch={"WatchUITests/testOne"}))
        out = self.plan()
        self.assertEqual(self.ran(out), {"iPhone 18 Pro": IPHONE - {"SmokeUITests/testLaunch"},
                                         "iPad Air 11-inch (M4)": {"OtherUITests/testOther"}})
        self.assertEqual([job["part"] for job in json.loads(out["plan_matrix"])["include"]], [1, 2, 1])
        self.assertEqual((out["plan_run"], out["plan_watch"]), ("true", "true"))
        self.assertIn("2 of 2 UI tests are needed; 2 run now.", out["plan_note_watch"])

    def test_a_test_that_was_cut_short_runs_and_one_skipped_by_its_condition_does_not(self):
        rows = [each for each in self.rows() if each["test"] != "OtherUITests/testOther" or "iPhone" not in each["device"]]
        rows += [self.row("OtherUITests/testOther", "interrupted")]
        for each in rows:
            if each["test"] == "SmokeUITests/testLaunch":
                each["result"] = "skipped"
        self.run_with(rows)
        self.assertEqual(self.ran(self.plan()), {"iPhone 18 Pro": {"OtherUITests/testOther"}})

    def test_a_test_cut_short_that_passed_in_the_same_attempt_counts(self):
        self.run_with([self.row("OtherUITests/testOther", "interrupted")] + self.rows())
        self.assertEqual(self.plan()["plan_run"], "false")

    def test_a_failure_is_not_cleared_by_a_pass_on_the_same_code(self):
        rows = [each for each in self.rows() if (each["test"], each["device"]) != ("OtherUITests/testOther", "iPhone 18 Pro")]
        self.run_with(rows + [self.row("OtherUITests/testOther", "failed")], [self.row("OtherUITests/testOther", "passed", attempt=2)])
        self.run_with(self.rows())
        out = self.plan()
        self.assertEqual((out["plan_failed_iphone"], out["plan_failed_ipad"], out["plan_run"]), ("1", "", "false"))
        self.assertIn("1 failed on the same app and tests and need a fix, not another run: OtherUITests/testOther (runs 1).",
                      out["plan_note_iphone"])

    def test_a_flaky_watch_test_fails_the_watch_check(self):
        self.run_with(self.rows(watch={"WatchUITests/testOne"}) + [self.row("WatchUITests/testTwo", "flaky", "Apple Watch Series 12 (46mm)")])
        out = self.plan()
        self.assertEqual((out["plan_failed_watch"], out["plan_watch"]), ("1", "false"))

    def test_only_failures_still_make_a_plan_and_a_long_list_is_cut(self):
        many = {f"ManyUITests/test{number}" for number in range(12)}
        self.commit(**{"App/NopeAppUITests/ManyUITests.swift": suite("ManyUITests", *(each.split("/")[1] for each in many)),
                       "scripts/ui-test-shards.txt": SHARDS + "".join(f"1 1 {each} 1 1\n" for each in many)})
        self.run_with([self.row(each, "failed") for each in many])
        out = self.plan()
        self.assertEqual((out["planned"], out["plan_failed_iphone"]), ("true", "12"))
        self.assertIn("and more (runs 1)", out["plan_note_iphone"])

    def fix(self, path, old, new):
        """Changes the code of a test source; a change of a comment alone is none."""
        with open(os.path.join(self.root, path), encoding="utf-8") as handle:
            text = handle.read()
        self.assertIn(old, text)
        return self.commit(**{path: text.replace(old, new, 1)})

    def test_a_fix_of_a_test_runs_that_test_again_and_keeps_the_rest(self):
        rows = [each for each in self.rows() if each["test"] != "LevelUITests/testLevel"]
        self.run_with(rows + [self.row("LevelUITests/testLevel", "failed")])
        self.fix("App/NopeAppUITests/LevelUITests.swift", "testLevel() {}", "testLevel() { tap() }")
        out = self.plan(event="push")
        self.assertEqual(self.ran(out), {"iPhone 18 Pro": {"LevelUITests/testLevel"}, "iPad Air 11-inch (M4)": {"LevelUITests/testLevel"}})
        self.assertEqual((out["plan_failed_iphone"], out["plan_watch"]), ("", "false"))
        # The fixed test's run and the first run together cover the next commit.
        self.run_with([self.row("LevelUITests/testLevel", "passed"), self.row("LevelUITests/testLevel", "passed", "iPad Air 11-inch (M4)")])
        self.change("docs/a.md")
        self.assertEqual(self.plan(event="push")["plan_run"], "false")

    def test_a_comment_does_not_fix_a_test(self):
        self.run_with([self.row("LevelUITests/testLevel", "failed")])
        self.change("App/NopeAppUITests/LevelUITests.swift")
        self.assertEqual(self.plan()["plan_failed_iphone"], "1")

    def test_a_watch_test_fix_runs_the_watch_tests(self):
        self.run_with(self.rows())
        self.fix("App/NopeWatchUITests/WatchUITests.swift", "testOne() {}", "testOne() { tap() }")
        out = self.plan()
        self.assertEqual((out["plan_run"], out["plan_watch"]), ("false", "true"))

    def with_a_shared_helper(self):
        """Two of the test files call shared(), and testOther failed on both devices."""
        self.fix("App/NopeAppUITests/LevelUITests.swift", "testLevel() {}", "testLevel() { shared() }")
        self.fix("App/NopeAppUITests/OtherUITests.swift", "testOther() {}", "testOther() { shared() }")
        other = {"OtherUITests/testOther"}
        self.run_with(self.rows(iphone=IPHONE - other, ipad=IPAD - other) + self.rows("failed", other, other, set()))
        self.fix("App/NopeAppUITests/Support.swift", "shared() {}", "shared() { tap() }")

    def test_a_fix_of_a_shared_helper_runs_the_failed_tests_of_a_ready_pull_request(self):
        self.with_a_shared_helper()
        out = self.plan()
        self.assertEqual(self.ran(out), {device: {"OtherUITests/testOther"} for device in ("iPhone 18 Pro", "iPad Air 11-inch (M4)")})
        self.assertEqual((out["plan_failed_iphone"], out["plan_watch"]), ("", "false"))
        self.assertIn("2 already passed on the same app and tests (runs 1). 1 already passed on the same app, before a helper "
                      "that several test files share changed (runs 1); they run again on main after the merge.", out["plan_note_iphone"])

    def test_main_a_draft_and_the_label_run_every_test_the_shared_helper_can_affect(self):
        self.with_a_shared_helper()
        both = {"OtherUITests/testOther", "LevelUITests/testLevel"}
        for choice in ({"event": "push"}, {"full": "true"}):
            out = self.plan(**choice)
            self.assertEqual(self.ran(out), {"iPhone 18 Pro": both, "iPad Air 11-inch (M4)": both})
            self.assertNotIn("run again on main", out["plan_note_iphone"])
        self.assertNotIn("run again on main", self.plan(draft=True)["plan_note_iphone"])

    def test_a_pass_before_a_later_failure_does_not_count_for_the_fixed_test(self):
        self.with_a_shared_helper()
        self.run_with(self.rows(iphone={"OtherUITests/testOther"}, ipad=set(), watch=set())
                      + self.rows("failed", {"LevelUITests/testLevel"}, set(), set()))
        self.fix("App/NopeAppUITests/Support.swift", "tap()", "tap(); tap()")
        # testLevel passed in run 1 and failed in run 2, testOther the other way round.
        self.assertEqual(self.ran(self.plan()), {"iPhone 18 Pro": {"LevelUITests/testLevel"},
                                                 "iPad Air 11-inch (M4)": {"OtherUITests/testOther"}})

    def test_a_failure_with_the_changed_helper_outweighs_an_earlier_pass(self):
        self.with_a_shared_helper()
        self.run_with(self.rows("failed", {"LevelUITests/testLevel"}, set(), set()))
        self.assertEqual(self.plan()["plan_failed_iphone"], "1")

    def test_a_change_outside_the_declarations_is_the_full_suite(self):
        self.run_with(self.rows())
        self.fix("App/NopeAppUITests/Support.swift", "func", "import Vision\nfunc")
        self.assertFull(self.plan(), "no earlier run has a result")

    def test_an_earlier_test_source_the_checkout_does_not_have_comes_from_github(self):
        self.with_a_shared_helper()
        path = "App/NopeAppUITests/Support.swift"
        blob = self.git("rev-parse", f"HEAD~1:{path}")
        os.remove(os.path.join(self.root, ".git/objects", blob[:2], blob[2:]))
        self.assertFull(self.plan(), "GitHub didn't answer")
        self.serve(f"repos/{REPO}/git/blobs/{blob}", {"content": base64.b64encode(b"func shared() {}\n").decode()})
        self.assertEqual(self.ran(self.plan())["iPhone 18 Pro"], {"OtherUITests/testOther"})

    def test_a_repeated_run_is_no_result(self):
        self.run_with([self.row(test, "passed", mode="repeat") for test in IPHONE])
        self.assertFull(self.plan(), "no earlier run has a result")

    def test_a_removed_test_is_not_needed(self):
        self.run_with(self.rows() + [self.row("GoneUITests/testGone", "failed")])
        self.assertEqual(self.plan()["plan_failed_iphone"], "")


class Records(Case):
    def test_runs_that_do_not_count(self):
        for name, options in {"a fork's": {"fork": True}, "an old run": {"created": "2026-12-18T11:59:59Z"},
                              "another workflow": {"path": ".github/workflows/other.yml"}, "another event": {"event": "workflow_dispatch"},
                              "another app with the same short key": {"inputs": [json.dumps({"app": "0" * 64, "tests": {}})]}}.items():
            with self.subTest(name):
                self.runs = []
                self.run_with(self.rows(), **options)
                self.assertFull(self.plan(), "no earlier run has a result")

    def test_a_run_within_the_days_and_a_path_with_its_branch_count(self):
        self.run_with(self.rows(), created="2026-12-18T12:00:00Z", path=".github/workflows/build.yml@refs/heads/main")
        self.assertEqual(self.plan()["plan_run"], "false")

    def test_what_cannot_be_read_is_the_full_suite(self):
        self.assertFull(self.plan(serve=False), "GitHub didn't answer")
        self.run_with(self.rows(), inputs=["{}", "{}"])
        self.assertFull(self.plan(), "has no single inputs file")
        self.runs = []
        self.run_with(self.rows(), inputs=["not json"])
        self.assertFull(self.plan(), "couldn't be read (JSONDecodeError)")

    def test_an_expired_or_missing_result_is_the_full_suite(self):
        run, listed = self.run_with(self.rows())
        listed[0]["expired"] = True
        self.serve(f"repos/{REPO}/actions/runs/{run}/artifacts?per_page=100&page=1", {"total_count": 2, "artifacts": listed})
        self.assertFull(self.plan(), "the artifact test-results-ui-tests-1 of run 1 has expired")
        listed[0].update(expired=False, id=9999)
        self.serve(f"repos/{REPO}/actions/runs/{run}/artifacts?per_page=100&page=1", {"total_count": 2, "artifacts": listed})
        self.assertFull(self.plan(), "GitHub didn't answer")

    def test_every_page_of_a_list_is_read(self):
        run, listed = self.run_with(self.rows(), [self.row("OtherUITests/testOther", "failed", job="other")])
        for page, part in enumerate((listed[:1], listed[1:]), 1):
            self.serve(f"repos/{REPO}/actions/runs/{run}/artifacts?per_page=100&page={page}", {"total_count": 3, "artifacts": part})
        self.assertEqual(self.plan()["plan_failed_iphone"], "1")

    def test_too_many_runs_is_the_full_suite(self):
        with unittest.mock.patch.object(ui_test_plan, "MAX_RUNS", 1):
            self.run_with(self.rows())
            self.assertEqual(self.plan()["planned"], "true")
            self.run_with(self.rows())
            self.assertFull(self.plan(), "more than 1 runs have the same app")


class Draft(Case):
    def test_a_draft_runs_the_smoke_tests_and_the_tests_it_affects(self):
        self.change("App/NopeUI/LevelView.swift")
        out = self.plan(draft=True)
        self.assertEqual(self.ran(out), {"iPhone 18 Pro": IPHONE - {"OtherUITests/testOther"},
                                         "iPad Air 11-inch (M4)": IPAD - {"OtherUITests/testOther"}})
        self.assertEqual(out["plan_watch"], "false")
        self.assertIn("A draft: only the smoke tests and the tests its changes can affect.", out["plan_note_iphone"])
        self.assertIn("The full suite runs when the pull request is ready for review.", out["plan_note_iphone"])

    def test_a_draft_that_can_affect_every_screen_runs_the_smoke_tests(self):
        self.change("App/NopeUI/Camera.swift")
        out = self.plan(draft=True)
        self.assertEqual(self.ran(out), {name: {"SmokeUITests/testLaunch"} for name in ("iPhone 18 Pro", "iPad Air 11-inch (M4)")})
        self.assertEqual(out["plan_watch"], "false")
        self.assertIn("because its changes can affect every screen", out["plan_note_ipad"])

    def test_a_drafts_changed_text_runs_the_tests_of_its_screen(self):
        rules = "texts *.xcstrings\n" + RULES
        texts = "App/NopeUIResources/Localizable.xcstrings"
        view = 'struct LevelView: View { var body: some View { Text("Hold it level") } }\n'
        self.base = self.commit(**{texts: json.dumps({"strings": {}}), "App/NopeUI/LevelView.swift": view,
                                   "scripts/affected-tests-rules.txt": rules})
        self.commit(**{texts: json.dumps({"strings": {"Hold it level": {}}})})
        out = self.plan(draft=True)
        self.assertIn("A draft: only the smoke tests and the tests its changes can affect.", out["plan_note_iphone"])
        self.assertIn("LevelUITests/testLevel", out["plan_matrix"])
        self.assertNotIn("OtherUITests", out["plan_matrix"])

    def test_a_draft_of_the_watch_app_runs_the_watch_tests(self):
        self.change("App/NopeWatch/Row.swift")
        self.assertEqual(self.plan(draft=True)["plan_watch"], "true")

    def test_a_draft_does_not_repeat_a_pass_and_the_ready_run_keeps_its_results(self):
        self.change("App/NopeUI/LevelView.swift")
        ran = IPHONE - {"OtherUITests/testOther"}
        self.run_with(self.rows(iphone=ran, ipad=IPAD - {"OtherUITests/testOther"}, watch=set()))
        self.assertEqual(self.plan(draft=True)["plan_run"], "false")
        out = self.plan()
        self.assertEqual(self.ran(out), {name: {"OtherUITests/testOther"} for name in ("iPhone 18 Pro", "iPad Air 11-inch (M4)")})
        self.assertEqual(out["plan_watch"], "true")
        self.assertNotIn("draft", out["plan_note_iphone"].lower())

    def test_a_draft_without_readable_results_still_runs_its_tests(self):
        self.change("App/NopeUI/LevelView.swift")
        self.assertEqual(self.plan(draft=True, serve=False)["plan_run"], "true")

    def test_the_label_and_a_push_are_not_a_draft(self):
        self.change("App/NopeUI/LevelView.swift")
        self.assertFull(self.plan(draft=True, full="true"), "no earlier run has a result")
        self.assertFull(self.plan(draft=True, event="push"), "no earlier run has a result")

    def test_a_draft_whose_changes_cannot_be_read_is_the_full_suite(self):
        self.assertFull(self.plan(draft=True, base="0" * 40), "couldn't be read (CalledProcessError)")


class AfterAFullRun(Case):
    """A change of the app after a finished full run of the same pull request."""

    SMOKE = {"SmokeUITests/testLaunch"}
    DEVICES = ("iPhone 18 Pro", "iPad Air 11-inch (M4)")

    def setUp(self):
        super().setUp()
        self.write("Config/Base.xcconfig", "MARKETING_VERSION = 1.3.0\nCURRENT_PROJECT_VERSION = 1\nOTHER = a\n")
        self.write("App/NopeApp/DebugTools/Tool.swift", "one\n")
        self.base = self.commit()
        self.commit(**{"App/NopeUI/Early.swift": "one\n"})

    def assertRan(self, out, iphone, ipad=None, watch="false"):
        found = self.ran(out)
        self.assertEqual({name: found.get(name, set()) for name in self.DEVICES},
                         dict(zip(self.DEVICES, (iphone, iphone if ipad is None else ipad))))
        self.assertEqual(out["plan_watch"], watch)

    def test_a_fix_of_one_screen_runs_the_smoke_tests_and_its_own(self):
        self.run_with(self.rows())
        sha = self.git("rev-parse", "HEAD")
        self.change("App/NopeUI/LevelView.swift", "docs/a.md")
        out = self.plan()
        self.assertRan(out, IPHONE - {"OtherUITests/testOther"}, IPAD - {"OtherUITests/testOther"})
        self.assertIn(f"A change after the full run on {sha[:8]} (runs 1): the smoke tests, the tests the change can affect and those "
                      "that hadn't passed there. The full suite runs on main after the merge.", out["plan_note_iphone"])
        self.assertIn("iPhone 18 Pro: 3 of 4 UI tests are needed; 3 run now.", out["plan_note_iphone"])

    def test_main_and_the_label_need_every_test(self):
        self.run_with(self.rows())
        self.change("App/NopeUI/LevelView.swift")
        for choice in ({"event": "push"}, {"full": "true"}):
            self.assertFull(self.plan(**choice), "no earlier run has a result")

    def test_main_after_the_merge_runs_what_the_reduced_run_left_out(self):
        self.run_with(self.rows())
        self.change("App/NopeUI/LevelView.swift")
        ran = IPHONE - {"OtherUITests/testOther"}
        self.run_with(self.rows(iphone=ran, ipad=ran & IPAD, watch=set()))
        self.assertEqual(self.plan()["plan_run"], "false")
        self.assertRan(self.plan(event="push"), {"OtherUITests/testOther"}, watch="true")

    def test_a_shared_source_file_is_left_to_the_smoke_and_the_watch_tests(self):
        self.run_with(self.rows())
        self.change("App/NopeUI/Camera.swift")
        self.assertRan(self.plan(), self.SMOKE, watch="true")

    def test_a_watch_change_runs_the_watch_tests(self):
        self.run_with(self.rows())
        self.change("App/NopeWatch/Row.swift")
        self.assertRan(self.plan(), self.SMOKE, watch="true")

    def test_a_new_build_number_runs_the_smoke_tests_and_another_setting_everything(self):
        self.run_with(self.rows())
        path = "Config/Base.xcconfig"
        self.commit(**{path: "MARKETING_VERSION = 1.3.0\nCURRENT_PROJECT_VERSION = 2\nOTHER = a\n"})
        self.assertRan(self.plan(), self.SMOKE)
        self.commit(**{path: "MARKETING_VERSION = 1.3.0\nCURRENT_PROJECT_VERSION = 2\nOTHER = b\n"})
        self.assertFull(self.plan(), "no earlier run has a result")

    def test_what_the_tests_run_on_and_other_shared_paths_need_everything(self):
        self.run_with(self.rows())
        start = self.git("rev-parse", "HEAD")
        for path in ("App/NopeApp/DebugTools/Tool.swift", "Package.swift", "App/Info.plist"):
            self.git("checkout", "-q", start)
            self.change(path)
            self.assertFull(self.plan(), "no earlier run has a result")

    def test_a_changed_text_runs_the_tests_of_its_screen_and_an_untraced_one_everything(self):
        rules, texts = "texts *.xcstrings\n" + RULES, "App/NopeUIResources/Localizable.xcstrings"
        view = 'struct LevelView: View { var body: some View { Text("Hold it level") } }\n'
        self.commit(**{texts: json.dumps({"strings": {}}), "App/NopeUI/LevelView.swift": view, "scripts/affected-tests-rules.txt": rules})
        self.run_with(self.rows())
        self.commit(**{texts: json.dumps({"strings": {"Hold it level": {}}})})
        self.assertRan(self.plan(), IPHONE - {"OtherUITests/testOther"}, IPAD - {"OtherUITests/testOther"})
        self.commit(**{texts: json.dumps({"strings": {"Nobody shows this": {}}})})
        self.assertFull(self.plan(), "no earlier run has a result")

    def test_a_test_that_failed_in_the_full_run_runs_again_with_the_fix(self):
        other = {"OtherUITests/testOther"}
        self.run_with(self.rows(iphone=IPHONE - other, ipad=IPAD - other) + self.rows("failed", other, other, set()))
        self.change("App/NopeUI/Camera.swift")
        self.assertRan(self.plan(), self.SMOKE | other, watch="true")

    def test_a_changed_test_runs_and_a_changed_helper_does_not_add_its_users(self):
        self.write("App/NopeAppUITests/LevelUITests.swift",
                   suite("LevelUITests", "testLevel", "testOnPhone").replace("testLevel() {}", "testLevel() { shared() }"))
        self.commit()
        self.run_with(self.rows())
        self.write("App/NopeAppUITests/Support.swift", "func shared() { tap() }\n")
        self.write("App/NopeAppUITests/OtherUITests.swift",
                   suite("OtherUITests", "testOther").replace("testOther() {}", "testOther() { tap() }"))
        self.change("App/NopeUI/Camera.swift")
        self.assertRan(self.plan(), self.SMOKE | {"OtherUITests/testOther"}, watch="true")

    def test_a_new_test_runs(self):
        self.run_with(self.rows())
        self.write("App/NopeAppUITests/NewUITests.swift", suite("NewUITests", "testNew"))
        self.write("scripts/ui-test-shards.txt", SHARDS + "1 1 NewUITests/testNew 10 10\n")
        self.change("App/NopeUI/Camera.swift")
        self.assertRan(self.plan(), self.SMOKE | {"NewUITests/testNew"}, watch="true")

    def test_a_failure_since_the_full_run_fails_the_check_until_it_is_fixed(self):
        self.write("App/NopeAppUITests/OtherUITests.swift",
                   suite("OtherUITests", "testOther").replace("testOther() {}", "testOther() { shared() }"))
        self.commit()
        self.run_with(self.rows())
        self.change("App/NopeUI/Camera.swift")
        other = {"OtherUITests/testOther"}
        self.run_with(self.rows(iphone=self.SMOKE, ipad=self.SMOKE) + self.rows("failed", other, set(), set()))
        out = self.plan()
        self.assertEqual((out["plan_failed_iphone"], out["plan_run"]), ("1", "false"))
        # Only the helper is fixed: the test passed with the old one before the app changed, and still runs.
        self.commit(**{"App/NopeAppUITests/Support.swift": "func shared() { tap() }\n"})
        self.assertRan(self.plan(), other, set())

    def test_a_run_that_did_not_finish_or_is_not_of_this_branch_is_no_full_run(self):
        other = {"OtherUITests/testOther"}
        self.run_with(self.rows(ipad=IPAD - other) + self.rows("incomplete", set(), other, set()))
        start = self.git("rev-parse", "HEAD")
        self.change("App/NopeUI/LevelView.swift")
        self.assertFull(self.plan(), "no earlier run has a result")
        # A second run of the same app gives the missing result.
        head = self.git("rev-parse", "HEAD")
        self.git("checkout", "-q", start)
        self.run_with(self.rows(iphone=set(), ipad=other, watch=set()))
        self.git("checkout", "-q", head)
        self.assertIn("(runs 1, 2)", self.plan()["plan_note_iphone"])
        self.on_branch = [{**run, "head_sha": "1" * 40} for run in self.on_branch]
        self.assertFull(self.plan(), "no earlier run has a result")

    def test_a_proof_from_the_owners_mac_is_a_full_run(self):
        sha = self.git("rev-parse", "HEAD")
        key = subprocess.run(["scripts/ui-content-key.sh", sha], cwd=self.root, check=True, capture_output=True, text=True).stdout.strip()
        self.serve(f"repos/{REPO}/contents/.github/owner-mac-proof-allowed.txt?ref={self.base}", b"maintainer\n")
        status = {"context": "ui-tests (owner Mac)", "state": "success", "creator": {"login": "maintainer"},
                  "description": f"All passed, key {key}", "created_at": "2026-12-25T00:00:00Z", "id": 1}
        self.serve(f"repos/{REPO}/commits/{sha}/statuses?per_page=100", [status])
        self.change("App/NopeUI/Camera.swift")
        self.change("App/NopeUI/LevelView.swift")
        out = self.plan()
        self.assertRan(out, IPHONE - {"OtherUITests/testOther"}, IPAD - {"OtherUITests/testOther"}, watch="true")
        self.assertIn(f"the full run on {sha[:8]} (on the owner's Mac)", out["plan_note_ipad"])
        self.serve(f"repos/{REPO}/commits/{sha}/statuses?per_page=100", [{**status, "state": "failure"}])
        self.assertFull(self.plan(), "no earlier run has a result")

    def test_the_newest_full_run_counts_and_a_smaller_run_after_it_does_not(self):
        self.run_with(self.rows())
        self.change("App/NopeUI/Camera.swift")
        self.run_with(self.rows())
        sha = self.git("rev-parse", "HEAD")
        self.change("App/NopeUI/Camera.swift")
        self.run_with(self.rows(iphone=self.SMOKE, ipad=self.SMOKE))
        self.change("App/NopeUI/Camera.swift")
        self.assertIn(f"the full run on {sha[:8]} (runs 2)", self.plan()["plan_note_iphone"])

    def test_without_a_list_of_the_branchs_runs_everything_runs(self):
        self.run_with(self.rows())
        self.change("App/NopeUI/LevelView.swift")
        with unittest.mock.patch.object(ui_test_plan, "full_run", side_effect=ui_test_plan.NoPlan("no answer")):
            self.assertFull(self.plan(), "no earlier run has a result")


class Workflow(unittest.TestCase):
    """How build.yml uses the plan, by evaluating its expressions."""

    @classmethod
    def setUpClass(cls):
        with open(os.path.join(HERE, "..", ui_test_plan.WORKFLOW), encoding="utf-8") as handle:
            cls.text = handle.read()

    def job(self, name):
        return re.search(rf"^  {name}:\n((?:(?:    .*|  *#.*)?\n)*)", self.text, re.M).group(1)

    def evaluate(self, expression, **values):
        """A GitHub expression of names, strings, ==, !=, !, && and ||; an unset name is ''."""
        names = {key.replace("__", "."): value for key, value in values.items()}
        code = re.sub(r"'[^']*'|[A-Za-z_][\w.-]*(?:\(\))?",
                      lambda m: m.group(0) if m.group(0)[0] == "'" else repr(names.get(m.group(0), "")), expression)
        code = re.sub(r"!(?!=)", " not ", code).replace("&&", " and ").replace("||", " or ")
        return eval(code, {"__builtins__": {}})  # The repository's own workflow file.

    def scope(self, **outputs):
        return {f"needs.scope.outputs.{name}": value for name, value in outputs.items()}

    def shards(self, name, **values):
        return self.evaluate(re.search(r"SHARDS: \$\{\{ (.*) \}\}", self.job(name)).group(1), **values)

    def test_the_checks_follow_the_plan(self):
        for check, kind, shard in (("ui-tests", "iphone", "ui-tests-shard"), ("ui-tests-ipad", "ipad", "ui-tests-ipad-shard")):
            built = {"needs.ui-build.result": "success", f"needs.{shard}.result": "skipped", "needs.ui-tests-planned.result": "skipped"}
            planned = {**built, **self.scope(planned="true", plan_run="false")}
            self.assertEqual(self.shards(check, **planned), "success")
            self.assertEqual(self.shards(check, **{**planned, "needs.ui-build.result": "failure"}), "failure")
            self.assertEqual(self.shards(check, **planned, **self.scope(**{f"plan_failed_{kind}": "2"})), "failure")
            for result in ("success", "failure", "cancelled", "skipped"):
                run = {**planned, **self.scope(plan_run="true"), "needs.ui-tests-planned.result": result}
                self.assertEqual(self.shards(check, **run), result)
                full = {**built, **self.scope(planned="false"), f"needs.{shard}.result": result}
                self.assertEqual(self.shards(check, **full), result)

    def test_the_watch_check_follows_the_plan(self):
        idle = {"needs.ui-tests-watch-run.result": "skipped", "needs.ui-tests-watch-again.result": "skipped"}
        self.assertEqual(self.shards("ui-tests-watch", **idle, **self.scope(planned="true", plan_watch="false")), "success")
        self.assertEqual(self.shards("ui-tests-watch", **idle, **self.scope(planned="true", plan_watch="true")), "skipped")
        self.assertEqual(self.shards("ui-tests-watch", **idle, **self.scope(planned="false")), "skipped")
        self.assertEqual(self.shards("ui-tests-watch", **{**idle, "needs.ui-tests-watch-run.result": "success"},
                                     **self.scope(planned="true", plan_watch="true", plan_failed_watch="1")), "failure")

    def runs(self, name, **outputs):
        values = {**{f"needs.{job}.result": "success" for job in ("c2pa-lib", "ui-build", "ui-build-watch")}, "cancelled()": "",
                  "needs.ui-tests-watch-run.result": "failure", **self.scope(app="true", **outputs)}
        return bool(self.evaluate(re.search(r"^    if: \$\{\{ (.*) \}\}$", self.job(name), re.M).group(1), **values))

    def test_the_jobs_follow_the_plan(self):
        for name in ("ui-tests-shard", "ui-tests-ipad-shard"):
            self.assertTrue(self.runs(name))
            self.assertTrue(self.runs(name, planned="false"))
            self.assertFalse(self.runs(name, planned="true"))
        self.assertTrue(self.runs("ui-tests-planned", planned="true", plan_run="true"))
        self.assertFalse(self.runs("ui-tests-planned", planned="true", plan_run="false"))
        self.assertFalse(self.runs("ui-tests-planned"))
        for name in ("ui-build-watch", "ui-tests-watch-run", "ui-tests-watch-again"):
            self.assertTrue(self.runs(name))
            self.assertTrue(self.runs(name, planned="true", plan_watch="true"))
            self.assertFalse(self.runs(name, planned="true", plan_watch="false"))

    def test_a_drafts_checks_have_names_of_their_own(self):
        self.assertIn("types: [opened, synchronize, reopened, ready_for_review]", self.text)
        for name in ("ui-tests", "ui-tests-ipad", "ui-tests-watch"):
            expression = re.search(r"^    name: \$\{\{ (.*) \}\}$", self.job(name), re.M).group(1)
            self.assertEqual(self.evaluate(expression, github__event__pull_request__draft=True), f"{name} (draft)")
            self.assertEqual(self.evaluate(expression, github__event__pull_request__draft=False), name)
            self.assertEqual(self.evaluate(expression), name)

    def test_the_scope_job_passes_every_output_on_and_records_the_inputs(self):
        scope = self.job("scope")
        for name in ("planned", "plan_run", "plan_matrix", "plan_watch", *(f"plan_{each}_{kind}" for each in ("failed", "note")
                                                                         for kind in ui_test_plan.KINDS)):
            self.assertIn(f"{name}: ${{{{ steps.plan.outputs.{name} }}}}", scope)
        self.assertIn("name: ${{ steps.inputs.outputs.name }}", scope)
        self.assertIn("name=ui-tests-inputs-", scope)

    def test_the_devices_are_the_shards_devices(self):
        for device in dict(ui_test_plan.hot_release.DEVICES).values():
            self.assertIn(f'"{device}" products', self.text)

    def test_this_repository_has_inputs(self):
        self.assertRegex(ui_test_plan.inputs(os.path.join(HERE, ".."))["app"], "^[0-9a-f]{64}$")


if __name__ == "__main__":
    unittest.main()
