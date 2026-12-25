#!/usr/bin/env bash
# Documentation checks (AGENTS.md, "Documentation is checked in CI").
# Usage: scripts/check-docs.sh <derived-data-path> [--write]
# 1. Builds the DocC documentation for every NopeKit module, with internal symbols included,
#    and fails on any documentation warning in a NopeKit module. Then does the same for the app's
#    interface, the NopeUI scheme of the app's project (App/NopeUI; decision 209), into
#    <derived-data-path>-app. Warnings in third-party
#    packages' own documentation (the C2PA library and Apple's Swift packages) aren't ours to fix,
#    so DocC's global --warnings-as-errors isn't used; the warnings are filtered by path instead.
# 2. Fails if any public or internal symbol lacks its own DocC comment, in the package or in
#    App/NopeUI.
# 3. Exports the package's API as Markdown to docs/api/ and fails if it differs from the
#    committed copy. App/NopeUI is not exported: docs/api/ is the package's API.
#    Pass --write to update docs/api/ instead of failing.
set -euo pipefail

derived="${1:?usage: check-docs.sh <derived-data-path> [--write]}"
mode="${2:-check}"
here="$(cd "$(dirname "$0")/.." && pwd)"
modules=(NopeCore NopeCapture NopeDevelop NopeSigning NopeViewfinder NopeWatchLink)
cd "$here"

build_log=$(mktemp)
if ! xcodebuild -quiet docbuild \
  -scheme NopeKit-Package \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$derived" \
  OTHER_SWIFT_FLAGS='$(inherited) -symbol-graph-minimum-access-level internal' 2>&1 | tee "$build_log"; then
  echo "docs: the DocC build failed"; exit 1
fi
if grep -E "/(Sources|Tests)/Nope[A-Za-z]+/.*: (warning|error):" "$build_log"; then
  echo "docs: documentation warnings in NopeKit modules (listed above)"; exit 1
fi

# The app's interface: the same warning rule and the same comment rule, nothing exported.
# -symbol-graph-skip-synthesized-members (swiftc -help-hidden: "Skip members inherited through
# classes or default implementations") leaves out the members every SwiftUI view inherits. They are
# declared outside App/NopeUI, so neither rule reads them; a member declared in App/NopeUI stays in
# the graph where it is declared. Measured on a Mac on 2026-12-24: 32 seconds instead of 496, a
# symbol file of 9.9 MB instead of 1,049, and the same 4,510 symbols declared in App/NopeUI.
app_derived="$derived-app"
if ! xcodebuild -quiet docbuild \
  -project App/NopeCamera.xcodeproj \
  -scheme NopeUI \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$app_derived" \
  CODE_SIGNING_ALLOWED=NO \
  OTHER_SWIFT_FLAGS='$(inherited) -symbol-graph-minimum-access-level internal -symbol-graph-skip-synthesized-members' 2>&1 | tee "$build_log"; then
  echo "docs: the DocC build of the app's interface failed"; exit 1
fi
if grep -E "/App/NopeUI/.*: (warning|error):" "$build_log"; then
  echo "docs: documentation warnings in App/NopeUI (listed above)"; exit 1
fi
rm -f "$build_log"

graphs=$(mktemp -d)
app_graphs=$(mktemp -d)
trap 'rm -rf "$graphs" "$app_graphs"' EXIT
# One architecture is enough: the API is the same on every simulator architecture.
find "$derived/Build/Intermediates.noindex" -path '*/symbol-graph/swift/arm64-apple-ios-simulator/*' \
  -name '*.symbols.json' -exec cp {} "$graphs/" \;
find "$app_derived/Build/Intermediates.noindex" -path '*/NopeUI.build/*' -path '*/symbol-graph/*' \
  -path '*arm64*' -name 'NopeUI*.symbols.json' -exec cp {} "$app_graphs/" \;
[[ -n $(find "$app_graphs" -name 'NopeUI.symbols.json') ]] || { echo "docs: no symbol graph of NopeUI was built"; exit 1; }
python3 -I "$here/scripts/docs_tool.py" --sources App/NopeUI "$here" "$app_graphs" - NopeUI

out="$here/docs/api"
[[ "$mode" == "--write" ]] || out=$(mktemp -d)
python3 -I "$here/scripts/docs_tool.py" "$here" "$graphs" "$out" "${modules[@]}"

if [[ "$mode" != "--write" ]]; then
  if ! diff -ru "$here/docs/api" "$out"; then
    echo "docs: docs/api/ is out of date; run scripts/check-docs.sh <derived-data-path> --write"
    exit 1
  fi
  echo "docs/api/ matches the code"
fi
