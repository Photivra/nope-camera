#!/usr/bin/env bash
# Waits, before a Simulator is booted, until the runner has finished remounting its Simulator
# runtime disk images:
#
#   scripts/wait-for-simulator-runtimes.sh
#   scripts/wait-for-simulator-runtimes.sh --not-ready <runtime identifier>…
#   scripts/wait-for-simulator-runtimes.sh --until-ready <runtime identifier>…
#
# --not-ready prints a line with the state of each named runtime that isn't ready, and exits 1
# when there is one. A runtime is ready when `simctl runtime list` shows its disk image as Ready
# and `simctl list runtimes` as available. --until-ready checks that every
# SIMULATOR_RUNTIME_POLL_SECONDS (default 30) for up to SIMULATOR_RUNTIME_READY_SECONDS (default
# 300) and exits 1, with the states, when a runtime still isn't ready. This is the one readiness
# test: scripts/add-simulator-runtime.sh uses it before it creates a Simulator on a runtime, and
# the wait below for a runtime the job downloaded uses it too.
#
# On the GitHub macOS runner the Simulator's disk image service mounts each runtime when the
# job first uses the Simulator. On some runners a mount fails at that moment ("Disk image
# operation failed with error code 153") and the runtime is mounted from a plain disk image
# under /Library/Developer/CoreSimulator/Volumes instead. Minutes later the service mounts it
# again the usual way and unmounts the first mount, also when a Simulator is running on it: in
# builds 44124454610 and 44149517211 that ended the Simulator's host process (SimLaunchHost)
# and every booted Simulator with it, and once left the iOS runtime under test unavailable
# (docs/TESTING.md, "Simulator runtime disk images on the runner"). In the 14 result bundles we
# have, the last such unmount came 716 seconds after the service started, and the two jobs with
# a runtime mounted this way at the start were the two whose host process crashed.
#
# So: when a runtime is mounted under that directory, other than the ones named in
# SIMULATOR_RUNTIMES_ON_DISK_IMAGES (runtime identifiers, space separated: the runtimes the
# runner image mounts that way in every job), this waits until SIMULATOR_RUNTIME_SETTLE_SECONDS
# (default 750) have passed since the job first used simctl, while nothing is booted. Otherwise
# it returns at once. The first call in a job notes the time in a file (SIMULATOR_FIRST_USE_FILE,
# by default in the runner's temporary directory), so a later call, before a second attempt to
# prepare the Simulator, waits only for what is left. Call it before the job's first use of
# simctl, since the service starts then. Its own simctl calls have a time limit.
#
# A runtime the job downloaded (scripts/add-simulator-runtime.sh records it in
# SIMULATOR_ADDED_RUNTIMES_FILE) is waited for too, up to SIMULATOR_RUNTIME_READY_SECONDS (default
# 300), until `simctl runtime list` shows its disk image as Ready and `simctl list runtimes` as
# available: in the 1.0.0 release run the watchOS 26 job's downloaded runtime went away while the
# runtimes the image mounts looked as expected (issue #163). When it isn't ready by then, this
# says so with the runtime's state and returns: preparing the Simulator then fails, and the job's
# next try adds the runtime again.
set -euo pipefail

settle=${SIMULATOR_RUNTIME_SETTLE_SECONDS:-750}
poll=${SIMULATOR_RUNTIME_POLL_SECONDS:-30}
ready_limit=${SIMULATOR_RUNTIME_READY_SECONDS:-300}
expected=${SIMULATOR_RUNTIMES_ON_DISK_IMAGES:-}
scripts=$(cd "$(dirname "$0")" && pwd)
now() { date +%s; }

