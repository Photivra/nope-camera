#!/usr/bin/env bash
# Tests for scripts/ui-test-shards.sh, the classification and second-run rules of
# scripts/ui-test-run-lib.sh, the on-demand modes of scripts/run-ui-test-shard.sh and
# scripts/run-watch-ui-tests.sh, scripts/flaky-tests.sh, scripts/stop-simulator-push.sh,
# scripts/stop-simulator-background-tasks.sh, scripts/wait-for-simulator-runtimes.sh,
# scripts/with-timeout.sh, scripts/prepare-simulator.sh and scripts/add-simulator-runtime.sh:
# each case builds a small tree, log or stand-in and checks the result.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/ui-test-shards.sh"
failures=0
# The tests set how often a test runs themselves (scripts/ui-test-run-lib.sh).
unset NOPE_UI_TEST_RETRY NOPE_UI_TEST_SECOND_RUN NOPE_UI_TEST_REPEAT SIMULATOR_RUNTIME_SETTLE_SECONDS
# The cases run as on GitHub Actions, which runs each test once as a Mac does, unless a case says
# otherwise (env -u GITHUB_ACTIONS: a run on a Mac).
export GITHUB_ACTIONS=true
# Nothing here reads or writes the runner's record of added runtimes.
SIMULATOR_ADDED_RUNTIMES_FILE=$(mktemp)
export SIMULATOR_ADDED_RUNTIMES_FILE
trap 'rm -f "$SIMULATOR_ADDED_RUNTIMES_FILE"' EXIT
check() { # check "name" "got" "want"
  if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: got [$2], want [$3]"; failures=$((failures + 1)); fi
}

tests='import XCTest

final class FirstUITests: XCTestCase {
    func testOne() {}
    // func testCommentedOut() {}
    private func helper() {}
}

extension FirstUITests {
    @MainActor
    func testTwo() throws {}
}

@MainActor final class SecondUITests: XCTestCase {
    @MainActor @available(iOS 26, *) override func testThree() {}
    private func testNothing() {}
}'

case_tree() { # case_tree "want" "name" "shard list" [mode args…]
  local want=$1 name=$2 shards=$3 d got
  shift 3
  d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/scripts"
  printf '%s\n' "$tests" >"$d/App/NopeAppUITests/A.swift"
  printf '%s\n' "$shards" >"$d/scripts/ui-test-shards.txt"
  if "$script" "${@:-check}" "$d" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}

# Two iPhone shards and one iPad shard.
all='# comment
1 1 FirstUITests/testOne 10 12
2 1 FirstUITests/testTwo 20e 22

2 1 SecondUITests/testThree 30 32e'

case_tree pass "every test in one shard per device" "$all"
case_tree fail "an empty list" "# no shards yet"
case_tree fail "a test in no shard" "1 1 FirstUITests/testOne 10 12
2 1 FirstUITests/testTwo 20 22"
case_tree fail "a test listed twice" "$all
1 1 FirstUITests/testTwo 20 22"
case_tree fail "a listed test that doesn't exist" "$all
1 1 FirstUITests/testGone 5 5"
case_tree fail "a commented-out test is not a test" "$all
1 1 FirstUITests/testCommentedOut 5 5"
case_tree fail "a test listed under the wrong class" "1 1 FirstUITests/testOne 10 12
2 1 SecondUITests/testTwo 20 22
2 1 SecondUITests/testThree 30 32"
case_tree fail "a gap in the iPhone shard numbers" "1 1 FirstUITests/testOne 10 12
3 1 FirstUITests/testTwo 20 22
3 1 SecondUITests/testThree 30 32"
case_tree fail "a gap in the iPad shard numbers" "1 1 FirstUITests/testOne 10 12
2 3 FirstUITests/testTwo 20 22
2 3 SecondUITests/testThree 30 32"
case_tree fail "a bad shard number" "x 1 FirstUITests/testOne 10 12
2 1 FirstUITests/testTwo 20 22
2 1 SecondUITests/testThree 30 32"
case_tree fail "a line without the iPad shard" "1 FirstUITests/testOne 10 12
2 1 FirstUITests/testTwo 20 22
2 1 SecondUITests/testThree 30 32"
case_tree fail "a time that isn't a number" "1 1 FirstUITests/testOne ten 12
2 1 FirstUITests/testTwo 20 22
2 1 SecondUITests/testThree 30 32"
case_tree pass "arguments of an iPhone shard" "$all" args iphone 2
case_tree pass "arguments of the iPad shard" "$all" args ipad 1
case_tree fail "arguments of a shard that doesn't exist" "$all" args iphone 3
case_tree fail "arguments of an iPad shard that doesn't exist" "$all" args ipad 2
case_tree fail "arguments without a device" "$all" args 2
case_tree pass "the number of a device's shards" "$all" count ipad

# A test that runs on iPhone only (issue #332): "-" for its iPad shard and its iPad time.
phone_only='1 1 FirstUITests/testOne 10 12
2 - FirstUITests/testTwo 20e -
2 1 SecondUITests/testThree 30 32e'
case_tree pass "a test on iPhone only" "$phone_only"
case_tree fail "an iPad shard of - with an iPad time" "1 1 FirstUITests/testOne 10 12
2 - FirstUITests/testTwo 20 22
2 1 SecondUITests/testThree 30 32"
case_tree fail "an iPad time of - with an iPad shard" "1 1 FirstUITests/testOne 10 12
2 1 FirstUITests/testTwo 20 -
2 1 SecondUITests/testThree 30 32"
case_tree fail "an iPhone shard of -" "1 1 FirstUITests/testOne 10 12
- 1 FirstUITests/testTwo - 22
2 1 SecondUITests/testThree 30 32"
case_tree fail "every test on iPhone only leaves no iPad shard" "1 - FirstUITests/testOne 10 -
2 - FirstUITests/testTwo 20 -
2 - SecondUITests/testThree 30 -"
status=0; "$script" ipad-ids >/dev/null 2>&1 || status=$?
check "ipad-ids without ids is refused" "$status" 2
d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/scripts"
printf '%s\n' "$tests" >"$d/App/NopeAppUITests/A.swift"
printf '%s\n' "$phone_only" >"$d/scripts/ui-test-shards.txt"
printf '%s\n' '# smoke' 'SecondUITests/testThree' >"$d/scripts/ui-smoke-tests.txt"
check "check counts the tests on iPhone only" "$("$script" check "$d")" "UI test shards checked: 3 tests in 2 iPhone and 1 iPad shards (1 on iPhone only)"
check "iphone-only lists them" "$("$script" iphone-only "$d")" "FirstUITests/testTwo"
check "the iPad shard leaves them out" "$("$script" args ipad 1 "$d" | tr '\n' ' ')" \
  "-only-testing:NopeAppUITests/FirstUITests/testOne -only-testing:NopeAppUITests/SecondUITests/testThree "
check "the iPhone shard keeps them" "$("$script" args iphone 2 "$d" | tr '\n' ' ')" \
  "-only-testing:NopeAppUITests/FirstUITests/testTwo -only-testing:NopeAppUITests/SecondUITests/testThree "
check "the iPad time leaves them out" "$("$script" times "$d" | tail -1)" "iPad shard 1: 44 s (1 min)"
check "ipad-ids drops them, keeps other targets, and takes commas and spaces" \
  "$("$script" ipad-ids "NopeAppUITests/FirstUITests/testTwo, NopeAppUITests/FirstUITests/testOne NopeAppIntentsUITests/FirstUITests/testTwo" "$d")" \
  "NopeAppUITests/FirstUITests/testOne,NopeAppIntentsUITests/FirstUITests/testTwo"
check "ipad-ids is empty when every id runs on iPhone only" "$("$script" ipad-ids "NopeAppUITests/FirstUITests/testTwo" "$d")" ""
printf '%s\n' 'FirstUITests/testTwo' >>"$d/scripts/ui-smoke-tests.txt"
status=0; out=$("$script" check "$d" 2>&1) || status=$?
check "a smoke test can't run on iPhone only" "$status/$(grep -c "is a smoke test" <<<"$out")" "1/1"
rm -rf "$d"

# The workflow's shard matrices and job names must match each device's shards (2 and 1 here).
case_workflow() { # case_workflow "want" "name" "workflow"
  local want=$1 name=$2 workflow=$3 d got
  d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/scripts" "$d/.github/workflows"
  printf '%s\n' "$tests" >"$d/App/NopeAppUITests/A.swift"
  printf '%s\n' "$all" >"$d/scripts/ui-test-shards.txt"
  printf '%s\n' "$workflow" >"$d/.github/workflows/build.yml"
  if "$script" check "$d" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}
workflow_with() { # workflow_with <iPhone job count> <iPhone matrix> <iPad job count> <iPad matrix>
  printf '%s\n' 'jobs:' '  a:' "    name: ui-tests \${{ matrix.shard }}/$1" '    strategy:' '      matrix:' "        shard: $2" \
    '  b:' "    name: ui-tests-ipad \${{ matrix.shard }}/$3" '    strategy:' '      matrix:' "        shard: $4"
}
case_workflow pass "workflow runs every shard of both devices" "$(workflow_with 2 '[1, 2]' 1 '[1]')"
case_workflow fail "workflow runs too few iPhone shards" "$(workflow_with 2 '[1]' 1 '[1]')"
case_workflow fail "workflow runs too many iPad shards" "$(workflow_with 2 '[1, 2]' 1 '[1, 2]')"
case_workflow fail "an iPhone job name has the wrong count" "$(workflow_with 3 '[1, 2]' 1 '[1]')"
case_workflow fail "an iPad job name has the wrong count" "$(workflow_with 2 '[1, 2]' 2 '[1]')"
case_workflow pass "the watch shard jobs are left to their own check" "$(workflow_with 2 '[1, 2]' 1 '[1]'
printf '%s\n' '  c:' '    name: ui-tests-watch ${{ matrix.shard }}/3' '    strategy:' '      matrix:' '        shard: [1, 2, 3]')"

# The arguments name the target, class and test; the count and the times follow the list.
d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/scripts"
printf '%s\n' "$tests" >"$d/App/NopeAppUITests/A.swift"
printf '%s\n' "$all" >"$d/scripts/ui-test-shards.txt"
got=$("$script" args iphone 2 "$d" | tr '\n' ' ')
want="-only-testing:NopeAppUITests/FirstUITests/testTwo -only-testing:NopeAppUITests/SecondUITests/testThree "
if [[ $got == "$want" ]]; then echo "ok   iPhone argument text"; else echo "FAIL iPhone argument text: $got"; failures=$((failures + 1)); fi
got=$("$script" args ipad 1 "$d" | wc -l | tr -d ' ')
if [[ $got == 3 ]]; then echo "ok   the iPad shard has every test"; else echo "FAIL the iPad shard has every test: $got"; failures=$((failures + 1)); fi
got="$("$script" count iphone "$d") $("$script" count ipad "$d")"
if [[ $got == "2 1" ]]; then echo "ok   shard counts"; else echo "FAIL shard counts: $got"; failures=$((failures + 1)); fi
got=$("$script" times "$d" | tr '\n' ';')
want="iPhone shard 1: 10 s (0 min);iPhone shard 2: 50 s (1 min);iPad shard 1: 66 s (1 min);"
if [[ $got == "$want" ]]; then echo "ok   shard times"; else echo "FAIL shard times: $got"; failures=$((failures + 1)); fi
rm -rf "$d"

