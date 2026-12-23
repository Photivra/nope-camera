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
# On a pull request the commits tried are its head (NOPE_HEAD_SHA), then its earlier commits, newest
# first (at most 30, read from GitHub with NOPE_CI_PR): a later commit that changed no UI test input,
# such as a documents change, keeps the proof made on an earlier one. On a push to main the commit
# is the head of the merged pull request that made the pushed commit, so the run after a squash
# merge reuses the proof of the pull request it came from. Whatever the commit, the content key is
# computed from the checked-out commit, so a proof never covers a change to a UI test input.
# Anything that goes wrong prints mac_proof=false: the shards then run as usual.
#
# With mac_proof=true, build.yml skips the UI shards and the watch tests on GitHub's runners and
# runs the smoke tests (scripts/ui-smoke-tests.txt) instead; the reporting jobs then check the same
# proof again with scripts/check-owner-mac-proof.sh and NOPE_HEAD_SHA set to proof_sha.
#
# Environment: NOPE_CI_EVENT (github.event_name), NOPE_HEAD_SHA (the pull request's head, or the
# pushed commit), NOPE_CI_PR (the pull request's number, optional), GITHUB_REPOSITORY, GH_TOKEN
# (statuses: read, pull-requests: read, contents: read), NOPE_BASE_SHA (the pull request's base commit,
# whose list of logins counts; scripts/check-owner-mac-proof.sh), NOPE_GH (the gh command, default gh; the tests use a
# stand-in), GITHUB_STEP_SUMMARY (optional).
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

candidates=()
case $event in
  pull_request)
    candidates=("$sha")
    pr=${NOPE_CI_PR:-}
    if [[ $pr =~ ^[1-9][0-9]*$ ]]; then
      earlier=$("$gh" api "repos/$repo/pulls/$pr/commits?per_page=100" --jq '.[].sha' 2>/dev/null) || earlier=
      while IFS= read -r commit; do
        [[ $commit =~ ^[0-9a-f]{40}$ && $commit != "$sha" ]] && candidates+=("$commit")
      done < <(printf '%s\n' "$earlier" | tail -r 2>/dev/null || printf '%s\n' "$earlier" | tac)
    fi
    ;;
  push)
    merged=$("$gh" api "repos/$repo/commits/$sha/pulls" \
      --jq '[.[] | select(.merged_at != null)][0].head.sha // empty' 2>/dev/null) || merged=
    [[ $merged =~ ^[0-9a-f]{40}$ ]] \
      || answer false "" "This push has no merged pull request to take a proof from: the UI shards run on GitHub."
    candidates=("$merged")
    ;;
  *) answer false "" "Event '${event:-none}': the UI shards run on GitHub." ;;
esac

# Each check writes its own reasons; keep them out of this job's summary and show one line instead.
reason=
for proof_sha in "${candidates[@]:0:31}"; do
  if out=$(GITHUB_STEP_SUMMARY=/dev/null NOPE_HEAD_SHA=$proof_sha "$scripts/check-owner-mac-proof.sh" ui-tests skipped 2>&1); then
    answer true "$proof_sha" "A valid proof from the owner's Mac covers these UI test inputs (posted on commit $proof_sha). The UI shards and the watch tests are skipped on GitHub; the smoke tests run instead."
  fi
  [[ -n $reason ]] || reason=$(printf '%s\n' "$out" | grep -v '^###' | grep -v '^$' | tail -1)
done
answer false "" "No valid proof from the owner's Mac (${reason:-no reason given}). The UI shards run on GitHub."
