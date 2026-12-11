#!/usr/bin/env bash
# Decides, in build.yml's scope job, whether a valid proof from the owner's Mac already covers the
# checked-out commit's UI test inputs (docs/TESTING.md, "The Mac proof and the smoke tests"):
#
#   scripts/mac-proof-probe.sh
#
# It prints two lines for the job's outputs:
#
#   mac_proof=true|false   true only when scripts/check-owner-mac-proof.sh accepts a proof
#   proof_sha=<commit>     the commit whose statuses hold the proof, or empty
#
# The commit is the pull request's head (NOPE_HEAD_SHA) on a pull request. On a push to main it is
# the head of the merged pull request that made the pushed commit (read from GitHub), so the run
# after a squash merge reuses the proof of the pull request it came from; the content key is still
# computed from the checked-out commit, so a merge that changed a UI test input doesn't match.
# Anything that goes wrong prints mac_proof=false: the shards then run as usual.
#
# With mac_proof=true, build.yml skips the UI shards and the watch tests on GitHub's runners and
# runs the smoke tests (scripts/ui-smoke-tests.txt) instead; the reporting jobs then check the same
# proof again with scripts/check-owner-mac-proof.sh and NOPE_HEAD_SHA set to proof_sha.
#
# Environment: NOPE_CI_EVENT (github.event_name), NOPE_HEAD_SHA (the pull request's head, or the
# pushed commit), GITHUB_REPOSITORY, GH_TOKEN (statuses: read, pull-requests: read), NOPE_GH (the
# gh command, default gh; the tests use a stand-in), GITHUB_STEP_SUMMARY (optional).
# Run it in the repository's top directory.
set -uo pipefail

scripts=$(cd "$(dirname "$0")" && pwd)
gh=${NOPE_GH:-gh}
summary=${GITHUB_STEP_SUMMARY:-/dev/null}
event=${NOPE_CI_EVENT:-}
sha=${NOPE_HEAD_SHA:-}
repo=${GITHUB_REPOSITORY:-}

answer() { # answer <true|false> <sha> <reason>
  echo "mac_proof=$1"
  echo "proof_sha=$2"
  printf '### Mac proof\n\n%s\n\n' "$3" >>"$summary"
  exit 0
}

[[ $sha =~ ^[0-9a-f]{40}$ ]] || answer false "" "No commit to look up: the UI shards run on GitHub."
[[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || answer false "" "GITHUB_REPOSITORY isn't set: the UI shards run on GitHub."

case $event in
  pull_request) proof_sha=$sha ;;
  push)
    proof_sha=$("$gh" api "repos/$repo/commits/$sha/pulls" \
      --jq '[.[] | select(.merged_at != null)][0].head.sha // empty' 2>/dev/null) || proof_sha=
    [[ $proof_sha =~ ^[0-9a-f]{40}$ ]] \
      || answer false "" "This push has no merged pull request to take a proof from: the UI shards run on GitHub."
    ;;
  *) answer false "" "Event '${event:-none}': the UI shards run on GitHub." ;;
esac

# The check writes its own reasons; keep them out of this job's summary and show one line instead.
if out=$(GITHUB_STEP_SUMMARY=/dev/null NOPE_HEAD_SHA=$proof_sha "$scripts/check-owner-mac-proof.sh" ui-tests skipped 2>&1); then
  answer true "$proof_sha" "A valid proof from the owner's Mac covers these UI test inputs (commit $proof_sha). The UI shards and the watch tests are skipped on GitHub; the smoke tests run instead."
fi
reason=$(printf '%s\n' "$out" | grep -v '^###' | grep -v '^$' | tail -1)
answer false "" "No valid proof from the owner's Mac (${reason:-no reason given}). The UI shards run on GitHub."
