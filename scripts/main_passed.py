"""Says whether the full run on main passed for the app a release ships (docs/RELEASING.md, "Before
submitting"; docs/TESTING.md, "A fix of the app after the full run"). Run it before a version is
submitted to the App Store: a pull request can merge on fewer UI tests, and the run on main after the
merge is the one that runs them all.

    python3 -I scripts/main_passed.py <commit> [--root DIR]

It looks for the newest commits of origin/main with the same UI test inputs as <commit>
(scripts/ui-content-key.sh), so a later change of documents doesn't matter, and takes the first whose
build.yml run built the app. It exits 0 only when that run's CHECKS all passed. It exits 1 with the
reason when one failed, is still running or is missing, when no such run is found among the newest
MAX_COMMITS commits, and when GitHub or git can't be read. Fetch main first.

Environment: GITHUB_REPOSITORY (default Photivra/nope-camera), NOPE_GH (the gh command, default gh; the
tests use a stand-in).
"""

import json
import os
import subprocess
import sys

CHECKS = ("unit-tests", "ui-tests", "ui-tests-ipad", "ui-tests-watch", "docs")
# This job is skipped on a run that changed only documents, store text or the site, which tests no app.
BUILD = "ui-build"
MAX_COMMITS = 50


class NotPassed(Exception):
    """Why the release can't rest on main's run."""


def output(root, *command):
    """What the command prints."""
    try:
        return subprocess.run(command, cwd=root, check=True, capture_output=True, text=True).stdout.strip()
    except (OSError, subprocess.CalledProcessError) as error:
        raise NotPassed(f"{' '.join(command[:3])} failed") from error


def jobs(root, sha):
    """(run id, {job name: conclusion, or status while it has none}) of the commit's newest build.yml run on
    main, or None without a run."""
    repo, gh = os.environ.get("GITHUB_REPOSITORY") or "Photivra/nope-camera", os.environ.get("NOPE_GH") or "gh"
    runs = json.loads(output(root, gh, "api", f"repos/{repo}/actions/workflows/build.yml/runs?branch=main&event=push&head_sha={sha}"))
    if not runs["workflow_runs"]:
        return None
    run = max(each["id"] for each in runs["workflow_runs"])
    listed = json.loads(output(root, gh, "api", f"repos/{repo}/actions/runs/{run}/jobs?per_page=100"))
    if listed["total_count"] > len(listed["jobs"]):
        raise NotPassed(f"run {run} has more jobs than one page lists")
    return run, {job["name"]: job["conclusion"] or job["status"] for job in listed["jobs"]}


def passed(root, commit):
    """A sentence naming the run that passed, or raises NotPassed."""
    def key(sha):
        return output(root, "scripts/ui-content-key.sh", sha)

    wanted = key(commit)
    for sha in output(root, "git", "rev-list", "--first-parent", f"--max-count={MAX_COMMITS}", "origin/main").split():
        if key(sha) != wanted:
            continue
        found = jobs(root, sha)
        # A run that didn't build the app says nothing; an earlier commit with the same app has the full one.
        if found is None or found[1].get(BUILD, "skipped") == "skipped":
            continue
        run, results = found
        bad = [f"{check}: {results.get(check, 'missing')}" for check in CHECKS if results.get(check) != "success"]
        if bad:
            raise NotPassed(f"run {run} of {sha[:8]} on main hasn't passed ({', '.join(bad)})")
        return f"The full run on main passed for this app: run {run} of {sha[:8]}."
    raise NotPassed(f"none of main's newest {MAX_COMMITS} commits has a run of this app")


def main(argv):
    args, root = list(argv), "."
    if "--root" in args[:-1]:
        index = args.index("--root")
        root = args[index + 1]
        del args[index:index + 2]
    if len(args) != 1 or args[0].startswith("-"):
        print(__doc__, file=sys.stderr)
        return 2
    try:
        print(passed(root, args[0]))
    except (NotPassed, ValueError, KeyError) as error:
        print(f"Don't submit this version: {error}.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