# The named runtimes that aren't ready, one per line with their state (see above).
not_ready() { # not_ready <runtime identifier>…
  (( $# > 0 )) || return 0
  local images runtimes
  images=$("$scripts/with-timeout.sh" 120 xcrun simctl runtime list -j 2>/dev/null) || images='{}'
  runtimes=$("$scripts/with-timeout.sh" 120 xcrun simctl list runtimes -j 2>/dev/null) || runtimes='{}'
  python3 -c '
import json, sys
wanted = sys.argv[3:]
try:
    images = json.loads(sys.argv[1]) or {}
except ValueError:
    images = {}
try:
    runtimes = (json.loads(sys.argv[2]) or {}).get("runtimes", [])
except ValueError:
    runtimes = []
for runtime in wanted:
    states = [i.get("state", "?") for i in images.values() if i.get("runtimeIdentifier") == runtime]
    available = any(r.get("identifier") == runtime and r.get("isAvailable") for r in runtimes)
    if "Ready" not in states or not available:
        print(runtime + ": disk image " + (", ".join(states) or "not listed") + "; " + ("available" if available else "not available"))
' "$images" "$runtimes" "$@"
}

# Waits until the named runtimes are ready, up to ready_limit seconds. Prints what it waits for;
# returns 1, with the states, when one still isn't ready.
until_ready() { # until_ready <runtime identifier>…
  local waiting started
  waiting=$(not_ready "$@")
  [[ -n $waiting ]] || return 0
  echo "Waiting up to $ready_limit seconds for the Simulator runtime to be ready:"
  echo "$waiting"
  started=$(now)
  while [[ -n $waiting ]] && (( $(now) - started < ready_limit )); do
    sleep "$poll"
    waiting=$(not_ready "$@")
  done
  if [[ -n $waiting ]]; then
    echo "A Simulator runtime isn't ready after $ready_limit seconds:"
    echo "$waiting"
    return 1
  fi
  echo "Simulator runtime ready after $(( $(now) - started )) seconds"
}

case ${1:-} in
  --not-ready)
    shift; (( $# > 0 )) || { echo "usage: $0 --not-ready <runtime identifier>..." >&2; exit 2; }
    waiting=$(not_ready "$@"); [[ -z $waiting ]] || { echo "$waiting"; exit 1; }; exit 0 ;;
  --until-ready)
    shift; (( $# > 0 )) || { echo "usage: $0 --until-ready <runtime identifier>..." >&2; exit 2; }
    until_ready "$@"; exit ;;
  "") ;;
  *) echo "usage: $0 [--not-ready | --until-ready <runtime identifier>...]" >&2; exit 2 ;;
esac

first_use=${SIMULATOR_FIRST_USE_FILE:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/nope-simulator-first-use}
if [[ -s $first_use && $(cat "$first_use") =~ ^[0-9]+$ ]]; then
  started=$(cat "$first_use")
else
  started=$(now)
  echo "$started" >"$first_use" 2>/dev/null || true
fi

# The runtimes mounted from a plain disk image that aren't expected to be, one per line.
unsettled() {
  "$scripts/with-timeout.sh" 120 xcrun simctl runtime list -j 2>/dev/null | python3 -c '
import json, sys
expected = set(sys.argv[1].split())
try:
    images = json.load(sys.stdin)
except ValueError:
    sys.exit()
for image in images.values():
    mount = image.get("mountPath") or ""
    runtime = image.get("runtimeIdentifier") or ""
    if mount.startswith("/Library/Developer/CoreSimulator/Volumes/") and runtime not in expected:
        print(runtime + " (" + str(image.get("build")) + ") at " + mount)
' "$expected"
}

# The runtimes this job downloaded (scripts/add-simulator-runtime.sh records them).
record=${SIMULATOR_ADDED_RUNTIMES_FILE:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/nope-simulator-added-runtimes}
downloaded=()
if [[ -s $record ]]; then
  while IFS= read -r runtime; do [[ -n $runtime ]] && downloaded+=("$runtime"); done \
    < <(awk -F'\t' '$6 == 1 { print $5 }' "$record" | sort -u)
fi
if (( ${#downloaded[@]} > 0 )); then
  if [[ -z $(not_ready "${downloaded[@]}") ]]; then
    echo "Downloaded Simulator runtimes: ready"
  elif ! until_ready "${downloaded[@]}"; then
    echo "::warning::A Simulator runtime this job downloaded isn't ready after $ready_limit seconds (its state is above)."
  fi
fi

# Read twice, a few seconds apart: the service is still mounting when it has just started.
first=$(unsettled)
sleep "${SIMULATOR_RUNTIME_FIRST_LOOK_SECONDS:-5}"
first=$(printf '%s\n%s\n' "$first" "$(unsettled)" | sort -u | sed '/^$/d')
if [[ -z $first ]]; then
  echo "Simulator runtimes: mounted as expected"
  exit 0
fi
echo "::warning::Simulator runtime mounted from a plain disk image; waiting up to $settle seconds for the runner to remount it before booting a Simulator:"
echo "$first"
while (( $(now) - started < settle )); do
  sleep "$poll"
  state=$(unsettled)
  echo "After $(( $(now) - started )) seconds: ${state:-none mounted from a plain disk image}"
done
echo "Simulator runtimes: $(( $(now) - started )) seconds since the job first used simctl"
