#!/usr/bin/env bash
# Coverage gate for the logic modules (AGENTS.md, "Full test coverage").
# Usage: scripts/check-coverage.sh <package-derived-data> [--app <app-derived-data>]
# Reads the coverage profile from an `xcodebuild test -enableCodeCoverage YES` run of the
# NopeKit-Package scheme, and fails unless every line and region in NopeCore, NopeCapture,
# NopeDevelop, NopeSigning and NopeWatchLink is covered, except the files in
# scripts/coverage-exclusions.txt. NopeViewfinder is an interface module, outside it.
#
# The app's interface (App/NopeUI, decision 209) is outside it too, except its non-UI code: every
# Swift file under App/NopeUI/Logic (the app's logic) and App/NopeUI/Configs (the configuration it
# passes to the package, decision 212) is held to the same 100%. Its coverage comes from the app's
# unit tests (`xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI -enableCodeCoverage
# YES`), whose derived data is passed with --app. NopeUI is a static framework, so its code is
# measured in the test bundle's binary; the unit tests compile Configs/ themselves. --app is
# required while either folder holds a Swift file.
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
app_roots=(App/NopeUI/Logic App/NopeUI/Configs)

# The app's roots that hold a Swift file; only those are gated.
gated_app_roots=()
for app_root in "${app_roots[@]}"; do
  if [[ -n $(find "$here/$app_root" -name '*.swift' -type f 2>/dev/null | head -n 1) ]]; then
    gated_app_roots+=("$app_root")
  fi
done
app_gated=no
if [[ ${#gated_app_roots[@]} -gt 0 ]]; then
  app_gated=yes
  [[ -n "$app" ]] || { echo "coverage: ${gated_app_roots[*]} hold Swift files; pass the app's unit-test derived data with --app"; exit 1; }
fi

# The newest coverage profile of a derived data folder: a run on another Simulator leaves its own there.
newest_profile() {
  local newest="" file
  while IFS= read -r file; do
    if [[ -z "$newest" || "$file" -nt "$newest" ]]; then newest=$file; fi
  done < <(find "$1/Build/ProfileData" -name Coverage.profdata)
  printf '%s' "$newest"
}

profile=$(newest_profile "$derived")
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
  echo "app: ${app_roots[*]} hold no Swift file; nothing of the app is gated"
  exit 0
fi
app_profile=$(newest_profile "$app")
[[ -n "$app_profile" ]] || { echo "coverage: no Coverage.profdata under $app"; exit 1; }
binary=$(find "$app/Build/Products" -path '*/NopeAppUnitTests.xctest/NopeAppUnitTests' -type f | head -n 1)
[[ -n "$binary" ]] || { echo "coverage: no NopeAppUnitTests binary under $app"; exit 1; }
xcrun llvm-cov export -summary-only -instr-profile "$app_profile" "$binary" |
  python3 -I "$here/scripts/coverage_gate.py" "$here" "${gated_app_roots[@]}"
