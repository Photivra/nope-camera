#!/usr/bin/env bash
# Tests for scripts/affected_tests.py and scripts/run-all-tests.sh --affected: the selection cases
# use a small tree with its own rules and UI test files; the last cases check the repository's own
# rules and a dry run. Nothing is built or run on a Simulator.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
failures=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; [[ -z ${2:-} ]] || printf '%s\n' "$2" | sed 's/^/     /'; failures=$((failures + 1)); }

tree=$work/tree
mkdir -p "$tree/scripts" "$tree/App/NopeAppUITests"
cat >"$tree/scripts/affected-tests-rules.txt" <<'EOF'
# test rules
none docs/*
full Sources/Shared.swift
tests App/NopeAppUITests/* @self
tests *Watch* @watch
tests *Settings* Settings*
tests *Viewer* Viewer* Settings*
full *
EOF
cat >"$tree/App/NopeAppUITests/SettingsUITests.swift" <<'EOF'
import XCTest
extension NopeAppUITests {
    func testSettingsOpen() {}
    // func testCommentedOut() {}
    func testSettingsSearch() {}
}
EOF
cat >"$tree/App/NopeAppUITests/ViewerUITests.swift" <<'EOF'
final class ViewerUITests: XCTestCase {
    @MainActor func testViewerCloses() {}
}
EOF

select_paths() { # select_paths <path…>: the selection for these paths
  printf '%s\n' "$@" >"$work/paths"
  python3 -I "$here/affected_tests.py" select --paths "$work/paths" --root "$tree"
}
expect() { # expect <name> <mode> <watch> <ids> <path…>
  local name=$1 mode=$2 watch=$3 ids=$4 out
  shift 4
  out=$(select_paths "$@")
  if grep -qx "mode=$mode" <<<"$out" && grep -qx "watch=$watch" <<<"$out" && grep -qx "ids=$ids" <<<"$out"; then ok "$name"
  else bad "$name" "$out"; fi
}

S=NopeAppUITests/NopeAppUITests
expect "a documents change runs no UI tests" none false "" docs/A.md
expect "a shared file runs everything" full true "" Sources/Shared.swift
expect "a path no rule names runs everything" full true "" Other/Thing.swift
expect "a Settings file runs the Settings tests" some false "$S/testSettingsOpen,$S/testSettingsSearch" Sources/SettingsRows.swift
expect "a commented-out test isn't chosen" some false "$S/testSettingsOpen,$S/testSettingsSearch" Sources/SettingsRows.swift
expect "a Viewer file runs the viewer and Settings tests" some false "$S/testSettingsOpen,$S/testSettingsSearch,NopeAppUITests/ViewerUITests/testViewerCloses" Sources/PhotoViewer.swift
expect "a changed UI test file runs its own tests" some false "NopeAppUITests/ViewerUITests/testViewerCloses" App/NopeAppUITests/ViewerUITests.swift
expect "a watch file runs only the watch tests" some true "" App/NopeWatch/Row.swift
expect "a watch file and a Settings file" some true "$S/testSettingsOpen,$S/testSettingsSearch" App/NopeWatch/Row.swift Sources/SettingsRows.swift
expect "a shared file wins over a chosen area" full true "" Sources/SettingsRows.swift Sources/Shared.swift
expect "no changes run no UI tests" none false "" ""

out=$(select_paths Sources/SettingsRows.swift)
if grep -qF "why Sources/SettingsRows.swift: *Settings* -> SettingsUITests.swift" <<<"$out"; then ok "each path says why"; else bad "each path says why" "$out"; fi

# Rules that can't be read are a full run, and the check finds the problems.
cp "$tree/scripts/affected-tests-rules.txt" "$work/rules"
echo "maybe docs/*" >>"$tree/scripts/affected-tests-rules.txt"
expect "an unknown kind is a full run" full true "" docs/A.md
if ! python3 -I "$here/affected_tests.py" check --root "$tree" >/dev/null 2>&1; then ok "check: an unknown kind fails"; else bad "check: an unknown kind fails"; fi
cp "$work/rules" "$tree/scripts/affected-tests-rules.txt"
python3 -I -c 'import sys; p = sys.argv[1]; t = open(p).read(); open(p, "w").write(t.replace("tests *Viewer* Viewer*", "tests *Viewer* Viewr*"))' "$tree/scripts/affected-tests-rules.txt"
out=$(python3 -I "$here/affected_tests.py" check --root "$tree" 2>&1 || true)
if grep -qF "'Viewr*'" <<<"$out"; then ok "check: a test file pattern that matches nothing fails"; else bad "check: a test file pattern that matches nothing fails"; fi
cp "$work/rules" "$tree/scripts/affected-tests-rules.txt"
python3 -I -c 'import sys; p = sys.argv[1]; t = open(p).read(); open(p, "w").write(t.replace("full *\n", ""))' "$tree/scripts/affected-tests-rules.txt"
out=$(python3 -I "$here/affected_tests.py" check --root "$tree" 2>&1 || true)
if grep -qF "the last rule must be 'full *'" <<<"$out"; then ok "check: the last rule must be full *"; else bad "check: the last rule must be full *"; fi
cp "$work/rules" "$tree/scripts/affected-tests-rules.txt"
if python3 -I "$here/affected_tests.py" check --root "$tree" >/dev/null; then ok "check: good rules pass"; else bad "check: good rules pass"; fi

# A base that git can't use is a full run.
git init -q "$work/repo"
out=$(python3 -I "$here/affected_tests.py" select not-a-commit --root "$work/repo")
if grep -qx "mode=full" <<<"$out"; then ok "a base git can't use is a full run"; else bad "a base git can't use is a full run" "$out"; fi

# The repository's own rules.
if out=$(python3 -I "$here/affected_tests.py" check --root "$root" 2>&1); then ok "the repository's rules pass the check"; else bad "the repository's rules pass the check" "$out"; fi
rules_select() { printf '%s\n' "$@" >"$work/paths"; python3 -I "$here/affected_tests.py" select --paths "$work/paths" --root "$root"; }
for shared in App/NopeUI/DesignTokens.swift App/NopeUI/CameraReadyView.swift Sources/NopeCore/CameraModel.swift App/NopeApp/NopeApp.swift Package.resolved \
  Sources/NopeCore/SimulatedCaptureBackend.swift App/NopeApp/DebugTools/SimulatedScreen.swift App/Shared/SeriesActivity.swift \
  Sources/NopeCore/SaveSettings.swift Sources/NopeCore/CameraIntent.swift App/NopeUIResources/Localizable.xcstrings \
  .github/workflows/build.yml App/NopeAppUITests/SettingsUITests.swift; do
  if rules_select "$shared" | grep -qx mode=full; then ok "repository rules: $shared runs everything"; else bad "repository rules: $shared runs everything"; fi
done
if rules_select App/NopeUI/LightMeterSheet.swift | grep -qx mode=some; then ok "repository rules: the Light Meter runs a part"; else bad "repository rules: the Light Meter runs a part"; fi
if rules_select App/NopeAppUITests/BurstUITests.swift | grep -qx mode=some; then ok "repository rules: a test file no other file calls runs itself"; else bad "repository rules: a test file no other file calls runs itself"; fi
if rules_select Sources/NopeCore/HeatLevel.swift | grep -q 'HeatLevel\* ->'; then ok "repository rules: HeatLevel is the thermal area"; else bad "repository rules: HeatLevel is the thermal area"; fi
if rules_select docs/TESTING.md | grep -qx mode=none; then ok "repository rules: a document runs no UI tests"; else bad "repository rules: a document runs no UI tests"; fi
if rules_select App/NopeAppUnitTests/ManualViewsTests.swift | grep -qx mode=none; then ok "repository rules: an app unit test runs no UI tests"; else bad "repository rules: an app unit test runs no UI tests"; fi
for path in Examples/ExampleCamera/ExampleCamera/ExampleApp.swift Tools/PackageConsumer/Sources/PackageConsumer/ConsumerCamera.swift; do
  if rules_select "$path" | grep -qx mode=none; then ok "repository rules: $path runs no UI tests"; else bad "repository rules: $path runs no UI tests"; fi
done

# How a String Catalog's changed texts are traced to their screens.
if out=$(python3 -I "$here/test_affected_tests.py" 2>&1); then ok "changed texts: scripts/test_affected_tests.py"; else bad "changed texts: scripts/test_affected_tests.py" "$out"; fi
if out=$(python3 -I "$here/test_changed_tests.py" 2>&1); then ok "changed test sources: scripts/test_changed_tests.py"; else bad "changed test sources: scripts/test_changed_tests.py" "$out"; fi

# --affected with other options is refused.
if ! "$here/run-all-tests.sh" --affected HEAD --only docs --dry-run >/dev/null 2>&1; then ok "run-all-tests: --affected with --only is refused"; else bad "run-all-tests: --affected with --only is refused"; fi
if ! "$here/run-all-tests.sh" --affected not-a-commit --dry-run >/dev/null 2>&1; then ok "run-all-tests: --affected needs a commit"; else bad "run-all-tests: --affected needs a commit"; fi

if ((failures > 0)); then echo "$failures failed"; exit 1; fi
echo "all affected-tests tests passed"
