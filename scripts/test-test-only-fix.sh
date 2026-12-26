#!/usr/bin/env bash
# Tests for scripts/test_only_fix.py and scripts/ui-content-key.sh --without-tests (issue #329):
# a small repository with its own rules, app file and UI test files, and a passing and a failing
# case for each rule. Nothing is built or run on a Simulator.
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

# --- failed: the failed tests of a finished run --------------------------------------------------
row() { printf '{"test": "%s", "result": "%s", "attempt": 1}\n' "$1" "$2"; }
{ row "NopeAppUITests/ViewerUITests/testViewerCloses()" failed; row "NopeAppUITests/SettingsUITests/testOpen()" passed; } >"$work/a.jsonl"
{ row "NopeAppUITests/SettingsUITests/testSearch" flaky; row "NopeAppUITests/SettingsUITests/testSearch" failed
  row "NopeAppUITests/SettingsUITests/testOther" failed; row "NopeAppUITests/SettingsUITests/testOther" passed; } >"$work/b.jsonl"
failed() { python3 -I "$here/test_only_fix.py" failed "$@" 2>&1; }
check "failed: failed and flaky tests, the last result of each, without ()" "$(failed "$work/a.jsonl" "$work/b.jsonl")" \
  "NopeAppUITests/SettingsUITests/testSearch
NopeAppUITests/ViewerUITests/testViewerCloses"
row "NopeAppUITests/ViewerUITests/testViewerCloses" interrupted >"$work/cut.jsonl"
status=0; out=$(failed "$work/a.jsonl" "$work/cut.jsonl") || status=$?
check "failed: a test cut short means the run didn't finish" "$status/$(grep -c "cut short" <<<"$out")" 1/1
status=0; out=$(failed "$work/missing.jsonl") || status=$?
check "failed: a missing results file" "$status/$(grep -c "can't be read" <<<"$out")" 1/1
: >"$work/empty.jsonl"
status=0; out=$(failed "$work/empty.jsonl") || status=$?
check "failed: an empty results file" "$status/$(grep -c "has no results" <<<"$out")" 1/1
echo '{"result": "failed"}' >"$work/bad.jsonl"
status=0; out=$(failed "$work/bad.jsonl") || status=$?
check "failed: a line that isn't a result" "$status/$(grep -c "isn't a result" <<<"$out")" 1/1
echo 'not json' >"$work/bad2.jsonl"
status=0; failed "$work/bad2.jsonl" >/dev/null || status=$?
check "failed: a line that isn't JSON" "$status" 1
status=0; python3 -I "$here/test_only_fix.py" failed >/dev/null 2>&1 || status=$?
check "failed: no file is a usage error" "$status" 2