# A failed run is a test failure when a test failed with a result, and an infrastructure
# failure when no test failed with a result and no test started or the Simulator died.
lib="$here/ui-test-run-lib.sh"
case_class() { # case_class "want" "name" "xcodebuild status" "host crashed" "log text"
  local want=$1 name=$2 log got
  log=$(mktemp); printf '%s\n' "$5" >"$log"
  got=$("$lib" --classify "$log" "$3" "$4")
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -f "$log"
}
# A failed test is announced when it fails. On GitHub Actions each "Test Case … failed" line is
# followed by an error annotation; every line of the log is copied unchanged, in order.
announce_log="Test Case '-[NopeAppUITests.NopeAppUITests testOne]' started.
error: -[NopeAppUITests.NopeAppUITests testOne] : XCTAssertTrue failed
Test Case '-[NopeAppUITests.NopeAppUITests testOne]' failed (3.5 seconds).
Test Case '-[NopeAppUITests.OverlayUITests testTwo]' passed (2.0 seconds).
A line that says Test Case '-[A.B testC]' failed (1.0 seconds). in its middle
Test Case '-[NopeAppUITests.OverlayUITests testThree]' failed (12.25 seconds)."
announce() { if [[ $1 == "$2" ]]; then echo "ok   $3"; else echo "FAIL $3"; printf 'got:\n%s\nwant:\n%s\n' "$1" "$2"; failures=$((failures + 1)); fi; }
announce "$(GITHUB_ACTIONS=true "$lib" --announce-failures "ui-tests 3/8" <<<"$announce_log")" \
"Test Case '-[NopeAppUITests.NopeAppUITests testOne]' started.
error: -[NopeAppUITests.NopeAppUITests testOne] : XCTAssertTrue failed
Test Case '-[NopeAppUITests.NopeAppUITests testOne]' failed (3.5 seconds).
::error title=UI test failed in ui-tests 3/8::NopeAppUITests/testOne failed after 3.5 seconds. The job goes on; its other results come when it ends.
Test Case '-[NopeAppUITests.OverlayUITests testTwo]' passed (2.0 seconds).
A line that says Test Case '-[A.B testC]' failed (1.0 seconds). in its middle
Test Case '-[NopeAppUITests.OverlayUITests testThree]' failed (12.25 seconds).
::error title=UI test failed in ui-tests 3/8::OverlayUITests/testThree failed after 12.25 seconds. The job goes on; its other results come when it ends." \
  "on GitHub Actions each failed test is announced after its line, and no other line is"
announce "$(GITHUB_ACTIONS= "$lib" --announce-failures "ui-tests 3/8" <<<"$announce_log")" "$announce_log" \
  "off GitHub Actions the log is copied unchanged"
announce "$(GITHUB_ACTIONS=false "$lib" --announce-failures "ui-tests 3/8" <<<"$announce_log")" "$announce_log" \
  "a GITHUB_ACTIONS that isn't true announces nothing"
announce "$(GITHUB_ACTIONS=true "$lib" --announce-failures "x" </dev/null)" "" "an empty log announces nothing"
status=0; "$lib" --announce-failures >/dev/null 2>&1 || status=$?
announce "$status" 2 "--announce-failures without a job label is a usage error"

started="Test Case '-[NopeAppUITests.NopeAppUITests testOne]' started."
case_class passed "every test passed" 0 0 "$started
Test Case '-[NopeAppUITests.NopeAppUITests testOne]' passed (3.0 seconds)."
case_class infrastructure "a run that started no test, whatever its status" 0 0 "Testing started
** TEST EXECUTE SUCCEEDED **"
case_class test "a test failed" 65 0 "$started
error: -[NopeAppUITests.NopeAppUITests testOne] : XCTAssertTrue failed
Test Case '-[NopeAppUITests.NopeAppUITests testOne]' failed (3.0 seconds)."
case_class test "a test failed and the Simulator died later" 65 1 "$started
Test Case '-[NopeAppUITests.NopeAppUITests testOne]' failed (3.0 seconds).
Test Case '-[NopeAppUITests.NopeAppUITests testTwo]' started.
The iOS 27.2 simulator runtime is not available."
case_class infrastructure "the runner crashed while preparing" 65 0 "Testing started
NopeAppUITests-Runner (11895) encountered an error (The test runner crashed while preparing to run tests: x)"
case_class infrastructure "a build error before any test" 65 0 "xcodebuild: error: Unknown build action ''."
case_class infrastructure "a test cut short and a host process crash report" 65 1 "$started
Restarting after unexpected exit, crash, or test timeout; summary will include totals from previous launches."
case_class infrastructure "the runtime became unavailable" 65 0 "$started
	The iOS 27.2 simulator runtime is not available."
case_class infrastructure "the Simulator's service died" 65 0 "$started
The operation couldn’t be completed. (Mach error -308 - (ipc/mig) server died)"
case_class test "a test cut short with no sign that the Simulator died" 65 0 "$started
Restarting after unexpected exit, crash, or test timeout; summary will include totals from previous launches."

# There is no retry (issue #333): a test that failed fails the run, and a test that both failed
# and passed in one log (xcodebuild ran it twice) fails it too. With repeated runs (the on-demand
# workflow), a test that passed some runs and failed others fails the run.
failed_one="Test Case '-[NopeAppUITests.NopeAppUITests testOne]' failed (3.0 seconds)."
passed_one="Test Case '-[NopeAppUITests.NopeAppUITests testOne]' passed (3.0 seconds)."
case_class test "a test that failed and then passed fails the run" 0 0 "$started
$failed_one
$started
$passed_one"
case_class test "a test that failed once fails the run" 65 0 "$started
$failed_one"
case_class passed "a test that passed once passes the run" 0 0 "$started
$passed_one"
case_class test "a test that failed and was then cut short fails the run" 65 1 "$started
$failed_one
$started
	The iOS 27.2 simulator runtime is not available."
NOPE_UI_TEST_REPEAT=3 case_class test "repeated runs: a test that passed and failed fails the run" 65 0 "$started
$passed_one
$started
$failed_one
$started
$passed_one"
# The second run's first run of a test cut short in the first run is the one that counts: a
# later run of it isn't counted.
nc=$(mktemp); echo NopeAppUITests/testOne >"$nc"
log=$(mktemp); printf '%s\n' "$started" "$failed_one" "$started" "$passed_one" >"$log"
check "a later run in the second run of a test cut short isn't counted" "$("$lib" --classify "$log" 0 0 "$nc")" test
rm -f "$nc" "$log"

# The second run after an infrastructure failure skips the tests that passed or were skipped,
# and only those.
case_skip() { # case_skip "name" "log text" "expected arguments, space separated"
  local name=$1 log got
  log=$(mktemp); printf '%s\n' "$2" >"$log"
  got=$("$lib" --passed-tests "$log" | tr '\n' ' ')
  if [[ $got == "$3" ]]; then echo "ok   $name"; else echo "FAIL $name: $got"; failures=$((failures + 1)); fi
  rm -f "$log"
}
case_skip "passed and skipped tests are not run again" "Test Case '-[NopeAppUITests.NopeAppUITests testOne]' started.
Restarting after unexpected exit, crash, or test timeout; summary will include totals from previous launches.
Test Case '-[NopeAppUITests.NopeAppUITests testTwo]' started.
Test Case '-[NopeAppUITests.NopeAppUITests testTwo]' passed (3.0 seconds).
Test Case '-[NopeAppUITests.OverlayUITests testThree]' started.
Test Case '-[NopeAppUITests.OverlayUITests testThree]' skipped (0.1 seconds).
Test Case '-[NopeAppUITests.OverlayUITests testFour]' started." \
  "-skip-testing:NopeAppUITests/NopeAppUITests/testTwo -skip-testing:NopeAppUITests/OverlayUITests/testThree "
case_skip "nothing is skipped when nothing finished" "Testing started" ""
case_skip "a flaky test isn't run again" "Test Case '-[T.C testOne]' started.
Test Case '-[T.C testOne]' failed (1.0 seconds).
Test Case '-[T.C testOne]' started.
Test Case '-[T.C testOne]' passed (1.0 seconds).
Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' failed (1.0 seconds).
Test Case '-[T.C testTwo]' started." "-skip-testing:T/C/testOne "

# The per-test results name each test once per run, with a test cut short as interrupted.
log=$(mktemp)
printf '%s\n' "Test Case '-[NopeAppUITests.NopeAppUITests testOne]' started." \
  "Test Case '-[NopeAppUITests.NopeAppUITests testOne]' passed (3.5 seconds)." \
  "Test Case '-[NopeAppUITests.NopeAppUITests testTwo]' started." \
  "Test Case '-[NopeAppUITests.NopeAppUITests testTwo]' failed (4.0 seconds)." \
  "Test Case '-[NopeAppUITests.NopeAppUITests testThree]' started." >"$log"
