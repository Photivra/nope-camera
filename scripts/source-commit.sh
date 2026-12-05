#!/usr/bin/env bash
# Prints the two build settings that record the source commit a build is made from (issue #203;
# docs/RELEASING.md, "Check the archive"), one per line, ready to pass to xcodebuild:
#   NOPE_SOURCE_COMMIT=<the 40-character hash of HEAD>
#   NOPE_SOURCE_MODIFIED=YES|NO   YES when `git status --porcelain` lists anything: a change to a
#                                 tracked file, staged or not, or a file git doesn't ignore
# Usage: scripts/source-commit.sh
#
# The settings fill NopeSourceCommit and NopeSourceModified in the Info.plist of the app, the Lock
# Screen camera, the controls and the watch app, which About shows. git runs here, never in a
# build phase: script sandboxing stays on, and a build started from Xcode records no commit.
# Reads the repository this script is in. Fails outside a git work tree or before the first
# commit. GIT names another command, as the tests do.
set -euo pipefail

GIT="${GIT:-git}"
root="$(cd "$(dirname "$0")/.." && pwd)"

commit=$($GIT -C "$root" rev-parse --verify --quiet 'HEAD^{commit}') || {
  echo "source commit: no commit in $root" >&2; exit 1; }
if ! [[ "$commit" =~ ^[0-9a-f]{40}$ ]]; then
  echo "source commit: HEAD is '$commit', not a 40-character hash" >&2; exit 1
fi
status=$($GIT -C "$root" status --porcelain) || { echo "source commit: git status failed in $root" >&2; exit 1; }
modified=NO
[[ -z "$status" ]] || modified=YES
echo "NOPE_SOURCE_COMMIT=$commit"
echo "NOPE_SOURCE_MODIFIED=$modified"
