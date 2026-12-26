#!/usr/bin/env bash
# Runs the NopeKit unit tests and the app's unit tests on the oldest supported iOS, on a Simulator that
# scripts/add-simulator-runtime.sh added (the `unit-tests-ios26` step of scripts/run-all-tests.sh, the
# release's iOS 26 run; build.yml's iOS 26 jobs were removed in issue #280):
#
#   scripts/run-unit-tests-oldest-os.sh <version> <device type> <device name> <udid> <derived data dir> <result bundle>
#
# for example `scripts/run-unit-tests-oldest-os.sh 26.5 iPhone-17-Pro "iPhone 17 Pro" <udid>
# DerivedData unit-tests-oldest-os.xcresult`.
#
# 1. Before the tests, checks that the iOS runtime is ready (scripts/wait-for-simulator-runtimes.sh
#    --not-ready) and that the Simulator is listed as available. When not, adds the runtime and the
#    Simulator again (scripts/add-simulator-runtime.sh) and uses the identifier it prints.
# 2. Runs `xcodebuild test -scheme NopeKit-Package`, then the app's unit tests (`xcodebuild test
#    -project App/NopeCamera.xcodeproj -scheme NopeUI`, into <derived data dir>-app and
#    <result bundle>-app.xcresult), on the Simulator by its identifier, never by name and OS
#    ("iOS Simulator (null) doesn't match" was reported for a name and OS, issue #211).
# 3. When that run fails before any test started, with xcodebuild reporting that it found no
#    matching destination or that the Simulator or its runtime isn't available, the Simulator is
#    a runner problem: its runtimes and devices are logged, the runtime and Simulator are added
#    again, and the tests run once more. A run in which a test started is never run again: unit
#    tests have no retry (docs/TESTING.md, "Flaky tests"). A Simulator that xcodebuild found but
#    lists as ineligible because its OS is lower than the deployment target is not a runner
#    problem either: the package no longer supports the oldest OS, so the run fails as it is.
# 4. When the second run also fails that way, or adding the Simulator again fails, the Simulator
#    could not be made ready: the script says so, writes "setup=failed" to the step's outputs
#    (GITHUB_OUTPUT), and exits 1.
#
# After a failed run in which tests started, it logs whether the runtime is still ready: in build
# 46229564115 the runner unmounted the iOS 26.5 runtime under the running tests (issue #199).
set -euo pipefail

