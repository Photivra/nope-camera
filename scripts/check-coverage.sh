#!/usr/bin/env bash
# Coverage gate for the logic modules (AGENTS.md, "Full test coverage").
# Usage: scripts/check-coverage.sh <package-derived-data> [--app <app-derived-data>]
# Reads the coverage profile from an `xcodebuild test -enableCodeCoverage YES` run of the
# NopeKit-Package scheme, and fails unless every line and region in NopeCore, NopeCapture,
# NopeDevelop, NopeSigning and NopeWatchLink is covered, except the files in
# scripts/coverage-exclusions.txt. NopeViewfinder is an interface module, outside it.
#
# The app's interface (App/NopeUI, decision 209) is outside it too, except its logic: every Swift
# file under App/NopeUI/Logic is held to the same 100%. Its coverage comes from the app's unit
# tests (`xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI -enableCodeCoverage
# YES`), whose derived data is passed with --app. NopeUI is a static framework, so its code is
# measured in the test bundle's binary. --app is required while App/NopeUI/Logic holds a Swift file.
# Swift's coverage mapping records each branch arm as a region and emits no separate branch
# records, so the region check is the branch check; branch records are also checked if present.
set -euo pipefail

usage="usage: check-coverage.sh <package-derived-data> [--app <app-derived-data>]"
derived="${1:?$usage}"
shift
app=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --app) app="${2:?$usage}"; shift 2 ;;
    *) echo "$usage"; exit 2 ;;
  esac
done
here="$(cd "$(dirname "$0")/.." && pwd)"
modules=(NopeCore NopeCapture NopeDevelop NopeSigning NopeWatchLink)
app_logic="App/NopeUI/Logic"

app_gated=no
if [[ -n $(find "$here/$app_logic" -name '*.swift' -type f 2>/dev/null | head -n 1) ]]; then
  app_gated=yes
  [[ -n "$app" ]] || { echo "coverage: $app_logic holds Swift files; pass the app's unit-test derived data with --app"; exit 1; }
fi

profile=$(find "$derived/Build/ProfileData" -name Coverage.profdata | head -n 1)
[[ -n "$profile" ]] || { echo "coverage: no Coverage.profdata under $derived"; exit 1; }

objects=()
for m in "${modules[@]}"; do
  o=$(find "$derived/Build/Products" -name "$m.o" | head -n 1)
  [[ -n "$o" ]] || { echo "coverage: no object file for $m"; exit 1; }
  objects+=("$o")
done

args=("${objects[0]}")
for o in "${objects[@]:1}"; do args+=(-object "$o"); done

xcrun llvm-cov export -summary-only -instr-profile "$profile" "${args[@]}" |
  python3 -I "$here/scripts/coverage_gate.py" "$here" "${modules[@]}"

if [[ $app_gated == no ]]; then
  echo "app: $app_logic holds no Swift file; nothing of the app is gated"
  exit 0
fi
app_profile=$(find "$app/Build/ProfileData" -name Coverage.profdata | head -n 1)
[[ -n "$app_profile" ]] || { echo "coverage: no Coverage.profdata under $app"; exit 1; }
binary=$(find "$app/Build/Products" -path '*/NopeAppUnitTests.xctest/NopeAppUnitTests' -type f | head -n 1)
[[ -n "$binary" ]] || { echo "coverage: no NopeAppUnitTests binary under $app"; exit 1; }
xcrun llvm-cov export -summary-only -instr-profile "$app_profile" "$binary" |
  python3 -I "$here/scripts/coverage_gate.py" "$here" "$app_logic"
