#!/usr/bin/env bash
# Tests for scripts/run-with-watchdog.sh (issue #379), in repo-checks: the output passes through,
# the command's exit status is kept, a command that goes quiet is stopped with the diagnostics and
# exit 124, a slow but steady command is not stopped, and a bad call is refused.
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
watchdog="$here/run-with-watchdog.sh"
failures=0
check() { # check "name" "got" "want"
  if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: got [$2], want [$3]"; failures=$((failures + 1)); fi
}
contains() { # contains "name" "text" "part"
  if [[ $2 == *"$3"* ]]; then echo "ok   $1"; else echo "FAIL $1: [$3] not in [$2]"; failures=$((failures + 1)); fi
}
lacks() { # lacks "name" "text" "part"
  if [[ $2 != *"$3"* ]]; then echo "ok   $1"; else echo "FAIL $1: [$3] in [$2]"; failures=$((failures + 1)); fi
}

export WATCHDOG_DIAGNOSE='echo DIAGNOSED'

out=$("$watchdog" 5 bash -c 'echo one; echo two >&2; printf three'); status=$?
check "output and errors pass through, with a last line that has no newline" "$out" $'one\ntwo\nthree'
check "a command that ends well exits 0" "$status" 0

out=$("$watchdog" 5 bash -c 'echo failing; exit 3'); status=$?
check "the command's exit status is kept" "$status" 3
lacks "a command that ends doesn't run the diagnostics" "$out" DIAGNOSED

start=$SECONDS
# A length no other program sleeps for: the check below looks at every process of the computer.
nap="30.$$"
out=$("$watchdog" 2 bash -c "echo started; sleep $nap; echo never"); status=$?
check "a quiet command is stopped with exit 124" "$status" 124
contains "the output before the stop is kept" "$out" started
contains "the diagnostics run" "$out" DIAGNOSED
contains "the stop is explained" "$out" "printed nothing for 2 seconds"
lacks "the command doesn't go on after the stop" "$out" never
sleep 1
check "the stopped command's children are ended too" "$(pgrep -f "sleep $nap; echo never" | wc -l | tr -d ' ')$(pgrep -fx "sleep $nap" | wc -l | tr -d ' ')" 00
check "it stops soon after the quiet limit" "$(( SECONDS - start < 10 ))" 1

start=$SECONDS
out=$(WATCHDOG_GRACE=2 "$watchdog" 2 bash -c 'trap "" TERM; echo started; while :; do sleep 1; done'); status=$?
check "a command that ignores the stop is ended all the same" "$status" 124
check "it is ended soon after its time to end" "$(( SECONDS - start < 12 ))" 1

# The command prints every second for longer than the limit. The watchdog looks once a second and
# counts whole seconds, so with a limit of 2 one late look on a busy runner was read as two quiet
# seconds (run 52201991884); 4 leaves room for that, and the 6 seconds still pass the limit.
out=$("$watchdog" 4 bash -c 'for i in 1 2 3 4 5 6; do echo "tick $i"; sleep 1; done'); status=$?
check "a command that keeps printing is not stopped" "$status" 0
contains "its whole output passes through" "$out" "tick 6"

out=$("$watchdog" 4 bash -c 'printf part; for w in " of" " a" " line" " that" " ends"; do sleep 1; printf "%s" "$w"; done; echo; sleep 1; echo done'); status=$?
check "a line written in parts counts as output" "$status" 0
contains "the parts of a line are kept together" "$out" "part of a line that ends"

out=$("$watchdog" 2>&1); status=$?
check "no arguments are refused" "$status" 2
out=$("$watchdog" 0 true 2>&1); status=$?
check "a quiet limit of 0 is refused" "$status" 2
out=$("$watchdog" soon true 2>&1); status=$?
check "a quiet limit that isn't a number is refused" "$status" 2
contains "the refusal shows the usage" "$out" "usage:"

if (( failures )); then
  echo "$failures watchdog test(s) failed"
  exit 1
fi
echo "all watchdog tests passed"