got=$(NOPE_JOB_LABEL="ui-tests 1/3" NOPE_HEAD_SHA=abc GITHUB_RUN_ID=7 ImageOS=macos27 ImageVersion=1.2 "$lib" --results "$log" 2 \
  | python3 -c 'import json, sys
rows = [json.loads(line) for line in sys.stdin]
print(" ".join(r["test"] + "=" + r["result"] for r in rows), rows[0]["seconds"], rows[0]["attempt"], rows[0]["job"], rows[0]["sha"], rows[0]["run_id"], rows[0]["runner_image"])')
want="NopeAppUITests/testOne=passed NopeAppUITests/testTwo=failed NopeAppUITests/testThree=interrupted 3.5 2 ui-tests 1/3 abc 7 macos27 1.2"
if [[ $got == "$want" ]]; then echo "ok   per-test results"; else echo "FAIL per-test results: $got"; failures=$((failures + 1)); fi
rm -f "$log"

# A flaky test's row: its runs in order, its first failure, the mode; with a no-credit file, a
# test whose first run in the log was its second run keeps that run's result.
log=$(mktemp)
printf '%s\n' "Test Case '-[T.C testOne]' started." \
  "/path/A.swift:12: error: -[T.C testOne] : XCTAssertTrue failed - the button" \
  "Test Case '-[T.C testOne]' failed (4.0 seconds)." \
  "Test Case '-[T.C testOne]' started." \
  "Test Case '-[T.C testOne]' passed (3.0 seconds)." \
  "Test Case '-[T.C testTwo]' started." \
  "Test Case '-[T.C testTwo]' failed (2.0 seconds)." \
  "Test Case '-[T.C testTwo]' started." \
  "Test Case '-[T.C testTwo]' passed (2.0 seconds)." >"$log"
nc=$(mktemp); echo C/testTwo >"$nc"
rows() { python3 -c 'import json, sys
for line in sys.stdin:
    r = json.loads(line)
    print(r["test"], r["result"], "/".join(r["iterations"]), r["seconds"], r["mode"], r.get("first_failure", "-"), r.get("retry_not_counted", False))'; }
check "a flaky test's row" "$("$lib" --results "$log" 1 | rows | head -1)" \
  "C/testOne flaky failed/passed 7.0 once XCTAssertTrue failed - the button False"
check "a later run that isn't counted keeps the first run's result" "$("$lib" --results "$log" 2 "$nc" | rows | tail -1)" \
  "C/testTwo failed failed/passed 4.0 once failed with no message in the log True"
check "repeated runs are marked" "$(NOPE_UI_TEST_REPEAT=2 "$lib" --results "$log" 1 | rows | head -1)" \
  "C/testOne flaky failed/passed 7.0 repeat XCTAssertTrue failed - the button False"
check "a test run once" "$("$lib" --results "$log" 1 | rows | head -1 | cut -d' ' -f5)" once
rm -f "$log" "$nc"

# An expected failure (XCTExpectFailure in tapIfStillThere) is not a test's first failure.
log=$(mktemp)
printf '%s\n' "Test Case '-[T.C testOne]' started." \
  "/path/A.swift:9: error: -[T.C testOne] : Expected failure: The element went away by itself before the tap.: Failed to get matching snapshot" \
  "/path/A.swift:12: error: -[T.C testOne] : XCTAssertTrue failed - the photo" \
  "Test Case '-[T.C testOne]' failed (4.0 seconds)." \
  "Test Case '-[T.C testTwo]' started." \
  "/path/A.swift:9: error: -[T.C testTwo] : Expected failure: The element went away by itself before the tap.: No matches found" \
  "Test Case '-[T.C testTwo]' passed (2.0 seconds)." \
  "Test Case '-[T.C testThree]' started." \
  "/path/A.swift:20: error: -[T.C testThree] : XCTAssertEqual failed - the expected failure: count" \
  "Test Case '-[T.C testThree]' failed (1.0 seconds)." >"$log"
check "a real failure that mentions an expected failure keeps its text" "$("$lib" --results "$log" 1 | rows | tail -1)" \
  "C/testThree failed failed 1.0 once XCTAssertEqual failed - the expected failure: count False"
check "an expected failure isn't the first failure" "$("$lib" --results "$log" 1 | rows | head -1)" \
  "C/testOne failed failed 4.0 once XCTAssertTrue failed - the photo False"
check "a test with only an expected failure passed" "$("$lib" --results "$log" 1 | rows | sed -n 2p)" \
  "C/testTwo passed passed 2.0 once - False"
rm -f "$log"

# How often a test runs: once, on GitHub Actions and elsewhere (no retry, issue #333), n runs with
# NOPE_UI_TEST_REPEAT (1 to 20). NOPE_UI_TEST_RETRY, which once asked for a retry, does nothing.
check "UI tests on GitHub Actions run each test once" "$(GITHUB_ACTIONS=true "$lib" --iteration-args | tr '\n' ' ')" ""
check "UI tests outside GitHub Actions run each test once" "$(env -u GITHUB_ACTIONS "$lib" --iteration-args | tr '\n' ' ')" ""
check "the old retry switch asks for no retry" "$(GITHUB_ACTIONS=true NOPE_UI_TEST_RETRY=1 "$lib" --iteration-args | tr '\n' ' ')" ""
check "the library has no retry left" "$(grep -c -- '-retry-tests-on-failure\|NOPE_UI_TEST_RETRY' "$lib" || true)" 0
check "a repeat count" "$(NOPE_UI_TEST_REPEAT=20 "$lib" --iteration-args | tr '\n' ' ')" "-test-iterations 20 "
check "a repeat count of one runs each test once" "$(NOPE_UI_TEST_REPEAT=1 "$lib" --iteration-args | tr '\n' ' ')" ""
for bad in 0 21 -3 2x "1 2" '$(true)'; do
  status=0; NOPE_UI_TEST_REPEAT=$bad "$lib" --iteration-args >/dev/null 2>&1 || status=$?
  check "the repeat count '$bad' is refused" "$status" 2
done
# Unit tests never retry: nothing in build.yml asks for a retry, and the unit test jobs don't
# use the UI test scripts.
workflow="$here/../.github/workflows/build.yml"
check "build.yml asks for no retry itself" "$(grep -c -- '-retry-tests-on-failure\|-test-iterations' "$workflow" || true)" 0
# Each UI test job keeps its result bundle on a failure or a flaky test: its test step has the id
# `tests`, and the bundle upload reads that step's `flaky` output.
ui_jobs="ui-tests-shard ui-tests-ipad-shard ui-tests-hot ui-tests-planned ui-tests-watch-run ui-tests-watch-again"
for job in $ui_jobs; do
  body=$(awk -v j="  $job:" '$0 == j { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$workflow")
  check "$job: the test step has the id tests" "$(grep -A1 -E '^      - name: Run the .*UI test' <<<"$body" | grep -c '^        id: tests$')" 1
  check "$job: the result bundle is kept on a failure or a flaky test" \
    "$(grep -A2 '^      - name: Upload test results$' <<<"$body" | grep -cF "if: failure() || (steps.tests.outputs.flaky != '' && steps.tests.outputs.flaky != '0')")" 1
done
check "the unit test jobs don't use the UI test scripts" "$(awk '/^  unit-tests[A-Za-z0-9-]*:$/ { on = 1; next } /^  [a-z]/ { on = 0 } on && /run-ui-test-shard|run-watch-ui-tests|ui-test-run-lib/' "$workflow")" ""

# Test identifiers for the on-demand runs: Target/Class/testName of a test that exists; anything
# else is refused, and nothing is evaluated.
d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/App/NopeWatchUITests"
printf '%s\n' "$tests" >"$d/App/NopeAppUITests/A.swift"
printf '%s\n' 'final class WatchUITests: XCTestCase {' '    func testLaunch() {}' '}' >"$d/App/NopeWatchUITests/W.swift"
check "test identifiers become -only-testing arguments" \
  "$("$lib" --only-testing "NopeAppUITests/FirstUITests/testOne, NopeAppUITests/FirstUITests/testTwo NopeWatchUITests/WatchUITests/testLaunch" "$d" | tr '\n' ' ')" \
  "-only-testing:NopeAppUITests/FirstUITests/testOne -only-testing:NopeAppUITests/FirstUITests/testTwo -only-testing:NopeWatchUITests/WatchUITests/testLaunch "
for bad in "FirstUITests/testOne" "NopeAppUITests/FirstUITests/helper" "NopeAppUITests/FirstUITests/testOne;touch $d/ran" \
    'NopeAppUITests/FirstUITests/$(touch '"$d"'/ran)' "NopeAppUITests/FirstUITests/testGone" "Other/FirstUITests/testOne" \
    "NopeAppUITests/MissingUITests/testOne" "../NopeAppUITests/FirstUITests/testOne" "" " , "; do
  status=0; "$lib" --only-testing "$bad" "$d" >/dev/null 2>&1 || status=$?
  check "the test identifier '$bad' is refused" "$status" 2
done
check "a refused identifier ran nothing" "$([[ -e $d/ran ]] && echo ran || echo none)" none
# A pattern isn't expanded against the files where the script runs.
mkdir -p "$d/glob/NopeAppUITests/FirstUITests" && touch "$d/glob/NopeAppUITests/FirstUITests/testOne"
status=0; (cd "$d/glob" && "$lib" --only-testing "NopeAppUITests/FirstUITests/test?ne" "$d") >/dev/null 2>&1 || status=$?
check "a test identifier with a pattern is refused, not expanded" "$status" 2
status=0; "$here/run-ui-test-shard.sh" --only "NopeAppUITests/FirstUITests/testOne;x" "iPhone 18 Pro" "$d" "$d/r.xcresult" >/dev/null 2>&1 || status=$?
check "the shard script refuses a bad identifier before anything runs" "$status" 2
mkdir -p "$d/derived/Build/Products/Debug-watchsimulator/NopeWatch.app"
status=0; "$here/run-watch-ui-tests.sh" --only "NopeWatchUITests/WatchUITests" "platform=watchOS Simulator,name=W,OS=27.2" "$d/derived" "$d/r.xcresult" >/dev/null 2>&1 || status=$?
check "the watch script refuses a bad identifier before anything runs" "$status" 2
rm -rf "$d"

# Each device and OS of the on-demand workflow is the Simulator build.yml uses.
env_of() { sed -nE "s/^  $1: \"?([^\"]*)\"?$/\1/p" "$workflow" | head -1; }
device_of() { "$here/run-ui-test-shard.sh" --device-for "$1" "$2" | sed -n 's/^destination=//p'; }
check "iPhone on 27 is build.yml's iPhone" "$(device_of iPhone 27)" "$(env_of SIMULATOR)"
check "iPad on 27 is build.yml's iPad" "$(device_of iPad 27)" "$(env_of IPAD_SIMULATOR)"
check "watch on 27 is build.yml's watch" "$(device_of watch 27)" "$(env_of WATCH_SIMULATOR)"
check "iPhone on 26 is build.yml's oldest iPhone" "$(device_of iPhone 26)" "platform=iOS Simulator,name=$(env_of OLDEST_IPHONE),OS=$(env_of OLDEST_OS)"
check "watch on 26 is build.yml's oldest watch" "$(device_of watch 26)" "platform=watchOS Simulator,name=$(env_of OLDEST_WATCH),OS=$(env_of OLDEST_OS)"
check "iPhone on 26 adds its runtime with build.yml's device type" \
  "$("$here/run-ui-test-shard.sh" --device-for iPhone 26 | sed -n 's/^type=//p')" "$(env_of OLDEST_IPHONE_TYPE)"
for bad in "iPad 26" "Mac 27" "iPhone 25" "iPhone 27.2"; do
  status=0; "$here/run-ui-test-shard.sh" --device-for $bad >/dev/null 2>&1 || status=$?
  check "the device choice '$bad' is refused" "$status" 2
done
d=$(mktemp -d)
printf '%s\n' 'env:' '  SIMULATOR: platform=iOS Simulator,name=iPhone 99,OS=99.1' >"$d/build.yml"
check "the device is read from build.yml" "$(NOPE_BUILD_WORKFLOW="$d/build.yml" "$here/run-ui-test-shard.sh" --device-for iPhone 27 | sed -n '1,2p' | tr '\n' ' ')" "name=iPhone 99 os=99.1 "
rm -rf "$d"
on_demand="$here/../.github/workflows/ui-tests-on-demand.yml"
check "the on-demand workflow is started by hand only" "$(sed -n '/^on:/,/^[a-z]/p' "$on_demand" | grep -cE '^  [a-z_]+:')" 1
check "the on-demand workflow is started by hand only (workflow_dispatch)" "$(sed -n '/^on:/,/^[a-z]/p' "$on_demand" | grep -E '^  [a-z_]+:')" "  workflow_dispatch:"
check "the on-demand workflow only reads the repository" "$(sed -n '/^permissions:/,/^[a-z]/p' "$on_demand" | grep -E '^  ' | tr -d ' ')" "contents:read"
check "the on-demand workflow uses no secrets" "$(grep -c 'secrets\.' "$on_demand" || true)" 0
# An input reaches a step only as an environment variable or the ref to check out.
check "the on-demand workflow never puts an input into a command" \
  "$(grep -F '${{ inputs.' "$on_demand" | grep -vE '^ +([A-Z_]+|ref): \$\{\{ inputs\.[a-z_]+ \}\}$' || true)" ""
check "the on-demand workflow's steps run with pipefail (shell: bash)" "$(sed -n '/^defaults:/,/^[a-z]/p' "$on_demand" | grep -E '^ ' | tr -d ' ' | tr '\n' ' ')" "run: shell:bash "
check "the on-demand workflow sets no other shell" "$(grep -E '^ +shell:' "$on_demand" | grep -vc '^    shell: bash$' || true)" 0
check "the on-demand workflow picks its device with --device-for" "$(grep -c 'run-ui-test-shard.sh --device-for "$DEVICE" "$OS_MAJOR"' "$on_demand")" 1
check "the on-demand workflow uses build.yml's Xcode" "$(env_of DEVELOPER_DIR)" "$(sed -nE 's/^  DEVELOPER_DIR: (.*)$/\1/p' "$on_demand")"
check "the on-demand workflow knows build.yml's runtimes on disk images" "$(env_of SIMULATOR_RUNTIMES_ON_DISK_IMAGES)" \
  "$(sed -nE 's/^  SIMULATOR_RUNTIMES_ON_DISK_IMAGES: (.*)$/\1/p' "$on_demand")"
check "the on-demand workflow runs on build.yml's runner image" "$(grep -E '^    runs-on:' "$on_demand" | sort -u)" "$(grep -E '^    runs-on: xcode' "$workflow" | sort -u)"

case_host() { # case_host "want" "name" "report file name, or none" "older|newer"
  local want=$1 name=$2 d got
  d=$(mktemp -d); mkdir "$d/reports"
  if [[ $4 == older && $3 != none ]]; then touch -t 202501010000 "$d/reports/$3"; fi
  touch -t 202601010000 "$d/marker"
  if [[ $4 == newer && $3 != none ]]; then touch "$d/reports/$3"; fi
  if "$lib" --simulator-host-crashed "$d/reports" "$d/marker"; then got=crashed; else got=no-crash; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}
case_host crashed "a new crash report of the Simulator's host" "SimLaunchHost.arm64-2026-11-17-174107.000.ips" newer
case_host no-crash "a crash report from before the run" "SimLaunchHost.arm64-2026-11-17-174107.000.ips" older
case_host no-crash "another process's crash report" "intelligencetasksd-2026-11-17-175520.ips" newer
case_host no-crash "no crash reports" none newer

# A whole job, with a stand-in for xcodebuild that prints a prepared log and exits with a
# prepared status for each run: a failed test is retried once within the run, an infrastructure
# failure is run again once without the finished tests, and the summary names the
# classification. A stand-in for xcrun answers the logging of the Simulator's state. Optional
# checks: CASE_JOB_FIRST_RUN_ARGS and CASE_JOB_NOT_IN_FIRST_RUN (text in, or not in, the first
# run's arguments), CASE_JOB_SECOND_RUN_ARGS and CASE_JOB_NOT_IN_SECOND_RUN (the same for the
# second), CASE_JOB_OUTPUT (text in the job's output), CASE_JOB_READDS (how often readd ran),
# CASE_JOB_FLAKY (the step output flaky=<n>, which build.yml's result bundle upload reads),
# CASE_JOB_SETUP (the step output setup=<state> after preparing failed twice), CASE_JOB_SETUP_STATE
# (the job's own setup_state answer, instead of the lib's, which the stand-in xcrun makes "failed").
case_job() { # case_job "name" "want exit" "want runs" "want summary text" "prepare: ok|once|first|fails" "run 1 status" "run 1 log" ["run 2 status" "run 2 log"]
  local name=$1 want_exit=$2 want_runs=$3 want_text=$4 prepare=$5 d got_exit=0 runs readds
  d=$(mktemp -d); mkdir "$d/bin" "$d/reports"
  printf '%s\n' '#!/usr/bin/env bash' 'echo "xcrun stand-in: $*"' >"$d/bin/xcrun"; chmod +x "$d/bin/xcrun"
  printf '%s\n' "$7" >"$d/run1.log"; echo "$6" >"$d/run1.status"
  printf '%s\n' "${9:-}" >"$d/run2.log"; echo "${8:-0}" >"$d/run2.status"
  cat >"$d/bin/xcodebuild" <<STUB
#!/usr/bin/env bash
n=\$(( \$(cat "$d/runs" 2>/dev/null || echo 0) + 1 )); echo "\$n" >"$d/runs"
printf '%s\n' "\$*" >"$d/args\$n"
cat "$d/run\$n.log"
exit "\$(cat "$d/run\$n.status")"
STUB
  chmod +x "$d/bin/xcodebuild"
  local override=""
  [[ -z ${CASE_JOB_SETUP_STATE:-} ]] || override="setup_state() { echo $CASE_JOB_SETUP_STATE; }"
  cat >"$d/job.sh" <<JOB
#!/usr/bin/env bash
set -euo pipefail
source "$lib"
prepare() {
  echo x >>"$d/prepares"
  case $prepare in ok) true ;; once) [[ \$(wc -l <"$d/prepares") -gt 1 ]] ;; first) [[ \$(wc -l <"$d/prepares") -eq 1 ]] ;; *) false ;; esac
}
reboot() { :; }
readd() { echo x >>"$d/readds"; }
$override
tests=(-only-testing:T/C/testOne -only-testing:T/C/testTwo -only-testing:T/C/testThree)
xcodebuild_args=(-xctestrun x)
result="$d/out.xcresult" job_label="ui-tests 1/3" device_label="iPhone" shard_label="1/3"
run_classified
JOB
  PATH="$d/bin:$PATH" NOPE_CRASH_REPORTS="$d/reports" GITHUB_STEP_SUMMARY="$d/summary" GITHUB_OUTPUT="$d/github-output" bash "$d/job.sh" >"$d/out" 2>&1 || got_exit=$?
  runs=$(cat "$d/runs" 2>/dev/null || echo 0)
  readds=0; [[ ! -f $d/readds ]] || readds=$(wc -l <"$d/readds" | tr -d ' ')
  if [[ $got_exit == "$want_exit" && $runs == "$want_runs" ]] && { [[ -z $want_text ]] || grep -q -- "$want_text" "$d/summary"; } \
      && { [[ -z ${CASE_JOB_FIRST_RUN_ARGS:-} ]] || grep -q -- "$CASE_JOB_FIRST_RUN_ARGS" "$d/args1"; } \
      && { [[ -z ${CASE_JOB_NOT_IN_FIRST_RUN:-} ]] || ! grep -q -- "$CASE_JOB_NOT_IN_FIRST_RUN" "$d/args1"; } \
      && { [[ -z ${CASE_JOB_SECOND_RUN_ARGS:-} ]] || grep -q -- "$CASE_JOB_SECOND_RUN_ARGS" "$d/args2"; } \
      && { [[ -z ${CASE_JOB_NOT_IN_SECOND_RUN:-} ]] || ! grep -q -- "$CASE_JOB_NOT_IN_SECOND_RUN" "$d/args2"; } \
      && { [[ -z ${CASE_JOB_OUTPUT:-} ]] || grep -q -- "$CASE_JOB_OUTPUT" "$d/out"; } \
      && { [[ -z ${CASE_JOB_READDS:-} ]] || [[ ${readds:-0} == "$CASE_JOB_READDS" ]]; } \
      && { [[ -z ${CASE_JOB_FLAKY:-} ]] || grep -qx "flaky=$CASE_JOB_FLAKY" "$d/github-output"; } \
      && { [[ -z ${CASE_JOB_SETUP:-} ]] || grep -qx "setup=$CASE_JOB_SETUP" "$d/github-output"; }; then
    echo "ok   $name"
  else
    echo "FAIL $name (exit $got_exit, $runs run(s), ${readds:-0} readd(s)): $(cat "$d/summary" 2>/dev/null) $(cat "$d/args1" "$d/args2" 2>/dev/null)"; failures=$((failures + 1))
  fi
  rm -rf "$d"
}
one="Test Case '-[T.C testOne]' started.
Test Case '-[T.C testOne]' passed (1.0 seconds)."
two="Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' passed (1.0 seconds)."
three="Test Case '-[T.C testThree]' started.
Test Case '-[T.C testThree]' passed (1.0 seconds)."
CASE_JOB_FLAKY=0 case_job "a job whose tests pass" 0 1 "ui-tests 1/3: Passed" ok 0 "$one
$two
$three"
CASE_JOB_NOT_IN_FIRST_RUN="-retry-tests-on-failure" \
  case_job "a test that failed fails the job, with no retry and no second run" 1 1 "ui-tests 1/3: Test failure" ok 65 "$one
