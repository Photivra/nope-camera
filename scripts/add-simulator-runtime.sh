#!/usr/bin/env bash
# Makes an older Simulator runtime available, with a Simulator on it, so CI can test the oldest
# supported iOS and watchOS (iOS, iPadOS and watchOS 26; AGENTS.md, "Code") on the Xcode 27
# runner, which has only the 27 runtimes (docs/TESTING.md, "Continuous integration"):
#
#   scripts/add-simulator-runtime.sh <iOS|watchOS> <version> <device type> <device name>
#
# for example `scripts/add-simulator-runtime.sh iOS 26.5 iPhone-17-Pro "iPhone 17 Pro"`.
#
# 1. When no runtime of that platform and version is installed, downloads Apple's with
#    `xcodebuild -downloadPlatform <platform> -buildVersion <version> -architectureVariant arm64`
#    (Xcode's documented way to add a Simulator runtime; the download comes from Apple), once
#    more when the first download fails.
# 2. Waits until the runtime is ready: its disk image Ready and the runtime available
#    (scripts/wait-for-simulator-runtimes.sh --until-ready, up to SIMULATOR_RUNTIME_READY_SECONDS,
#    default 300). A runtime that has just been downloaded is often listed but not yet available,
#    and a device created on it then was unavailable (issue #211). When it isn't ready in time,
#    the script fails with its state.
# 3. When no available Simulator of that name runs on the runtime, creates one of the device
#    type (`com.apple.CoreSimulator.SimDeviceType.<device type>`), and confirms that simctl lists
#    it as available with no availability error; when not, deletes that new device and creates it
#    once more, and fails when the second one isn't available either.
#
# It prints the Simulator's identifier ("udid=…") and in a GitHub Actions step writes it to the
# step's outputs. It records the platform, version, device type, name and runtime, and whether it
# downloaded the runtime, in a file (SIMULATOR_ADDED_RUNTIMES_FILE, by default in the runner's
# temporary directory), so that scripts/run-ui-test-shard.sh and scripts/run-watch-ui-tests.sh can
# run it again before they prepare a Simulator once more, and
# scripts/wait-for-simulator-runtimes.sh can wait until a downloaded runtime is ready. Run again,
# it downloads a runtime that is no longer available and creates a device that is no longer
# there (issues #163, #164). The runtime isn't cached between jobs: at 4 to 9 GB it doesn't fit the
# repository's cache.
#
# Its simctl calls are the job's first use of the Simulator, which starts the runner's disk image
# service, so before the first one it notes the time in the file that
# scripts/wait-for-simulator-runtimes.sh counts from (SIMULATOR_FIRST_USE_FILE, the same default),
# unless an earlier step noted it. A simctl call that gives no result within its time limit is
# tried once more, and then ends the script with a message that says so.
set -euo pipefail