# --- decide: a small repository ----------------------------------------------------------------
repo=$work/repo
mkdir -p "$repo/scripts" "$repo/App/NopeApp" "$repo/App/NopeAppUITests" "$repo/App/NopeWatchUITests" "$repo/Tests/NopeCoreTests" "$repo/Sources"
cp "$here/ui-content-key.sh" "$here/affected_tests.py" "$here/changed_tests.py" "$here/test_only_fix.py" "$repo/scripts/"
cat >"$repo/scripts/affected-tests-rules.txt" <<'EOF'
none Tests/*
none scripts/ui-test-shards.txt
tests App/NopeAppUITests/* @self
tests App/NopeWatchUITests/* @watch
full *
EOF
echo "struct App {}" >"$repo/App/NopeApp/App.swift"
echo "enum Core {}" >"$repo/Sources/Core.swift"
cat >"$repo/App/NopeAppUITests/ViewerUITests.swift" <<'EOF'
final class ViewerUITests: XCTestCase {
    func testViewerCloses() { XCTAssert(false) }
    func testViewerOpens() {}
}
EOF
cat >"$repo/App/NopeAppUITests/SettingsUITests.swift" <<'EOF'
final class SettingsUITests: XCTestCase {
    func testSearch() {}
}
extension XCTestCase {
    func openSettings() {}
}
EOF
cat >"$repo/App/NopeAppUITests/HelpUITests.swift" <<'EOF'
final class HelpUITests: XCTestCase {
    func testHelp() { openSettings() }
}
EOF
cat >"$repo/App/NopeAppUITests/NopeAppUITests.swift" <<'EOF'
final class NopeAppUITests: XCTestCase {
    func testFirstTap() { XCTAssert(false) }
}
EOF
cat >"$repo/App/NopeWatchUITests/WatchUITests.swift" <<'EOF'
final class WatchUITests: XCTestCase {
    func testWatchShutter() {}
}
EOF
echo "func coreWorks() {}" >"$repo/Tests/NopeCoreTests/CoreTests.swift"
echo "1 1 ViewerUITests/testViewerCloses 10e 10e" >"$repo/scripts/ui-test-shards.txt"
git -C "$repo" init -q
git -C "$repo" -c user.name=t -c user.email=t@example.invalid add -A
git -C "$repo" -c user.name=t -c user.email=t@example.invalid commit -qm base
base=$(git -C "$repo" rev-parse HEAD)
commit() { git -C "$repo" -c user.name=t -c user.email=t@example.invalid commit -qam "$1"; git -C "$repo" rev-parse HEAD; }
decide() { # decide <head> <failed test…>: the decision, run in the repository at <head>
  local head=$1
  shift
  git -C "$repo" checkout -q "$head"
  printf '%s\n' "$@" >"$work/failed"
  (cd "$repo" && python3 -I scripts/test_only_fix.py decide "$base" "$head" "$work/failed")
}
reset() { git -C "$repo" checkout -q "$base"; }

# A fix of the failing test, and its shard line.
sed -i.orig 's/XCTAssert(false)/XCTAssert(true)/' "$repo/App/NopeAppUITests/ViewerUITests.swift"
echo "1 1 ViewerUITests/testViewerCloses 12e 12e" >"$repo/scripts/ui-test-shards.txt"
rm -f "$repo"/App/NopeAppUITests/*.orig
fix=$(commit fix)
out=$(decide "$fix" NopeAppUITests/ViewerUITests/testViewerCloses)
check "decide: a fix of the failed test's file is targeted" "$(sed -n 1p <<<"$out")" "targeted=true"
check "decide: it runs the fixed test, not the others in its file" "$(grep '^ids=' <<<"$out")" \
  "ids=NopeAppUITests/ViewerUITests/testViewerCloses"
check "decide: no kept result rests on a changed helper" "$(grep '^kept=' <<<"$out")" "kept=false"
check "decide: the watch tests don't run" "$(grep '^watch=' <<<"$out")" "watch=false"
check "keys: the same app without tests" "$(cd "$repo" && scripts/ui-content-key.sh --without-tests "$base")" \
  "$(cd "$repo" && scripts/ui-content-key.sh --without-tests "$fix")"
if [[ $(cd "$repo" && scripts/ui-content-key.sh "$base") != "$(cd "$repo" && scripts/ui-content-key.sh "$fix")" ]]; then
  ok "keys: the full key still changes with a test"
else bad "keys: the full key still changes with a test"; fi
check "keys: --without-tests lists no test source" \
  "$(cd "$repo" && scripts/ui-content-key.sh --without-tests --inputs "$fix" | grep -cE 'Tests|ui-test-shards' || true)" 0
check "keys: --without-tests lists the rest of App/" \
  "$(cd "$repo" && scripts/ui-content-key.sh --without-tests --inputs "$fix" | grep -c '^App/NopeApp ')" 1

out=$(decide "$fix")
check "decide: a base with no failed test is not a failed run" "$(head -2 <<<"$out")" \
  $'targeted=false\nwhy=the base\'s run has no failed test, so it isn\'t a failed run'
out=$(decide "$fix" NopeAppUITests/HelpUITests/testHelp)
check "decide: a failed test the head doesn't change" "$(head -2 <<<"$out")" \
  $'targeted=false\nwhy=NopeAppUITests/HelpUITests/testHelp failed but the head doesn\'t change it or anything it uses'
check "decide: not targeted runs the watch tests too" "$(grep '^watch=' <<<"$out")" "watch=true"

# An app file changed with the test.
echo "struct App { let x = 1 }" >"$repo/App/NopeApp/App.swift"
app=$(commit app)
out=$(decide "$app" NopeAppUITests/ViewerUITests/testViewerCloses)
check "decide: a change to the app is not test-only" "$(head -2 <<<"$out")" \
  $'targeted=false\nwhy=the content key without tests differs from the base\'s (changed: App/NopeApp/App.swift)'
reset

# A unit test of the app and a document changed with the test.
mkdir -p "$repo/App/NopeAppUnitTests" "$repo/docs"
echo "func unit() {}" >"$repo/App/NopeAppUnitTests/UnitTests.swift"; echo "Results." >"$repo/docs/TESTING.md"
printf 'none docs/*\nnone App/NopeAppUnitTests/*\n' | cat - "$repo/scripts/affected-tests-rules.txt" >"$work/rules"
cat "$work/rules" >"$repo/scripts/affected-tests-rules.txt"
sed -i.orig 's/XCTAssert(false)/XCTAssert(true)/' "$repo/App/NopeAppUITests/ViewerUITests.swift"
rm -f "$repo"/App/NopeAppUITests/*.orig
git -C "$repo" add -A
out=$(decide "$(commit documents)" NopeAppUITests/ViewerUITests/testViewerCloses)
check "decide: a document and a unit test may change with the fix" "$(head -1 <<<"$out")/$(grep '^ids=' <<<"$out")" \
  "targeted=true/ids=NopeAppUITests/ViewerUITests/testViewerCloses"
reset

# A shared helper changed: the failed test that uses it runs, and the others keep their results.
sed -i.orig 's/func openSettings() {}/func openSettings() { tap() }/' "$repo/App/NopeAppUITests/SettingsUITests.swift"
rm -f "$repo"/App/NopeAppUITests/*.orig
helper=$(commit helper)
out=$(decide "$helper" NopeAppUITests/HelpUITests/testHelp)
check "decide: a fix in a shared helper is targeted" "$(head -1 <<<"$out")" "targeted=true"
check "decide: it runs the failed test that uses the helper" "$(grep '^ids=' <<<"$out")" "ids=NopeAppUITests/HelpUITests/testHelp"
check "decide: it keeps no other result of the helper" "$(grep '^kept=' <<<"$out")" "kept=false"
out=$(decide "$helper" NopeAppUITests/SettingsUITests/testSearch)
check "decide: a failed test that doesn't use the helper isn't fixed" "$(sed -n 2p <<<"$out" | grep -c "or anything it uses")" 1
reset
sed -i.orig 's/func testSearch() {}/func testSearch() { openSettings() }/; s/func openSettings() {}/func openSettings() { tap() }/' "$repo/App/NopeAppUITests/SettingsUITests.swift"
rm -f "$repo"/App/NopeAppUITests/*.orig
out=$(decide "$(commit both)" NopeAppUITests/SettingsUITests/testSearch)
check "decide: a passed test of another file isn't run for a shared helper" "$(grep '^ids=' <<<"$out")" "ids=NopeAppUITests/SettingsUITests/testSearch"
check "decide: and the result says that it was kept" "$(grep '^kept=' <<<"$out")" "kept=true"
reset
echo "import Vision" >>"$work/imports"; cat "$repo/App/NopeAppUITests/ViewerUITests.swift" >>"$work/imports"
cp "$work/imports" "$repo/App/NopeAppUITests/ViewerUITests.swift"
out=$(decide "$(commit imports)" NopeAppUITests/ViewerUITests/testViewerCloses)
check "decide: a change outside the declarations runs everything" "$(sed -n 2p <<<"$out")" \
  "why=App/NopeAppUITests/ViewerUITests.swift changed outside its declarations, so everything runs"
reset

# A watch test and a unit test fixed.
sed -i.orig 's/func testWatchShutter() {}/func testWatchShutter() { tap() }/' "$repo/App/NopeWatchUITests/WatchUITests.swift"
rm -f "$repo"/App/NopeWatchUITests/*.orig
echo "// fixed" >>"$repo/Tests/NopeCoreTests/CoreTests.swift"
watch=$(commit watch)
out=$(decide "$watch" NopeWatchUITests/WatchUITests/testWatchShutter NopeCoreTests/CoreTests/coreWorks)
check "decide: a watch and a unit test fix are targeted" "$(head -1 <<<"$out")" "targeted=true"
check "decide: no iPhone or iPad test runs" "$(grep '^ids=' <<<"$out")" "ids="
check "decide: the watch tests run" "$(grep '^watch=' <<<"$out")" "watch=true"
reset

# A failed test of a UI test target that a targeted run doesn't run.
mkdir -p "$repo/App/NopeAppIntentsUITests"
echo "    func testShortcut() {}" >"$repo/App/NopeAppIntentsUITests/IntentsUITests.swift"
echo "none App/NopeAppIntentsUITests/*" | cat - "$repo/scripts/affected-tests-rules.txt" >"$work/rules"
cat "$work/rules" >"$repo/scripts/affected-tests-rules.txt"
git -C "$repo" add -A; first=$base; base=$(commit intents)
echo "    // fixed" >>"$repo/App/NopeAppIntentsUITests/IntentsUITests.swift"
sed -i.orig 's/XCTAssert(false)/XCTAssert(true)/' "$repo/App/NopeAppUITests/ViewerUITests.swift"
rm -f "$repo"/App/NopeAppUITests/*.orig
intents=$(commit "fix two")
for name in IntentsUITests/testShortcut NopeAppIntentsUITests/IntentsUITests/testShortcut; do
  out=$(decide "$intents" NopeAppUITests/ViewerUITests/testViewerCloses "$name")
  check "decide: a failed test that wouldn't run again ($name)" "$(head -2 <<<"$out")" \
    $'targeted=false\nwhy=NopeAppIntentsUITests/IntentsUITests/testShortcut failed and wouldn\'t run again'
done
base=$first
reset

# Failed tests named as a run's results name them, Class/test.
out=$(decide "$fix" ViewerUITests/testViewerCloses)
check "decide: a Class/test failure runs as Target/Class/test" "$(grep '^ids=' <<<"$out")" \
  "ids=NopeAppUITests/ViewerUITests/testViewerCloses"
reset
sed -i.orig 's/XCTAssert(false)/XCTAssert(true)/' "$repo/App/NopeAppUITests/NopeAppUITests.swift"
rm -f "$repo"/App/NopeAppUITests/*.orig
named=$(commit named)
out=$(decide "$named" NopeAppUITests/testFirstTap)
check "decide: a class named like its target is listed once, with its target" "$(grep '^ids=' <<<"$out")" \
  "ids=NopeAppUITests/NopeAppUITests/testFirstTap"
out=$(cd "$repo" && python3 -I -c 'import sys; sys.path.insert(0, "scripts"); import test_only_fix as t
print(t.qualified(".", "Gone/testGone", ["App/NopeAppUITests/NopeAppUITests.swift", "Sources/Core.swift"]))')
check "decide: a Class/test no changed App file defines stays as it is" "$out" "Gone/testGone"
reset

out=$(cd "$repo" && python3 -I scripts/test_only_fix.py decide "$base" no-such-commit "$work/failed")
check "decide: a git failure is not targeted" "$(head -1 <<<"$out")/$(sed -n 2p <<<"$out" | grep -c "couldn't be compared")" "targeted=false/1"
out=$(cd "$repo" && python3 -I scripts/test_only_fix.py decide "$base" "$base" "$work/no-file")
check "decide: a missing failed tests file is not targeted" "$(head -1 <<<"$out")" "targeted=false"
printf 'NopeAppUITests/ViewerUITests/testViewerCloses\n' >"$work/failed"
out=$(cd "$repo" && python3 -I scripts/test_only_fix.py decide "$base" "$base" "$work/failed")
check "decide: a head that changes nothing" "$(sed -n 2p <<<"$out")" "why=the head changes nothing"
out=$(python3 -I "$repo/scripts/test_only_fix.py" decide "$base" "$base" "$work/failed" --root "$repo")
check "decide: --root names the repository" "$(sed -n 2p <<<"$out")" "why=the head changes nothing"
status=0; (cd "$repo" && python3 -I scripts/test_only_fix.py decide "$base") >/dev/null 2>&1 || status=$?
check "decide: too few arguments is a usage error" "$status" 2

# The keys differ although only test sources changed (a guard for a mismatch between the two lists).
out=$(cd "$repo" && python3 -I -c 'import sys; sys.path.insert(0, "scripts"); import test_only_fix as t
print(t.decide(".", {"Tests/NopeCoreTests/CoreTests.swift": ""}, ["NopeCoreTests/CoreTests/coreWorks"], False)[1])')
check "decide: a different key without tests is not targeted" "$out" "the content key without tests differs from the base's"
out=$(cd "$repo" && python3 -I -c 'import sys; sys.path.insert(0, "scripts"); import test_only_fix as t
print(t.defined_in(".", "A/B/coreWorks", ["Tests/NopeCoreTests/CoreTests.swift", "missing.swift", "scripts/ui-test-shards.txt"]))')
check "decide: a test is found in a changed Swift file, other files skipped" "$out" "True"

# The repository's own key: the default key is unchanged by --without-tests's code.
check "keys: the repository's --without-tests inputs leave out its test folders" \
  "$(cd "$here/.." && scripts/ui-content-key.sh --without-tests --inputs | grep -cE '^(Tests|App/NopeAppUnitTests|App/NopeAppUITests|App/NopeWatchUITests|App/NopeAppIntentsUITests|scripts/ui-test-shards.txt|scripts/audit-coverage-baseline.txt) ' || true)" 0
status=0; (cd "$here/.." && scripts/ui-content-key.sh --without-tests a b) >/dev/null 2>&1 || status=$?
check "keys: too many arguments is a usage error" "$status" 2

if ((failures)); then echo "$failures case(s) failed"; exit 1; fi
echo "all test-only fix tests passed"
