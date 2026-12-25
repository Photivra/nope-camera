#!/usr/bin/env bash
# Runs a command and passes its output through. If the command prints nothing for <quiet seconds>,
# it records what the test processes are doing, stops the command and exits 124 (issue #379).
#
#   scripts/run-with-watchdog.sh <quiet seconds> <command> [argument ...]
#
# Twice on GitHub's runner the package's unit tests stopped printing in the NopeSigning suites
# and ran into the job's 30-minute limit, with no trace of the test that waited; on a Mac they
# passed 5 times in 5. When the output stops for too long, the watchdog samples every `xctest`
# process with `sample` and prints the Simulator's recent log of it, so the next hang names the
# waiting code, and the job ends with that record instead of at its limit with none.
# WATCHDOG_DIAGNOSE replaces those diagnostics with another command, and WATCHDOG_GRACE the 30 seconds
# a command gets to end after the stop (the tests use both).
# Uses only what macOS's bash 3.2 has (CI's `bash` is /bin/bash): the command writes to a file,
# and the script copies each new part of it to its own output once a second, so no `read -t`
# status is involved (bash 3.2's timeout status is 1, the same as the end of the input).
set -uo pipefail

if [[ $# -lt 2 || ! $1 =~ ^[1-9][0-9]*$ ]]; then
  echo "usage: scripts/run-with-watchdog.sh <quiet seconds> <command> [argument ...]" >&2
  exit 2
fi
quiet_limit=$1
shift

diagnose() {
  if [[ -n ${WATCHDOG_DIAGNOSE:-} ]]; then
    bash -c "$WATCHDOG_DIAGNOSE"
    return
  fi
  local pid
  for pid in $(pgrep -x xctest); do
    echo "--- sample of xctest $pid"
    sample "$pid" 10 2>&1
  done
  echo "--- the Simulator's log of xctest, last 5 minutes"
  xcrun simctl spawn booted log show --last 5m --style compact --predicate 'process == "xctest"' 2>&1 | tail -n 300
}

work=$(mktemp -d)
log="$work/output"
: >"$log"
printed=0

# Prints what the command has written since the last call.
print_new_output() {
  local size
  size=$(wc -c <"$log" | tr -d ' ')
  if (( size > printed )); then
    tail -c "+$((printed + 1))" "$log" | head -c "$((size - printed))"
    printed=$size
  fi
}

"$@" >"$log" 2>&1 &
command_pid=$!
# On the way out, end the command if it still runs.
end_all() {
  kill "$command_pid" 2>/dev/null
  rm -rf "$work"
}
trap end_all EXIT

quiet_since=$SECONDS
stopped=0
while kill -0 "$command_pid" 2>/dev/null; do
  sleep 1
  before=$printed
  print_new_output
  if (( printed > before )); then
    quiet_since=$SECONDS
  elif (( SECONDS - quiet_since >= quiet_limit )); then
    echo
    echo "### The command printed nothing for $quiet_limit seconds; recording what the tests are doing (issue #379)."
    diagnose
    stopped=1
    # Its direct children too (a shell's command, xcodebuild's helpers), so none keeps running;
    # the command first, so it can't go on once a child has ended.
    children=$(pgrep -P "$command_pid")
    kill "$command_pid" 2>/dev/null
    [[ -n $children ]] && kill $children 2>/dev/null
    # A command that ignores the stop is ended later. Waited for here, not in the background: a
    # background wait ended while it started could leave its `sleep` running after this script.
    grace_end=$((SECONDS + ${WATCHDOG_GRACE:-30}))
    while kill -0 "$command_pid" 2>/dev/null && (( SECONDS < grace_end )); do sleep 1; done
    kill -9 "$command_pid" 2>/dev/null
    break
  fi
done

wait "$command_pid"
command_status=$?
print_new_output
if (( stopped )); then
  echo "### Stopped after $quiet_limit seconds with no output."
  exit 124
fi
exit "$command_status"
