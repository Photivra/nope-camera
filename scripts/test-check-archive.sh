#!/usr/bin/env bash
# Tests for scripts/check-archive.sh: each case builds a small archive tree (plists, and binaries
# whose UUID a fake dwarfdump reads from their first line, and whose linked libraries a fake otool
# reads from the lines after it, and whose imported symbols a fake nm reads from the lines after
# it that start with "_") and checks pass or fail. The bundles (the app, an extension and the
# watch app) record a source commit (issue #203); no binary links an AI or machine-learning
# framework (issue #216) or holds a path from a home folder (issue #311); each privacy manifest
# declares exactly the required-reason APIs its binary uses (issue #314).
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
# The fake nm prints the lines after the first that start with "_", as `nm -u` prints imports.
cat >"$work/nm" <<'SH'
#!/usr/bin/env bash
[[ "$1" == "-u" && "$2" == "-arch" && "$3" == "all" && -f "$4" ]] || exit 1
tail -n +2 "$4" | grep -a '^_' || true
SH
chmod +x "$work/nm"
export NM="$work/nm"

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

# A resource bundle names no executable (App Store Connect's error 90535 on 1.2.0's first upload).
a=$(new_archive resource-bundle)
plist "$a/Products/Applications/nope.app/NopeUIResources.bundle" 26.0
plist "$a/Products/Applications/nope.app/Extensions/NopeCaptureExtension.appex/NopeUIResources.bundle" 26.0
mkdir -p "$a/Products/Applications/nope.app/NoPlist.bundle"
expect pass "resource bundles without an executable's name, one without an Info.plist" "$a"
grep -q "2 resource bundle(s) name no executable" "$work/out" || { echo "FAIL the message counts the resource bundles"; failures=$((failures + 1)); }
plist "$a/Products/Applications/nope.app/Extensions/NopeCaptureExtension.appex/NopeUIResources.bundle" 26.0 NopeUIResources
expect fail "a resource bundle in an extension that names an executable" "$a"
grep -q "NopeCaptureExtension.appex/NopeUIResources.bundle: names a CFBundleExecutable ('NopeUIResources')" "$work/out" \
  || { echo "FAIL the message names the bundle"; failures=$((failures + 1)); }
a=$(new_archive resource-bundle-unreadable)
mkdir -p "$a/Products/Applications/nope.app/NopeUIResources.bundle"
echo "not a plist" >"$a/Products/Applications/nope.app/NopeUIResources.bundle/Info.plist"
expect fail "a resource bundle whose Info.plist can't be read" "$a"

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

# No absolute path from a home folder of the build machine (issue #311).
expect_message() { # expect_message "text": the last output says it
  grep -qF -- "$1" "$work/out" || { echo "FAIL the message says: $1"; sed 's/^/     /' "$work/out"; failures=$((failures + 1)); }
}
crypto_path=Library/Developer/Xcode/DerivedData/NopeCamera-abc/SourcePackages/checkouts/swift-crypto/Sources/CCryptoBoringSSL/crypto/asn1/a_int.cc
a=$(new_archive paths-pass)
links "$a/Products/Applications/nope.app/nope" "swift-crypto/Sources/CCryptoBoringSSL/crypto/asn1/a_int.cc" \
  "/home/.cargo/registry/src/serde-1.0.229/src/private/de.rs" "/rustc/58cf8f9c/library/std/src/fs.rs" "/UsersGuide"