usage() { echo "usage: $0 <version> <device type> <device name> <udid> <derived data dir> <result bundle>" >&2; exit 2; }
[[ $# -eq 6 ]] || usage
version=$1 device_type=$2 name=$3 udid=$4 derived=$5 result=$6
[[ $version =~ ^[0-9]+(\.[0-9]+)+$ && -n $udid ]] || usage
scripts=$(cd "$(dirname "$0")" && pwd)
runtime_id="com.apple.CoreSimulator.SimRuntime.iOS-${version//./-}"

setup_failed() { # setup_failed <why>
  echo "::error::Runner problem, not a test failure: $1 No test started."
  [[ -z ${GITHUB_OUTPUT:-} ]] || echo "setup=failed" >>"$GITHUB_OUTPUT"
  exit 1
}

log_state() { # log_state <why>
  echo "::group::Simulator runtimes and devices ($1)"
  "$scripts/with-timeout.sh" 60 xcrun simctl runtime list 2>&1 || echo "(simctl runtime list failed or gave no result within 60 seconds)"
  "$scripts/with-timeout.sh" 60 xcrun simctl list devices 2>&1 || echo "(simctl list devices failed or gave no result within 60 seconds)"
  echo "::endgroup::"
}

# Whether simctl lists the Simulator as available.
listed() {
  # Read in full first: grep -q ends at its first match, and simctl ended by the closed pipe
  # would fail the pipeline (pipefail) though the Simulator is listed.
  local list
  list=$("$scripts/with-timeout.sh" 120 xcrun simctl list devices available 2>/dev/null) || return 1
  grep -qF "($udid)" <<<"$list"
}

# Adds the runtime and the Simulator again; sets udid to the identifier it prints.
readd() {
  local output added
  echo "Adding the iOS $version Simulator runtime and $name again (scripts/add-simulator-runtime.sh)"
  output=$("$scripts/add-simulator-runtime.sh" iOS "$version" "$device_type" "$name" 2>&1) || { echo "$output"; return 1; }
  echo "$output"
  added=$(sed -n 's/^udid=//p' <<<"$output" | tail -1)
  [[ -n $added ]] || return 1
  [[ $added == "$udid" ]] || echo "$name is now $added (was $udid)"
  udid=$added
}

# Whether the log shows a test that started.
test_started() {
  grep -qE "^Test [Cc]ase '.*' (started|passed|failed)|^Test Suite '.*' started|^(◇|✔|✘) Test |^Test .* (started|passed|failed)" "$1"
}

# Whether the log shows that the Simulator was the problem: no matching destination, or the
# Simulator or its runtime not available. Not when xcodebuild lists this Simulator as ineligible
# for its OS being lower than the deployment target: that is the package's, and adding the
# Simulator again can't change it.
simulator_problem() {
  ! grep -iE "deployment target" "$1" | grep -qF "id:$udid" || return 1
  grep -qiE "unable to find a (destination|device) matching|Simulator.*doesn't match|simulator runtime is not available|unable to boot (the )?simulator|device is not available|Failed to prepare device|\(ipc/mig\) server died" "$1"
}

if ! not_ready=$("$scripts/wait-for-simulator-runtimes.sh" --not-ready "$runtime_id") || ! listed; then
  [[ -n $not_ready ]] || not_ready="$name ($udid) isn't listed as available"
  echo "::warning::Before the tests: $not_ready"
  log_state "before the tests"
  readd || setup_failed "the iOS $version Simulator couldn't be added again before the tests."
fi

log=$(mktemp)
trap 'rm -f "$log"' EXIT
# The package's tests, then the app's own unit tests (the NopeUI scheme of the app's project,
# decision 209) on the same Simulator. A part that passed is not run again on the second attempt:
# a test runs once.
app_result="${result%.xcresult}-app.xcresult"
package_passed=no
run() {
  set +e
  if [[ $package_passed == no ]]; then
    rm -rf "$result"
    # At most 6 tests at once, as in build.yml (docs/TESTING.md, "Six tests at once").
    TEST_RUNNER_SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH=6 \
      xcodebuild test -scheme NopeKit-Package -destination "id=$udid" -derivedDataPath "$derived" \
      -resultBundlePath "$result" CODE_SIGNING_ALLOWED=NO 2>&1 | tee "$log"
    status=${PIPESTATUS[0]}
    if (( status != 0 )); then set -e; return; fi
    package_passed=yes
  fi
  rm -rf "$app_result"
  xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI -destination "id=$udid" \
    -derivedDataPath "$derived-app" -resultBundlePath "$app_result" CODE_SIGNING_ALLOWED=NO 2>&1 | tee "$log"
  status=${PIPESTATUS[0]}
  set -e
}

for attempt in 1 2; do
  run
  (( status != 0 )) || exit 0
  if test_started "$log" || ! simulator_problem "$log"; then
    # A test started, or the failure isn't the Simulator's (a build error, for example).
    if not_ready=$("$scripts/wait-for-simulator-runtimes.sh" --not-ready "$runtime_id"); then
      echo "The iOS $version runtime is still ready after the run."
    else
      echo "::warning::The iOS $version runtime isn't ready after the run: $not_ready. The runner may have unmounted it under the tests (docs/TESTING.md, issue #199)."
      log_state "after the run"
    fi
    exit "$status"
  fi
  log_state "no test started: xcodebuild couldn't use the Simulator (attempt $attempt)"
  (( attempt == 1 )) || setup_failed "xcodebuild couldn't use the iOS $version Simulator twice, the second time after it was added again."
  echo "::warning::No test started: xcodebuild couldn't use $name ($udid). Adding it again and running the tests once more."
  readd || setup_failed "the iOS $version Simulator couldn't be added again after xcodebuild couldn't use it."
  "$scripts/wait-for-simulator-runtimes.sh"
done