Test Case '-[T.C testTwo]' started.
/x/A.swift:9: error: -[T.C testTwo] : XCTAssertTrue failed - the menu
Test Case '-[T.C testTwo]' failed (1.0 seconds).
$three"
flaky_two="Test Case '-[T.C testTwo]' started.
/x/A.swift:9: error: -[T.C testTwo] : XCTAssertTrue failed - the menu
Test Case '-[T.C testTwo]' failed (1.0 seconds).
Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' passed (1.0 seconds)."
CASE_JOB_FLAKY=1 case_job "a fail then a pass fails the job and names the test" 1 1 "ui-tests 1/3: Test failure" ok 0 "$one
$flaky_two
$three"
case_job "the failed test's first failure is in the summary" 1 1 "C/testTwo.: XCTAssertTrue failed - the menu" ok 65 "$one
$flaky_two
$three"
case_job "a job in which no test starts fails, after a second run" 1 2 "ui-tests 1/3: Infrastructure failure" ok 0 "Testing started" 0 "Testing started"
case_job "a failure status fails the job though every test passed" 1 1 "ui-tests 1/3: Test failure" ok 65 "$one
$two
$three"
unset GITHUB_ACTIONS
CASE_JOB_NOT_IN_FIRST_RUN="-retry-tests-on-failure" \
  case_job "outside GitHub Actions, a job runs each test once and a failure fails it" 1 1 "ui-tests 1/3: Test failure" ok 65 "$one
$flaky_two
$three"
export GITHUB_ACTIONS=true
CASE_JOB_FIRST_RUN_ARGS="-test-iterations 3" CASE_JOB_NOT_IN_FIRST_RUN="-retry-tests-on-failure" NOPE_UI_TEST_REPEAT=3 \
  case_job "repeated runs: one failed run of three fails the job and is counted" 1 1 "C/testTwo.: 2 of 3 passed" ok 65 "$one
Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' passed (1.0 seconds).
Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' failed (1.0 seconds).
Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' passed (1.0 seconds)."
NOPE_UI_TEST_REPEAT=2 case_job "repeated runs: no second run after an infrastructure failure" 1 1 "Infrastructure failure" ok 65 "Testing started"
NOPE_UI_TEST_REPEAT=25 case_job "a repeat count out of range runs nothing" 2 0 "" ok 0 ""
case_job "a failed test is listed in the summary" 1 1 "C/testTwo.: failed" ok 65 "$one
Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' failed (1.0 seconds)."
case_job "no test started: the whole job runs once more" 0 2 "ui-tests 1/3: Passed" ok 65 "Testing started
The test runner crashed while preparing to run tests" 0 "$one
$two
$three"
# The Simulator died in the second test and xcodebuild gave up: the first test keeps its result,
# and the test cut short and the test that never started both run again.
CASE_JOB_SECOND_RUN_ARGS="-skip-testing:T/C/testOne" CASE_JOB_NOT_IN_SECOND_RUN="-skip-testing:T/C/testT[hw]" \
  case_job "unfinished and unstarted tests run again, finished ones don't" 0 2 "the 1 test(s) it finished were kept" ok 65 "$one
Test Case '-[T.C testTwo]' started.
	The iOS 27.2 simulator runtime is not available." 0 "$two
$three"
case_job "an infrastructure failure twice fails the job as one" 1 2 "ui-tests 1/3: Infrastructure failure" ok 65 "Testing started" 65 "Testing started"
case_job "a test failure in the second run is a test failure" 1 2 "ui-tests 1/3: Test failure" ok 65 "Testing started" 65 "$one
Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' failed (1.0 seconds)."
CASE_JOB_OUTPUT="xcrun stand-in: simctl list devices" CASE_JOB_READDS=1 CASE_JOB_SETUP=failed \
  case_job "preparing the Simulator fails twice: no test runs, and the Simulator's state is logged" 1 0 "Preparing the Simulator failed twice" fails 0 ""
CASE_JOB_SETUP_STATE=ready CASE_JOB_SETUP=ready \
  case_job "preparing fails twice with the Simulator ready: the app didn't install, a test failure" 1 0 "ui-tests 1/3: Test failure" fails 0 ""
CASE_JOB_SETUP_STATE=failed CASE_JOB_SETUP=failed \
  case_job "preparing fails twice with the Simulator not ready: setup failed" 1 0 "ui-tests 1/3: Infrastructure failure" fails 0 ""
CASE_JOB_SETUP_STATE=ready CASE_JOB_SETUP=ready \
  case_job "preparing for the second run fails with the Simulator ready: a test failure" 1 1 "ui-tests 1/3: Test failure" first 65 "Testing started"
