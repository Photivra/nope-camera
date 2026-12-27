#!/usr/bin/env bash
# Runs the whole UI suite on the owner's Mac and, only when every part passes, posts the
# "ui-tests (owner Mac)" commit status that the `ui-tests`, `ui-tests-ipad` and `ui-tests-watch`
# checks accept in place of their GitHub shards (docs/TESTING.md, "The Mac proof and the smoke
# tests"). Run on a release's final commit, it lets that commit's CI run skip the UI shards and the
# watch tests and run the smoke tests instead; it also stands in when the GitHub UI runners fail.
#
#   scripts/owner-mac-ui-proof.sh [--dry-run] [--after <base commit>]
#
# Run it in a clean checkout of the commit to prove, pushed to GitHub, with the newest Xcode
# installed on the Mac (27.2, the version CI uses, or later) and the iOS and watchOS 27.2 Simulators. It refuses a tree with changes or untracked files, checks that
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
# shards, the watch tests still run, and the end lists every failed shard (and a lane that stopped
# early, or a shard with no recorded result) and leaves the worktree, the lane logs and the result
# bundles for inspection, posting nothing. It posts only when every shard of both lanes is
# recorded as passed and the watch tests passed. If it stops early, or gets Ctrl-C or TERM, it
# stops both lanes with every process they started and posts nothing.
# Unlike build.yml it builds against the published C2PA library that Package.swift pins by
# checksum, not one built from source (the c2pa-lib job checks that they are the same).
# When all pass it posts the status on the commit, with the content key of its UI test inputs
# (scripts/ui-content-key.sh) in the description, and removes the worktree.
#
# --dry-run does the checks, prints the steps and the status it would post, and stops: it runs
# no build or test and posts nothing.
#
# Each full run that gets as far as the watch tests writes a record of the commit to
# NOPE_PROOF_RECORDS/<commit> (default ~/.nope-proof-records, outside the repository): its content
# key, whether the run finished ("complete yes": every shard and the watch tests have per-test
# results, every failed shard has a failed test, no test was cut short) and each test that failed
# or passed only on a second try (scripts/test_only_fix.py failed).
#
# --after <base commit> is the targeted run of a test-only fix (issue #329; docs/TESTING.md, "A
# test-only fix after a failed run"): the commit to prove fixes only tests after a full run of the
# base on this Mac failed. It needs the base's record, complete with at least one failed test, and
# scripts/test_only_fix.py decide to call the commit a test-only fix of those tests (same content
# key without tests, every failed test changed). It then runs, once and without retry,
# the tests that script chooses (each failed UI test and every one whose own code changed)
# on the iPhone and the iPad Simulators, and the watch tests when it says so, and posts the same
# status with the commit's own content key, so the checks accept it as they accept a full proof.
# When other tests that passed on the base use a shared helper the commit changed, the status says
# "Test fix after <base>": it counts on the pull request, and not for the run on main after the merge.
# Anything else stops it before a build, and nothing is posted: run the full proof instead.
#
# Environment: NOPE_PROOF_REPO (default Photivra/nope-camera), NOPE_PROOF_DIR (the worktree,
# default a new directory under TMPDIR), NOPE_GH (the gh command, default gh),
# NOPE_PROOF_LANE_STAGGER (seconds between the start of the iPhone lane and the iPad lane,
# default 60).
set -euo pipefail