expect pass "mapped paths, the C2PA library's remapped paths and /Users without a slash" "$a"
expect_message "6 binary(ies) hold no absolute path from a home folder"
a=$(new_archive paths-app)
links "$a/Products/Applications/nope.app/nope" "/Users/someone/$crypto_path" "/Users/someone/$crypto_path.2"
expect fail "the app holds a swift-crypto path in /Users/ (build 8 of 1.1.0)" "$a"
expect_message "nope.app/nope: holds 2 absolute path(s) from a home folder of the build machine, for example /Users/<name>/$crypto_path"
if grep -q someone "$work/out"; then echo "FAIL the message doesn't name the user"; failures=$((failures + 1)); fi
a=$(new_archive paths-extension)
printf '\0/Users/someone/src/a.swift\0' >>"$a/Products/Applications/nope.app/Extensions/NopeCaptureExtension.appex/NopeCaptureExtension"
expect fail "an extension holds a NUL-terminated /Users/ path" "$a"
expect_message "NopeCaptureExtension.appex/NopeCaptureExtension: holds 1 absolute path(s)"
a=$(new_archive paths-framework)
links "$a/Products/Applications/nope.app/Watch/NopeWatch.app/Frameworks/Kit.framework/Kit" "/Users/runner/work/a.c"
expect fail "a watch app framework holds a /Users/ path" "$a"
a=$(new_archive paths-dylib)
binary "$a/Products/Applications/nope.app/Frameworks/libextra.dylib" "-"
links "$a/Products/Applications/nope.app/Frameworks/libextra.dylib" "/Users/someone/a.c"
expect fail "an embedded dylib holds a /Users/ path" "$a"
a=$(new_archive paths-home)
links "$a/Products/Applications/nope.app/nope" "/home/builder/src/a.c"
HOME=/home/builder expect fail "a path in the home folder of an account outside /Users" "$a"
expect_message "for example <home>/src/a.c"
HOME=/home/other expect pass "a path in another account's folder outside /Users isn't known" "$a"

