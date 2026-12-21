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
# WATCHDOG_DIAGNOSE replaces those diagnostics with another command (the tests use it).
# Uses only what macOS's bash 3.2 has: a named pipe instead of `$!` after process substitution,
# and `read -t` with whole seconds.
set -uo pipefail

if [[ $# -lt 2 || ! $1 =~ ^[1-9][0-9]*$ ]]; then
  echo "usage: scripts/run-with-watchdog.sh <quiet seconds> <command> [argument ...]" >&2
  exit 2
fi
quiet_limit=$1
shift

# How often the reader wakes while the command is quiet: every 5 seconds, or sooner for a short limit.
check_every=5
(( quiet_limit < check_every )) && check_every=$quiet_limit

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
trap 'rm -rf "$work"' EXIT
mkfifo "$work/output"

"$@" >"$work/output" 2>&1 &
command_pid=$!

quiet_since=$SECONDS
stopped=0
while true; do
  line=
  read_status=0
  IFS= read -r -t "$check_every" line || read_status=$?
  if (( read_status == 0 )); then
    printf '%s\n' "$line"
    quiet_since=$SECONDS
    continue
  fi
  if (( read_status <= 128 )); then
    # The end of the output; print a last line that has no newline.
    [[ -n $line ]] && printf '%s\n' "$line"
    break
  fi
  # The read timed out. Keep any part of a line it got.
  if [[ -n $line ]]; then
    printf '%s' "$line"
    quiet_since=$SECONDS
  fi
  if (( SECONDS - quiet_since >= quiet_limit )); then
    echo
    echo "### The command printed nothing for $quiet_limit seconds; recording what the tests are doing (issue #379)."
    diagnose
    stopped=1
    kill "$command_pid" 2>/dev/null
    # A command that ignores the stop is ended 30 seconds later.
    ( sleep 30; kill -9 "$command_pid" 2>/dev/null ) >/dev/null 2>&1 &
    killer_pid=$!
    break
  fi
done <"$work/output"

wait "$command_pid"
command_status=$?
[[ -n ${killer_pid:-} ]] && kill "$killer_pid" 2>/dev/null
if (( stopped )); then
  echo "### Stopped after $quiet_limit seconds with no output."
  exit 124
fi
exit "$command_status"
