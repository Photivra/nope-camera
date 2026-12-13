#!/usr/bin/env bash
# Runs the whole UI suite on the owner's Mac and, only when every part passes, posts the
# "ui-tests (owner Mac)" commit status that the `ui-tests`, `ui-tests-ipad` and `ui-tests-watch`
# checks accept in place of their GitHub shards (docs/TESTING.md, "The Mac proof and the smoke
# tests"). Run on a release's final commit, it lets that commit's CI run skip the UI shards and the
# watch tests and run the smoke tests instead; it also stands in when the GitHub UI runners fail.
#
#   scripts/owner-mac-ui-proof.sh [--dry-run]
#
# Run it in a clean checkout of the commit to prove, pushed to GitHub, with Xcode 27.2 and the
# iOS and watchOS 27.2 Simulators. It refuses a tree with changes or untracked files, checks that
# the gh login is listed in .github/owner-mac-proof-allowed.txt and that GitHub has the commit,
# then in a new detached worktree of the commit (so ignored local files such as
# Config/Local.xcconfig don't take part) runs, in order, with build.yml's scripts and
# devices (and the published C2PA library):
#   0. scripts/ui-test-shards.sh check, and reads the iPhone and iPad shard counts;
#   1. xcodebuild build-for-testing of the NopeApp scheme for the iPhone 18 Pro Simulator;
#   2. every iPhone shard on the iPhone 18 Pro Simulator (scripts/run-ui-test-shard.sh) and, at
#      the same time, every iPad shard on the iPad Air 11-inch (M4) Simulator;
#   3. the NopeWatch build and its UI tests on the Apple Watch Series 12 (46mm) Simulator
#      (scripts/run-watch-ui-tests.sh).
# A failure in the checks or the build stops it. A failing shard doesn't: both lanes run all their
# shards, and the end lists every failed shard and leaves the worktree, the lane logs and the
# result bundles for inspection, posting nothing.
# Unlike build.yml it builds against the published C2PA library that Package.swift pins by
# checksum, not one built from source (the c2pa-lib job checks that they are the same).
# When all pass it posts the status on the commit, with the content key of its UI test inputs
# (scripts/ui-content-key.sh) in the description, and removes the worktree.
#
# --dry-run does the checks, prints the steps and the status it would post, and stops: it runs
# no build or test and posts nothing.
#
# Environment: NOPE_PROOF_REPO (default Photivra/nope-camera), NOPE_PROOF_DIR (the worktree,
# default a new directory under TMPDIR), NOPE_GH (the gh command, default gh).
set -euo pipefail

dry_run=
case ${1:-} in
  --dry-run) dry_run=1 ;;
  "") ;;
  *) echo "usage: $0 [--dry-run]" >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || { echo "usage: $0 [--dry-run]" >&2; exit 2; }

repo=${NOPE_PROOF_REPO:-Photivra/nope-camera}
gh=${NOPE_GH:-gh}
context="ui-tests (owner Mac)"
iphone="iPhone 18 Pro"
ipad="iPad Air 11-inch (M4)"
simulator="platform=iOS Simulator,name=$iphone,OS=27.2"
watch="platform=watchOS Simulator,name=Apple Watch Series 12 (46mm),OS=27.2"

root=$(git rev-parse --show-toplevel)
cd "$root"
if [[ -n $(git status --porcelain) ]]; then
  echo "error: the working tree has changes or untracked files; commit or stash them first:" >&2
  git status --short >&2
  exit 1
fi
sha=$(git rev-parse HEAD)
key=$(scripts/ui-content-key.sh HEAD)

login=$("$gh" api user --jq .login) || { echo "error: gh couldn't read the signed-in login (gh auth login)" >&2; exit 1; }
if ! git show "HEAD:.github/owner-mac-proof-allowed.txt" 2>/dev/null | sed 's/#.*//' | tr -d ' \t' \
    | grep -ixF -- "$login" >/dev/null; then
  echo "error: $login is not listed in .github/owner-mac-proof-allowed.txt, so CI wouldn't accept the proof" >&2
  exit 1
fi
"$gh" api "repos/$repo/commits/$sha" --silent 2>/dev/null \
  || { echo "error: $repo has no commit $sha; push it first" >&2; exit 1; }

description="iPhone, iPad and watch UI tests passed; key $key"
work=${NOPE_PROOF_DIR:-${TMPDIR:-/tmp}/nope-owner-mac-proof-${sha:0:12}}

echo "Commit:      $sha ($repo)"
echo "Content key: $key"
echo "gh login:    $login"
echo "Worktree:    $work"
echo "Steps:       build-for-testing NopeApp; every iPhone shard on $iphone and, at the same time, every iPad shard on $ipad;"
echo "             build-for-testing NopeWatch and its UI tests on the watch Simulator"
echo "Then posts:  gh api repos/$repo/statuses/$sha -f state=success -f context=\"$context\" -f description=\"$description\""
if [[ -n $dry_run ]]; then
  echo "Dry run: nothing was built, tested or posted."
  exit 0
fi

# sed reads all of xcodebuild's output: with pipefail, head would end it early and stop the script (141).
version=$(xcodebuild -version | sed -n 1p)
[[ $version == "Xcode 27.2" ]] || { echo "error: CI uses Xcode 27.2, this is $version (select it with xcode-select or DEVELOPER_DIR)" >&2; exit 1; }

