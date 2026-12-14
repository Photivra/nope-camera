#!/usr/bin/env bash
# Tests for scripts/check-archive.sh: each case builds a small archive tree (plists, and binaries
# whose UUID a fake dwarfdump reads from their first line, and whose linked libraries a fake otool
# reads from the lines after it) and checks pass or fail. The bundles (the app, an extension and
# the watch app) record a source commit (issue #203); no binary links an AI or machine-learning
# framework (issue #216).
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-archive.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0

# The fake dwarfdump prints "UUID: <id> (arm64) <path>" for each id on the file's first line.
cat >"$work/dwarfdump" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "--uuid" && -f "$2" ]] || exit 1
for id in $(head -n 1 "$2"); do echo "UUID: $id (arm64) $2"; done
SH
chmod +x "$work/dwarfdump"
export DWARFDUMP="$work/dwarfdump"
# The fake otool prints the file's name, then each line after the first as a linked library.
cat >"$work/otool" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "-L" && -f "$2" ]] || exit 1
echo "$2:"
tail -n +2 "$2" | while IFS= read -r library; do printf '\t%s (compatibility version 1.0.0, current version 1.0.0)\n' "$library"; done
SH
chmod +x "$work/otool"
export OTOOL="$work/otool"

plist() { # plist <bundle> <MinimumOSVersion or -> [executable]
  mkdir -p "$1"
  python3 -I - "$1/Info.plist" "$2" "${3:-}" <<'PY'
import plistlib, sys
info = {"CFBundlePackageType": "FMWK"}
if sys.argv[2] != "-":
    info["MinimumOSVersion"] = sys.argv[2]
if sys.argv[3]:
    info["CFBundleExecutable"] = sys.argv[3]
with open(sys.argv[1], "wb") as handle:
    plistlib.dump(info, handle, fmt=plistlib.FMT_BINARY)
PY
}
# stamp <bundle> <commit or -> <modified or -> [MinimumOSVersion]: a bundle's Info.plist with its
# source keys ("-" leaves a key out).
commit=1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d
other_commit=0123456789abcdef0123456789abcdef01234567
upper_commit=$(tr a-f A-F <<<"$commit")
stamp() {
  mkdir -p "$1"
  python3 -I - "$1/Info.plist" "$2" "$3" "${4:-26.0}" <<'PY'
import plistlib, sys
path, commit, modified, minimum = sys.argv[1:]
info = {"CFBundlePackageType": "APPL", "MinimumOSVersion": minimum}
if commit != "-":
    info["NopeSourceCommit"] = commit
if modified != "-":
    info["NopeSourceModified"] = modified
with open(path, "wb") as handle:
    plistlib.dump(info, handle, fmt=plistlib.FMT_BINARY)
PY
}
binary() { mkdir -p "$(dirname "$1")"; echo "$2" >"$1"; }
# links <binary> <library>…: adds linked libraries to a binary.
links() { local b=$1; shift; printf '%s\n' "$@" >>"$b"; }
system=/System/Library/Frameworks
dsym() { binary "$1/dSYMs/$2.dSYM/Contents/Resources/DWARF/$2" "$3"; }

