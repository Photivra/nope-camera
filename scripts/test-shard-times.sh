#!/usr/bin/env bash
# Tests for scripts/shard_times.py (issue #335): measured times written into a small shard list,
# and the shards balanced again, with a passing and a failing case for each input it refuses.
# Nothing is built or run on a Simulator.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
failures=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; [[ -z ${2:-} ]] || printf '%s\n' "$2" | sed 's/^/     /'; failures=$((failures + 1)); }
check() { # check <name> <got> <want>
  if [[ $2 == "$3" ]]; then ok "$1"; else bad "$1" "got:  $2"$'\n'"want: $3"; fi
}
times() { python3 -I "$here/shard_times.py" "$@" 2>&1; }

list="$work/shards.txt"
new_list() {
  cat >"$list" <<'EOF'
# A comment, kept.

1 1 A/testOne 100e 50e
2 2 A/testTwo 10e 20e
1 2 B/testThree 30e 30
2 - C/testPhone 5e -
EOF
}
# row <test> <result> <seconds> <device> [mode] [run]
row() { printf '{"test": "%s", "result": "%s", "seconds": %s, "device": "%s", "mode": "%s", "run_id": "%s", "run_attempt": "1"}\n' \
  "$1" "$2" "$3" "$4" "${5:-once}" "${6:-42}"; }

# --- measure ---------------------------------------------------------------------------------
new_list
{ row "A/testOne()" passed 61.2 "iPhone 18 Pro"; row A/testTwo passed 0.2 "iPhone 18 Pro"
  row B/testThree failed 99 "iPhone 18 Pro"; row C/testGone passed 5 "iPhone 18 Pro"; row C/testPhone passed 7 "iPhone 18 Pro"; } >"$work/iphone.jsonl"
{ row A/testOne flaky 70 "iPad Air 11-inch (M4)"; row A/testTwo passed 12 "iPad Air 11-inch (M4)" repeat
  echo; row B/testThree passed 44.01 "iPad Air 11-inch (M4)"; row C/testPhone passed 9 "iPad Air 11-inch (M4)"; } >"$work/ipad.jsonl"
out=$(times measure "$list" "$work/iphone.jsonl" "$work/ipad.jsonl")
check "measure: passing single runs are written, rounded up, at least 1 s, without the e; the rest keep theirs" \
  "$(cat "$list")" "# A comment, kept.

1 1 A/testOne 62 50e
2 2 A/testTwo 1 20e
1 2 B/testThree 30e 45
2 - C/testPhone 7 -"
check "measure: the summary names the run and counts" "$out" \
  "run 42/1: 3 iPhone and 1 iPad times measured
4 results kept their listed time (not a single passing run)
1 tests in the results aren't in the list: C/testGone"
new_list
row A/testOne passed 3 "iPhone 18 Pro" >"$work/one.jsonl"
out=$(times measure "$list" "$work/one.jsonl")
check "measure: no unknown tests, no line about them" "$(wc -l <<<"$out" | tr -d ' ')" 2
printf '{"test": "A/testTwo", "result": "passed", "seconds": 4, "device": "iPhone"}\n' >"$work/nomode.jsonl"
times measure "$list" "$work/nomode.jsonl" >/dev/null
check "measure: a row without a mode or run counts as one run" "$(grep testTwo "$list")" "2 2 A/testTwo 4 20e"

refused() { # refused <name> <message part> <args...>
  local name=$1 part=$2 status=0 out; shift 2
  out=$(times "$@") || status=$?
  check "$name" "$status/$(grep -c -- "$part" <<<"$out")" "1/1"
}
new_list
{ row A/testOne passed 1 iPhone "" 1; row A/testTwo passed 1 iPhone "" 2; } >"$work/two-runs.jsonl"
refused "measure: results from two runs are refused" "more than one run" measure "$list" "$work/two-runs.jsonl"
check "measure: a refused run leaves the list as it was" "$(grep testOne "$list")" "1 1 A/testOne 100e 50e"
refused "measure: a missing results file" "can't be read" measure "$list" "$work/missing.jsonl"
: >"$work/empty.jsonl"
refused "measure: no results" "have no results" measure "$list" "$work/empty.jsonl"
echo 'not json' >"$work/bad.jsonl"
refused "measure: a line that isn't JSON" "isn't JSON" measure "$list" "$work/bad.jsonl"
echo '{"test": "A/testOne", "result": "passed"}' >"$work/short.jsonl"
refused "measure: a line that isn't a result" "isn't a result" measure "$list" "$work/short.jsonl"
echo '[1]' >"$work/array.jsonl"
refused "measure: JSON that isn't an object" "isn't a result" measure "$list" "$work/array.jsonl"
refused "measure: a missing list" "can't be read" measure "$work/missing.txt" "$work/one.jsonl"
echo '1 1 A/testOne 100e' >"$work/short.txt"
refused "measure: a list line with four fields" "isn't a test line" measure "$work/short.txt" "$work/one.jsonl"
echo 'x 1 A/testOne 100e 1' >"$work/shard.txt"
refused "measure: a list line whose shard isn't a number" "isn't a test line" measure "$work/shard.txt" "$work/one.jsonl"
echo '1 x A/testOne 100e 1' >"$work/ipadshard.txt"
refused "measure: a list line whose iPad shard isn't a number" "isn't a test line" measure "$work/ipadshard.txt" "$work/one.jsonl"
echo '1 1 A/testOne 1.5 1' >"$work/time.txt"
refused "measure: a time that isn't whole seconds" "isn't whole seconds" measure "$work/time.txt" "$work/one.jsonl"
echo '# only a comment' >"$work/none.txt"
refused "measure: a list with no tests" "lists no tests" measure "$work/none.txt" "$work/one.jsonl"

