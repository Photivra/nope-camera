#!/usr/bin/env bash
# Tests for scripts/check-audit-coverage.sh (docs/TESTING.md, "Audit coverage"): each case builds
# a small tree with UI tests, a coverage table and a baseline, and checks that the check passes or
# fails.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/check-audit-coverage.sh"
failures=0

# Two auditing tests (one through a helper in another file), one test without an audit, and a
# watch test that audits through a helper with a trailing closure.
tests='import XCTest

final class FirstUITests: XCTestCase {
    func testAudited() throws {
        try audit(XCUIApplication())
    }

    // func testCommentedOut() { try audit(XCUIApplication()) }
    func testNoAudit() {
        let text = "try audit(app) in a string is not a call"
        XCTAssertFalse(text.isEmpty)
    }
}

extension FirstUITests {
    @MainActor
    func testThroughAHelper() throws {
        try auditTwice(XCUIApplication())
    }
}'

helpers='import XCTest

extension FirstUITests {
    func audit(_ app: XCUIApplication) throws {
        try app.performAccessibilityAudit()
    }

    private func auditTwice(_ app: XCUIApplication) throws {
        try audit(app)
        try audit(app)
    }
}'

watch='import XCTest

final class WatchUITests: XCTestCase {
    func look(_ app: XCUIApplication) throws {
        try app.performCompleteAccessibilityAudit { _ in false }
    }

    func testWatch() throws {
        try look(XCUIApplication())
    }
}'

header='| Screen | State | Text size | Layout | Appearance | Device | Checks | Test |
| --- | --- | --- | --- | --- | --- | --- | --- |'
row_a='| Camera | default | default | left to right | dark | both | all | `FirstUITests/testAudited` |'
row_b='| Settings | default | largest | left to right | light | iPhone | all | `FirstUITests/testThroughAHelper` |'
row_c='| Settings | default | largest | left to right | light | iPad | all but contrast (iPad) | `FirstUITests/testThroughAHelper` |'
row_w='| Watch › Remote Shutter | camera ready | default | left to right | dark | watch | all | `WatchUITests/testWatch` |'
rows="$row_a
$row_b
$row_c
$row_w"
baseline='# comment
Camera | default | default | left to right | dark | both | all
Settings | default | largest | left to right | light | iPhone | all
Settings | default | largest | left to right | light | iPad | all but contrast (iPad)
Watch › Remote Shutter | camera ready | default | left to right | dark | watch | all'

case_tree() { # case_tree "want" "name" "table rows" ["baseline"]
  local want=$1 name=$2 table=$3 base=${4-$baseline} d got
  d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/App/NopeWatchUITests" "$d/docs" "$d/scripts"
  printf '%s\n' "$tests" >"$d/App/NopeAppUITests/A.swift"
  printf '%s\n' "$helpers" >"$d/App/NopeAppUITests/Support.swift"
  printf '%s\n' "$watch" >"$d/App/NopeWatchUITests/W.swift"
  printf '# Testing\n\n### Audit coverage\n\n<!-- audit-coverage:start -->\n%s\n%s\n<!-- audit-coverage:end -->\n' \
    "$header" "$table" >"$d/docs/TESTING.md"
  printf '%s\n' "$base" >"$d/scripts/audit-coverage-baseline.txt"
  if "$script" "$d" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}

case_tree pass "every audit listed once, every baseline row present" "$rows"
case_tree pass "a baseline state audited by another test" "$row_b
$row_c
$row_w
| Camera | default | default | left to right | dark | both | all | \`FirstUITests/testThroughAHelper\` |
| Camera | Burst running | default | left to right | dark | both | all | \`FirstUITests/testAudited\` |"
case_tree pass "a new state that the baseline doesn't have" "$rows
| Camera | Burst running | default | left to right | dark | both | all | \`FirstUITests/testAudited\` |"
case_tree fail "a test that doesn't exist" "$rows
| Camera | Burst running | default | left to right | dark | both | all | \`FirstUITests/testMissing\` |"
case_tree fail "a test that calls no audit helper" "$rows
| Camera | Burst running | default | left to right | dark | both | all | \`FirstUITests/testNoAudit\` |"
case_tree fail "a commented-out test" "$rows
| Camera | Burst running | default | left to right | dark | both | all | \`FirstUITests/testCommentedOut\` |"
case_tree fail "an auditing test in no row" "$row_b
$row_c
$row_w" "Settings | default | largest | left to right | light | iPhone | all"
case_tree fail "an auditing watch test in no row" "$row_a
$row_b
$row_c" ""
case_tree fail "two rows of the same state" "$rows
| Camera | default | default | left to right | dark | both | all | \`FirstUITests/testThroughAHelper\` |"
case_tree fail "a baseline row removed from the table" "$row_a
$row_b
$row_w"
case_tree fail "a baseline row whose checks changed" "$row_a
$row_b
| Settings | default | largest | left to right | light | iPad | all but contrast, Dynamic Type (iPad) | \`FirstUITests/testThroughAHelper\` |
$row_w"
case_tree fail "a row without its test in backticks" "$row_a
$row_b
$row_c
| Watch › Remote Shutter | camera ready | default | left to right | dark | watch | all | WatchUITests/testWatch |"
case_tree fail "a row with a missing column" "$rows
| Camera | Burst running | default | left to right | dark | all | \`FirstUITests/testAudited\` |"
case_tree fail "an unknown layout" "$rows
| Camera | Burst running | default | sideways | dark | both | all | \`FirstUITests/testAudited\` |"
case_tree fail "an unknown device" "$rows
| Camera | Burst running | default | left to right | dark | Mac | all | \`FirstUITests/testAudited\` |"
case_tree fail "an empty table" ""

# No table markers at all.
d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/docs" "$d/scripts"
printf '# Testing\n' >"$d/docs/TESTING.md"; : >"$d/scripts/audit-coverage-baseline.txt"
if "$script" "$d" >/dev/null 2>&1; then echo "FAIL no table (expected fail, got pass)"; failures=$((failures + 1)); else echo "ok   no table"; fi
rm -rf "$d"

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all audit coverage check tests passed"
