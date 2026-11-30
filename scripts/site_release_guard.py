#!/usr/bin/env python3
"""Stops the site's January 1 run unless it would publish the live site with only its copyright
years changed (issue #209).

    scripts/site_release_guard.py [--commit REF] [--date YYYY-MM-DD]

The scheduled run publishes main with no one watching, so it may change nothing but the
copyright years. This builds the site twice with the same build date (today in UTC, or --date):
from HEAD, and from the live site's commit, the newest deployment to github-pages whose status is
"success", read from the GitHub API with the workflow's token (GITHUB_TOKEN and
GITHUB_REPOSITORY; the job needs `deployments: read`). The two builds must be identical except
for the copyright years ("© 2026", "© 2026–2027") and the commit each was built from. Any other
difference stops the run and lists the pages and files; so does a live site that can't be found
or built. The maintainer then checks and runs the workflow by hand, which doesn't run this guard.
--commit compares with that commit (a SHA, tag or branch) instead of asking GitHub. Needs git and
site/node_modules (the pinned Tailwind CLI), as scripts/build-site.py does.
"""
import argparse
import datetime
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
API = "https://api.github.com"
ENVIRONMENT = "github-pages"
RETRY_SECONDS = 10

# The files the site is built from: what scripts/build-site.py reads, the check it runs with,
# and this guard. scripts/test_check_site.py copies them into its test trees.
BUILD_INPUTS = [
    "scripts/build-site.py", "scripts/site_checks.py", "scripts/site_release_guard.py",
    "site/site.json", "site/content", "site/templates", "site/styles", "site/assets",
    "docs/store/privacy-policy-draft.md", "docs/store/accessibility-label.md", "docs/store/README.md",
    "docs/design/tokens.md", "store/metadata/en-US", "store/accessibility-status.json",
    "Config/Base.xcconfig", "CHANGELOG.md", "README.md", "NOTICE",
    "Sources/NopeUI/AccessibilitySettingsView.swift",
]

# Builds one checkout's site with its own scripts/build-site.py, as a publishing build, with the
# build date fixed, so both builds share one date whatever their build script's age.
BUILD_WITH_DATE = """
import datetime, importlib.util, pathlib, sys
spec = importlib.util.spec_from_file_location("build_site", "scripts/build-site.py")
build_site = importlib.util.module_from_spec(spec)
spec.loader.exec_module(build_site)
day = datetime.date.fromisoformat(sys.argv[2])
build_site.utc_today = lambda: day
try:
    build_site.build(pathlib.Path(sys.argv[1]), False)
except build_site.BuildError as error:
    sys.exit(f"build-site: {error}")
"""
TEXT_SUFFIXES = {".html", ".xml", ".txt", ".css", ".json", ".webmanifest", ".svg", ".js"}
COPYRIGHT_YEARS = re.compile("© [0-9]{4}(?:–[0-9]{4})?")


class GuardError(Exception):
    """A reason the scheduled run mustn't publish; printed without a traceback."""


def git(*args, cwd=ROOT):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)


# ---------------------------------------------------------------------------------------------
# The live site's commit


def transient(error):
    """A network failure or a server-side HTTP error (429, 5xx), worth one more try."""
    if isinstance(error, urllib.error.HTTPError):
        return error.code == 429 or error.code >= 500
    return isinstance(error, OSError)


def github_fetch(path, opener=urllib.request.urlopen, sleep=time.sleep):
    """GET a GitHub REST API path with the workflow's token; returns the parsed JSON. A
    transient error is tried once more after a short pause."""
    token = os.environ.get("GITHUB_TOKEN")
    if not token:
        raise GuardError("GITHUB_TOKEN is not set, so the live site's commit can't be read")
    request = urllib.request.Request(f"{API}{path}", headers={
        "Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "site-release-guard",
    })
    for attempt in (1, 2):
        try:
            with opener(request, timeout=30) as response:
                return json.load(response)
        except ValueError as error:
            raise GuardError(f"the GitHub API's answer for {path} isn't JSON ({error})") from error
        except OSError as error:
            if attempt == 1 and transient(error):
                sleep(RETRY_SECONDS)
                continue
            raise GuardError(f"the GitHub API request for {path} failed: {error}") from error


def live_commit(repository, fetch):
    """The commit of the newest deployment to github-pages whose latest status is "success".

    A newer successful deployment marks the older ones "inactive", and a failed one never reaches
    "success", so the first one found, newest first, is the live site. None if there is none."""
    deployments = fetch(f"/repos/{repository}/deployments?environment={ENVIRONMENT}&per_page=100")
    if not isinstance(deployments, list):
        raise GuardError("the GitHub API's list of deployments isn't a list")
    for deployment in deployments:
        if not isinstance(deployment, dict) or not isinstance(deployment.get("id"), int) \
                or not isinstance(deployment.get("sha"), str):
            raise GuardError("the GitHub API returned a deployment without an id and a commit")
        statuses = fetch(f"/repos/{repository}/deployments/{deployment['id']}/statuses?per_page=1")
        if not isinstance(statuses, list) or (statuses and not isinstance(statuses[0], dict)):
            raise GuardError(f"the GitHub API's statuses of deployment {deployment['id']} aren't a list")
        if statuses and statuses[0].get("state") == "success":
            return deployment["sha"]
    return None