echo '1 1 A/testOne 1 -' >"$work/half.txt"
refused "measure: an iPad time of - with an iPad shard" "isn't whole seconds" measure "$work/half.txt" "$work/one.jsonl"
echo '1 - A/testOne 1 2' >"$work/half2.txt"
refused "measure: an iPad shard of - with an iPad time" "isn't a test line" measure "$work/half2.txt" "$work/one.jsonl"

# --- balance ---------------------------------------------------------------------------------
cat >"$list" <<'EOF'
# Balanced on measured times.
1 1 A/t1 10 1
1 1 A/t2 40 1
2 1 A/t3 30 5e
2 2 A/t4 20 5
3 1 A/t5 20 1
1 - A/t6 15 -
EOF
out=$(times balance "$list")
# iPhone, longest first: t2 40 -> 1; t3 30 -> 2; t4 20 -> 3; t5 20 -> 3 (20 < 30); t6 15 -> 2;
# t1 10 -> 1 (40 < 45). t6 runs on iPhone only and stays out of the iPad balance.
# iPad: t3 5 -> 1; t4 5 -> 2; then t1, t2 and t5 (1 s each, in the list's order) each go to the
# shard with less time, the lower-numbered one on a tie: 1, 2, 1.
check "balance: longest first into the shard with the least time, keeping the shard count and times" \
  "$(cat "$list")" "# Balanced on measured times.
1 1 A/t1 10 1
1 2 A/t2 40 1
2 1 A/t3 30 5e
3 2 A/t4 20 5
3 1 A/t5 20 1
2 - A/t6 15 -"
check "balance: the summary gives each shard's time and the spread" "$out" \
  "iPhone shard 1: 50 s (1 min)
iPhone shard 2: 45 s (1 min)
iPhone shard 3: 40 s (1 min)
iPhone: the longest shard is 1.25 × the shortest
iPad shard 1: 7 s (0 min)
iPad shard 2: 6 s (0 min)
iPad: the longest shard is 1.17 × the shortest"
# With two numbers the tests go into that many shards on each device: two on iPhone, one on iPad.
# iPhone: t2 40 -> 1; t3 30 -> 2; t4 20 -> 2 (30 < 40); t5 20 -> 1 (40 < 50); t6 15 -> 2
# (50 < 60); t1 10 -> 1 (60 < 65).
out=$(times balance "$list" 2 1)
check "balance: two numbers set each device's shard count" \
  "$(cat "$list")" "# Balanced on measured times.
1 1 A/t1 10 1
1 1 A/t2 40 1
2 1 A/t3 30 5e
2 1 A/t4 20 5
1 1 A/t5 20 1
2 - A/t6 15 -"
check "balance: the summary names the new shards" "$out" \
  "iPhone shard 1: 70 s (1 min)
iPhone shard 2: 65 s (1 min)
iPhone: the longest shard is 1.08 × the shortest
iPad shard 1: 13 s (0 min)
iPad: the longest shard is 1.00 × the shortest"
for counts in "0 1" "2 x" "-1 2" "1.5 2"; do
  # shellcheck disable=SC2086
  refused "balance: the shard counts '$counts'" "two whole numbers of at least 1" balance "$list" $counts
done
echo '1 1 A/t1 0 0' >"$work/zero.txt"
out=$(times balance "$work/zero.txt")
check "balance: a shard of no time has no spread" "$(grep -c "no spread" <<<"$out")" 2
echo '1 - A/t1 3 -' >"$work/phone.txt"
refused "balance: a list with no iPad test" "has no iPad tests" balance "$work/phone.txt"
refused "balance: a missing list" "can't be read" balance "$work/missing.txt"

# --- usage -----------------------------------------------------------------------------------
for args in "" "measure $list" "balance" "balance $list extra" "balance $list 1 2 3" "other $list"; do
  status=0; times $args >/dev/null || status=$?
  check "usage: '$args' is refused" "$status" 2
done

# Imported, the module runs nothing and exposes its commands.
printf 'import sys\nsys.path.insert(0, sys.argv[1])\nimport shard_times\nprint(callable(shard_times.main))\n' >"$work/imports.py"
check "import: nothing runs on import" "$(python3 -I "$work/imports.py" "$here")" True

# The list in the repository is one the script reads and writes back unchanged when balanced on
# the shards it has: only the shard numbers may move.
cp "$here/ui-test-shards.txt" "$work/repo.txt"
times balance "$work/repo.txt" >/dev/null
check "balance: the repository's list keeps every test, time and comment" \
  "$(awk '/^#|^$/ { print; next } { print $3, $4, $5 }' "$work/repo.txt")" \
  "$(awk '/^#|^$/ { print; next } { print $3, $4, $5 }' "$here/ui-test-shards.txt")"

if ((failures > 0)); then echo "$failures shard time test(s) failed"; exit 1; fi
echo "all shard time tests passed"
