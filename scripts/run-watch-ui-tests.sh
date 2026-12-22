#!/usr/bin/env bash
# Runs the Apple Watch app's UI tests in CI from a build made with xcodebuild build-for-testing:
#
#   scripts/run-watch-ui-tests.sh [--only "<ids>" | --shard <n>] "<xcodebuild destination>" <derived data dir> <result bundle>
#
# It boots the watch Simulator and its paired iPhone, each step with a time limit, and launches
# the watch app once (scripts/prepare-simulator.sh); when that fails or runs out of time it is
# an infrastructure failure: the Simulator's runtimes and devices are logged, and when this job
# added the watchOS runtime and the watch (scripts/add-simulator-runtime.sh, as the watchOS 26
# job does), they are added again before it prepares once more, so a runtime or device that went
# away is added back, not looked up (issue #163). It then runs the NopeWatch scheme's tests (with
# --only, the given test identifiers, Target/Class/testName; with --shard, the tests of that shard
# in scripts/watch-ui-test-shards.txt) with test-without-building, and
# handles a failed run as the iPhone and iPad shards do (scripts/ui-test-run-lib.sh): a failed
# test fails the shard, with no second try (issue #333); an infrastructure failure is run again
# once, without the tests that already passed. It writes the classification to the job
# summary and the per-test results to <result>-results.jsonl.
set -euo pipefail

usage="usage: $0 [--only \"<ids>\" | --shard <n>] <destination> <derived data dir> <result bundle>"
only= shard=
if [[ ${1:-} == --only ]]; then
  [[ $# -ge 2 ]] || { echo "$usage" >&2; exit 2; }
  only=$2
  shift 2
elif [[ ${1:-} == --shard ]]; then
  [[ $# -ge 2 && $2 =~ ^[1-9][0-9]*$ ]] || { echo "$usage" >&2; exit 2; }
  shard=$2
  shift 2
fi
[[ $# -eq 3 ]] || { echo "$usage" >&2; exit 2; }
destination=$1 derived=$2 result=$3
scripts=$(cd "$(dirname "$0")" && pwd)
set --
# shellcheck source=scripts/ui-test-run-lib.sh
source "$scripts/ui-test-run-lib.sh"

app="$derived/Build/Products/Debug-watchsimulator/NopeWatch.app"
[[ -d $app ]] || { echo "error: $app not found" >&2; exit 1; }
xctestrun=$(find "$derived/Build/Products" -maxdepth 1 -name '*.xctestrun' | head -1)
# The iOS app, when the derived data holds one (CI unpacks it from the ui-build job): installed
# on the paired iPhone first, so the watch's pairing service keeps the watch app (issue #373;
# scripts/prepare-simulator.sh, --companion).
companion="$derived/Build/Products/Debug-iphonesimulator/nope.app"
[[ -d $companion ]] || companion=
field() { sed -nE "s/.*(^|,)$1=([^,]*).*/\2/p" <<<"$destination"; }

udid=
prepare() {
  local output
  output=$("$scripts/prepare-simulator.sh" ${companion:+--companion "$companion"} "$destination" "$app" -NopeSimulatedPhone ready) \
    || { echo "$output"; return 1; }
  echo "$output"
  udid=$(sed -n 's/^udid=//p' <<<"$output" | head -1)
  [[ -n $udid ]] || return 1
  # With the build's .xctestrun (CI's watch shards unpack it from the ui-build-watch job),
  # xcodebuild runs the tests without resolving the package graph, which took 13 to 15 minutes
  # on a GitHub runner (build run 50154058091); the iPhone and iPad shards run the same way.
  # Without one (a local build into a derived data folder of its own), it runs the scheme.
  if [[ -n $xctestrun ]]; then
    xcodebuild_args=(-xctestrun "$xctestrun" -destination "id=$udid")
  else
    xcodebuild_args=(
      -project App/NopeCamera.xcodeproj -scheme NopeWatch -destination "id=$udid"
      -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO)
  fi
}

# The watch and its paired iPhone both boot again in prepare.
reboot() {
  "$scripts/with-timeout.sh" 180 xcrun simctl shutdown all 2>/dev/null || true
}

# When this job added the watchOS runtime and the watch, adds them again; prepare then finds the
# watch by name on the runtime.
readd() {
  local name os type
  name=$(field name) os=$(field OS)
  type=$(recorded_runtime watchOS "$os" "$name")
  [[ -n $type ]] || return 0
  echo "Adding the watchOS $os Simulator runtime and $name again (scripts/add-simulator-runtime.sh)"
  "$scripts/add-simulator-runtime.sh" watchOS "$os" "$type" "$name" || return 1
  "$scripts/wait-for-simulator-runtimes.sh"
}

# A shard's tests, from scripts/watch-ui-test-shards.txt (scripts/watch_ui_test_shards.py).
shards=
if [[ -n $shard ]]; then
  only=$(python3 -I "$scripts/watch_ui_test_shards.py" ids "$shard" "$scripts/..") || exit 2
  shards=$(python3 -I "$scripts/watch_ui_test_shards.py" count "$scripts/..") || exit 2
fi
tests=()
if [[ -n $only ]]; then
  listed=$(only_testing "$only") || exit 2
  while IFS= read -r arg; do [[ -n $arg ]] && tests+=("$arg"); done <<<"$listed"
fi
xcodebuild_args=()
job_label="ui-tests-watch" device_label=$(field name) shard_label="1/1"
if [[ -n $shard ]]; then
  shard_label="$shard/$shards"
elif [[ -n $only ]]; then
  job_label="ui-tests on demand ($device_label)" shard_label=only
fi
run_classified
