"""Tests for scripts/main_passed.py: a small repository with a main branch, and a stand-in for gh.
Nothing reaches GitHub.

    python3 -I scripts/test_main_passed.py
"""

import contextlib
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

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import main_passed  # noqa: E402


class MainPassed(unittest.TestCase):
    def setUp(self):
        self.work = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.work)
        self.root, self.api = os.path.join(self.work, "repo"), os.path.join(self.work, "api")
        os.makedirs(os.path.join(self.root, "scripts"))
        os.makedirs(self.api)
        shutil.copy(os.path.join(HERE, "ui-content-key.sh"), os.path.join(self.root, "scripts"))
        self.git("init", "-q")
        self.gh = os.path.join(self.work, "gh")
        with open(self.gh, "w", encoding="utf-8") as handle:
            handle.write('#!/bin/sh\nexec cat "$FAKE_API/$(printf %s "$2" | tr "/?&=" "____")"\n')
        os.chmod(self.gh, 0o755)
        self.app = self.commit("App/View.swift", "one\n")

    def git(self, *args):
        return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "core.hooksPath=/dev/null",
                               "-C", self.root, *args], check=True, capture_output=True, text=True).stdout.strip()

    def commit(self, path, text):
        """Commits the file to main; the commit has no run until one is served."""
        full = os.path.join(self.root, path)
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w", encoding="utf-8") as handle:
            handle.write(text)
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "change")
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")
        sha = self.git("rev-parse", "HEAD")
        self.serve(f"actions/workflows/build.yml/runs?branch=main&event=push&head_sha={sha}", {"workflow_runs": []})
        return sha

    def serve(self, path, content):
        name = re.sub(r"[/?&=]", "_", f"repos/Photivra/nope-camera/{path}")
        with open(os.path.join(self.api, name), "w", encoding="utf-8") as handle:
            json.dump(content, handle)

    def run_of(self, sha, run, total=None, **results):
        named = {"ui-build": "success", **{check: "success" for check in main_passed.CHECKS},
                 **{name.replace("_", "-"): result for name, result in results.items()}}
        jobs = [{"name": name, "status": "completed" if result else "in_progress", "conclusion": result}
                for name, result in named.items() if result != "missing"]
        self.serve(f"actions/workflows/build.yml/runs?branch=main&event=push&head_sha={sha}",
                   {"workflow_runs": [{"id": run - 1}, {"id": run}]})
        self.serve(f"actions/runs/{run}/jobs?per_page=100", {"total_count": total or len(jobs), "jobs": jobs})

    def ask(self, *args):
        out, error = io.StringIO(), io.StringIO()
        environment = {"NOPE_GH": self.gh, "FAKE_API": self.api, "GITHUB_REPOSITORY": ""}
        with unittest.mock.patch.dict(os.environ, environment), contextlib.redirect_stdout(out), contextlib.redirect_stderr(error):
            status = main_passed.main([*(args or ("HEAD",)), "--root", self.root])
        return status, out.getvalue() + error.getvalue()

    def assertRefused(self, why):
        status, said = self.ask()
        self.assertEqual(status, 1)
        self.assertIn("Don't submit this version: ", said)
        self.assertIn(why, said)

    def test_a_passed_run_of_the_commit(self):
        self.run_of(self.app, 7)
        self.assertEqual(self.ask(), (0, f"The full run on main passed for this app: run 7 of {self.app[:8]}.\n"))

    def test_a_later_document_change_rests_on_the_full_run_before_it(self):
        self.run_of(self.app, 7)
        later = self.commit("docs/a.md", "one\n")
        self.assertIn("run 7", self.ask()[1])
        # A light run is green and tested no app.
        self.run_of(later, 9, ui_build="skipped")
        self.assertIn("run 7", self.ask()[1])
        self.run_of(self.app, 7, ui_tests="failure")
        self.assertRefused("ui-tests: failure")

    def test_a_failed_running_or_missing_check(self):
        self.run_of(self.app, 7, ui_tests="failure", ui_tests_ipad=None, docs="missing")
        self.assertRefused(f"run 7 of {self.app[:8]} on main hasn't passed (ui-tests: failure, ui-tests-ipad: in_progress, docs: missing)")

    def test_another_app_does_not_count(self):
        self.run_of(self.app, 7)
        self.commit("App/View.swift", "two\n")
        self.assertRefused("none of main's newest 50 commits has a run of this app")
        # The earlier app is found by its commit.
        self.assertEqual(self.ask(self.app)[0], 0)

    def test_what_cannot_be_read(self):
        self.run_of(self.app, 7, total=200)
        self.assertRefused("more jobs than one page lists")
        self.serve("actions/runs/7/jobs?per_page=100", {})
        self.assertRefused("total_count")
        self.git("update-ref", "-d", "refs/remotes/origin/main")
        self.assertRefused("git rev-list --first-parent failed")

    def test_the_command_line(self):
        for args in ((), ("a", "b"), ("--help",)):
            with contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(main_passed.main(list(args)), 2)


if __name__ == "__main__":
    unittest.main()