CASE_JOB_OUTPUT="xcrun stand-in: simctl runtime list" CASE_JOB_READDS=1 \
  case_job "preparing the Simulator fails once: the state is logged, the runtime added back, and the tests run" 0 1 "Preparing the Simulator failed once" once 0 "$one
$two
$three"
CASE_JOB_READDS=1 CASE_JOB_OUTPUT="the run ended with an infrastructure failure" \
  case_job "the runtime is added back before the second run after an infrastructure failure" 0 2 "Passed" ok 65 "Testing started" 0 "$one
$two
$three"
# A test cut short in the first run counts its first run in the second run, not a later one.
case_job "a test cut short, then failed and passed in the second run, fails the job" 1 2 "its run in the second run counted" ok 65 "$one
Test Case '-[T.C testTwo]' started.
	The iOS 27.2 simulator runtime is not available." 0 "$flaky_two
$three"
CASE_JOB_SECOND_RUN_ARGS="-skip-testing:T/C/testTwo" \
  case_job "a test cut short in its run and its retry isn't run a third time" 1 2 "isn't run a third time" ok 65 "$one
Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' started.
	The iOS 27.2 simulator runtime is not available." 0 "$three"
case_job "in the second run, a test that failed and then passed fails the job" 1 2 "C/testThree.: failed with no message" ok 65 "$one
Test Case '-[T.C testTwo]' started.
	The iOS 27.2 simulator runtime is not available." 0 "Test Case '-[T.C testTwo]' started.
Test Case '-[T.C testTwo]' passed (1.0 seconds).
Test Case '-[T.C testThree]' started.
Test Case '-[T.C testThree]' failed (1.0 seconds).
Test Case '-[T.C testThree]' started.
Test Case '-[T.C testThree]' passed (1.0 seconds)."
case_job "a test cut short without a sign of the Simulator dying is not run again" 1 1 "ui-tests 1/3: Test failure" ok 65 "$one
Test Case '-[T.C testTwo]' started.
Restarting after unexpected exit, crash, or test timeout; summary will include totals from previous launches.
$three"

# The flaky test report: a test that passed and failed on one commit, tests that did across
# commits, and a test that passed only in the second run after an infrastructure failure.
d=$(mktemp -d); mkdir -p "$d/1/a" "$d/2/a"
row() { # row <test> <result> <attempt> <job> <sha> <run>
  printf '{"test": "%s", "result": "%s", "seconds": 3, "attempt": %s, "job": "%s", "sha": "%s", "run_id": "%s", "run_attempt": "1"}\n' "$@"
}
{ row C/testOne passed 1 "ui-tests 1/3" aaaaaaa1 1; row C/testTwo failed 1 "ui-tests 1/3" aaaaaaa1 1
  row C/testThree interrupted 1 "ui-tests-ipad 1/2" aaaaaaa1 1; row C/testThree passed 2 "ui-tests-ipad 1/2" aaaaaaa1 1
} >"$d/1/a/results.jsonl"
{ row C/testTwo passed 1 "ui-tests 1/3" aaaaaaa1 2; row C/testOne failed 1 "ui-tests 1/3" bbbbbbb2 3; } >"$d/2/a/results.jsonl"
got=$("$here/flaky-tests.sh" --from "$d")
want="5 results of 3 tests from 3 run(s) on 2 commit(s)

Flaky (failed and passed in the same job):
  none

Passed and failed on the same commit:
  C/testTwo (iPhone) at aaaaaaa: 1 passed, 1 failed

Passed and failed across these commits:
  C/testTwo (iPhone): 1 passed, 1 failed
  C/testOne (iPhone): 1 passed, 1 failed

Passed only in the second run after an infrastructure failure:
  C/testThree (iPad): 1 time(s)"
if [[ $got == "$want" ]]; then echo "ok   flaky test report"; else echo "FAIL flaky test report: $got"; failures=$((failures + 1)); fi
rm -rf "$d"
# Flaky tests: one flaky in two runs needs an issue, one flaky in one run doesn't, and repeated
# runs of the on-demand workflow aren't counted as flaky.
d=$(mktemp -d); mkdir -p "$d/1" "$d/2" "$d/3"
flaky_row() { # flaky_row <test> <job> <run> [mode]
  printf '{"test": "%s", "result": "flaky", "iterations": ["failed", "passed"], "seconds": 3, "attempt": 1, "mode": "%s", "job": "%s", "sha": "aaaaaaa1", "run_id": "%s", "run_attempt": "1"}\n' "$1" "${4:-retry}" "$2" "$3"
}
{ flaky_row C/testOne "ui-tests 1/3" 1; flaky_row C/testTwo "ui-tests 2/3" 1; } >"$d/1/results.jsonl"
flaky_row C/testOne "ui-tests 1/3" 2 >"$d/2/results.jsonl"
flaky_row C/testThree "ui-tests on demand (iPhone 18 Pro)" 3 repeat >"$d/3/results.jsonl"
got=$("$here/flaky-tests.sh" --from "$d" | sed -n '/^Flaky/,/^$/p')
want="Flaky (failed and passed in the same job):
  C/testOne (iPhone): 2 run(s); flaky in 2 or more runs: open an issue
  C/testTwo (iPhone): 1 run(s)"
check "flaky tests, and one flaky in two runs needs an issue" "$got" "$want"
rm -rf "$d"
got=$("$here/flaky-tests.sh" --from "$(mktemp -d)")
if [[ $got == "No per-test results found." ]]; then echo "ok   flaky test report without results"; else echo "FAIL flaky test report without results: $got"; failures=$((failures + 1)); fi

# The push service is stopped when launchd has it, and a service that stays is reported without
# failing the run. A stand-in for xcrun plays the Simulator's launchctl: the service is loaded
# while the state file exists, and bootout removes the file unless told to refuse.
push="$(cd "$(dirname "$0")" && pwd)/stop-simulator-push.sh"
case_push() { # case_push "name" "loaded|absent" "works|refuses" "expected text"
  local name=$1 d got
  d=$(mktemp -d)
  [[ $2 == loaded ]] && touch "$d/loaded"
  cat >"$d/xcrun" <<STUB
#!/usr/bin/env bash
case "\$*" in
  *"launchctl print system/com.apple.apsd") [[ -e "$d/loaded" ]] ;;
  *"launchctl print "*) exit 1 ;;
  *"launchctl bootout system/com.apple.apsd") [[ $3 == refuses ]] || rm -f "$d/loaded" ;;
  *"log show"*) echo "apsd Could not get certificate from simulator" ;;
esac
STUB
  chmod +x "$d/xcrun"
  if got=$(PATH="$d:$PATH" "$push" TEST-DEVICE 2>&1) && grep -q "gave up its connection 1 time" <<<"$got" && grep -q "$4" <<<"$got"; then
    echo "ok   $name"
  else
    echo "FAIL $name: $got"; failures=$((failures + 1))
  fi
  rm -rf "$d"
}
case_push "push service stopped" loaded works "Push service on TEST-DEVICE stopped"
case_push "push service already gone" absent works "Push service on TEST-DEVICE stopped"
case_push "push service that stays is a warning" loaded refuses "::warning::The push service of Simulator TEST-DEVICE is still loaded"

# The background task scheduler is stopped the same way, with the same stand-in.
tasks="$(cd "$(dirname "$0")" && pwd)/stop-simulator-background-tasks.sh"
case_tasks() { # case_tasks "name" "loaded|absent" "works|refuses" "expected text"
  local name=$1 d got
  d=$(mktemp -d)
  [[ $2 == loaded ]] && touch "$d/loaded"
  cat >"$d/xcrun" <<STUB
#!/usr/bin/env bash
case "\$*" in
  *"launchctl print system/com.apple.dasd") [[ -e "$d/loaded" ]] ;;
  *"launchctl print "*) exit 1 ;;
  *"launchctl bootout system/com.apple.dasd") [[ $3 == refuses ]] || rm -f "$d/loaded" ;;
esac
STUB
  chmod +x "$d/xcrun"
  if got=$(PATH="$d:$PATH" "$tasks" TEST-DEVICE 2>&1) && grep -q "$4" <<<"$got"; then
    echo "ok   $name"
  else
    echo "FAIL $name: $got"; failures=$((failures + 1))
  fi
  rm -rf "$d"
}
case_tasks "scheduler stopped" loaded works "Background task scheduler on TEST-DEVICE stopped"
case_tasks "scheduler already gone" absent works "Background task scheduler on TEST-DEVICE stopped"
case_tasks "scheduler that stays is a warning" loaded refuses "::warning::The background task scheduler of Simulator TEST-DEVICE is still loaded"

# Before a Simulator is booted: no wait when every runtime is mounted as expected, and a wait
# when one is mounted from a plain disk image that isn't named as always mounted that way. A
# stand-in for xcrun lists the runtimes.
runtimes="$(cd "$(dirname "$0")" && pwd)/wait-for-simulator-runtimes.sh"
case_runtimes() { # case_runtimes "name" "mount path of iOS 27.2" "expected text"
  local name=$1 d got
  d=$(mktemp -d)
  cat >"$d/xcrun" <<STUB
#!/usr/bin/env bash
cat <<JSON
{"A": {"runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-27-2", "build": "24B8117", "mountPath": "$2"},
 "B": {"runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.watchOS-27-0", "build": "24R362",
       "mountPath": "/Library/Developer/CoreSimulator/Volumes/watchOS_24R362"}}
JSON
STUB
  chmod +x "$d/xcrun"
  # A job that first used simctl long ago has nothing left to wait for.
  [[ -z ${CASE_RUNTIMES_FIRST_USE:-} ]] || echo "$CASE_RUNTIMES_FIRST_USE" >"$d/first-use"
  if got=$(PATH="$d:$PATH" SIMULATOR_RUNTIMES_ON_DISK_IMAGES="com.apple.CoreSimulator.SimRuntime.watchOS-27-0" \
      SIMULATOR_RUNTIME_SETTLE_SECONDS=2 SIMULATOR_RUNTIME_POLL_SECONDS=1 SIMULATOR_RUNTIME_FIRST_LOOK_SECONDS=0 \
      SIMULATOR_FIRST_USE_FILE="$d/first-use" \
      "$runtimes" 2>&1) && grep -q "$3" <<<"$got"; then
    echo "ok   $name"
  else
    echo "FAIL $name: $got"; failures=$((failures + 1))
  fi
  rm -rf "$d"
}
case_runtimes "runtimes mounted as expected: no wait" \
  "/private/var/run/com.apple.security.cryptexd/mnt/com.apple.iPhoneOS.SimulatorRuntime-v24.2.8117.0.abc" \
  "Simulator runtimes: mounted as expected"
# The first poll's time is 1 second, or 2 on a busy machine.
case_runtimes "the runtime under test on a plain disk image: wait" \
  "/Library/Developer/CoreSimulator/Volumes/iOS_24B8117" "After [0-9]* seconds: "
case_runtimes "the wait names the runtime" \
  "/Library/Developer/CoreSimulator/Volumes/iOS_24B8117" "iOS-27-2 (24B8117) at /Library/Developer/CoreSimulator/Volumes/iOS_24B8117"
CASE_RUNTIMES_FIRST_USE=1000 case_runtimes "a later call in the job doesn't wait again" \
  "/Library/Developer/CoreSimulator/Volumes/iOS_24B8117" "since the job first used simctl"

