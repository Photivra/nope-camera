#!/usr/bin/env bash
# Decides, in build.yml's scope job, whether a pull request gets the reduced run of a hot release
# (issue #384; docs/TESTING.md, "Hot release runs"):
#
#   scripts/hot-release-probe.sh
#
# It prints six lines for the job's outputs:
#
#   hot=true|false
#   hot_matrix=<JSON>         the UI test jobs to run in place of the shards
#   hot_watch=true|false      whether the watch UI tests run
#   hot_note_iphone=<text>    what each UI check ran and skipped, for its summary;
#   hot_note_ipad=<text>      each is empty when the run isn't hot
#   hot_note_watch=<text>
#
# The run is hot only when it is a pull request to main that has the label hot-release now (read
# from GitHub, so a re-run after adding or removing the label follows it), hasn't the label ci:full,
# and scripts/hot_release.py decide says that the change qualifies. The label is the maintainer's to
# add (AGENTS.md). Anything else, or anything that goes wrong, prints hot=false, and the full run
# follows. A hot run posts no status, so it never counts as a proof from the owner's Mac, and the
# push to main after the merge runs the full suite.
#
# Environment: NOPE_CI_EVENT (github.event_name), NOPE_CI_BASE_REF (github.base_ref), NOPE_CI_PR (the
# pull request's number), BASE_SHA and NOPE_HEAD_SHA (its base and head commits), GITHUB_REPOSITORY,
# GH_TOKEN (pull-requests: read), NOPE_GH (the gh command, default gh; the tests use a stand-in),
# GITHUB_STEP_SUMMARY (optional). Run it in the repository's top directory, in a checkout with its
# history.
set -uo pipefail

scripts=$(cd "$(dirname "$0")" && pwd)
summary=${GITHUB_STEP_SUMMARY:-/dev/null}
repo=${GITHUB_REPOSITORY:-}
pr=${NOPE_CI_PR:-}
decision=

value() { sed -n "s/^$1=//p" <<<"$decision" | head -1; }
answer() { # answer <true|false> <reason>
  [[ $1 == true ]] || decision=
  echo "hot=$1"
  echo "hot_matrix=$(value matrix)"
  echo "hot_watch=$(value watch)"
  echo "hot_note_iphone=$(value note_iphone)"
  echo "hot_note_ipad=$(value note_ipad)"
  echo "hot_note_watch=$(value note_watch)"
  printf '### Hot release\n\n%s\n\n' "$2" >>"$summary"
  exit 0
}

[[ ${NOPE_CI_EVENT:-} == pull_request ]] || answer false "Not a pull request, so not a hot release run."
[[ ${NOPE_CI_BASE_REF:-} == main ]] || answer false "Not a pull request to main, so not a hot release run."
[[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ && $pr =~ ^[1-9][0-9]*$ ]] || answer false "No pull request to read: not a hot release run."
[[ ${BASE_SHA:-} =~ ^[0-9a-f]{40}$ && ${NOPE_HEAD_SHA:-} =~ ^[0-9a-f]{40}$ ]] || answer false "No base or head commit: not a hot release run."

labels=$("${NOPE_GH:-gh}" api "repos/$repo/issues/$pr/labels?per_page=100" --jq '.[].name' 2>/dev/null) \
  || answer false "The pull request's labels couldn't be read: not a hot release run."
grep -qxF hot-release <<<"$labels" || answer false "The pull request hasn't the label hot-release."
! grep -qxF ci:full <<<"$labels" || answer false "The label ci:full asks for the full run, so the label hot-release has no effect."

decision=$(python3 -I "$scripts/hot_release.py" decide "$BASE_SHA" "$NOPE_HEAD_SHA") \
  || answer false "The hot release decision failed: the full run."
[[ $(value hot) == true ]] || answer false "The label hot-release is set, but this change doesn't qualify: $(value why). The full run follows."
answer true "A hot release run: reduced, by the label hot-release.

- iPhone: $(value note_iphone)
- iPad: $(value note_ipad)
- Watch: $(value note_watch)

Everything but the UI tests runs in full. The full UI suite runs on main after the merge."
