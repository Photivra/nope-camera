#!/usr/bin/env bash
# Tests for scripts/watch_ui_test_shards.py: each case builds a small tree (watch UI test
# sources, a shard list and a workflow) and checks the result.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/watch_ui_test_shards.py"
failures=0
check() { # check "name" "got" "want"
  if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: got [$2], want [$3]"; failures=$((failures + 1)); fi
}

sources='import XCTest

final class WatchUITests: XCTestCase {
    func testLaunch() {}
    // func testCommentedOut() {}
    private func helper() {}
}

extension WatchUITests {
    @MainActor
    func testShutter() throws {}
}

@MainActor final class OtherWatchUITests: XCTestCase {
    @MainActor override func testBurst() {}
    private func testNothing() {}
}'

all='# comment
1 WatchUITests/testLaunch 30

2 WatchUITests/testShutter 20
2 OtherWatchUITests/testBurst 15'

workflow_with() { # workflow_with <run name count> <run matrix> <again name count> <again matrix>
  printf '%s\n' 'jobs:' '  ui-tests-watch-run:' "    name: ui-tests-watch \${{ matrix.shard }}/$1" '    strategy:' '      matrix:' \
    "        shard: $2" '  ui-tests-watch-again:' "    name: ui-tests-watch \${{ matrix.shard }}/$3 (second runner)" '    strategy:' \
    '      matrix:' "        shard: $4" '  other:' '    name: other'
}

tree() { # tree "list" ["workflow"] [source text]: a new tree's path
  local d
  d=$(mktemp -d); mkdir -p "$d/App/NopeWatchUITests" "$d/scripts"
  printf '%s\n' "${3:-$sources}" >"$d/App/NopeWatchUITests/W.swift"
  printf '%s\n' "$1" >"$d/scripts/watch-ui-test-shards.txt"
  if [[ -n ${2:-} ]]; then mkdir -p "$d/.github/workflows"; printf '%s\n' "$2" >"$d/.github/workflows/build.yml"; fi
  echo "$d"
}

case_check() { # case_check "want" "name" "list" ["workflow"] [source text]
  local d got
  d=$(tree "$3" "${4:-}" "${5:-}")
  if python3 -I "$script" check "$d" >/dev/null 2>&1; then got=pass; else got=fail; fi
  check "$2" "$got" "$1"
  rm -rf "$d"
}

case_check pass "every test in one shard" "$all"
case_check pass "and the workflow runs both shards in both jobs" "$all" "$(workflow_with 2 '[1, 2]' 2 '[1, 2]')"
case_check fail "an empty list" "# none yet"
case_check fail "a test in no shard" "1 WatchUITests/testLaunch 30
2 WatchUITests/testShutter 20"
case_check fail "a test listed twice" "$all
1 WatchUITests/testShutter 20"
case_check fail "a listed test that doesn't exist" "$all
1 WatchUITests/testGone 5"
case_check fail "a commented-out test is not a test" "$all
1 WatchUITests/testCommentedOut 5"
case_check fail "a gap in the shard numbers" "1 WatchUITests/testLaunch 30
3 WatchUITests/testShutter 20
3 OtherWatchUITests/testBurst 15"
case_check fail "a bad shard number" "x WatchUITests/testLaunch 30
2 WatchUITests/testShutter 20
2 OtherWatchUITests/testBurst 15"
case_check fail "a time that isn't a number" "1 WatchUITests/testLaunch ten
2 WatchUITests/testShutter 20
2 OtherWatchUITests/testBurst 15"
case_check fail "a line without its time" "1 WatchUITests/testLaunch
2 WatchUITests/testShutter 20
2 OtherWatchUITests/testBurst 15"
case_check fail "the workflow runs too few shards" "$all" "$(workflow_with 2 '[1]' 2 '[1, 2]')"
case_check fail "the second runner runs too many shards" "$all" "$(workflow_with 2 '[1, 2]' 2 '[1, 2, 3]')"
case_check fail "a job name has the wrong count" "$all" "$(workflow_with 1 '[1, 2]' 2 '[1, 2]')"
case_check fail "the second runner's name has the wrong count" "$all" "$(workflow_with 2 '[1, 2]' 3 '[1, 2]')"
case_check fail "a test outside a class" "$all" "" 'import XCTest
    func testLaunch() {}'
d=$(mktemp -d)
status=0; python3 -I "$script" check "$d" >/dev/null 2>&1 || status=$?
check "a tree without a list fails" "$status" 1
rm -rf "$d"

d=$(tree "$all" "$(workflow_with 2 '[1, 2]' 2 '[1, 2]')")
check "the check says what it checked" "$(python3 -I "$script" check "$d")" "Watch UI test shards checked: 3 tests in 2 shards"
check "a shard's tests with their target" "$(python3 -I "$script" ids 2 "$d")" \
  "NopeWatchUITests/WatchUITests/testShutter,NopeWatchUITests/OtherWatchUITests/testBurst"
check "the shard count" "$(python3 -I "$script" count "$d")" 2
check "the shard times" "$(python3 -I "$script" times "$d" | tr '\n' ';')" "watch shard 1: 30 s (0 min);watch shard 2: 35 s (1 min);"
status=0; python3 -I "$script" ids 3 "$d" >/dev/null 2>&1 || status=$?
check "a shard that isn't listed" "$status" 1
for bad in "" "nope" "ids" "ids x" "ids 0" "check $d extra"; do
  status=0
  # shellcheck disable=SC2086 # each case is its own argument list
  python3 -I "$script" $bad >/dev/null 2>&1 || status=$?
  check "usage error: '$bad'" "$status" 2
done
check "the current directory is the default root" "$(cd "$d" && python3 -I "$script" count)" 2
rm -rf "$d"

# The repository's own list and workflow.
check "the repository's watch shards check" "$(cd "$here/.." && python3 -I "$script" check >/dev/null 2>&1 && echo pass || echo fail)" pass

if ((failures > 0)); then echo "$failures watch UI test shard test(s) failed"; exit 1; fi
echo "all watch UI test shard tests passed"
