#!/usr/bin/env bash
# Runs one CI shard of the UI tests (docs/TESTING.md, "UI test shards") from a build made with
# xcodebuild build-for-testing, or chosen tests (the on-demand workflow):
#
#   scripts/run-ui-test-shard.sh <shard> <device name> <products dir> <result bundle> [xcodebuild args…]
#   scripts/run-ui-test-shard.sh --only "<ids>" <device name> <products dir> <result bundle> [xcodebuild args…]
#   scripts/run-ui-test-shard.sh --device-for <iPhone|iPad|watch> <27|26>
#
# The shard is the iPad shard when the device name contains "iPad", the iPhone shard otherwise
# (scripts/ui-test-shards.txt lists both for every test). With --only, the tests are the given
# identifiers (Target/Class/testName, separated by spaces or commas; scripts/ui-test-run-lib.sh
# --only-testing checks each one and evaluates nothing) instead of a shard.
#
# --device-for prints the Simulator build.yml uses for a device and OS (name=, os=, platform=,
# type= when the job adds the runtime, and destination=), read from build.yml's env, so the
# on-demand workflow runs on the same devices; iPad on 26 has no job in build.yml and fails.
#
# 0. On a runner that mounted a Simulator runtime from a plain disk image, waits until the
#    runner has remounted it (scripts/wait-for-simulator-runtimes.sh).
# 1. Finds the Simulator by name and iOS version (SIMULATOR_OS, default 27.2), boots it and waits
#    until it has finished booting (simctl bootstatus -b), so the test runner doesn't start on a
#    Simulator that is still booting, stops its background task scheduler
#    (scripts/stop-simulator-background-tasks.sh) and its push service
#    (scripts/stop-simulator-push.sh), then switches it to dark and back with simctl: when a
#    Simulator's first change of the light or dark setting came from a test, it didn't apply.
# 2. Installs the app and launches it once, so the first test's launch isn't the Simulator's
#    first launch of the app.
# 3. Runs the shard's tests (scripts/ui-test-shards.sh args <device> <shard>) with
#    test-without-building, with one retry of a failed test (scripts/ui-test-run-lib.sh).
# 4. Classifies a failed run (scripts/ui-test-run-lib.sh): a test that failed on its retry too
#    is a test failure; one that passed on its retry is flaky and the shard passes. An
#    infrastructure failure (preparing the Simulator failed, no test started, or the Simulator
#    died under the tests) is run again once, after rebooting the Simulator, and only the tests
#    without a result: tests that passed keep their result. The first run's result bundle is
#    kept as <result>-interrupted.xcresult. When preparing fails, the Simulator's runtimes and
#    devices are logged, and when this job added the iOS runtime and the device
#    (scripts/add-simulator-runtime.sh, as the iOS 26 shard does), they are added again before
#    the next try, so a runtime or device that went away is added back, not looked up.
# 5. Writes the classification to the job summary and the per-test results to
#    <result>-results.jsonl (docs/TESTING.md, "Flaky tests").
set -euo pipefail

scripts=$(cd "$(dirname "$0")" && pwd)

