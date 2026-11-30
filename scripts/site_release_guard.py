#!/usr/bin/env python3
"""Stops the site's January 1 run when the site's sources on this commit differ from the latest
release (issue #209).

    scripts/site_release_guard.py [--tag vX.Y.Z]

The scheduled run publishes main with no one watching, so it may publish only what the newest
release tag already published: the copyright years are the one thing it changes. If any file the
site is built from differs between that tag and HEAD, this prints the files and exits 1; the
maintainer then checks them and runs the workflow by hand, which doesn't run this guard.
Python standard library and git only.
"""
import argparse
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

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
RELEASE_TAG = re.compile(r"v([0-9]+)\.([0-9]+)\.([0-9]+)")


def git(*args):
    return subprocess.run(["git", *args], cwd=ROOT, capture_output=True, text=True)


def latest_release_tag():
    """The highest vMAJOR.MINOR.PATCH tag; pre-release tags never publish, so they don't count."""
    tags = [tag for tag in git("tag", "--list", "v*").stdout.split() if RELEASE_TAG.fullmatch(tag)]
    if not tags:
        return None
    return max(tags, key=lambda tag: tuple(int(part) for part in RELEASE_TAG.fullmatch(tag).groups()))


def changed_sources(tag):
    """The site's source files that differ between `tag` and HEAD, sorted."""
    result = git("diff", "--name-only", f"{tag}^{{commit}}", "HEAD", "--", *GUARDED)
    if result.returncode != 0:
        raise RuntimeError(f"git diff against {tag} failed: {result.stderr.strip()}")
    return sorted(filter(None, result.stdout.split("\n")))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--tag", help="the release to compare with (default: the newest vX.Y.Z tag)")
    args = parser.parse_args()
    tag = args.tag or latest_release_tag()
    if not tag:
        print("site release guard: no release tag (vX.Y.Z) to compare with. "
              "Check main and run the site workflow by hand.", file=sys.stderr)
        return 1
    try:
        changed = changed_sources(tag)
    except RuntimeError as error:
        print(f"site release guard: {error}", file=sys.stderr)
        return 1
    if changed:
        print(f"site release guard: the site's sources on this commit differ from {tag}, so the "
              "scheduled run doesn't publish them. Check these files, then run the site workflow by "
              "hand from main (docs/RELEASING.md, \"Each January 1\"):", file=sys.stderr)
        for path in changed:
            print(f"  {path}", file=sys.stderr)
        return 1
    print(f"site release guard: the site's sources match {tag}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
