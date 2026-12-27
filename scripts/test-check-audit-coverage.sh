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

case_tree() { # case_tree "want" "name" "table rows" ["baseline"] ["another test file"] ["shard list"]
  local want=$1 name=$2 table=$3 base=${4-$baseline} extra=${5-} shards=${6-} d got
  d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/App/NopeWatchUITests" "$d/docs" "$d/scripts"
  printf '%s\n' "$tests" >"$d/App/NopeAppUITests/A.swift"
  [[ -z $extra ]] || printf '%s\n' "$extra" >"$d/App/NopeAppUITests/Checks.swift"
  printf '%s\n' "$helpers" >"$d/App/NopeAppUITests/Support.swift"
  printf '%s\n' "$watch" >"$d/App/NopeWatchUITests/W.swift"
  printf '# Testing\n\n### Audit coverage\n\n<!-- audit-coverage:start -->\n%s\n%s\n<!-- audit-coverage:end -->\n' \
    "$header" "$table" >"$d/docs/TESTING.md"
  printf '%s\n' "$base" >"$d/scripts/audit-coverage-baseline.txt"
  [[ -z $shards ]] || printf '%s\n' "$shards" >"$d/scripts/ui-test-shards.txt"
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

# The checks column (issue #236): a test whose every audit call turns a check off, or turns it off
# on iPad, and the rows that must set that check aside.
checks_tests='import XCTest

final class ChecksUITests: XCTestCase {
    var isPad: Bool { false }

    func auditWith(_ app: XCUIApplication, checksDynamicType: Bool = true, checksContrast: Bool = true) throws {
        try app.performAccessibilityAudit()
    }

    func testNoContrast() throws {
        try auditWith(XCUIApplication(), checksContrast: false)
        try auditWith(XCUIApplication(), checksDynamicType: false, checksContrast: false)
    }

    func testNoContrastOnIPad() throws {
        try auditWith(XCUIApplication(), checksDynamicType: false, checksContrast: !isPad)
    }

    func testContrastOnce() throws {
        try auditWith(XCUIApplication(), checksContrast: false)
        try auditWith(XCUIApplication())
    }
}'
row_x='| Camera | x | default | left to right | dark | both | all but contrast (test choice) | `ChecksUITests/testNoContrast` |'
row_y='| Camera | y | default | left to right | dark | both | all but Dynamic Type (default size), contrast (iPad) | `ChecksUITests/testNoContrastOnIPad` |'
row_z='| Camera | z | default | left to right | dark | both | all | `ChecksUITests/testContrastOnce` |'
case_tree pass "rows that set aside the checks their tests never run" "$rows
$row_x
$row_y
$row_z" "$baseline" "$checks_tests"
case_tree pass "an iPhone row of a test that turns contrast off only on iPad" "$rows
$row_x
| Camera | y | default | left to right | dark | iPhone | all but Dynamic Type (default size) | \`ChecksUITests/testNoContrastOnIPad\` |
$row_z" "$baseline" "$checks_tests"
case_tree fail "a row that claims contrast for a test that never checks it" "$rows
| Camera | x | default | left to right | dark | both | all | \`ChecksUITests/testNoContrast\` |
$row_y
$row_z" "$baseline" "$checks_tests"
case_tree fail "a row that claims Dynamic Type for a test that never checks it" "$rows
$row_x
| Camera | y | default | left to right | dark | iPhone | all | \`ChecksUITests/testNoContrastOnIPad\` |
$row_z" "$baseline" "$checks_tests"
case_tree fail "an iPad row that claims contrast for a test that turns it off on iPad" "$rows
$row_x
| Camera | y | default | left to right | dark | iPad | all but Dynamic Type (default size) | \`ChecksUITests/testNoContrastOnIPad\` |
$row_z" "$baseline" "$checks_tests"
case_tree fail "contrast only for a test that never checks contrast" "$rows
| Camera | x | default | left to right | dark | both | contrast only | \`ChecksUITests/testNoContrast\` |
$row_y
$row_z" "$baseline" "$checks_tests"
case_tree fail "checks that don't start with all or contrast only" "$rows
| Camera | Burst running | default | left to right | dark | both | most | \`FirstUITests/testAudited\` |"

# Rule 6 (issue #332): a test on iPhone only (iPad shard "-") neither audits nor, in its own
# body, checks the idiom or size class or turns the device. A shared helper that checks the
# idiom doesn't count.
device_tests='import XCTest

final class DeviceUITests: XCTestCase {
    var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    func openSettings() { if isPad { } }
    func testPlain() { openSettings() }
    func testChecksTheIdiom() { if isPad { } }
    func testChecksTheSizeClass() { _ = XCUIApplication().horizontalSizeClass }
    func testTurns() { XCUIDevice.shared.orientation = .landscapeLeft }
    func testMentionsIsPadInAComment() {
        // isPad
    }
}'
on_iphone() { printf '# a comment: 1 - FirstUITests/testAudited 1 -\n'; for test in "$@"; do echo "1 - $test 1 -"; done; echo "1 1 FirstUITests/testNoAudit 1 1"; }
case_tree pass "iPhone only: a test that neither audits nor checks the device" "$rows" "$baseline" "$device_tests" \
  "$(on_iphone DeviceUITests/testPlain DeviceUITests/testMentionsIsPadInAComment)"
case_tree fail "iPhone only: a test that audits" "$rows" "$baseline" "$device_tests" "$(on_iphone FirstUITests/testThroughAHelper)"
case_tree fail "iPhone only: a test that checks the idiom" "$rows" "$baseline" "$device_tests" "$(on_iphone DeviceUITests/testChecksTheIdiom)"
case_tree fail "iPhone only: a test that checks the size class" "$rows" "$baseline" "$device_tests" "$(on_iphone DeviceUITests/testChecksTheSizeClass)"
case_tree fail "iPhone only: a test that turns the device" "$rows" "$baseline" "$device_tests" "$(on_iphone DeviceUITests/testTurns)"
case_tree pass "an auditing test with an iPad shard" "$rows" "$baseline" "$device_tests" "1 1 FirstUITests/testAudited 1 1"

# No table markers at all.
d=$(mktemp -d); mkdir -p "$d/App/NopeAppUITests" "$d/docs" "$d/scripts"
printf '# Testing\n' >"$d/docs/TESTING.md"; : >"$d/scripts/audit-coverage-baseline.txt"
if "$script" "$d" >/dev/null 2>&1; then echo "FAIL no table (expected fail, got pass)"; failures=$((failures + 1)); else echo "ok   no table"; fi
rm -rf "$d"

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all audit coverage check tests passed"