usage() { echo "usage: $0 [--dry-run] [--after <base commit>]" >&2; exit 2; }
dry_run= after=
while [[ $# -gt 0 ]]; do
  case $1 in
    --dry-run) [[ -z $dry_run ]] || usage; dry_run=1; shift ;;
    --after) [[ $# -ge 2 && -z $after && $2 =~ ^[0-9a-f]{7,40}$ ]] || usage; after=$2; shift 2 ;;
    *) usage ;;
  esac
done
records=${NOPE_PROOF_RECORDS:-$HOME/.nope-proof-records}

repo=${NOPE_PROOF_REPO:-Photivra/nope-camera}
gh=${NOPE_GH:-gh}
stagger=${NOPE_PROOF_LANE_STAGGER:-60}
[[ $stagger =~ ^[0-9]+$ ]] || { echo "error: NOPE_PROOF_LANE_STAGGER must be a whole number of seconds" >&2; exit 2; }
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

# A targeted run: the base's record and the decision, before anything is built.
if [[ -n $after ]]; then
  base=$(git rev-parse --verify --quiet "$after^{commit}") || { echo "error: $after is not a commit here; fetch it first" >&2; exit 1; }
  record="$records/$base"
  [[ -f $record ]] || { echo "error: no record of a full run of $base on this Mac ($record); run the full proof instead" >&2; exit 1; }
  grep -qx "complete yes" "$record" || { echo "error: the full run of $base didn't finish (see $record); run the full proof instead" >&2; exit 1; }
  sed -n 's/^failed //p' "$record" >"${TMPDIR:-/tmp}/nope-proof-failed-${sha:0:12}"
  decision=$(python3 -I scripts/test_only_fix.py decide "$base" "$sha" "${TMPDIR:-/tmp}/nope-proof-failed-${sha:0:12}")
  rm -f "${TMPDIR:-/tmp}/nope-proof-failed-${sha:0:12}"
  if ! grep -qx "targeted=true" <<<"$decision"; then
    echo "error: $sha isn't a test-only fix of $base's failed tests: $(sed -n 's/^why=//p' <<<"$decision"); run the full proof instead" >&2
    exit 1
  fi
  targeted_ids=$(sed -n 's/^ids=//p' <<<"$decision")
  targeted_watch=$(sed -n 's/^watch=//p' <<<"$decision")
  count=0
  [[ -z $targeted_ids ]] || count=$(tr ',' '\n' <<<"$targeted_ids" | grep -c .)
  with_watch=
  [[ $targeted_watch != true ]] || with_watch=" and the watch tests"
  description="Targeted after ${base:0:12}: $count UI tests$with_watch passed; key $key"
  # A status description holds at most 140 characters.
  ! grep -qx "kept=true" <<<"$decision" || description="Test fix after ${base:0:12}: $count UI tests$with_watch passed; key $key"
fi

echo "Commit:      $sha ($repo)"
echo "Content key: $key"
echo "gh login:    $login"
echo "Worktree:    $work"
if [[ -n $after ]]; then
  echo "Targeted:    a test-only fix of $base ($(sed -n 's/^why=//p' <<<"$decision"))"
  echo "Steps:       build-for-testing NopeApp; these $count tests on $iphone and on $ipad: ${targeted_ids:-none}"
  [[ $targeted_watch != true ]] || echo "             build-for-testing NopeWatch and its UI tests on the watch Simulator"
else
  echo "Steps:       build-for-testing NopeApp; every iPhone shard on $iphone and, at the same time, every iPad shard on $ipad;"
  echo "             build-for-testing NopeWatch and its UI tests on the watch Simulator"
fi
echo "Then posts:  gh api repos/$repo/statuses/$sha -f state=success -f context=\"$context\" -f description=\"$description\""
if [[ -n $dry_run ]]; then
  echo "Dry run: nothing was built, tested or posted."
  exit 0
fi

# The maintainer's rule (2026-12-18): the proof uses the newest Xcode installed on the Mac, never an
# older one kept only to match CI. Only a version older than CI's 27.2 is refused; the Simulators
# stay the 27.2 runtimes that CI uses.
# sed reads all of xcodebuild's output: with pipefail, head would end it early and stop the script (141).
version=$(xcodebuild -version | sed -n 1p)
if ! [[ $version =~ ^Xcode\ ([0-9]+)\.([0-9]+) ]] || ((BASH_REMATCH[1] < 27 || (BASH_REMATCH[1] == 27 && BASH_REMATCH[2] < 2))); then
  echo "error: the proof needs Xcode 27.2 or later, this is $version (select the newest with xcode-select or DEVELOPER_DIR)" >&2
  exit 1
fi

[[ ! -e $work ]] || { echo "error: $work exists; remove it (git worktree remove --force) or set NOPE_PROOF_DIR" >&2; exit 1; }
git worktree add --detach "$work" "$sha"
cd "$work"
# From here on, any exit before the status is posted says that nothing was posted (unless the
# error it stops at already said so) and stops the shard lanes with every process they started
# (xcodebuild and the test scripts), so no shard keeps running after the proof ended. Ctrl-C,
# Ctrl-\, TERM, HUP and a broken output pipe end the proof the same way; only kill -9 can't be
# handled. A signal sent to the script alone during a foreground build or the watch tests takes
# effect when that command ends (Ctrl-C in the terminal reaches the command too).
lane_groups=
stagger_pid=
reported=
posted=
stop_lanes() { # stops each running lane's process group: TERM, then KILL after 10 seconds
  local group alive i
  [[ -n $lane_groups ]] || return 0
  for group in $lane_groups; do kill -TERM -- "-$group" 2>/dev/null || true; done
  for (( i = 0; i < 20; i++ )); do
    alive=
    for group in $lane_groups; do
      if kill -0 -- "-$group" 2>/dev/null; then alive=1; fi
    done
    [[ -n $alive ]] || break
    sleep 0.5 || true
  done
  for group in $lane_groups; do kill -KILL -- "-$group" 2>/dev/null || true; done
  lane_groups=
}
on_exit() {
  local status=$?
  # A second signal must not cut the cleanup short.
  trap '' INT TERM HUP QUIT PIPE
  stop_lanes
  [[ -z $stagger_pid ]] || kill "$stagger_pid" 2>/dev/null || true
  if [[ $status -ne 0 && -z $posted && -z $reported ]]; then
    echo "error: the proof stopped (exit $status); nothing was posted. The worktree is $work" >&2
  fi
}
trap on_exit EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 131' QUIT
trap 'exit 129' HUP
trap 'exit 141' PIPE
export NOPE_HEAD_SHA=$sha
# The shards run as build.yml runs them: on iOS 27.2, with the published C2PA library (pinned by
# checksum in Package.swift) and the default result files.
unset SIMULATOR_OS NOPE_C2PA_LIB_FROM_SOURCE NOPE_TEST_RESULTS NOPE_CRASH_REPORTS
# The Simulator runtimes are already in use on this Mac: no first-use settling wait.
export SIMULATOR_RUNTIME_SETTLE_SECONDS=0
mkdir -p results

step() { echo; echo "==> $*"; "$@"; }

# The proof is a local run: each UI test runs once (there is no retry anywhere, issue #333), and
# there is no second run after an infrastructure failure. A test that passes only on a second try
# counts as a failure here (docs/TESTING.md, "Run every test locally before CI").
export NOPE_UI_TEST_SECOND_RUN=0

# Posts the status, after the content key is checked again; then removes the worktree.
post() {
  if [[ $(scripts/ui-content-key.sh HEAD) != "$key" ]]; then
    reported=1
    echo "error: the worktree's content key changed; nothing was posted. The worktree is $work" >&2
    exit 1
  fi
  # No signal may end the script between a successful post and posted=1.
  trap '' INT TERM HUP QUIT PIPE
  if ! "$gh" api "repos/$repo/statuses/$sha" -f state=success -f context="$context" -f description="$description" --silent; then
    reported=1
    echo "error: every test passed but the status couldn't be posted; nothing was posted. The worktree is $work" >&2
    exit 1
  fi
  posted=1
  echo
  echo "Posted \"$context\" (success) on $sha with content key $key."
  cd "$root"
  git worktree remove --force "$work"
}

# The watch build and its UI tests; a failure is listed in results/failures.txt.
watch_tests() {
  local udid
  # The lookup's failure is listed with the others: with pipefail, a failing --find would otherwise
  # end the script here.
  udid=$(scripts/prepare-simulator.sh --find "$watch" | sed -n 's/^udid=//p' | sed -n 1p) || udid=
  if [[ -z $udid ]]; then
    echo "error: no watch Simulator for $watch" >&2
    echo "the watch tests: no watch Simulator for $watch" >>results/failures.txt
  elif ! step xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeWatch \
      -destination "id=$udid" -derivedDataPath DerivedData-watch CODE_SIGNING_ALLOWED=NO; then
    echo "the watch tests: the NopeWatch build failed" >>results/failures.txt
  elif ! step scripts/run-watch-ui-tests.sh "$watch" DerivedData-watch results/ui-tests-watch.xcresult; then
    echo "the watch tests" >>results/failures.txt
  fi
}

if [[ -n $after ]]; then
  # The targeted run: the chosen tests on each device in turn, once, then the watch tests when
  # chosen. Any failure posts nothing.
  step xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeApp \
    -destination "$simulator" -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO
  : >results/failures.txt
  if [[ -n $targeted_ids ]]; then
    step scripts/run-ui-test-shard.sh --only "$targeted_ids" "$iphone" DerivedData/Build/Products results/ui-tests-targeted.xcresult \
      || echo "the chosen tests on $iphone" >>results/failures.txt
    step scripts/run-ui-test-shard.sh --only "$targeted_ids" "$ipad" DerivedData/Build/Products results/ui-tests-ipad-targeted.xcresult \
      || echo "the chosen tests on $ipad" >>results/failures.txt
  fi
  [[ $targeted_watch != true ]] || watch_tests
  if [[ -s results/failures.txt ]]; then
    reported=1
    echo >&2
    echo "error: these failed; nothing was posted. The worktree, its logs and result bundles are in $work/results" >&2
    sed 's/^/  /' results/failures.txt >&2
    exit 1
  fi
  post
  exit 0
fi

# The counts are read into variables and checked: a failing command substitution inside (( ))
# would end the loop at once without stopping the script (bash 3.2, even with set -e).
step scripts/ui-test-shards.sh check
iphone_shards=$(scripts/ui-test-shards.sh count iphone) || iphone_shards=
ipad_shards=$(scripts/ui-test-shards.sh count ipad) || ipad_shards=
if [[ ! $iphone_shards =~ ^[1-9][0-9]*$ || ! $ipad_shards =~ ^[1-9][0-9]*$ ]]; then
  reported=1
  echo "error: the shard counts couldn't be read; nothing was posted. The worktree is $work" >&2
  exit 1
fi

step xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeApp \
  -destination "$simulator" -derivedDataPath DerivedData CODE_SIGNING_ALLOWED=NO
step scripts/check-launch-screen.sh DerivedData/Build/Products/Debug-iphonesimulator/nope.app

# The iPhone and iPad shards run at the same time, one lane per device (two Simulators, the
# owner's limit of two UI runs at once), and each lane runs every one of its shards even after a
# failure, so one run lists every failing shard. Each lane writes its output to its own log in
# results/, and each shard it ran to results/passed-<lane>.txt or results/failed-<lane>.txt. A
# shard counts as passed only when it is listed in passed-<lane>.txt, so a lane that stops early
# (or can't record a pass) fails the proof. Nothing is posted unless every shard of both lanes and
# the watch tests passed.
lane() { # lane <name> <device> <shard count> <result prefix>; runs in the background
  # No set -e here: a failed write must not end the lane quietly. Each step's status is handled,
  # and the lane exits non-zero when it couldn't record a result.
  set +e
  local name=$1 device=$2 count=$3 prefix=$4 shard status=0
  for (( shard = 1; shard <= count; shard++ )); do
    echo; echo "==> $name shard $shard of $count"
    if scripts/run-ui-test-shard.sh "$shard" "$device" DerivedData/Build/Products "results/$prefix-$shard.xcresult"; then
      echo "$name shard $shard" >>"results/passed-$name.txt" || status=1
    else
      echo "$name shard $shard" >>"results/failed-$name.txt" || status=1
    fi
  done
  return $status
}
for name in iphone ipad; do : >"results/passed-$name.txt"; : >"results/failed-$name.txt"; done
echo; echo "==> iPhone and iPad shards at the same time (logs: $work/results/lane-iphone.log, lane-ipad.log)"
# Each lane runs in its own process group (job control on while it starts), so stop_lanes can end
# it with every shard and xcodebuild it started.
set -m
lane iphone "$iphone" "$iphone_shards" ui-tests </dev/null >results/lane-iphone.log 2>&1 &
iphone_lane=$!
set +m
lane_groups="$iphone_lane"
# The second lane starts a little later, so the two Simulators don't boot at the same moment.
# (sleep runs in the background so INT and TERM are handled at once.)
sleep "$stagger" &
stagger_pid=$!
wait "$stagger_pid"
stagger_pid=
set -m
lane ipad "$ipad" "$ipad_shards" ui-tests-ipad </dev/null >results/lane-ipad.log 2>&1 &
ipad_lane=$!
set +m
lane_groups="$iphone_lane $ipad_lane"
: >results/failures.txt
wait "$iphone_lane" 2>/dev/null || echo "the iphone lane stopped with status $?; see results/lane-iphone.log" >>results/failures.txt
# The iPhone lane has been reaped: its process group id may be reused, so stop_lanes leaves it out.
lane_groups="$ipad_lane"
wait "$ipad_lane" 2>/dev/null || echo "the ipad lane stopped with status $?; see results/lane-ipad.log" >>results/failures.txt
lane_groups=
cat results/failed-iphone.txt results/failed-ipad.txt >>results/failures.txt
for name in iphone ipad; do
  if [[ $name == iphone ]]; then count=$iphone_shards; else count=$ipad_shards; fi
  for (( shard = 1; shard <= count; shard++ )); do
    if ! grep -qxF "$name shard $shard" "results/passed-$name.txt" 2>/dev/null \
        && ! grep -qxF "$name shard $shard" "results/failed-$name.txt" 2>/dev/null; then
      echo "$name shard $shard: no result (the lane didn't run it or couldn't record it)" >>results/failures.txt
    fi
  done
done

watch_tests

# The record of this run, for a later targeted run (--after). A run that didn't finish says so.
write_record() {
  local complete=yes name count prefix shard file listed=() failed
  for name in iphone ipad; do
    if [[ $name == iphone ]]; then count=$iphone_shards prefix=ui-tests; else count=$ipad_shards prefix=ui-tests-ipad; fi
    for (( shard = 1; shard <= count; shard++ )); do
      file=results/$prefix-$shard-results.jsonl
      [[ -s $file ]] && listed+=("$file") || complete=no
      if grep -qxF "$name shard $shard" "results/failed-$name.txt" 2>/dev/null; then
        # A failed shard must name the test that failed; otherwise it failed for another reason.
        [[ -n $(python3 -I scripts/test_only_fix.py failed "$file" 2>/dev/null) ]] || complete=no
      elif ! grep -qxF "$name shard $shard" "results/passed-$name.txt" 2>/dev/null; then
        complete=no
      fi
    done
  done
  grep -q 'lane stopped' results/failures.txt && complete=no
  grep -q '^the watch tests: ' results/failures.txt && complete=no
  [[ -s results/ui-tests-watch-results.jsonl ]] && listed+=(results/ui-tests-watch-results.jsonl) || complete=no
  failed=$(python3 -I scripts/test_only_fix.py failed ${listed[@]+"${listed[@]}"} 2>/dev/null) || { complete=no failed=; }
  mkdir -p "$records" && {
    echo "commit $sha"
    echo "key $key"
    echo "complete $complete"
    [[ -z $failed ]] || sed 's/^/failed /' <<<"$failed"
  } >"$records/$sha" || echo "warning: the record couldn't be written to $records/$sha" >&2
}
write_record

# Positive evidence: every shard of both lanes is listed as passed, and nothing failed.
passed_iphone=$(grep -c . results/passed-iphone.txt 2>/dev/null) || passed_iphone=0
passed_ipad=$(grep -c . results/passed-ipad.txt 2>/dev/null) || passed_ipad=0
if [[ -s results/failures.txt || $passed_iphone -ne $iphone_shards || $passed_ipad -ne $ipad_shards ]]; then
  reported=1
  echo >&2
  echo "error: these failed; nothing was posted. The worktree, its lane logs and result bundles are in $work/results" >&2
  sed 's/^/  /' results/failures.txt >&2
  echo "  (passed: $passed_iphone of $iphone_shards iPhone shards, $passed_ipad of $ipad_shards iPad shards)" >&2
  exit 1
fi
post