# A command that doesn't return is ended, with status 124; one that returns keeps its status.
timeout="$here/with-timeout.sh"
case_timeout() { # case_timeout "name" "want status" <seconds> <command…>
  local name=$1 want=$2 got=0
  shift 2
  "$timeout" "$@" >/dev/null 2>&1 || got=$?
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
}
case_timeout "a command that returns in time" 0 5 true
case_timeout "a command's own failure" 3 5 bash -c 'exit 3'
case_timeout "a command that doesn't return" 124 1 sleep 30
case_timeout "a missing command" 127 5 /no/such/command
started=$SECONDS
"$timeout" 1 sleep 30 >/dev/null 2>&1 || true
if (( SECONDS - started < 10 )); then echo "ok   the time limit ends the command"; else echo "FAIL the time limit ends the command"; failures=$((failures + 1)); fi

# Finding a Simulator boots nothing; preparing one fails, within its limits, when a simctl call
# fails. A stand-in for xcrun lists one watch Simulator and records what it is asked.
prepare="$here/prepare-simulator.sh"
case_prepare() { # case_prepare "name" "want exit" "want output text" "simctl boot: ok|fails" [script args…]
  local name=$1 want=$2 text=$3 boot=$4 d got status=0
  shift 4
  d=$(mktemp -d)
  cat >"$d/xcrun" <<STUB
#!/usr/bin/env bash
echo "\$*" >>"$d/calls"
case "\$*" in
  *"list devices available -j") echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.watchOS-27-2": [{"name": "Watch", "udid": "WATCH-1"}]}}' ;;
  *"list pairs -j") echo '{"pairs": {}}' ;;
  *"runtime list -j") echo '{}' ;;
  *"bootstatus"*) [[ $boot == ok ]] ;;
  *"launchctl print"*) exit 1 ;;
  *) exit 0 ;;
esac
STUB
  chmod +x "$d/xcrun"
  got=$(PATH="$d:$PATH" SIMULATOR_FIRST_USE_FILE="$d/first-use" SIMULATOR_RUNTIME_FIRST_LOOK_SECONDS=0 \
    "$prepare" "$@" 2>&1) || status=$?
  if [[ $status == "$want" ]] && grep -q "$text" <<<"$got" \
      && { [[ -z ${CASE_PREPARE_NEVER:-} ]] || ! grep -q -- "$CASE_PREPARE_NEVER" "$d/calls"; }; then
    echo "ok   $name"
  else
    echo "FAIL $name (exit $status): $got"; failures=$((failures + 1))
  fi
  rm -rf "$d"
}
watch="platform=watchOS Simulator,name=Watch,OS=27.2"
CASE_PREPARE_NEVER="simctl boot" case_prepare "finding a Simulator boots nothing" 0 "udid=WATCH-1" ok --find "$watch"
case_prepare "starting a boot doesn't wait for it" 0 "Booting Watch (WATCH-1)" fails --start "$watch"
case_prepare "preparing boots the Simulator" 0 "Booting Watch (WATCH-1)" ok "$watch"
case_prepare "a Simulator that doesn't finish booting fails the preparation" 1 "Booting Watch" fails "$watch"
case_prepare "a Simulator that isn't there" 1 "no Other Simulator" ok "platform=watchOS Simulator,name=Other,OS=27.2"

# With --companion, the iOS app goes on the paired iPhone before the watch app goes on the watch,
# and the watch's copy from the companion is waited for (issue #373). A stand-in for xcrun lists
# a watch paired with PHONE-1; the companion's watch app arrives on the third check, or never.
case_companion() { # case_companion "name" "want exit" "want output text" "want calls" "arrives: yes|no" [script args…]
  local name=$1 want=$2 text=$3 calls=$4 arrives=$5 d got status=0
  shift 5
  d=$(mktemp -d); mkdir -p "$d/NopeWatch.app" "$d/nope.app"
  cat >"$d/PlistBuddy" <<STUB
#!/usr/bin/env bash
echo com.example.watchkitapp
STUB
  cat >"$d/xcrun" <<STUB
#!/usr/bin/env bash
case "\$*" in
  *"list devices available -j") echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.watchOS-27-2": [{"name": "Watch", "udid": "WATCH-1"}]}}' ;;
  *"list pairs -j") [[ -e "$d/unpaired" ]] && echo '{"pairs": {}}' || echo '{"pairs": {"P": {"watch": {"udid": "WATCH-1"}, "phone": {"udid": "PHONE-1"}}}}' ;;
  *"runtime list -j") echo '{}' ;;
  *"launchctl print"*) exit 1 ;;
  *"get_app_container"*) echo container >>"$d/checks"; [[ $arrives == yes && \$(wc -l <"$d/checks") -ge 3 ]] ;;
  *"install "*) echo "\$*" | sed "s|$d/||" >>"$d/calls" ;;
  *) exit 0 ;;
esac
STUB
  chmod +x "$d/xcrun" "$d/PlistBuddy"
  [[ ${CASE_UNPAIRED:-} ]] && touch "$d/unpaired"
  got=$(cd "$d" && PATH="$d:$PATH" SIMULATOR_FIRST_USE_FILE="$d/first-use" SIMULATOR_RUNTIME_FIRST_LOOK_SECONDS=0 \
    COMPANION_WATCH_APP_WAIT=6 PLISTBUDDY="$d/PlistBuddy" "$prepare" "$@" 2>&1) || status=$?
  if [[ $status == "$want" ]] && grep -q "$text" <<<"$got" && [[ $(tr '\n' ';' <"$d/calls" 2>/dev/null) == "$calls" ]]; then
    echo "ok   $name"
  else
    echo "FAIL $name (exit $status, calls $(tr '\n' ';' <"$d/calls" 2>/dev/null)): $got"; failures=$((failures + 1))
  fi
  rm -rf "$d"
}
case_companion "the companion app goes on the paired iPhone first, and its watch app is waited for" 0 \
  "watch app is on the watch after about 4 seconds" "simctl install PHONE-1 nope.app;simctl install WATCH-1 NopeWatch.app;" yes \
  --companion nope.app "$watch" NopeWatch.app
case_companion "a companion watch app that never arrives: the watch app is installed directly" 0 \
  "didn't reach the watch within 6 seconds" "simctl install PHONE-1 nope.app;simctl install WATCH-1 NopeWatch.app;" no \
  --companion nope.app "$watch" NopeWatch.app
CASE_UNPAIRED=1 case_companion "a watch with no paired iPhone can't take a companion app" 1 "has no paired iPhone" "" yes \
  --companion nope.app "$watch" NopeWatch.app
case_companion "a companion app that doesn't exist is a usage error" 2 "needs an app that exists" "" yes \
  --companion missing.app "$watch" NopeWatch.app

# An older runtime is downloaded only when it isn't installed, and a Simulator is created on it
# only when there isn't one. Stand-ins for xcrun and xcodebuild keep the runtime's state in a
# file: the download "installs" it unless told to fail.
add_runtime="$here/add-simulator-runtime.sh"
case_runtime_add() { # case_runtime_add "name" "want exit" "want output text" "installed|missing" "download: works|fails" "device: present|absent"
  local name=$1 want=$2 text=$3 d got status=0
  d=$(mktemp -d)
  [[ $4 == installed ]] && touch "$d/installed"
  [[ $6 == present ]] && touch "$d/device"
  [[ $4 == unanswered ]] && touch "$d/unanswered"
  # A runtime with a file "$d/mounting" holding n is listed but not available or Ready for its
  # first n reads after the download; a device created while "$d/bad-creates" holds n > 0 is
  # unavailable (n counts down with each create).
  cat >"$d/xcrun" <<STUB
#!/usr/bin/env bash
echo "\$*" >>"$d/calls"
ready=true state=Ready
if [[ -e "$d/installed" && -s "$d/mounting" ]] && (( \$(cat "$d/mounting") > 0 )); then
  ready=false state=Mounting
  [[ \$* != *"list runtimes -j" ]] || echo \$(( \$(cat "$d/mounting") - 1 )) >"$d/mounting"
fi
case "\$*" in
  *"list runtimes -j")
    if [[ -e "$d/unanswered" ]]; then exit 1
    elif [[ -e "$d/installed" ]]; then
      echo '{"runtimes": [{"platform": "iOS", "version": "26.5", "isAvailable": '\$ready', "identifier": "com.apple.CoreSimulator.SimRuntime.iOS-26-5"}]}'
    else echo '{"runtimes": []}'; fi ;;
  *"runtime list -j")
    if [[ -e "$d/installed" ]]; then echo '{"X": {"runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.iOS-26-5", "state": "'\$state'"}}'
    else echo '{}'; fi ;;
  *"list devices available -j")
    if [[ -e "$d/device" ]]; then echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-26-5": [{"name": "iPhone 17 Pro", "udid": "OLD-1"}]}}'
    else echo '{"devices": {}}'; fi ;;
  *"list devices -j")
    if [[ -e "$d/unavailable" ]]; then a=false e='"availabilityError": "runtime profile not found", '; else a=true e=; fi
    echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.iOS-26-5": [{"name": "iPhone 17 Pro", '\$e'"isAvailable": '\$a', "udid": "NEW-1"}]}}' ;;
  *"simctl create"*)
    n=\$(cat "$d/bad-creates" 2>/dev/null || echo 0)
    if (( n > 0 )); then touch "$d/unavailable"; echo \$(( n - 1 )) >"$d/bad-creates"; else rm -f "$d/unavailable"; fi
    echo NEW-1 ;;
esac
STUB
  cat >"$d/xcodebuild" <<STUB
#!/usr/bin/env bash
echo "xcodebuild \$*" >>"$d/calls"
[[ $5 == works ]] && touch "$d/installed"
[[ $5 == works ]]
STUB
  chmod +x "$d/xcrun" "$d/xcodebuild"
  [[ -z ${CASE_RUNTIME_FIRST_USE:-} ]] || echo "$CASE_RUNTIME_FIRST_USE" >"$d/first-use"
  [[ -z ${CASE_RUNTIME_MOUNTING:-} ]] || echo "$CASE_RUNTIME_MOUNTING" >"$d/mounting"
  [[ -z ${CASE_RUNTIME_BAD_CREATES:-} ]] || echo "$CASE_RUNTIME_BAD_CREATES" >"$d/bad-creates"
  got=$(PATH="$d:$PATH" GITHUB_OUTPUT= SIMULATOR_FIRST_USE_FILE="$d/first-use" \
    SIMULATOR_RUNTIME_READY_SECONDS=3 SIMULATOR_RUNTIME_POLL_SECONDS=1 \
    "$add_runtime" iOS 26.5 iPhone-17-Pro "iPhone 17 Pro" 2>&1) || status=$?
  # The first use of simctl is noted for the runtime wait, and an earlier note is kept.
  if [[ $status == "$want" ]] && grep -q "$text" <<<"$got" \
      && grep -Eq "^${CASE_RUNTIME_FIRST_USE:-[0-9]+}$" "$d/first-use" \
      && { [[ -z ${CASE_RUNTIME_NEVER:-} ]] || ! grep -q -- "$CASE_RUNTIME_NEVER" "$d/calls"; } \
      && { [[ -z ${CASE_RUNTIME_CALLS:-} ]] || [[ $(grep -oE 'downloadPlatform|runtime list -j|simctl create|simctl delete' "$d/calls" | uniq | tr '\n' ';') == "$CASE_RUNTIME_CALLS" ]]; }; then
    echo "ok   $name"
  else
    echo "FAIL $name (exit $status): $got"; failures=$((failures + 1))
  fi
  rm -rf "$d"
}
CASE_RUNTIME_NEVER="downloadPlatform" case_runtime_add "an installed runtime isn't downloaded again" 0 "udid=OLD-1" installed works present
CASE_RUNTIME_NEVER="simctl create" case_runtime_add "an existing Simulator is used" 0 "udid=OLD-1" installed works present
case_runtime_add "a missing runtime is downloaded and a Simulator created" 0 "udid=NEW-1" missing works absent
case_runtime_add "a download that fails twice fails the step" 1 "no iOS 26.5 Simulator runtime" missing fails absent
CASE_RUNTIME_FIRST_USE=1000 case_runtime_add "an earlier first use of simctl is kept" 0 "udid=OLD-1" installed works present
CASE_RUNTIME_NEVER="downloadPlatform" case_runtime_add "a simctl call that fails twice says so and stops" 1 \
  "simctl list runtimes -j failed twice" unanswered works absent