# A passing archive: the app, an extension and the watch app, all with the same commit, and the
# app and the watch app each with one framework at its own minimum.
new_archive() {
  local a="$work/$1.xcarchive" app
  app="$a/Products/Applications/nope.app"
  stamp "$app" "$commit" NO
  binary "$app/nope" "-"
  links "$app/nope" /usr/lib/libSystem.B.dylib "$system/AVFoundation.framework/AVFoundation" "$system/SwiftUI.framework/SwiftUI" \
    "@rpath/C2PAC.framework/C2PAC" "$system/VisionKit.framework/VisionKit"
  plist "$app/Frameworks/C2PAC.framework" 26.0 C2PAC
  binary "$app/Frameworks/C2PAC.framework/C2PAC" "11111111-1111-1111-1111-111111111111"
  stamp "$app/PlugIns/NopeControls.appex" "$commit" NO
  binary "$app/PlugIns/NopeControls.appex/NopeControls" "-"
  stamp "$app/Extensions/NopeCaptureExtension.appex" "$commit" NO
  binary "$app/Extensions/NopeCaptureExtension.appex/NopeCaptureExtension" "-"
  stamp "$app/Watch/NopeWatch.app" "$commit" NO
  binary "$app/Watch/NopeWatch.app/NopeWatch" "-"
  plist "$app/Watch/NopeWatch.app/Frameworks/Kit.framework" 26.0 Kit
  binary "$app/Watch/NopeWatch.app/Frameworks/Kit.framework/Kit" "22222222-2222-2222-2222-222222222222"
  dsym "$a" C2PAC "11111111-1111-1111-1111-111111111111"
  dsym "$a" Kit "22222222-2222-2222-2222-222222222222"
  echo "$a"
}

expect() { # expect pass|fail "name" <archive> [arguments...]
  local want=$1 name=$2 got
  shift 2
  if "$check" "$@" >"$work/out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else
    echo "FAIL $name (expected $want, got $got)"; sed 's/^/     /' "$work/out"; failures=$((failures + 1)); fi
}

a=$(new_archive pass); expect pass "every framework matches its bundle and has a dSYM" "$a"

a=$(new_archive old-minimum)
plist "$a/Products/Applications/nope.app/Frameworks/C2PAC.framework" 15.0 C2PAC
expect fail "a framework at 15.0 in an app at 26.0 (the 1.0.0 archive)" "$a"
grep -q "MinimumOSVersion 15.0, but nope.app has 26.0" "$work/out" || { echo "FAIL the message names both versions"; failures=$((failures + 1)); }

a=$(new_archive no-minimum)
plist "$a/Products/Applications/nope.app/Frameworks/C2PAC.framework" - C2PAC
expect fail "a framework without MinimumOSVersion" "$a"

a=$(new_archive watch-minimum)
plist "$a/Products/Applications/nope.app/Watch/NopeWatch.app/Frameworks/Kit.framework" 27.0 Kit
expect fail "a watch app framework that doesn't match the watch app" "$a"

a=$(new_archive no-dsym)
rm -rf "$a/dSYMs/C2PAC.dSYM"
expect fail "a framework without a dSYM" "$a"

a=$(new_archive wrong-dsym)
dsym "$a" C2PAC "33333333-3333-3333-3333-333333333333"
expect fail "a dSYM whose UUID doesn't match the framework" "$a"

a=$(new_archive no-binary)
rm "$a/Products/Applications/nope.app/Frameworks/C2PAC.framework/C2PAC"
expect fail "a framework without its binary" "$a"

a=$(new_archive two-apps)
plist "$a/Products/Applications/other.app" 26.0
expect fail "an archive with two apps" "$a"

expect fail "a missing archive" "$work/none.xcarchive"

# The source commit (issue #203).
a=$(new_archive commit)
expect pass "every bundle records the commit the archive was built from" "$a" --commit "$commit"
grep -q "4 bundle(s) record commit $commit, unmodified" "$work/out" || { echo "FAIL the message names the commit"; failures=$((failures + 1)); }
expect fail "a commit that isn't the one the archive was built from" "$a" --commit "$other_commit"
grep -q "but the archive was built from $other_commit" "$work/out" || { echo "FAIL the message names both commits"; failures=$((failures + 1)); }
for bad in 1a2b3c4 "$upper_commit" "${commit:0:39}g" ""; do
  expect fail "--commit '$bad' refused" "$a" --commit "$bad"
done
expect fail "a second argument other than --commit" "$a" --sha "$commit"
expect fail "--commit without its value" "$a" --commit