[[ ! -e $work ]] || { echo "error: $work exists; remove it (git worktree remove --force) or set NOPE_PROOF_DIR" >&2; exit 1; }
git worktree add --detach "$work" "$sha"
cd "$work"
trap 'echo "error: the proof stopped at a failure; nothing was posted. The worktree is $work" >&2' ERR
export NOPE_HEAD_SHA=$sha
# The shards run as build.yml runs them: on iOS 27.2, with the published C2PA library (pinned by
# checksum in Package.swift) and the default result files.
unset SIMULATOR_OS NOPE_C2PA_LIB_FROM_SOURCE NOPE_TEST_RESULTS NOPE_CRASH_REPORTS
# The Simulator runtimes are already in use on this Mac: no first-use settling wait.
export SIMULATOR_RUNTIME_SETTLE_SECONDS=0
mkdir -p results

step() { echo; echo "==> $*"; "$@"; }

# The proof is a local run: each UI test runs once, with no retry and no second run after an
# infrastructure failure. A test that passes only on a second try counts as a failure here
# (docs/TESTING.md, "Run every test locally before CI").
export NOPE_UI_TEST_RETRY=0 NOPE_UI_TEST_SECOND_RUN=0

# The counts are read into variables and checked: a failing command substitution inside (( ))
# would end the loop at once without stopping the script (bash 3.2, even with set -e).
step scripts/ui-test-shards.sh check
iphone_shards=$(scripts/ui-test-shards.sh count iphone) || iphone_shards=
ipad_shards=$(scripts/ui-test-shards.sh count ipad) || ipad_shards=
if [[ ! $iphone_shards =~ ^[1-9][0-9]*$ || ! $ipad_shards =~ ^[1-9][0-9]*$ ]]; then
  trap - ERR
  echo "error: the shard counts couldn't be read; nothing was posted. The worktree is $work" >&2
  exit 1
fi

step xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeApp \
  -destination "$simulator" -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO
step scripts/check-launch-screen.sh DerivedData/Build/Products/Debug-iphonesimulator/nope.app

# The iPhone and iPad shards run at the same time, one lane per device (two Simulators, the
# owner's limit of two UI runs at once), and each lane runs every one of its shards even after a
# failure, so one run lists every failing shard. Each lane writes its output to its own log in
# results/ and the shards it failed to results/failed-<lane>.txt. Nothing is posted unless every
# shard of both lanes and the watch tests passed.
trap - ERR
lane() { # lane <name> <device> <shard count> <result prefix>
  local name=$1 device=$2 count=$3 prefix=$4 shard
  : >"results/failed-$name.txt"
  for (( shard = 1; shard <= count; shard++ )); do
    echo; echo "==> $name shard $shard of $count"
    scripts/run-ui-test-shard.sh "$shard" "$device" DerivedData/Build/Products "results/$prefix-$shard.xcresult" \
      || echo "$name shard $shard" >>"results/failed-$name.txt"
  done
}
echo; echo "==> iPhone and iPad shards at the same time (logs: $work/results/lane-iphone.log, lane-ipad.log)"
lane iphone "$iphone" "$iphone_shards" ui-tests >results/lane-iphone.log 2>&1 &
iphone_lane=$!
# The second lane starts a little later, so the two Simulators don't boot at the same moment.
sleep 60
lane ipad "$ipad" "$ipad_shards" ui-tests-ipad >results/lane-ipad.log 2>&1 &
ipad_lane=$!
wait "$iphone_lane" || true
wait "$ipad_lane" || true

watch_failed=
udid=$(scripts/prepare-simulator.sh --find "$watch" | sed -n 's/^udid=//p' | sed -n 1p)
if [[ -z $udid ]]; then
  echo "error: no watch Simulator for $watch" >&2; watch_failed=1
elif ! step xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeWatch \
    -destination "id=$udid" -derivedDataPath DerivedData-watch CODE_SIGNING_ALLOWED=NO \
  || ! step scripts/run-watch-ui-tests.sh "$watch" DerivedData-watch results/ui-tests-watch.xcresult; then
  watch_failed=1
fi

failed=$(cat results/failed-iphone.txt results/failed-ipad.txt)
if [[ -n $failed || -n $watch_failed ]]; then
  echo >&2
  echo "error: these failed; nothing was posted. The worktree, its lane logs and result bundles are in $work/results" >&2
  [[ -z $failed ]] || printf '  %s\n' $failed | paste -d' ' - - - >&2
  [[ -z $watch_failed ]] || echo "  the watch tests" >&2
  exit 1
fi
[[ $(scripts/ui-content-key.sh HEAD) == "$key" ]] || { echo "error: the worktree's content key changed; nothing was posted" >&2; exit 1; }
"$gh" api "repos/$repo/statuses/$sha" -f state=success -f context="$context" -f description="$description" --silent \
  || { echo "error: every test passed but the status couldn't be posted; nothing was posted. The worktree is $work" >&2; exit 1; }
echo
echo "Posted \"$context\" (success) on $sha with content key $key."
cd "$root"
git worktree remove --force "$work"