usage() { echo "usage: $0 <iOS|watchOS> <version> <device type> <device name>" >&2; exit 2; }
[[ $# -eq 4 ]] || usage
platform=$1 version=$2 device_type=$3 name=$4
[[ $platform =~ ^(iOS|watchOS)$ && $version =~ ^[0-9]+(\.[0-9]+)+$ ]] || usage
scripts=$(cd "$(dirname "$0")" && pwd)
limited() { "$scripts/with-timeout.sh" "$@"; }

# The job's first use of simctl (scripts/wait-for-simulator-runtimes.sh counts from it).
first_use=${SIMULATOR_FIRST_USE_FILE:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/nope-simulator-first-use}
if ! [[ -s $first_use && $(cat "$first_use") =~ ^[0-9]+$ ]]; then
  date +%s >"$first_use" 2>/dev/null || true
fi

# Runs `xcrun simctl <arguments…>` with a 120-second limit, once more when it fails, and prints
# its output. When both tries fail it says why and returns 1.
simctl_query() {
  local attempt status output
  for attempt in 1 2; do
    status=0
    output=$(limited 120 xcrun simctl "$@") || status=$?
    if (( status == 0 )); then
      printf '%s\n' "$output"
      return 0
    fi
    if (( status == 124 )); then
      echo "simctl $* gave no result within 120 seconds (attempt $attempt)" >&2
    else
      echo "simctl $* failed with status $status (attempt $attempt)" >&2
    fi
  done
  echo "error: simctl $* failed twice; the Simulator service may not have started on this runner" >&2
  return 1
}

# The identifier of the installed runtime of this platform and version, or nothing; an available
# one first. With "available", only an available one.
runtime() { # runtime [available]
  local list
  list=$(simctl_query list runtimes -j) || return 1
  python3 -c '
import json, sys
platform, version, only_available = sys.argv[1], sys.argv[2], sys.argv[3] == "available"
found = [r for r in json.load(sys.stdin)["runtimes"]
         if r.get("platform") == platform and r.get("version") == version]
found.sort(key=lambda r: not r.get("isAvailable"))
for runtime in found:
    if runtime.get("isAvailable") or not only_available:
        print(runtime["identifier"]); sys.exit()
' "$platform" "$version" "${1:-any}" <<<"$list"
}

id=$(runtime available)
downloaded=0
if [[ -z $id ]]; then
  downloaded=1
  for attempt in 1 2; do
    echo "Downloading the $platform $version Simulator runtime (attempt $attempt)"
    if limited 2400 xcodebuild -downloadPlatform "$platform" -buildVersion "$version" -architectureVariant arm64; then
      break
    fi
  done
  # Listed, but maybe not available yet: the wait below is for that.
  id=$(runtime)
fi
[[ -n $id ]] || { echo "error: no $platform $version Simulator runtime after the download" >&2; exit 1; }
echo "Runtime: $id"
if ! "$scripts/wait-for-simulator-runtimes.sh" --until-ready "$id"; then
  echo "error: the $platform $version Simulator runtime ($id) isn't ready, so no Simulator can run on it" >&2
  exit 1
fi

# The available Simulator of this name on the runtime, or nothing.
device() {
  local list
  list=$(simctl_query list devices available -j) || return 1
  python3 -c '
import json, sys
name, runtime = sys.argv[1], sys.argv[2]
for device in json.load(sys.stdin)["devices"].get(runtime, []):
    if device["name"] == name:
        print(device["udid"]); sys.exit()
' "$name" "$id" <<<"$list"
}

# Nothing when simctl lists the device as available with no availability error; otherwise why not.
unavailable() { # unavailable <udid>
  local list
  list=$(simctl_query list devices -j) || { echo "simctl list devices failed"; return 0; }
  python3 -c '
import json, sys
udid = sys.argv[1]
for devices in json.load(sys.stdin)["devices"].values():
    for device in devices:
        if device.get("udid") == udid:
            error = device.get("availabilityError") or ""
            if not device.get("isAvailable") or error:
                print("not available" + (": " + error if error else ""))
            sys.exit()
print("not listed")
' "$1" <<<"$list"
}

udid=$(device)
if [[ -z $udid ]]; then
  for attempt in 1 2; do
    udid=$(simctl_query create "$name" "com.apple.CoreSimulator.SimDeviceType.$device_type" "$id")
    echo "Created $name ($udid) on $id"
    why=$(unavailable "$udid")
    [[ -n $why ]] || break
    echo "$name ($udid) is $why (attempt $attempt)" >&2
    simctl_query delete "$udid" >/dev/null || true
    if (( attempt == 2 )); then
      echo "error: $name on $id is $why after it was created twice" >&2
      exit 1
    fi
  done
fi
echo "udid=$udid"
if [[ -n ${GITHUB_OUTPUT:-} ]]; then echo "udid=$udid" >>"$GITHUB_OUTPUT"; fi

# The record (tab separated): platform, version, device type, name, runtime, downloaded (0 or 1;
# 1 once any run of this script downloaded it). One line per platform, version and name.
record=${SIMULATOR_ADDED_RUNTIMES_FILE:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/nope-simulator-added-runtimes}
if [[ -s $record ]]; then
  previous=$(awk -F'\t' -v p="$platform" -v v="$version" -v n="$name" '$1 == p && $2 == v && $4 == n { d = $6 } END { print d }' "$record")
  [[ $previous != 1 ]] || downloaded=1
  others=$(awk -F'\t' -v p="$platform" -v v="$version" -v n="$name" '!($1 == p && $2 == v && $4 == n)' "$record")
else
  others=
fi
{ [[ -z $others ]] || printf '%s\n' "$others"
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$platform" "$version" "$device_type" "$name" "$id" "$downloaded"
} >"$record.new" 2>/dev/null && mv "$record.new" "$record" || echo "::warning::Couldn't record the added runtime in $record"