# Issue #211: the runtime is listed but not Ready when the download returns. The device is created
# only after the wait, and a device created unavailable is deleted and created once more.
CASE_RUNTIME_MOUNTING=2 CASE_RUNTIME_CALLS="downloadPlatform;runtime list -j;simctl create;" case_runtime_add \
  "a runtime not ready after the download is waited for before the device is created" 0 "Simulator runtime ready after" missing works absent
CASE_RUNTIME_MOUNTING=99 CASE_RUNTIME_NEVER="simctl create" case_runtime_add \
  "a runtime that never becomes ready fails the step, with its state, and creates nothing" 1 "disk image Mounting; not available" missing works absent
CASE_RUNTIME_BAD_CREATES=1 CASE_RUNTIME_CALLS="runtime list -j;simctl create;simctl delete;simctl create;" case_runtime_add \
  "a device created unavailable is deleted and created once more" 0 "udid=NEW-1" installed works absent
CASE_RUNTIME_BAD_CREATES=2 case_runtime_add "a device unavailable after two creates fails the step" 1 \
  "is not available: runtime profile not found after it was created twice" installed works absent
# The runtime and device the job added are recorded, and run again after the runtime went away
# (issue #163) the script downloads it again and creates the device, instead of looking it up.
d=$(mktemp -d)
cat >"$d/xcrun" <<STUB
#!/usr/bin/env bash
case "\$*" in
  *"list runtimes -j")
    if [[ -e "$d/installed" ]]; then
      echo '{"runtimes": [{"platform": "watchOS", "version": "26.5", "isAvailable": true, "identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-5"}]}'
    else echo '{"runtimes": [{"platform": "watchOS", "version": "26.5", "isAvailable": false, "identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-5"}]}'; fi ;;
  *"runtime list -j")
    if [[ -e "$d/installed" ]]; then echo '{"X": {"runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-5", "state": "Ready"}}'
    else echo '{}'; fi ;;
  *"list devices available -j")
    if [[ -e "$d/device" ]]; then echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.watchOS-26-5": [{"name": "Watch 11", "udid": "OLD-1"}]}}'
    else echo '{"devices": {}}'; fi ;;
  *"list devices -j") echo '{"devices": {"com.apple.CoreSimulator.SimRuntime.watchOS-26-5": [{"name": "Watch 11", "isAvailable": true, "udid": "'\$(cat "$d/created")'"}]}}' ;;
  *"simctl create"*) touch "$d/device"; echo "NEW-\$(date +%s%N)" | tee "$d/created" ;;
esac
STUB
printf '%s\n' '#!/usr/bin/env bash' "echo download >>'$d/downloads'; touch '$d/installed'" >"$d/xcodebuild"
chmod +x "$d/xcrun" "$d/xcodebuild"
add() { PATH="$d:$PATH" GITHUB_OUTPUT= SIMULATOR_FIRST_USE_FILE="$d/first-use" SIMULATOR_ADDED_RUNTIMES_FILE="$d/record" \
  SIMULATOR_RUNTIME_READY_SECONDS=3 SIMULATOR_RUNTIME_POLL_SECONDS=1 \
  "$add_runtime" watchOS 26.5 Apple-Watch-Series-11-46mm "Watch 11" 2>&1; }
add >/dev/null
check "the added runtime is recorded, with its download" "$(cat "$d/record")" \
  "$(printf 'watchOS\t26.5\tApple-Watch-Series-11-46mm\tWatch 11\tcom.apple.CoreSimulator.SimRuntime.watchOS-26-5\t1')"
check "the device type is found from the record" \
  "$(SIMULATOR_ADDED_RUNTIMES_FILE="$d/record" "$lib" --recorded-runtime watchOS 26.5 "Watch 11")" Apple-Watch-Series-11-46mm
check "another device isn't in the record" "$(SIMULATOR_ADDED_RUNTIMES_FILE="$d/record" "$lib" --recorded-runtime watchOS 26.5 "Watch 12")" ""
rm -f "$d/installed" "$d/device"
got=$(add)
check "a runtime that went away is downloaded again" "$(wc -l <"$d/downloads" | tr -d ' ')" 2
check "a device that went away is created again" "$(grep -c '^Created Watch 11' <<<"$got")" 1
check "the record keeps one line for the device" "$(wc -l <"$d/record" | tr -d ' ')" 1
add >/dev/null
check "an installed runtime isn't downloaded a third time" "$(wc -l <"$d/downloads" | tr -d ' ')" 2
check "the record still says the job downloaded it" "$(cut -f6 "$d/record")" 1
rm -rf "$d"

# The wait for a downloaded runtime: none without a record, a wait until its disk image is
# Ready, and a warning (not a failure) when it never is.
case_ready() { # case_ready "name" "state file content: Ready|Mounting|gone" "want text" [ready after n polls]
  local name=$1 d got status=0
  d=$(mktemp -d)
  printf 'watchOS\t26.5\tW\tWatch 11\tcom.apple.CoreSimulator.SimRuntime.watchOS-26-5\t1\n' >"$d/record"
  echo "$2" >"$d/state"
  cat >"$d/xcrun" <<STUB
#!/usr/bin/env bash
n=\$(( \$(cat "$d/polls" 2>/dev/null || echo 0) + 1 )); echo "\$n" >"$d/polls"
[[ -z "${4:-}" || \$n -lt ${4:-0} ]] || echo Ready >"$d/state"
state=\$(cat "$d/state")
case "\$*" in
  *"runtime list -j")
    [[ \$state == gone ]] && { echo '{}'; exit 0; }
    echo '{"X": {"runtimeIdentifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-5", "build": "23T570", "state": "'\$state'", "mountPath": "/private/var/run/x"}}' ;;
  *"list runtimes -j")
    [[ \$state == Ready ]] && a=true || a=false
    echo '{"runtimes": [{"identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-5", "isAvailable": '\$a'}]}' ;;
esac
STUB
  chmod +x "$d/xcrun"
  got=$(PATH="$d:$PATH" SIMULATOR_ADDED_RUNTIMES_FILE="$d/record" SIMULATOR_FIRST_USE_FILE="$d/first-use" \
    SIMULATOR_RUNTIME_READY_SECONDS=3 SIMULATOR_RUNTIME_POLL_SECONDS=1 SIMULATOR_RUNTIME_FIRST_LOOK_SECONDS=0 \
    "$runtimes" 2>&1) || status=$?
  if [[ $status == 0 ]] && grep -q -- "$3" <<<"$got"; then echo "ok   $name"; else echo "FAIL $name (exit $status): $got"; failures=$((failures + 1)); fi
  rm -rf "$d"
}
case_ready "a downloaded runtime that is ready: no wait" Ready "Downloaded Simulator runtimes: ready"
case_ready "a downloaded runtime that becomes ready is waited for" Mounting "ready after" 4
case_ready "a downloaded runtime that never becomes ready is reported" Mounting "::warning::A Simulator runtime this job downloaded isn't ready"
case_ready "the report names the runtime's state" gone "watchOS-26-5: disk image not listed; not available"

# The watch job's retry: preparing fails because the watch went away; the Simulator's state is
# logged, the runtime and watch the job added are added again, and the second preparation finds
# them. Stand-ins for the scripts it runs record what they are asked.
d=$(mktemp -d); mkdir -p "$d/scripts" "$d/bin" "$d/derived/Build/Products/Debug-watchsimulator/NopeWatch.app"
cp "$here/run-watch-ui-tests.sh" "$here/ui-test-run-lib.sh" "$here/with-timeout.sh" "$d/scripts/"
cat >"$d/scripts/prepare-simulator.sh" <<STUB
#!/usr/bin/env bash
echo prepare >>"$d/calls"
[[ -e "$d/added" ]] || { echo "error: no Watch 11 Simulator with watchOS 26.5"; exit 1; }
echo "udid=W-2"
STUB
printf '%s\n' '#!/usr/bin/env bash' "echo \"add \$*\" >>'$d/calls'; touch '$d/added'; echo udid=W-2" >"$d/scripts/add-simulator-runtime.sh"
printf '%s\n' '#!/usr/bin/env bash' "echo wait >>'$d/calls'" >"$d/scripts/wait-for-simulator-runtimes.sh"
printf '%s\n' '#!/usr/bin/env bash' 'echo "xcrun stand-in: $*"' >"$d/bin/xcrun"
printf '%s\n' '#!/usr/bin/env bash' "echo \"\$*\" >'$d/xcodebuild-args'" "echo \"Test Case '-[NopeWatchUITests.WatchUITests testLaunch]' started.\"" \
  "echo \"Test Case '-[NopeWatchUITests.WatchUITests testLaunch]' passed (2.0 seconds).\"" >"$d/bin/xcodebuild"
chmod +x "$d/scripts/"*.sh "$d/bin/"*
printf 'watchOS\t26.5\tApple-Watch-Series-11-46mm\tWatch 11\tcom.apple.CoreSimulator.SimRuntime.watchOS-26-5\t1\n' >"$d/record"
status=0
out=$(cd "$d" && PATH="$d/bin:$PATH" SIMULATOR_ADDED_RUNTIMES_FILE="$d/record" GITHUB_STEP_SUMMARY="$d/summary" NOPE_CRASH_REPORTS="$d/none" \
  scripts/run-watch-ui-tests.sh "platform=watchOS Simulator,name=Watch 11,OS=26.5" "$d/derived" "$d/w.xcresult" 2>&1) || status=$?
check "the watch job recovers when its watch went away" "$status" 0
check "the watch job adds the runtime and watch back before preparing again" "$(tr '\n' ';' <"$d/calls")" \
  "prepare;add watchOS 26.5 Apple-Watch-Series-11-46mm Watch 11;wait;prepare;"
check "the watch job logs the Simulator's runtimes and devices" "$(grep -c 'xcrun stand-in: simctl \(runtime list\|list devices\)$' <<<"$out")" 2
check "the watch job runs on the watch it added back" "$(grep -o 'id=W-2' "$d/xcodebuild-args")" id=W-2
rm -rf "$d"

# A watch shard runs the tests scripts/watch-ui-test-shards.txt lists for it, and its results
# carry the shard's label; a shard that isn't listed runs nothing.
d=$(mktemp -d); mkdir -p "$d/scripts" "$d/bin" "$d/App/NopeWatchUITests" "$d/derived/Build/Products/Debug-watchsimulator/NopeWatch.app"
cp "$here/run-watch-ui-tests.sh" "$here/ui-test-run-lib.sh" "$here/with-timeout.sh" "$here/watch_ui_test_shards.py" "$d/scripts/"
printf '%s\n' 'final class WatchUITests: XCTestCase {' '    func testLaunch() {}' '    func testShutter() {}' '}' >"$d/App/NopeWatchUITests/W.swift"
printf '%s\n' '1 WatchUITests/testLaunch 30' '2 WatchUITests/testShutter 20' >"$d/scripts/watch-ui-test-shards.txt"
printf '%s\n' '#!/usr/bin/env bash' "echo prepare >>'$d/calls'; echo udid=W-1" >"$d/scripts/prepare-simulator.sh"
printf '%s\n' '#!/usr/bin/env bash' "echo \"\$*\" >'$d/xcodebuild-args'" "echo \"Test Case '-[NopeWatchUITests.WatchUITests testShutter]' started.\"" \
  "echo \"Test Case '-[NopeWatchUITests.WatchUITests testShutter]' passed (2.0 seconds).\"" >"$d/bin/xcodebuild"
