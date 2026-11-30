#!/usr/bin/env python3
"""Stops the site's January 1 run when the site's sources on this commit differ from the live site
(issue #209).

    scripts/site_release_guard.py [--commit SHA | --tag vX.Y.Z]

The scheduled run publishes main with no one watching, so it may publish only what is already
live: the copyright years are the one thing it changes. The live site is the commit of the last
successful deployment to the github-pages environment, read from the GitHub API with the
workflow's token (GITHUB_TOKEN and GITHUB_REPOSITORY; the job needs `deployments: read`). If any
file the site is built from differs between that commit and HEAD, or no successful deployment is
found, this says so and exits 1; the maintainer then checks and runs the workflow by hand, which
doesn't run this guard. --commit or --tag compares with that commit instead of asking GitHub (for
tests and local checks). Python standard library and git only.
"""
import argparse
import json
import os
import pathlib
import subprocess
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
API = "https://api.github.com"
ENVIRONMENT = "github-pages"

# The files the site is built from: what scripts/build-site.py reads (and the check it runs
# with), the whole of site/ (content, templates, styles, assets and the pinned tools), and this
# guard. scripts/test_check_site.py copies the same list into its test trees.
BUILD_INPUTS = [
    "scripts/build-site.py", "scripts/site_checks.py", "scripts/site_release_guard.py",
    "site/site.json", "site/content", "site/templates", "site/styles", "site/assets",
    "docs/store/privacy-policy-draft.md", "docs/store/accessibility-label.md", "docs/store/README.md",
    "docs/design/tokens.md", "store/metadata/en-US", "store/accessibility-status.json",
    "Config/Base.xcconfig", "CHANGELOG.md", "README.md", "NOTICE",
    "Sources/NopeUI/AccessibilitySettingsView.swift",
]
GUARDED = ["site"] + [path for path in BUILD_INPUTS if not path.startswith("site/")]


class GuardError(Exception):
    """A reason the scheduled run mustn't publish; printed without a traceback."""


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)


def github_fetch(path):
    """GET a GitHub REST API path with the workflow's token; returns the parsed JSON."""
    token = os.environ.get("GITHUB_TOKEN")
    if not token:
        raise GuardError("GITHUB_TOKEN is not set, so the live site's commit can't be read")
    request = urllib.request.Request(f"{API}{path}", headers={
        "Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "site-release-guard",
    })
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return json.load(response)
    except OSError as error:
        raise GuardError(f"the GitHub API request for {path} failed: {error}") from error


def live_commit(repository, fetch):
    """The commit of the newest deployment to github-pages whose latest status is "success".

    A newer successful deployment marks the older ones "inactive", and a failed one never reaches
    "success", so the first one found, newest first, is the live site. None if there is none."""
    deployments = fetch(f"/repos/{repository}/deployments?environment={ENVIRONMENT}&per_page=100")
    for deployment in deployments:
        statuses = fetch(f"/repos/{repository}/deployments/{deployment['id']}/statuses?per_page=1")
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
        raise GuardError(f"the live site's commit {commit} isn't in this clone and couldn't be fetched")
    return found.stdout.strip()


def changed_sources(commit):
    """The site's source files that differ between `commit` and HEAD, sorted."""
    result = git("diff", "--name-only", resolve(commit), "HEAD", "--", *GUARDED)
    if result.returncode != 0:
        raise GuardError(f"git diff against {commit} failed: {result.stderr.strip()}")
    return sorted(filter(None, result.stdout.split("\n")))


def main(argv=None, fetch=github_fetch):
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--commit", help="compare with this commit instead of the live site's")
    group.add_argument("--tag", help="compare with this tag instead of the live site's commit")
    args = parser.parse_args(argv)
    try:
        base = args.commit or args.tag
        label = base
        if not base:
            repository = os.environ.get("GITHUB_REPOSITORY")
            if not repository:
                raise GuardError("GITHUB_REPOSITORY is not set, so the live site's commit can't be read")
            base = live_commit(repository, fetch)
            if not base:
                raise GuardError(f"no successful deployment to {ENVIRONMENT} was found, so there is no "
                                 "live site to compare with")
            label = f"the live site ({base[:7]})"
        changed = changed_sources(base)
    except GuardError as error:
        print(f"site release guard: {error}. Check main and run the site workflow by hand from main "
              "(docs/RELEASING.md, \"Each January 1\").", file=sys.stderr)
        return 1
    if changed:
        print(f"site release guard: the site's sources on this commit differ from {label}, so the "
              "scheduled run doesn't publish them. Check these files, then run the site workflow by "
              "hand from main (docs/RELEASING.md, \"Each January 1\"):", file=sys.stderr)
        for path in changed:
            print(f"  {path}", file=sys.stderr)
        return 1
    print(f"site release guard: the site's sources match {label}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