# The Simulator build.yml uses for a device and OS, from its env (see above).
device_for() { # device_for <iPhone|iPad|watch> <27|26>
  local workflow=${NOPE_BUILD_WORKFLOW:-$scripts/../.github/workflows/build.yml} kind=$1 major=$2
  env_value() { sed -nE "s/^  $1: \"?([^\"]*)\"?$/\1/p" "$workflow" | head -1; }
  field() { sed -nE "s/.*(^|,)$1=([^,]*).*/\2/p" <<<"$2"; }
  local destination name os platform type=
  case $kind/$major in
    iPhone/27) destination=$(env_value SIMULATOR) ;;
    iPad/27) destination=$(env_value IPAD_SIMULATOR) ;;
    watch/27) destination=$(env_value WATCH_SIMULATOR) ;;
    iPhone/26)
      os=$(env_value OLDEST_OS) name=$(env_value OLDEST_IPHONE) type=$(env_value OLDEST_IPHONE_TYPE)
      destination="platform=iOS Simulator,name=$name,OS=$os" ;;
    watch/26)
      os=$(env_value OLDEST_OS) name=$(env_value OLDEST_WATCH) type=$(env_value OLDEST_WATCH_TYPE)
      destination="platform=watchOS Simulator,name=$name,OS=$os" ;;
    iPad/26) echo "error: build.yml has no iPad job on iOS 26, so there is no iPad Simulator to match" >&2; return 2 ;;
    *) echo "error: the device is iPhone, iPad or watch, and the OS 27 or 26, not '$kind' and '$major'" >&2; return 2 ;;
  esac
  name=$(field name "$destination") os=$(field OS "$destination")
  platform=$(field platform "$destination" | sed -E 's/ Simulator$//')
  [[ -n $name && -n $os && -n $platform ]] || { echo "error: no Simulator for $kind $major in $workflow" >&2; return 1; }
  printf '%s\n' "name=$name" "os=$os" "platform=$platform" "type=$type" "destination=$destination"
}
if [[ ${1:-} == --device-for ]]; then
  [[ $# -eq 3 ]] || { echo "usage: $0 --device-for <iPhone|iPad|watch> <27|26>" >&2; exit 2; }
  device_for "$2" "$3"; exit
fi

only=
if [[ ${1:-} == --only ]]; then
  [[ $# -ge 2 ]] || { echo "usage: $0 --only \"<ids>\" <device name> <products dir> <result bundle> [xcodebuild args…]" >&2; exit 2; }
  only=$2
  shift 2
  set -- only "$@"
fi
[[ $# -ge 4 ]] || { echo "usage: $0 <shard> <device name> <products dir> <result bundle> [xcodebuild args…]" >&2; exit 2; }
shard=$1 device=$2 products=$3 result=$4
shift 4
extra=(${@+"$@"})
set --
os=${SIMULATOR_OS:-27.2}
# shellcheck source=scripts/ui-test-run-lib.sh
source "$scripts/ui-test-run-lib.sh"
# Runs a command with a time limit in seconds: a simctl call that never returns must not use up
# the job (scripts/with-timeout.sh).
limited() { "$scripts/with-timeout.sh" "$@"; }

kind=iphone
[[ $device == *iPad* ]] && kind=ipad

tests=()
if [[ -n $only ]]; then
  listed=$(only_testing "$only") || exit 2
  while IFS= read -r arg; do [[ -n $arg ]] && tests+=("$arg"); done <<<"$listed"
else
  while IFS= read -r arg; do
    [[ -n $arg ]] && tests+=("$arg")
  done < <("$scripts/ui-test-shards.sh" args "$kind" "$shard")
  [[ ${#tests[@]} -gt 0 ]] || { echo "error: $kind shard $shard has no tests" >&2; exit 1; }
  total=$("$scripts/ui-test-shards.sh" count "$kind")
fi

xctestrun=$(find "$products" -maxdepth 1 -name '*.xctestrun' | head -1)
app=$(find "$products" -maxdepth 2 -path '*-iphonesimulator/*.app' ! -name '*-Runner.app' | head -1)
[[ -n $xctestrun && -n $app ]] || { echo "error: no .xctestrun or app in $products" >&2; exit 1; }
bundle_id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")

# Before anything is booted: on a runner that mounted a runtime from a plain disk image, wait
# until it has remounted it (scripts/wait-for-simulator-runtimes.sh).
"$scripts/wait-for-simulator-runtimes.sh"

runtime_prefix="com.apple.CoreSimulator.SimRuntime.iOS-${os//./-}"
udid=$(limited 120 xcrun simctl list devices available -j | python3 -c '
import json, sys
name, prefix = sys.argv[1], sys.argv[2]
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if runtime == prefix or runtime.startswith(prefix + "-"):
        for device in devices:
            if device["name"] == name:
                print(device["udid"]); sys.exit()
' "$device" "$runtime_prefix")
[[ -n $udid ]] || { echo "error: no $device Simulator with iOS $os" >&2; exit 1; }

prepare() {
  # A Simulator that is already booted (one kept between runs on a Mac) has a history this
  # script can't see, and one such Simulator had stopped passing the light or dark setting to
  # running apps (docs/TESTING.md, "UI tests and accessibility audits"). It is booted again, so
  # every run starts as a runner's does: a fresh boot, then the first change from simctl.
  if limited 60 xcrun simctl list devices 2>/dev/null | grep "$udid" | grep -q '(Booted)'; then
    echo "$device is already booted; shutting it down to boot it again"
    limited 120 xcrun simctl shutdown "$udid" 2>/dev/null || true
  fi
  echo "Booting $device ($udid)"
  local status=0
  limited 180 xcrun simctl boot "$udid" 2>/dev/null || status=$?
  [[ $status -ne 124 ]] || { echo "error: booting $device didn't return" >&2; return 1; }
  limited 600 xcrun simctl bootstatus "$udid" -b || return 1
  # Tests that check the keyboard (the presets band check, the night search tests) need the
  # software keyboard, which a Simulator that has seen a hardware keyboard can keep minimized,
  # with HardwareKeyboardLastSeen set. The record is cleared; a failure here doesn't stop the run.
  limited 60 xcrun simctl spawn "$udid" defaults write com.apple.keyboard.preferences HardwareKeyboardLastSeen -bool false || true
  # The Simulator's scheduler starts first-boot background tasks a few minutes after boot, and
  # the runner stalls while they run; no test needs it. It is stopped first, before they start.
  limited 180 "$scripts/stop-simulator-background-tasks.sh" "$udid" || return 1
  # The Simulator's push service reconnects without a pause on the runner; no test needs it.
  limited 300 "$scripts/stop-simulator-push.sh" "$udid" || return 1
  # The first change of a Simulator's light or dark setting must come from simctl: when the
  # first one came from a test (XCUIDevice.appearance), the setting stayed light for every app,
  # the system's Settings included, until the Simulator booted again, and the appearance tests
  # failed. Switching to dark and back here makes the tests' changes apply.
  echo "Switching $device to dark and back, so the tests' light and dark changes apply"
  local style
  for style in dark light; do
    limited 60 xcrun simctl ui "$udid" appearance "$style" || return 1
    if [[ $(limited 60 xcrun simctl ui "$udid" appearance) != "$style" ]]; then
      echo "error: $device didn't switch to $style" >&2
      return 1
    fi
  done
  echo "Installing and launching $bundle_id once"
  limited 300 xcrun simctl install "$udid" "$app" || return 1
  limited 120 xcrun simctl launch "$udid" "$bundle_id" -NopeSimulatedCamera allow >/dev/null || true
  sleep 5
  limited 60 xcrun simctl terminate "$udid" "$bundle_id" 2>/dev/null || true
}

# Shuts the Simulator down and waits, up to five minutes, until simctl lists it as available
# again: while the runner remounts the runtime's disk image, booting fails at once with "The
# iOS 27.2 simulator runtime is not available" (iPhone shard 8 of build 44149517211).
reboot() {
  limited 120 xcrun simctl shutdown "$udid" 2>/dev/null || true
  local waited=0
  until limited 60 xcrun simctl list devices available 2>/dev/null | grep -q "$udid"; do
    (( waited >= 300 )) && return 0
    sleep 10
    waited=$(( waited + 10 ))
  done
}

# When this job added the iOS runtime and the device (scripts/add-simulator-runtime.sh), adds
# them again: a downloaded runtime that went away takes its device with it (issues #163, #164).
readd() {
  local type output added
  type=$(recorded_runtime iOS "$os" "$device")
  [[ -n $type ]] || return 0
  echo "Adding the iOS $os Simulator runtime and $device again (scripts/add-simulator-runtime.sh)"
  output=$("$scripts/add-simulator-runtime.sh" iOS "$os" "$type" "$device" 2>&1) || { echo "$output"; return 1; }
  echo "$output"
  added=$(sed -n 's/^udid=//p' <<<"$output" | tail -1)
  [[ -n $added ]] || return 1
  if [[ $added != "$udid" ]]; then
    echo "$device is now $added (was $udid)"
    udid=$added
    xcodebuild_args=(-xctestrun "$xctestrun" -destination "id=$udid" ${extra[@]+"${extra[@]}"})
  fi
  "$scripts/wait-for-simulator-runtimes.sh"
}

if [[ -n $only ]]; then
  job_label="ui-tests on demand ($device)" shard_label=only
elif [[ $kind == ipad ]]; then
  job_label="ui-tests-ipad $shard/$total" shard_label="$shard/$total"
else
  job_label="ui-tests $shard/$total" shard_label="$shard/$total"
fi
device_label=$device
xcodebuild_args=(-xctestrun "$xctestrun" -destination "id=$udid" ${extra[@]+"${extra[@]}"})
run_classified