# Required-reason APIs and the privacy manifests (issue #314). manifest <bundle> <category=reasons>…
manifest() {
  local bundle=$1; shift
  python3 -I - "$bundle/PrivacyInfo.xcprivacy" "$@" <<'PY'
import plistlib, sys
types = []
for item in sys.argv[2:]:
    category, _, reasons = item.partition("=")
    types.append({"NSPrivacyAccessedAPIType": category,
                  "NSPrivacyAccessedAPITypeReasons": [r for r in reasons.split(",") if r]})
with open(sys.argv[1], "wb") as handle:
    plistlib.dump({"NSPrivacyTracking": False, "NSPrivacyAccessedAPITypes": types}, handle)
PY
}
c=NSPrivacyAccessedAPICategory
app=Products/Applications/nope.app
ext=$app/Extensions/NopeCaptureExtension.appex
# The Objective-C class symbol has a literal "$" in its name.
# shellcheck disable=SC2016
uses_c2pa() { # the app and the Lock Screen camera as in build 8, with their manifests after #314
  links "$1/$app/nope" _stat _fstat '_OBJC_CLASS_$_NSUserDefaults' _NSURLVolumeAvailableCapacityForImportantUsageKey
  printf '\0systemUptime\0' >>"$1/$app/nope"
  manifest "$1/$app" "${c}UserDefaults=CA92.1,1C8F.1" "${c}SystemBootTime=35F9.1" "${c}DiskSpace=E174.1,85F4.1" "${c}FileTimestamp=C617.1"
  links "$1/$ext/NopeCaptureExtension" _stat _fstat '_OBJC_CLASS_$_NSUserDefaults'
  printf '\0systemUptime\0' >>"$1/$ext/NopeCaptureExtension"
  manifest "$1/$ext" "${c}UserDefaults=CA92.1" "${c}SystemBootTime=35F9.1" "${c}FileTimestamp=C617.1"
}
a=$(new_archive reasons-pass); uses_c2pa "$a"
expect pass "every bundle declares exactly the categories it uses" "$a"
expect_message "6 bundle(s) and framework(s) declare exactly the required-reason APIs they use"
a=$(new_archive reasons-build8); uses_c2pa "$a"
manifest "$a/$app" "${c}UserDefaults=CA92.1,1C8F.1" "${c}SystemBootTime=35F9.1" "${c}DiskSpace=E174.1,85F4.1"
expect fail "the app imports stat and fstat without File timestamp (build 8 of 1.1.0)" "$a"
expect_message "nope.app: uses fstat, stat, but its privacy manifest doesn't declare ${c}FileTimestamp"
a=$(new_archive reasons-unused); uses_c2pa "$a"
manifest "$a/$ext" "${c}UserDefaults=CA92.1" "${c}SystemBootTime=35F9.1" "${c}FileTimestamp=C617.1" "${c}DiskSpace=E174.1,85F4.1"
expect fail "the Lock Screen camera declares Disk space it doesn't use (build 8 of 1.1.0)" "$a"
expect_message "NopeCaptureExtension.appex: its privacy manifest declares ${c}DiskSpace, but its binary doesn't use it"
a=$(new_archive reasons-no-manifest); uses_c2pa "$a"
mv "$a/$ext/PrivacyInfo.xcprivacy" "$work/moved-manifest"
expect fail "a bundle that uses required-reason APIs without a manifest" "$a"
expect_message "NopeCaptureExtension.appex: no PrivacyInfo.xcprivacy, but its binary uses FileTimestamp (fstat, stat), SystemBootTime (systemUptime), UserDefaults (OBJC_CLASS_\$_NSUserDefaults)"
a=$(new_archive reasons-framework)
links "$a/$app/Frameworks/C2PAC.framework/C2PAC" _lstat
expect fail "an embedded framework that uses lstat without a manifest" "$a"
manifest "$a/$app/Frameworks/C2PAC.framework" "${c}FileTimestamp=C617.1"
expect pass "an embedded framework with its own manifest" "$a"
a=$(new_archive reasons-selector); uses_c2pa "$a"
manifest "$a/$ext" "${c}UserDefaults=CA92.1" "${c}FileTimestamp=C617.1"
expect fail "the systemUptime selector without System boot time" "$a"
expect_message "uses systemUptime, but its privacy manifest doesn't declare ${c}SystemBootTime"
a=$(new_archive reasons-selector-part)
printf '\0setSystemUptime:\0systemUptimeValue\0' >>"$a/$app/nope"
expect pass "selectors that only contain systemUptime" "$a"
a=$(new_archive reasons-getattrlist)
links "$a/$app/PlugIns/NopeControls.appex/NopeControls" _getattrlist
manifest "$a/$app/PlugIns/NopeControls.appex" "${c}FileTimestamp=C617.1"
expect fail "getattrlist is on both lists, so it needs Disk space too" "$a"
manifest "$a/$app/PlugIns/NopeControls.appex" "${c}FileTimestamp=C617.1" "${c}DiskSpace=E174.1"
expect pass "getattrlist with both categories" "$a"
for wrong in "${c}FileTimestamp=E174.1" "${c}FileTimestamp=" "${c}FileTimestamp=C617.1,C617.2"; do
  a=$(new_archive "reasons-wrong-${#wrong}"); uses_c2pa "$a"
  manifest "$a/$ext" "${c}UserDefaults=CA92.1" "${c}SystemBootTime=35F9.1" "$wrong"
  expect fail "reasons not on Apple's list: '${wrong#*=}'" "$a"
  expect_message "${c}FileTimestamp needs reasons from Apple's list for it"
done
a=$(new_archive reasons-unknown); uses_c2pa "$a"
manifest "$a/$ext" "${c}UserDefaults=CA92.1" "${c}SystemBootTime=35F9.1" "${c}FileTimestamp=C617.1" "${c}Location=A1.1"
expect fail "a category that isn't a required-reason category" "$a"
expect_message "declares ${c}Location, not a required-reason category"
a=$(new_archive reasons-unreadable); uses_c2pa "$a"
echo "not a plist" >"$a/$ext/PrivacyInfo.xcprivacy"
expect fail "a manifest that can't be read" "$a"
expect_message "PrivacyInfo.xcprivacy: can't be read"
a=$(new_archive reasons-nm-fails)
NM=false expect fail "nm failing on a binary" "$a"
expect_message "nm -u failed"

if [[ $failures -ne 0 ]]; then echo "$failures archive check test(s) failed"; exit 1; fi
echo "all archive check tests passed"