a=$(new_archive no-commit)
stamp "$a/Products/Applications/nope.app/Extensions/NopeCaptureExtension.appex" - NO
expect fail "an extension without a commit" "$a" --commit "$commit"
grep -q "NopeCaptureExtension.appex: no NopeSourceCommit" "$work/out" || { echo "FAIL the message names the bundle"; failures=$((failures + 1)); }

a=$(new_archive empty-commit)
stamp "$a/Products/Applications/nope.app" "" NO
expect fail "an app with an empty commit (a build started from Xcode)" "$a"

for bad in "${commit:0:7}" "$upper_commit" "${commit:0:39}g" "${commit}0"; do
  a=$(new_archive "bad-commit-${bad:0:8}-${#bad}")
  stamp "$a/Products/Applications/nope.app/Watch/NopeWatch.app" "$bad" NO
  expect fail "a watch app commit '$bad'" "$a"
done

a=$(new_archive modified)
stamp "$a/Products/Applications/nope.app/PlugIns/NopeControls.appex" "$commit" YES
expect fail "an extension built from a tree with uncommitted changes" "$a" --commit "$commit"
grep -q "uncommitted changes" "$work/out" || { echo "FAIL the message says uncommitted changes"; failures=$((failures + 1)); }

a=$(new_archive no-modified)
stamp "$a/Products/Applications/nope.app" "$commit" -
expect fail "an app without NopeSourceModified" "$a"

a=$(new_archive differ)
stamp "$a/Products/Applications/nope.app/Watch/NopeWatch.app" "$other_commit" NO
expect fail "a watch app with another commit than the app" "$a"
grep -q "the bundles record different commits" "$work/out" || { echo "FAIL the message says the commits differ"; failures=$((failures + 1)); }

# No AI or machine-learning framework is linked (issue #216).
a=$(new_archive links-pass); expect pass "an archive linking only other frameworks (VisionKit is not Vision)" "$a"
grep -q "6 binary(ies) link no AI or machine-learning framework" "$work/out" || { echo "FAIL the message counts the binaries checked"; failures=$((failures + 1)); }
for framework in CoreML Vision NaturalLanguage Speech SoundAnalysis CreateML FoundationModels; do
  a=$(new_archive "links-$framework")
  links "$a/Products/Applications/nope.app/nope" "$system/$framework.framework/$framework"
  expect fail "the app links $framework" "$a"
  grep -q "nope.app/nope: links $framework.framework" "$work/out" || { echo "FAIL the message names the binary and $framework"; failures=$((failures + 1)); }
done
a=$(new_archive links-extension)
links "$a/Products/Applications/nope.app/Extensions/NopeCaptureExtension.appex/NopeCaptureExtension" "$system/Vision.framework/Vision"
expect fail "an extension links Vision" "$a"
a=$(new_archive links-watch)
links "$a/Products/Applications/nope.app/Watch/NopeWatch.app/NopeWatch" "$system/CoreML.framework/CoreML"
expect fail "the watch app links Core ML" "$a"
a=$(new_archive links-framework)
links "$a/Products/Applications/nope.app/Frameworks/C2PAC.framework/C2PAC" "$system/FoundationModels.framework/FoundationModels"
expect fail "an embedded framework links Foundation Models" "$a"
a=$(new_archive links-dylib)
binary "$a/Products/Applications/nope.app/Frameworks/libextra.dylib" "-"
links "$a/Products/Applications/nope.app/Frameworks/libextra.dylib" "$system/Speech.framework/Speech"
expect fail "an embedded dylib links Speech" "$a"
a=$(new_archive no-executable)
rm "$a/Products/Applications/nope.app/PlugIns/NopeControls.appex/NopeControls"
expect fail "an extension without its executable" "$a"
grep -q "NopeControls.appex: no executable NopeControls" "$work/out" || { echo "FAIL the message names the missing executable"; failures=$((failures + 1)); }

if [[ $failures -ne 0 ]]; then echo "$failures archive check test(s) failed"; exit 1; fi
echo "all archive check tests passed"