def resolve(commit):
    """The full SHA of `commit`, fetched from origin if this clone doesn't have it (the live
    commit may be on a release branch deleted after its merge)."""
    found = git("rev-parse", "--verify", "--quiet", f"{commit}^{{commit}}")
    if found.returncode != 0:
        git("fetch", "--quiet", "--no-tags", "origin", commit)
        found = git("rev-parse", "--verify", "--quiet", f"{commit}^{{commit}}")
    if found.returncode != 0:
        raise GuardError(f"the commit {commit} isn't in this clone and couldn't be fetched from origin")
    return found.stdout.strip()


# ---------------------------------------------------------------------------------------------
# The two builds


def build(checkout, out, day, label):
    """Builds `checkout`'s site into `out` with its own build script, dated `day`."""
    result = subprocess.run([sys.executable, "-c", BUILD_WITH_DATE, str(out), day.isoformat()],
                            cwd=checkout, capture_output=True, text=True)
    if result.returncode != 0:
        lines = (result.stderr or result.stdout).strip().splitlines()
        raise GuardError(f"the site at {label} doesn't build: {lines[-1] if lines else 'no output'}")


def normalized(path, commits):
    """A built file's bytes, with the copyright years and the commit it was built from replaced
    by placeholders in text files."""
    data = path.read_bytes()
    if path.suffix not in TEXT_SUFFIXES:
        return data
    text = data.decode("utf-8")
    for sha in commits:
        text = text.replace(sha, "{commit}").replace(sha[:7], "{commit}")
    return COPYRIGHT_YEARS.sub("© {years}", text).encode("utf-8")


def differences(live_out, head_out, commits):
    """The built files that differ between the two builds, beyond the copyright years and the
    commit stamp: (path, what) pairs, sorted."""
    def files(out):
        return {str(p.relative_to(out)) for p in out.rglob("*") if p.is_file()}

    live_files, head_files = files(live_out), files(head_out)
    found = [(path, "only in main's build") for path in head_files - live_files]
    found += [(path, "only in the live site") for path in live_files - head_files]
    for path in live_files & head_files:
        if normalized(live_out / path, commits) != normalized(head_out / path, commits):
            found.append((path, "changed"))
    return sorted(found)


def compare(base, day):
    """Builds HEAD and `base` with the build date `day`; returns their differences."""
    live_sha = resolve(base)
    head_sha = git("rev-parse", "HEAD").stdout.strip()
    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        live = tmp / "live"
        added = git("worktree", "add", "--quiet", "--detach", str(live), live_sha)
        if added.returncode != 0:
            raise GuardError(f"couldn't check out {live_sha[:7]}: {added.stderr.strip()}")
        try:
            # The live checkout builds with this checkout's pinned tools.
            tools = live / "site/node_modules"
            if not os.path.lexists(tools):
                tools.symlink_to(ROOT / "site/node_modules")
            build(live, tmp / "live-out", day, f"the compared commit ({live_sha[:7]})")
            build(ROOT, tmp / "head-out", day, f"this commit ({head_sha[:7]})")
            return differences(tmp / "live-out", tmp / "head-out", [live_sha, head_sha])
        finally:
            git("worktree", "remove", "--force", str(live))


def main(argv=None, fetch=github_fetch):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--commit", help="compare with this commit, tag or branch instead of the live site's")
    parser.add_argument("--date", help="the build date, YYYY-MM-DD (default: today, UTC)")
    args = parser.parse_args(argv)
    try:
        day = (datetime.date.fromisoformat(args.date) if args.date
               else datetime.datetime.now(datetime.timezone.utc).date())
        base, label = args.commit, args.commit
        if not base:
            repository = os.environ.get("GITHUB_REPOSITORY")
            if not repository:
                raise GuardError("GITHUB_REPOSITORY is not set, so the live site's commit can't be read")
            base = live_commit(repository, fetch)
            if not base:
                raise GuardError(f"no successful deployment to {ENVIRONMENT} was found, so there is no "
                                 "live site to compare with")
            label = f"the live site ({base[:7]})"
        found = compare(base, day)
    except (GuardError, ValueError) as error:
        print(f"site release guard: {error}. Check main and run the site workflow by hand from main "
              "(docs/RELEASING.md, \"Each January 1\").", file=sys.stderr)
        return 1
    if found:
        print(f"site release guard: built on {day}, main's site differs from {label} in more than the "
              "copyright years, so the scheduled run doesn't publish it. Check these pages and files, "
              "then run the site workflow by hand from main (docs/RELEASING.md, \"Each January 1\"):",
              file=sys.stderr)
        for path, what in found:
            print(f"  {path} ({what})", file=sys.stderr)
        return 1
    print(f"site release guard: built on {day}, main's site matches {label} apart from the copyright years")
    return 0


if __name__ == "__main__":
    sys.exit(main())