chmod +x "$d/scripts/"*.sh "$d/bin/"*
status=0
(cd "$d" && PATH="$d/bin:$PATH" GITHUB_STEP_SUMMARY="$d/summary" NOPE_CRASH_REPORTS="$d/none" \
  scripts/run-watch-ui-tests.sh --shard 2 "platform=watchOS Simulator,name=Watch 12,OS=27.2" "$d/derived" "$d/w.xcresult" >/dev/null 2>&1) || status=$?
check "a watch shard passes" "$status" 0
check "a watch shard runs only its tests" "$(grep -o 'only-testing:[^ ]*' "$d/xcodebuild-args" | tr '\n' ' ')" "only-testing:NopeWatchUITests/WatchUITests/testShutter "
check "a watch shard without an .xctestrun runs the scheme" "$(grep -o -- '-scheme NopeWatch' "$d/xcodebuild-args")" "-scheme NopeWatch"
check "a watch shard's results carry its label" "$(python3 -c 'import json,sys; r=json.loads(open(sys.argv[1]).readline()); print(r["job"], r["shard"])' "$d/w-results.jsonl")" "ui-tests-watch 2/2"
rm -f "$d/xcodebuild-args"
status=0; (cd "$d" && PATH="$d/bin:$PATH" scripts/run-watch-ui-tests.sh --shard 3 "platform=watchOS Simulator,name=Watch 12,OS=27.2" "$d/derived" "$d/w.xcresult" >/dev/null 2>&1) || status=$?
check "a watch shard that isn't listed is refused" "$status/$([[ -e $d/xcodebuild-args ]] && echo ran || echo none)" "2/none"
status=0; (cd "$d" && scripts/run-watch-ui-tests.sh --shard x "platform=watchOS Simulator,name=Watch 12,OS=27.2" "$d/derived" "$d/w.xcresult" >/dev/null 2>&1) || status=$?
check "a watch shard that isn't a number is a usage error" "$status" 2
touch "$d/derived/Build/Products/NopeWatch_NopeWatch_watchsimulator27.2-arm64.xctestrun"
status=0
(cd "$d" && PATH="$d/bin:$PATH" GITHUB_STEP_SUMMARY="$d/summary" NOPE_CRASH_REPORTS="$d/none" \
  scripts/run-watch-ui-tests.sh --shard 2 "platform=watchOS Simulator,name=Watch 12,OS=27.2" "$d/derived" "$d/w.xcresult" >/dev/null 2>&1) || status=$?
check "a watch shard with the build's .xctestrun passes" "$status" 0
printf '%s\n' '#!/usr/bin/env bash' "echo \"prepare \$*\" >>'$d/calls'; echo udid=W-1" >"$d/scripts/prepare-simulator.sh"
rm -f "$d/calls"
(cd "$d" && PATH="$d/bin:$PATH" GITHUB_STEP_SUMMARY="$d/summary" NOPE_CRASH_REPORTS="$d/none" \
  scripts/run-watch-ui-tests.sh --shard 2 "platform=watchOS Simulator,name=Watch 12,OS=27.2" "$d/derived" "$d/w.xcresult" >/dev/null 2>&1) || true
check "a watch shard without the iOS app prepares with no companion" "$(grep -c -- '--companion' "$d/calls")" 0
mkdir -p "$d/derived/Build/Products/Debug-iphonesimulator/nope.app"; rm -f "$d/calls"
(cd "$d" && PATH="$d/bin:$PATH" GITHUB_STEP_SUMMARY="$d/summary" NOPE_CRASH_REPORTS="$d/none" \
  scripts/run-watch-ui-tests.sh --shard 2 "platform=watchOS Simulator,name=Watch 12,OS=27.2" "$d/derived" "$d/w.xcresult" >/dev/null 2>&1) || true
check "a watch shard with the iOS app installs it as the companion" "$(grep -o -- '--companion [^ ]*nope.app' "$d/calls" | sed 's|.*/||')" "nope.app"
check "a watch shard with the build's .xctestrun runs it, not the scheme" \
  "$(grep -o -- '-xctestrun [^ ]*\.xctestrun\|-scheme' "$d/xcodebuild-args" | sed 's|.*/||')" "NopeWatch_NopeWatch_watchsimulator27.2-arm64.xctestrun"
rm -rf "$d"

# The iOS 26 unit tests (scripts/run-unit-tests-oldest-os.sh, issue #211). Stand-ins: the runtime
# scripts record their calls; xcodebuild takes its outcome for each run from a list, one per line:
# nodest (no matching destination, no test started), pass, testfail (a test started and failed),
# builderr (a build error, no test started), unmount (a test started, then the runtime went away),
# ineligible (the Simulator's OS is lower than the deployment target, no test started). A run with
# no outcome left passes. Each call records its scheme: NopeKit-Package, then the app's NopeUI.
case_unit() { # case_unit "name" "want exit" "want calls" "want setup output" "runs" [not ready before: 0|1]
  local name=$1 want=$2 calls=$3 setup=$4 d status=0 got
  d=$(mktemp -d); mkdir -p "$d/scripts" "$d/bin"
  cp "$here/run-unit-tests-oldest-os.sh" "$here/with-timeout.sh" "$d/scripts/"
  printf '%s\n' '#!/usr/bin/env bash' "echo add >>'$d/calls'; [[ ! -e '$d/add-fails' ]] || exit 1; echo udid=NEW-2" >"$d/scripts/add-simulator-runtime.sh"
  printf '%s\n' '#!/usr/bin/env bash' "echo \"wait \$*\" | sed 's/ *\$//' >>'$d/calls'" \
    "[[ \$1 != --not-ready || ! -s '$d/not-ready' ]] || { n=\$(cat '$d/not-ready'); echo \$((n - 1)) >'$d/not-ready'; (( n <= 0 )) || { echo 'iOS-26-5: disk image Mounting; not available'; exit 1; }; }" \
    >"$d/scripts/wait-for-simulator-runtimes.sh"
  printf '%s\n' '#!/usr/bin/env bash' 'case "$*" in *"list devices available"*) echo "    iPhone 17 Pro (OLD-1) (Shutdown)" ;; *) echo "xcrun stand-in: $*" ;; esac' >"$d/bin/xcrun"
  printf '%s\n' "$5" >"$d/runs"
  cat >"$d/bin/xcodebuild" <<STUB
#!/usr/bin/env bash
echo "xcodebuild \$(sed -n 's/.*-scheme \([^ ]*\).*/\1/p' <<<"\$*") \$(sed -n 's/.*-destination \([^ ]*\).*/\1/p' <<<"\$*")" >>"$d/calls"
outcome=\$(head -1 "$d/runs"); sed -i '' 1d "$d/runs" 2>/dev/null || sed -i 1d "$d/runs"
case \$outcome in
  nodest) echo "xcodebuild: error: Unable to find a destination matching the provided destination specifier:"; exit 70 ;;
  pass) echo "Test Case '-[NopeCoreTests.A testB]' started."; echo "Test Case '-[NopeCoreTests.A testB]' passed (0.1 seconds)." ;;
  testfail) echo "◇ Test theSettingIsStored() started."; echo "✘ Test theSettingIsStored() failed"; exit 65 ;;
  builderr) echo "error: cannot find 'x' in scope"; exit 65 ;;
  unmount) echo "◇ Test theSettingIsStored() started."; echo "The iOS 26.5 simulator runtime is not available."; exit 65 ;;
  ineligible)
    id=\$(sed -n 's/.*-destination id=\([^ ]*\).*/\1/p' <<<"\$*")
    echo "xcodebuild: error: Unable to find a destination matching the provided destination specifier:"
    echo "		{ id:\$id }"
    echo "	Ineligible destinations for the \"NopeKit-Package\" scheme:"
    echo "		{ platform:iOS Simulator, id:\$id, OS:26.5, name:iPhone 17 Pro, error:iOS 26.5 is lower than deployment target of 27.0 }"
    exit 70 ;;
esac
STUB
  chmod +x "$d/scripts/"*.sh "$d/bin/"*
  [[ ${6:-0} == 0 ]] || echo 1 >"$d/not-ready"
  [[ -z ${CASE_UNIT_ADD_FAILS:-} ]] || touch "$d/add-fails"
  : >"$d/output"
  got=$(cd "$d" && PATH="$d/bin:$PATH" GITHUB_OUTPUT="$d/output" scripts/run-unit-tests-oldest-os.sh 26.5 iPhone-17-Pro "iPhone 17 Pro" OLD-1 \
    "$d/DD" "$d/u.xcresult" 2>&1) || status=$?
  local seen; seen=$(tr '\n' ';' <"$d/calls")
  if [[ $status == "$want" && $seen == "$calls" && $(cat "$d/output") == "$setup" ]]; then echo "ok   $name"
  else echo "FAIL $name (exit $status, calls $seen, output $(cat "$d/output")): $got"; failures=$((failures + 1)); fi
  rm -rf "$d"
}
case_unit "iOS 26 unit tests: a pass runs once on the Simulator's identifier" 0 "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;xcodebuild NopeUI id=OLD-1;" "" pass
case_unit "iOS 26 unit tests: no destination first, found after the Simulator is added again" 0 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;add;wait;xcodebuild NopeKit-Package id=NEW-2;xcodebuild NopeUI id=NEW-2;" "" "$(printf 'nodest\npass')"
case_unit "iOS 26 unit tests: no destination twice records setup failed" 1 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;add;wait;xcodebuild NopeKit-Package id=NEW-2;" "setup=failed" "$(printf 'nodest\nnodest')"
case_unit "iOS 26 unit tests: a test that started and failed isn't run again and isn't a setup failure" 65 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;" "" testfail
case_unit "iOS 26 unit tests: a test failure after a missing destination isn't a setup failure" 65 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;add;wait;xcodebuild NopeKit-Package id=NEW-2;wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;" "" "$(printf 'nodest\ntestfail')"
case_unit "iOS 26 unit tests: a build error isn't run again and isn't a setup failure" 65 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;" "" builderr
case_unit "iOS 26 unit tests: a runtime that goes away after a test started isn't run again and isn't a setup failure" 65 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;" "" unmount
case_unit "iOS 26 unit tests: a deployment target above the Simulator's OS isn't run again and isn't a setup failure" 70 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;" "" ineligible
case_unit "iOS 26 unit tests: a runtime not ready before the tests is added again first" 0 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;add;xcodebuild NopeKit-Package id=NEW-2;xcodebuild NopeUI id=NEW-2;" "" pass 1
CASE_UNIT_ADD_FAILS=1 case_unit "iOS 26 unit tests: adding the Simulator again failing records setup failed" 1 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;add;" "setup=failed" pass 1

case_unit "iOS 26 unit tests: an app test that fails after the package passed isn't run again" 65 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;xcodebuild NopeUI id=OLD-1;wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;" "" "$(printf 'pass\ntestfail')"
case_unit "iOS 26 unit tests: the app's run without a destination is run again, the package's is not" 0 \
  "wait --not-ready com.apple.CoreSimulator.SimRuntime.iOS-26-5;xcodebuild NopeKit-Package id=OLD-1;xcodebuild NopeUI id=OLD-1;add;wait;xcodebuild NopeUI id=NEW-2;" "" "$(printf 'pass\nnodest\npass')"

if [[ $failures -ne 0 ]]; then echo "$failures case(s) failed"; exit 1; fi
echo "all UI test shard tests passed"
