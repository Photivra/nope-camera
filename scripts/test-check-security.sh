#!/usr/bin/env bash
# Tests for scripts/check-security.sh: each case builds a small tree and checks pass or fail.
# Most cases run with no --scope, so both scopes run; the cases at the end give each scope, the
# package's and Photivra Nope Camera's, passing and failing trees (decision 211, question 5).
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-security.sh"
failures=0

# The cases don't depend on each other, so they run several at a time: one after another they took
# 82 of the repo-checks job's 300 seconds on GitHub (build of 2026-12-23). Each writes its line to
# a file of its own; finish_cases prints the lines in order and counts the failures.
results=$(mktemp -d)
trap 'rm -rf "$results"' EXIT
cases=0
cases_at_once=$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 2)

# The tree's security/allowed-networking.txt keeps only its comments: an entry must name a file
# that exists, so a case that needs one adds it (allow_networking).
new_tree() {
  local d; d=$(mktemp -d)
  cp -R "$here/security" "$d/security"
  grep -E '^\s*(#|$)' "$here/security/allowed-networking.txt" >"$d/security/allowed-networking.txt" || true
  echo "$d"
}
allow_networking() { # allow_networking <tree> <entry>
  echo "$2" >>"$1/security/allowed-networking.txt"
}

expect() { # expect pass|fail "name" dir [check options...]
  local want=$1 name=$2 dir=$3 result
  shift 3
  cases=$((cases + 1))
  result=$results/$(printf '%04d' "$cases")
  {
    if "$check" "$@" "$dir" >/dev/null 2>&1; then got=pass; else got=fail; fi
    if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; fi >"$result"
    rm -rf "$dir"
  } &
  if ((cases % cases_at_once == 0)); then wait; fi
}

finish_cases() { # waits for the cases, prints their lines in order and adds up the failures
  local line printed
  wait
  cat "$results"/*
  printed=$(cat "$results"/* | wc -l)
  failures=$((failures + $(cat "$results"/* | grep -c '^FAIL ' || true)))
  # A case that wrote no line is a failure too.
  if ((printed != cases)); then echo "FAIL $((cases - printed)) case(s) gave no result"; failures=$((failures + 1)); fi
}

d=$(new_tree); mkdir -p "$d/App"; printf 'import SwiftUI\nstruct A {}\n' >"$d/App/A.swift"
expect pass "clean Swift source" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'let s = URLSession.shared\n' >"$d/App/A.swift"
expect fail "URLSession is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'import WebKit\n' >"$d/App/A.swift"
expect fail "WebKit is banned" "$d"

f=Tools/StorePage/Sources/StorePageKit/URLSessionTransport.swift
d=$(new_tree); mkdir -p "$d/$(dirname "$f")"; printf 'let s = URLSession(configuration: .ephemeral)\n' >"$d/$f"; allow_networking "$d" "$f"
expect pass "URLSession in the file security/allowed-networking.txt lists" "$d"

d=$(new_tree); mkdir -p "$d/$(dirname "$f")"; printf 'let s = URLSession(configuration: .ephemeral)\n' >"$d/$f"
expect fail "URLSession in that file when it isn't listed" "$d"

d=$(new_tree); mkdir -p "$d/$(dirname "$f")"; printf 'let s = URLSession.shared\nprint(s)\n' >"$d/$f"; allow_networking "$d" "$f"
expect fail "other banned APIs in the allowed networking file" "$d"

d=$(new_tree); mkdir -p "$d/$(dirname "$f")"; printf 'let s = URLSession.shared; print(s)\n' >"$d/$f"; allow_networking "$d" "$f"
expect fail "a banned API on the same line as URLSession in the allowed file" "$d"

d=$(new_tree); mkdir -p "$d/Tools/StorePage/Sources/StorePageKit"; printf 'let s = URLSession.shared\n' >"$d/Tools/StorePage/Sources/StorePageKit/Other.swift"; allow_networking "$d" "$f"
expect fail "URLSession in another file of the same tool" "$d"

# An allowed networking entry must name an existing file under Tools/.
d=$(new_tree); allow_networking "$d" "$f"
expect fail "an allowed networking entry naming a file that doesn't exist" "$d"
for entry in App/NopeApp/Net.swift Sources/NopeCore/Net.swift /Tools/Net.swift Tools/../App/Net.swift Tools/./Net.swift Tools/ "Tools/a b.swift" ToolsX/Net.swift; do
  d=$(new_tree); mkdir -p "$d/App/NopeApp" "$d/Sources/NopeCore" "$d/Tools"
  for made in App/NopeApp/Net.swift Sources/NopeCore/Net.swift Tools/Net.swift "Tools/a b.swift" App/Net.swift; do
    printf 'struct N {}\n' >"$d/$made"
  done
  allow_networking "$d" "$entry"
  expect fail "the allowed networking entry '$entry' (not a file under Tools/)" "$d"
done
d=$(new_tree); mkdir -p "$d/Tools/Other"; printf 'struct N {}\n' >"$d/Tools/Other/Net.swift"; allow_networking "$d" Tools/Other/Net.swift
expect pass "an allowed networking entry naming an existing file under Tools/" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'import AdjustSdk\n' >"$d/App/A.swift"
expect fail "Adjust SDK import is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'Adjust.trackEvent(event)\n' >"$d/App/A.swift"
expect fail "Adjust SDK call is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'import Segment\n' >"$d/App/A.swift"
expect fail "Segment SDK import is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'let busy = device.isAdjustingExposure || device.isAdjustingFocus\nlet t = AVSemanticSegmentationMatte.MatteType.hair\n' >"$d/App/A.swift"
expect pass "camera APIs containing Adjust or Segment are allowed" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'print("exif")\n' >"$d/App/A.swift"
expect fail "print is banned in app code" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeAppUnitTests"; printf 'print("ok in tests")\n' >"$d/App/NopeAppUnitTests/T.swift"
expect pass "print is allowed in tests" "$d"

d=$(new_tree); mkdir -p "$d/android"; printf '<uses-permission android:name="android.permission.INTERNET"/>\n' >"$d/android/AndroidManifest.xml"
expect fail "Android INTERNET permission is banned" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nimport SwiftUI\nenum Tool {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect pass "Debug tool wrapped in #if DEBUG" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf 'import SwiftUI\nenum Tool {}\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool without #if DEBUG" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum Tool {}\n#endif\nenum Leak {}\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with code after #endif" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n#else\nenum Leak {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with #else in the #if DEBUG block" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n#elseif !DEBUG\nenum Leak {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with #elseif in the #if DEBUG block" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n#endif\nenum Leak {}\n#if DEBUG\nenum B {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with code between two #if DEBUG blocks" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '// A comment\n#if DEBUG\nenum A {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with a line before #if DEBUG" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool whose #if DEBUG block isn't closed" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nimport SwiftUI\n  #if os(iOS)\nenum A {}\n  #elseif os(watchOS)\nenum B {}\n  #else\nenum C {}\n  #endif\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect pass "Debug tool with nested conditions inside #if DEBUG" "$d"

# Debug tool bypasses: a directive followed by a comment or a parenthesis, and directives
# hidden in a block comment or a multi-line string. Each compiles `Leak` into Release.
d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n#else//x\nenum Leak {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with #else followed by a line comment" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n#else/**/\nenum Leak {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with #else followed by a block comment" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n#elseif(!DEBUG)\nenum Leak {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with #elseif( in the #if DEBUG block" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\n/*\n#if X\n*/\nenum A {}\n#else\nenum Leak {}\n/*\n#endif\n*/\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with directives inside block comments" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nlet s = """\n#if X\n"""\n#else\nenum Leak {}\nlet t = """\n#endif\n"""\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "Debug tool with directives inside multi-line strings" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n  #if os(iOS)\nenum B {}\n  #endif // os\n#endif // DEBUG\n' >"$d/App/DebugTools/Tool.swift"
expect pass "Debug tool with #if( and #endif followed by comments" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n' >"$d/App/DebugTools/Tool.swift"
out=$("$check" "$d" 2>&1 || true); rm -rf "$d"
if [[ $(grep -c 'not closed' <<<"$out") == 1 ]]; then echo "ok   unclosed block reported once"; else echo "FAIL unclosed block reported once"; failures=$((failures + 1)); fi

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nenum A {}\n#else\nenum Leak {}\n#endif\n' >"$d/App/DebugTools/Tool.swift"
out=$("$check" "$d" 2>&1 || true); rm -rf "$d"
if grep -q '#else in the' <<<"$out" && ! grep -q 'not closed' <<<"$out"; then echo "ok   a stop at a line adds no end-of-file message"; else echo "FAIL a stop at a line adds no end-of-file message"; failures=$((failures + 1)); fi

# Debug launch arguments: 16 bytes or more, so the Release binary search can find them.
d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nlet a = "-NopeArmDebugRun"\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect pass "a 16-byte launch argument" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nlet a = "-NopeProbeFront"\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect fail "a 15-byte launch argument" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'let ok = args.contains("-NopeSimulatedPhone") || args.contains("-NopeTagCheck")\n' >"$d/App/A.swift"
expect fail "a short launch argument outside DebugTools, after a long one" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeAppUITests"; printf 'app.launchArguments = ["-NopeShort"]\n' >"$d/App/NopeAppUITests/T.swift"
expect pass "launch arguments in tests aren't checked" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'import StoreKit\n' >"$d/App/A.swift"
expect fail "StoreKit import is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'import  StoreKit\n' >"$d/App/A.swift"
expect fail "StoreKit import with two spaces is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'import struct StoreKit.SKOverlay\n' >"$d/App/A.swift"
expect fail "import struct from StoreKit is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'import class StoreKit.SKStoreProductViewController\n' >"$d/App/A.swift"
expect fail "import class from StoreKit is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf '@preconcurrency import StoreKit\n' >"$d/App/A.swift"
expect fail "@preconcurrency StoreKit import is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'let a: RequestReviewAction? = nil\n' >"$d/App/A.swift"
expect fail "RequestReviewAction is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf '#import <StoreKit/StoreKit.h>\n' >"$d/App/A.m"
expect fail "the StoreKit Objective-C header is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf '#if canImport(StoreKit)\nenum A {}\n#endif\n' >"$d/App/A.swift"
expect fail "canImport(StoreKit) is banned" "$d"


d=$(new_tree); mkdir -p "$d/App"; printf '@Environment(\\.requestReview) private var requestReview\n' >"$d/App/A.swift"
expect fail "requestReview is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'SKStoreReviewController.requestReview()\n' >"$d/App/A.swift"
expect fail "SKStoreReviewController is banned" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf '/// The app uses no StoreKit review request; Rate or Review is a plain link.\nimport SwiftUI\n' >"$d/App/A.swift"
expect pass "a comment naming StoreKit is allowed" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeAppUnitTests"; printf 'import StoreKit\n' >"$d/App/NopeAppUnitTests/T.swift"
expect pass "StoreKit is allowed in tests" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'let p: UnsafeRawPointer? = nil\n' >"$d/App/B.swift"
expect fail "Unsafe pointer outside the allowlist" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'let p: UnsafeRawPointer? = nil\n' >"$d/App/B.swift"; echo "App/B.swift" >>"$d/security/allowed-unsafe.txt"
expect pass "Unsafe pointer in an allowlisted file" "$d"

d=$(new_tree); printf '{"pins":[{"identity":"c2pa-swift-offline"}]}\n' >"$d/Package.resolved"
expect pass "allowlisted dependency" "$d"

d=$(new_tree); printf '{"pins":[{"identity":"c2pa-swift-offline"},{"identity":"swift-certificates"},{"identity":"swift-asn1"},{"identity":"swift-crypto"}]}\n' >"$d/Package.resolved"
expect pass "C2PA with its Apple dependencies" "$d"

d=$(new_tree); printf '{"pins":[{"identity":"c2pa-swift"},{"identity":"some-analytics"}]}\n' >"$d/Package.resolved"
expect fail "dependency not on the allowlist" "$d"

d=$(new_tree); printf '<plist><dict><key>com.apple.developer.locked-camera-capture</key><true/></dict></plist>\n' >"$d/App.entitlements"
expect pass "allowlisted entitlement" "$d"

d=$(new_tree); printf '<plist><dict><key>com.apple.developer.networking.wifi-info</key><true/></dict></plist>\n' >"$d/App.entitlements"
expect fail "entitlement not on the allowlist" "$d"

d=$(new_tree); mkdir -p "$d/App.xcodeproj"
expect fail "Xcode project without a privacy manifest" "$d"

d=$(new_tree); mkdir -p "$d/App.xcodeproj"; printf '<plist><dict>\n<key>NSPrivacyTracking</key>\n<false/>\n<key>NSPrivacyTrackingDomains</key><array/>\n</dict></plist>\n' >"$d/PrivacyInfo.xcprivacy"
expect pass "privacy manifest with no tracking" "$d"

# Many manifests (a build folder's copies): the check reads find's whole output, so a search that
# stops at the first match can't fail the pipeline on find's broken pipe under pipefail.
d=$(new_tree); mkdir -p "$d/App.xcodeproj"
for i in $(seq 1 1200); do
  m="$d/build/Products/Debug-iphonesimulator/NopeApp.app/Frameworks/Copy$i.framework"
  mkdir -p "$m"
  printf '<plist><dict><key>NSPrivacyTracking</key><false/></dict></plist>\n' >"$m/PrivacyInfo.xcprivacy"
done
expect pass "many privacy manifests with no tracking" "$d"

d=$(new_tree); mkdir -p "$d/App.xcodeproj"; printf '<plist><dict><key>NSPrivacyTracking</key><true/></dict></plist>\n' >"$d/PrivacyInfo.xcprivacy"
expect fail "privacy manifest declaring tracking" "$d"

d=$(new_tree); mkdir -p "$d/App.xcodeproj"; printf '<plist><dict><key>NSPrivacyTracking</key><false/><key>NSPrivacyTrackingDomains</key><array><string>t.example</string></array></dict></plist>\n' >"$d/PrivacyInfo.xcprivacy"
expect fail "privacy manifest listing a tracking domain" "$d"

# Tests and documents are left out by their place in the repository, not by a folder's name.
for folder in Tests/NopeCoreTests App/NopeAppUITests Examples/ExampleCamera/ExampleCameraTests Tools/StorePage/Tests/StorePageKitTests android/app/src/test docs/plans scripts; do
  d=$(new_tree); mkdir -p "$d/$folder"; printf 'print("not shipped")\n' >"$d/$folder/T.swift"
  expect pass "print is allowed in $folder" "$d"
done
for folder in App/NopeUI/Tests App/NopeUI/docs App/NopeApp/ColorTests Sources/NopeCore/test Sources/NopeCore/scripts Examples/ExampleCamera/ExampleCamera/Tests Tools/StorePage/Sources/docs; do
  d=$(new_tree); mkdir -p "$d/$folder"; printf 'print("shipped")\n' >"$d/$folder/T.swift"
  expect fail "print is banned in $folder, which ships" "$d"
done

# Each of these files is in one scope, so only that scope runs.
# Networking APIs other than URLSession, and loads from a URL.
for code in 'AsyncImage(url: address)' 'var r = URLRequest(url: address)' 'let l = try NWListener(using: .tcp)' 'import struct Network.NWEndpoint' 'internal import Network' 'import  WebKit' 'import MultipeerConnectivity' 'let c = CKContainer.default()' 'let b = NetServiceBrowser()' 'let s = CFSocketCreate(nil, 0, 0, 0, 0, nil, nil)' 'let s = socket(AF_INET, SOCK_STREAM, 0)' 'for try await byte in address.resourceBytes {}'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$code" >"$d/App/A.swift"
  expect fail "networking: $code" "$d" --scope app
done
d=$(new_tree); mkdir -p "$d/App"; printf 'hub.socket(named: 1)\nlet networkFree = true\n// AsyncImage is not used\n' >"$d/App/A.swift"
expect fail "a banned API named in a comment, as for every banned API" "$d" --scope app
d=$(new_tree); mkdir -p "$d/App"; printf 'hub.socket(named: 1)\nlet networkFree = true\nlet ANWR = 1\n' >"$d/App/A.swift"
expect pass "names that only look like networking" "$d" --scope app
d=$(new_tree); mkdir -p "$d/$(dirname "$f")"; printf 'var r = URLRequest(url: address)\nlet s = URLSession.shared\n' >"$d/$f"; allow_networking "$d" "$f"
expect pass "URLRequest in the file security/allowed-networking.txt lists" "$d" --scope app
for code in 'let d = try Data(contentsOf: address)' 'let t = try String(\n    contentsOf: address, encoding: .utf8)' 'let p = XMLParser(contentsOf: address)' 'let s = CGImageSourceCreateWithURL(address, nil)' 'let a = AVURLAsset(url: address)' 'let p = AVPlayer(url: address)' 'list.append(contentsOf: try Data(contentsOf: address))'; do
  d=$(new_tree); mkdir -p "$d/App"; printf "$code\n" >"$d/App/A.swift"
  expect fail "a load from a URL: $code" "$d" --scope app
  d=$(new_tree); mkdir -p "$d/App"; printf "$code\n" >"$d/App/A.swift"; echo App/A.swift >>"$d/security/allowed-url-loads.txt"
  expect pass "a load from a URL in a listed file: $code" "$d" --scope app
done
d=$(new_tree); mkdir -p "$d/App"; printf 'list.append(contentsOf: more)\nlist.insert(contentsOf: more, at: 0)\ntry handle.write(contentsOf: data)\n/// Reads with Data(contentsOf:).\n' >"$d/App/A.swift"
expect pass "contentsOf: that reads no URL" "$d" --scope app

# Memory read or rebound through a pointer whose type the line doesn't name.
for code in 'let b = base.load(fromByteOffset: 4, as: UInt8.self)' 'let v = base.loadUnaligned(fromByteOffset: 1, as: UInt16.self)' 'base.storeBytes(of: 1, as: UInt8.self)' 'let t = base.assumingMemoryBound(to: UInt8.self)' 'let t = base.bindMemory(to: UInt8.self, capacity: 4)' 'let o = Unmanaged.passUnretained(box).toOpaque()' 'let c = unsafeDowncast(object, to: Box.self)' 'bytes.withUnsafeBytes { use($0) }' 'let b = CVPixelBufferGetBaseAddressOfPlane(buffer, 0)'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$code" >"$d/App/B.swift"
  expect fail "unsafe memory outside the allowlist: $code" "$d" --scope app
done
d=$(new_tree); mkdir -p "$d/App"; printf 'let length = try await asset.load(.duration)\nmodel.load()\n' >"$d/App/B.swift"
expect pass "a load that isn't through a pointer" "$d" --scope app

# Dependencies declared before anything pins them.
manifest() { printf 'let package = Package(name: "A", dependencies: [\n%s\n], targets: [\n%s\n])\n' "$1" "${2:-}"; }
releases=https://github.com/Photivra/nope-camera/releases/download
checksum=$(printf 'a%.0s' {1..64})
d=$(new_tree); manifest '  .package(url: "https://github.com/apple/swift-crypto.git", exact: "4.5.2"), .package(path: "../..")' "  .binaryTarget(name: \"C\", url: \"$releases/v1/C.zip\", checksum: \"$checksum\")" >"$d/Package.swift"
expect pass "a manifest with listed packages and this repository's library" "$d" --scope package
d=$(new_tree); manifest $'  .package(\n    url: "https://example.com/some-analytics", from: "1.0.0")' >"$d/Package.swift"
expect fail "a manifest with an unlisted package" "$d" --scope package
d=$(new_tree); mkdir -p "$d/Tools/T"; manifest '  .package(id: "example.some-analytics", from: "1.0.0")' >"$d/Tools/T/Package.swift"
expect fail "a tool's manifest with an unlisted registry package" "$d" --scope app
d=$(new_tree); manifest '  .package(url: address, from: "1.0.0")' >"$d/Package.swift"
expect fail "a manifest with a package whose address isn't written out" "$d" --scope package
d=$(new_tree); manifest '  // .package(url: "https://example.com/some-analytics", from: "1.0.0")' >"$d/Package.swift"
expect pass "a manifest that names a package in a comment" "$d" --scope package
d=$(new_tree); manifest '' "  .binaryTarget(name: \"C\", url: \"https://example.com/C.zip\", checksum: \"$checksum\")" >"$d/Package.swift"
expect fail "a binary library from another address" "$d" --scope package
d=$(new_tree); manifest '' "  .binaryTarget(name: \"C\", url: \"$releases/v1/C.zip\")" >"$d/Package.swift"
expect fail "a binary library without a checksum" "$d" --scope package
d=$(new_tree); mkdir -p "$d/Config/A.xcodeproj"; printf 'repositoryURL = "https://example.com/some-analytics.git";\n' >"$d/Config/A.xcodeproj/project.pbxproj"; printf '<key>NSPrivacyTracking</key><false/>\n' >"$d/PrivacyInfo.xcprivacy"
expect fail "an Xcode project with an unlisted package" "$d" --scope app
d=$(new_tree); mkdir -p "$d/Config/A.xcodeproj"; printf 'repositoryURL = "https://github.com/apple/swift-asn1.git";\n' >"$d/Config/A.xcodeproj/project.pbxproj"; printf '<key>NSPrivacyTracking</key><false/>\n' >"$d/PrivacyInfo.xcprivacy"
expect pass "an Xcode project with a listed package" "$d" --scope app

# Background modes.
for setting in '<key>UIBackgroundModes</key>' '<key>WKBackgroundModes</key>' '<key>BGTaskSchedulerPermittedIdentifiers</key>'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$setting" >"$d/App/Info.plist"
  expect fail "a background mode: $setting" "$d" --scope app
done
d=$(new_tree); mkdir -p "$d/Config"; printf 'INFOPLIST_KEY_UIBackgroundModes = audio\n' >"$d/Config/Base.xcconfig"
expect fail "a background mode in the build settings" "$d" --scope app
for code in 'BGTaskScheduler.shared.register()' 'import BackgroundTasks' '.backgroundTask(.appRefresh("a")) {}' 'let s = WKExtendedRuntimeSession()'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$code" >"$d/App/A.swift"
  expect fail "background work: $code" "$d" --scope app
done
d=$(new_tree); mkdir -p "$d/App"; printf 'let id = application.beginBackgroundTask(withName: "Finish saving photos")\n' >"$d/App/A.swift"
expect pass "finishing a save after leaving the app" "$d" --scope app

# Every way to declare an entry point is found.
for declaration in 'public final class SneakyIntent: AppIntent {' 'package struct SneakyIntent: AppIntent {' '@MainActor struct SneakyIntent: AppIntent {' 'nonisolated struct SneakyIntent: AppIntent {' 'struct SneakyIntent:\n    Sendable,\n    AppIntent {' 'struct SneakyIntent: Sendable, AppIntents.AppIntent\n{' 'struct SneakyIntent<Value>: AppIntent {' 'extension Outer.SneakyIntent: AppIntent {' 'struct SneakyIntent: WidgetConfigurationIntent {' 'struct SneakyIntent: AudioRecordingIntent {' 'struct SneakyOptions: DynamicOptionsProvider {' 'struct SneakyEntity: FileEntity {' 'protocol TakePhotoIntent: AppIntent {'; do
  d=$(new_tree); mkdir -p "$d/App"; printf "$declaration\n}\n" >"$d/App/I.swift"
  expect fail "an entry point that isn't listed: $declaration" "$d" --scope app
done
d=$(new_tree); mkdir -p "$d/App"; printf 'typealias TakePhotoIntent = AppIntent\n' >"$d/App/I.swift"
expect fail "a typealias of an entry point's protocol" "$d" --scope app
d=$(new_tree); mkdir -p "$d/App"; printf '// struct SneakyIntent: AppIntent {}\n/* struct SneakyIntent: AppIntent {\n} */\nstruct Runner<Value>: Sendable where Value: AppIntent {}\nfunc run(_ intent: some AppIntent) {}\nstruct FocusRangeChoice: Equatable {}\n' >"$d/App/I.swift"
expect pass "naming an entry point's protocol without adopting it" "$d" --scope app

# Assistant entry points (issue #82).
gated='struct TakePhotoIntent: AppIntent {\n    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication\n    func perform() async throws -> some IntentResult & ReturnsValue<Int> {\n        let a = await gate.answer(.takePhoto) {}\n    }\n}\n'
d=$(new_tree); mkdir -p "$d/App"; printf "$gated" >"$d/App/I.swift"
expect pass "a listed gated intent that runs the check and requires an unlock" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct SneakyIntent: AppIntent {\n    func perform() async throws -> some IntentResult { .result() }\n}\n' >"$d/App/I.swift"
expect fail "an intent not listed in assistant-entry-points.txt" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct SneakyControlIntent: OpenIntent {\n    func perform() async throws -> some IntentResult { .result() }\n}\n' >"$d/App/I.swift"
expect fail "an intent that opens the app from a control and is not listed" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct TakePhotoIntent: AppIntent {\n    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication\n    func perform() async throws -> some IntentResult { await inbox.submit(.x) }\n}\n' >"$d/App/I.swift"
expect fail "a gated intent that skips the check" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct TakePhotoIntent: AppIntent {\n    func perform() async throws -> some IntentResult { await gate.answer(.takePhoto) {} }\n}\n' >"$d/App/I.swift"
expect fail "a gated intent without the unlock requirement" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct PhotoEntity: AppEntity {\n    let id: String\n}\n' >"$d/App/E.swift"
expect fail "an entity not listed" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct Sneaky {}\nextension Sneaky: AppIntent {\n    func perform() async throws -> some IntentResult { .result() }\n}\n' >"$d/App/I.swift"
expect fail "an intent declared in an extension and not listed" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct TakePhotoIntent {}\nextension TakePhotoIntent: AppIntent {\n    func perform() async throws -> some IntentResult { await inbox.submit(.x) }\n}\n' >"$d/App/I.swift"
expect fail "a gated intent declared in an extension that skips the check" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct TakePhotoIntent {}\nextension TakePhotoIntent: AppIntent {\n    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication\n    func perform() async throws -> some IntentResult & ReturnsValue<Int> {\n        let a = await gate.answer(.takePhoto) {}\n    }\n}\n' >"$d/App/I.swift"
expect pass "a listed gated intent declared in an extension" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'struct OpenCameraIntent: CameraCaptureIntent {\n    func perform() async throws -> some IntentResult { .result() }\n}\n' >"$d/App/I.swift"
expect pass "an intent that only opens a screen needs no check" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {}\n' >"$d/App/R.swift"
expect fail "an intent result that returns a file" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'let activity = NSUserActivity(activityType: "a")\n' >"$d/App/U.swift"
expect fail "a user activity" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'import CoreSpotlight\n' >"$d/App/S.swift"
expect fail "search indexing" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf '.onOpenURL { _ in }\n' >"$d/App/L.swift"
expect fail "a URL handler" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf '<key>CFBundleURLTypes</key>\n' >"$d/App/Info.plist"
expect fail "a URL scheme" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf '@AppIntent(schema: .camera.startCapture)\nstruct S {}\n' >"$d/App/A.swift"
expect fail "an assistant schema" "$d"

# Leave less behind (issue #135): intent parameters (rule 9).
d=$(new_tree); mkdir -p "$d/App"; printf 'enum PhotoDelay: String, AppEnum { case none }\nstruct TakePhotoIntent {\n    @Parameter(title: "Delay")\n    var delay: PhotoDelay\n    @Parameter(\n        title: "Count")\n    var count: Int?\n    @Parameter(title: "On") var isOn: Bool\n    @Parameter(title: "Seconds")\n    var seconds: Double = 1\n    @Parameter(title: "Preset")\n    var preset: PresetEntity\n}\n' >"$d/App/P.swift"
expect pass "intent parameters of the allowed types" "$d"

for type in String URL IntentFile Date 'Measurement<UnitDuration>' '[Int]'; do
  d=$(new_tree); mkdir -p "$d/App"; printf 'struct TakePhotoIntent {\n    @Parameter(title: "X")\n    var value: %s\n}\n' "$type" >"$d/App/P.swift"
  expect fail "an intent parameter of type $type" "$d"
done

d=$(new_tree); mkdir -p "$d/App"; printf 'struct TakePhotoIntent {\n    @Parameter(title: "Name") var name: String?\n}\n' >"$d/App/P.swift"
expect fail "an optional string intent parameter on one line" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'enum Mode: String { case a }\nstruct TakePhotoIntent {\n    @Parameter(title: "Mode")\n    var mode: Mode\n}\n' >"$d/App/P.swift"
expect fail "an intent parameter of an enumeration that isn't an AppEnum" "$d"

# User activities, search and Handoff (rule 10).
d=$(new_tree); mkdir -p "$d/App"; printf '<plist><dict><key>NSUserActivityTypes</key><array/></dict></plist>\n' >"$d/App/Info.plist"
expect fail "user activity types in an Info.plist" "$d"

manifest='<plist><dict><key>NSPrivacyTracking</key><false/></dict></plist>'
d=$(new_tree); mkdir -p "$d/App/App.xcodeproj"; echo "$manifest" >"$d/PrivacyInfo.xcprivacy"; printf 'INFOPLIST_KEY_NSUserActivityTypes = "com.example.view";\n' >"$d/App/App.xcodeproj/project.pbxproj"
expect fail "user activity types in the project's build settings" "$d"

d=$(new_tree); mkdir -p "$d/App/App.xcodeproj"; echo "$manifest" >"$d/PrivacyInfo.xcprivacy"; printf 'INFOPLIST_KEY_CFBundleDisplayName = "nope.";\n' >"$d/App/App.xcodeproj/project.pbxproj"
expect pass "build settings without user activity types" "$d"

for code in 'activity.isEligibleForSearch = true' 'activity.isEligibleForHandoff = true' '.userActivity("view") { _ in }' '.onContinueUserActivity("view") { _ in }' 'let index = CSSearchableIndex.default()' '.handlesExternalEvents(matching: [])'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$code" >"$d/App/A.swift"
  expect fail "search or Handoff: $code" "$d"
done

d=$(new_tree); mkdir -p "$d/App"; printf '.searchable(text: $query)\n// A comment about isEligibleForSearch.\n' >"$d/App/A.swift"
expect pass "a search field and a comment aren't search indexing" "$d"

# Saved scene state (rule 11).
for code in '@SceneStorage("tab") var tab = 0' 'view.restorationIdentifier = "camera"' 'func application(_ a: UIApplication, shouldSaveSecureApplicationState c: NSCoder) -> Bool { true }' 'scene.stateRestorationActivity'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$code" >"$d/App/A.swift"
  expect fail "saved scene state: $code" "$d"
done

d=$(new_tree); mkdir -p "$d/App"; printf '@State private var tab = 0\n' >"$d/App/A.swift"
expect pass "view state that isn't saved" "$d"

# Clipboard and drag (rule 12).
d=$(new_tree); mkdir -p "$d/App"; printf 'UIPasteboard.general.string = "x"\n' >"$d/App/A.swift"
expect fail "the pasteboard outside the wrapper" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Text("x").copyable([text])\n' >"$d/App/NopeUI/A.swift"
expect fail "a copy action outside the wrapper" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeApp"; printf 'UIPasteboard.general.setItems(items, options: [.localOnly: true, .expirationDate: date])\n' >"$d/App/NopeApp/LocalPasteboard.swift"
expect pass "the wrapper, this device only and expiring" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeApp"; printf 'UIPasteboard.general.setItems(items, options: [.localOnly: true])\n' >"$d/App/NopeApp/LocalPasteboard.swift"
expect fail "the wrapper without an expiry" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeApp"; printf 'UIPasteboard.general.setItems(items, options: [.expirationDate: date])\n' >"$d/App/NopeApp/LocalPasteboard.swift"
expect fail "the wrapper without this device only" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'controller.excludedActivityTypes = [.copyToPasteboard]\n' >"$d/App/A.swift"
expect pass "excluding the share sheet's Copy" "$d"

for code in 'Image("x").draggable(url)' 'Image("x").onDrag { NSItemProvider() }' 'view.addInteraction(UIDragInteraction(delegate: self))'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$code" >"$d/App/A.swift"
  expect fail "a drag source: $code" "$d"
done

# Logs (rule 13).
d=$(new_tree); mkdir -p "$d/App"; printf 'logger.info("Saved \\(count, privacy: .private) of \\(total, privacy: .private)")\nSelf.logger.notice("No values")\nlogger.error("Failed: \\(error, privacy: .private)")\nlog.debug("\\(shape, privacy: .private(mask: .hash))")\nlogger.fault("\\(reason, privacy: .sensitive)")\n' >"$d/App/A.swift"
expect pass "log values marked private" "$d"

for code in 'logger.info("Saved \(count)")' 'logger.info("Saved \(count, privacy: .public)")' 'Self.logger.error("A \(a, privacy: .private) B \(b)")' 'os_log("%{public}@", log: log, name)' 'logger.error("At \(url.path, privacy: .private)")' 'logger.notice("File \(fileName, privacy: .private)")' 'logger.info("Asset \(asset.localIdentifier, privacy: .private)")' 'signposter.emitEvent("Saved", "\(count)")'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$code" >"$d/App/A.swift"
  expect fail "a log call: $code" "$d"
done

d=$(new_tree); mkdir -p "$d/Sources/NopeCapture"; printf 'logger.error(\n    "Failed: \\(reason, privacy: .private) for \\(shape)"\n)\n' >"$d/Sources/NopeCapture/A.swift"
expect fail "a log call over several lines with a value not marked private" "$d"

d=$(new_tree); mkdir -p "$d/Tools/StorePage"; printf 'logger.info("Uploaded \\(path)")\n' >"$d/Tools/StorePage/A.swift"
expect pass "the logging rule is for app code, not host tools" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf '// logger.info("Saved \\(count)")\n' >"$d/App/A.swift"
expect pass "a log call in a comment" "$d"

# Crash and assertion messages (rule 14).
for code in 'fatalError("Unexpected \(value)")' 'precondition(count > 0, "count is \(count)")' 'preconditionFailure("at \(path)")' 'assert(ok, "failed: \(error)")' 'assertionFailure(error.localizedDescription)' 'fatalError(String(describing: error))'; do
  d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf '%s\n' "$code" >"$d/Sources/NopeCore/A.swift"
  expect fail "a crash message: $code" "$d"
done

d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'precondition(count > 0, "A burst has at least one frame")\nassert(isReady)\nfatalError("Not reached")\nlet text = "\\(value)"\n' >"$d/Sources/NopeCore/A.swift"
expect pass "crash messages with fixed text" "$d"

d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'precondition(\n    count > 0,\n    "count is \\(count)")\n' >"$d/Sources/NopeCore/A.swift"
expect fail "a crash message over several lines with an interpolated value" "$d"

# On-screen errors (rule 15).
for code in 'Text("Failed: \(error)")' 'Text(error.localizedDescription)' '.accessibilityLabel("File \(fileName)")' 'String(localized: "Saved to \(url.path)")' '.alert("Couldn'"'"'t save \(photo.identifier)", isPresented: $shown) {}' 'Label("\(saveError)", systemImage: "x")'; do
  d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf '%s\n' "$code" >"$d/App/NopeUI/A.swift"
  expect fail "an interface string: $code" "$d"
done

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Text("\\(count) photos")\n    .accessibilityIdentifier("\\(identifier).settings")\nText(verbatim: name)\n' >"$d/App/NopeUI/A.swift"
expect pass "interface strings with counts, and identifiers for the UI tests" "$d"

d=$(new_tree); mkdir -p "$d/App/DebugTools"; printf '#if DEBUG\nlet a = Text(verbatim: "failed: \\(error)")\nlet b = error.localizedDescription\n#endif\n' >"$d/App/DebugTools/Tool.swift"
expect pass "the Debug tools may show error text" "$d"

d=$(new_tree); mkdir -p "$d/Vendor/c2pa-swift/Sources"; printf 'throw SigningError(error.localizedDescription)\n' >"$d/Vendor/c2pa-swift/Sources/A.swift"
expect pass "the vendored library's own error text isn't the interface's" "$d"

# Mail links (rule 16, issue #144).
d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'let address = "mailto:nope@example.com"\n' >"$d/Sources/NopeCore/FeedbackMessage.swift"
expect pass "a mailto: address in FeedbackMessage.swift" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Link("Mail", destination: URL(string: "mailto:nope@example.com")!)\n' >"$d/App/NopeUI/AboutScreen.swift"
expect fail "a mailto: address anywhere else" "$d"

# File import (rule 17, issue #362).
d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Form {}.fileImporter(isPresented: $shows, allowedContentTypes: [.json], allowsMultipleSelection: true) { _ in }\n' >"$d/App/NopeUI/PictureStylesSettingsView.swift"
expect pass "the Files picker on LUTs" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'NopeForm {}.fileImporter(isPresented: $shows, allowedContentTypes: [.data]) { _ in }\n' >"$d/App/NopeUI/ViewfinderLookSettingsView.swift"
expect pass "the Files picker on Viewfinder Look" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'NopeForm {}.dropDestination(for: Data.self) { _, _ in true }\n' >"$d/App/NopeUI/ViewfinderLookSettingsView.swift"
expect fail "a drop target, even on Viewfinder Look" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Form {}.fileImporter(isPresented: $shows, allowedContentTypes: [.json]) { _ in }\n' >"$d/App/NopeUI/PresetsScreen.swift"
expect fail "a Files picker anywhere else" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Form {}.onOpenURL { _ in }\n' >"$d/App/NopeUI/PictureStylesSettingsView.swift"
expect fail "an opened URL, even on LUTs" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeApp"; printf '<key>CFBundleDocumentTypes</key>\n' >"$d/App/NopeApp/Info.plist"
expect fail "a document type" "$d"

# The .cube Open in (rule 17, the maintainer's decision of 2026-12-22).
cube_plist() { # cube_plist <file> <content type> <opens in place: true|false>
  cat >"$1" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDocumentTypes</key>
	<array><dict><key>LSItemContentTypes</key><array><string>$2</string></array></dict></array>
	<key>LSSupportsOpeningDocumentsInPlace</key>
	<$3/>
	<key>UTImportedTypeDeclarations</key>
	<array><dict>
		<key>UTTypeIdentifier</key><string>com.photivra.nope.cube</string>
		<key>UTTypeTagSpecification</key><dict><key>public.filename-extension</key><array><string>cube</string></array></dict>
	</dict></array>
</dict>
</plist>
PLIST
}
open_line='            .onOpenURL { url in ScreenRequest.shared.requestPictureStyleImport(url) }'

d=$(new_tree); mkdir -p "$d/App/NopeApp"; cube_plist "$d/App/NopeApp-Info.plist" com.photivra.nope.cube false
printf '%s\n' "$open_line" >"$d/App/NopeApp/NopeApp.swift"
expect pass "the .cube document type and its one opened-URL handler" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf '%s\n' "$open_line" >"$d/App/NopeUI/CameraScreen.swift"
expect fail "the opened-URL handler outside the app's scene" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeApp"; printf '            .onOpenURL { url in open(url) }\n' >"$d/App/NopeApp/NopeApp.swift"
expect fail "an opened-URL handler that doesn't go to the .cube import" "$d"

d=$(new_tree); mkdir -p "$d/App"; cube_plist "$d/App/NopeApp-Info.plist" public.zip-archive false
expect fail "a document type other than .cube" "$d"

d=$(new_tree); mkdir -p "$d/App"; cube_plist "$d/App/NopeApp-Info.plist" com.photivra.nope.cube true
expect fail "documents opened in place" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Image("x").dropDestination(for: Data.self) { _, _ in true }\n' >"$d/App/NopeUI/Camera.swift"
expect fail "a drop target" "$d"

# No bundled picture style (rule 18, issue #362).
d=$(new_tree); mkdir -p "$d/App/NopeUIResources"; printf 'LUT_3D_SIZE 2\n' >"$d/App/NopeUIResources/Warm.cube"
expect fail "a .cube file in the app" "$d"

d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'LUT_3D_SIZE 2\n' >"$d/Sources/NopeCore/Warm.CUBE"
expect fail "a .cube file in the package" "$d"

# The app's own tables for previewing Log video, listed with their checksums (issue #393).
d=$(new_tree); mkdir -p "$d/App/NopeUIResources"; cp "$here"/App/NopeUIResources/*.previewtable "$d/App/NopeUIResources/"
expect pass "the listed preview tables" "$d"
d=$(new_tree); mkdir -p "$d/App/NopeUIResources"; cp "$here"/App/NopeUIResources/*.previewtable "$d/App/NopeUIResources/"
printf 'x' >>"$d/App/NopeUIResources/AppleLog.previewtable"
expect fail "a listed preview table that was changed" "$d"
d=$(new_tree); mkdir -p "$d/App/NopeUIResources"; printf 'x' >"$d/App/NopeUIResources/Warm.previewtable"
expect fail "a preview table that isn't listed" "$d"
d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'x' >"$d/Sources/NopeCore/Warm.previewtable"
expect fail "a preview table in the package" "$d"

d=$(new_tree); mkdir -p "$d/Tests/NopeCoreTests"; printf 'LUT_3D_SIZE 2\n' >"$d/Tests/NopeCoreTests/Identity.cube"
expect pass "a .cube file in the tests" "$d"

d=$(new_tree); mkdir -p "$d/Examples/ExampleCamera/ExampleCamera"; printf 'LUT_3D_SIZE 2\n' >"$d/Examples/ExampleCamera/ExampleCamera/Warm.cube"
expect pass "a .cube file in a developer example app" "$d"

# Review of group J (2026-11-29): the rules' gaps, each closed with its cases.
d=$(new_tree); mkdir -p "$d/App"; printf 'struct TakePhotoIntent {\n    @Parameter(title: "Seconds")\n    var seconds = 5\n}\n' >"$d/App/P.swift"
expect fail "an intent parameter without a type annotation" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'Image("x").itemProvider { NSItemProvider() }\n' >"$d/App/A.swift"
expect fail "an item provider is a drag source" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Text(license).textSelection(.enabled)\n' >"$d/App/NopeUI/AboutScreen.swift"
expect pass "selectable text on About" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Text(verbatim: sample).textSelection(.enabled)\n' >"$d/App/NopeUI/CopyrightLineField.swift"
expect pass "the selectable example under the Copyright Line field" "$d"

d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'Text(details).textSelection(.enabled)\n' >"$d/App/NopeUI/PhotoDetailsSheet.swift"
expect fail "selectable text anywhere else" "$d"

for code in 'Logger(subsystem: "a", category: "b").info("Saved \(count)")' 'os_signpost(.event, log: log, name: "Saved", "%d", count)' 'os_log("%d photos", log: log, count)' 'os_log("%{public}s", log: log, name)' 'logger.info("ok \(a, privacy: .private)"); logger.info("bad \(b)")' 'logger.info("\(join(base, path), privacy: .private)")'; do
  d=$(new_tree); mkdir -p "$d/App"; printf '%s\n' "$code" >"$d/App/A.swift"
  expect fail "a log call: $code" "$d"
done

d=$(new_tree); mkdir -p "$d/App"; printf 'import os\nsink.notice("Saved \\(count)")\n' >"$d/App/A.swift"
expect fail "a log method on any receiver in a file that imports os" "$d"
d=$(new_tree); mkdir -p "$d/App"; printf 'internal import os\nsink.notice("Saved \\(count)")\n' >"$d/App/A.swift"
expect fail "a log method in a file that imports os with an access level" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'sink.notice("Saved \\(count)")\n' >"$d/App/A.swift"
expect pass "a notice method in a file that doesn't import os isn't a log call" "$d"

d=$(new_tree); mkdir -p "$d/App"; printf 'os_log("%%{private}@ of %%{sensitive}d, 100%%%%", log: log, name, count)\n' >"$d/App/A.swift"
expect pass "os_log with private and sensitive specifiers" "$d"

for code in 'Swift.fatalError("Unexpected \(value)")' 'fatalError(message)' 'precondition(ok, reason)' 'assertionFailure(describe(error))'; do
  d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf '%s\n' "$code" >"$d/Sources/NopeCore/A.swift"
  expect fail "a crash message: $code" "$d"
done

d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'fatalError()\nSwift.fatalError("Not reached")\nassert(ok, "A frame, with a comma")\nprecondition(a == b)\n' >"$d/Sources/NopeCore/A.swift"
expect pass "crash messages that are absent or plain literals" "$d"

d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'let data = try! JSONEncoder().encode(envelope)\n' >"$d/Sources/NopeCore/WatchMessages.swift"
expect pass "an allowed try!" "$d"

d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'let data = try! JSONEncoder().encode(envelope)\n' >"$d/Sources/NopeCore/Other.swift"
expect fail "the same try! in another file" "$d"

d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'let data = try! Data(contentsOf: url)\n' >"$d/Sources/NopeCore/WatchMessages.swift"
expect fail "another try! in an allowed file" "$d"

for code in 'Text("\(count) photos"); Text("Failed: \(error)")' 'Text(String(describing: value))' 'Toggle("Saved to \(url.path)", isOn: $on)' 'Section("\(saveError)") {}' 'NavigationLink("\(fileName)") {}' 'LabeledContent("Asset", value: "\(asset.localIdentifier)")'; do
  d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf '%s\n' "$code" >"$d/App/NopeUI/A.swift"
  expect fail "an interface string: $code" "$d"
done

# The two scopes. The package's scope reads Sources/, Vendor/, the package manifests and the root
# Package.resolved; the app's reads everything else. Each holds the package's guarantees (no
# network, no print, the unsafe list, the dependency list), passes a clean tree, and does not read
# the other's files.
for scope in package app; do
  if [[ $scope == package ]]; then own=Sources/NopeCore other=App/NopeUI; else own=App/NopeUI other=Sources/NopeCore; fi
  d=$(new_tree); mkdir -p "$d/$own"; printf 'import Foundation\nstruct A {}\n' >"$d/$own/A.swift"
  expect pass "$scope scope: a clean tree" "$d" --scope "$scope"
  d=$(new_tree); mkdir -p "$d/$own"; printf 'let s = URLSession.shared\n' >"$d/$own/A.swift"
  expect fail "$scope scope: networking in $own" "$d" --scope "$scope"
  d=$(new_tree); mkdir -p "$d/$own"; printf 'print("exif")\n' >"$d/$own/A.swift"
  expect fail "$scope scope: print in $own" "$d" --scope "$scope"
  d=$(new_tree); mkdir -p "$d/$own"; printf 'let p: UnsafeRawPointer? = nil\n' >"$d/$own/A.swift"
  expect fail "$scope scope: an Unsafe pointer API in $own outside the list" "$d" --scope "$scope"
  d=$(new_tree); mkdir -p "$d/$own"; printf 'logger.info("\\(name, privacy: .public)")\n' >"$d/$own/A.swift"
  expect fail "$scope scope: a public log value in $own" "$d" --scope "$scope"
  d=$(new_tree); mkdir -p "$d/$other"; printf 'let s = URLSession.shared\nprint(s)\n' >"$d/$other/A.swift"
  expect pass "$scope scope: does not read $other" "$d" --scope "$scope"
done
d=$(new_tree); printf '{"pins":[{"identity":"some-analytics"}]}\n' >"$d/Package.resolved"
expect fail "package scope: an unlisted dependency in the root Package.resolved" "$d" --scope package
d=$(new_tree); printf '{"pins":[{"identity":"some-analytics"}]}\n' >"$d/Package.resolved"
expect pass "app scope: does not read the root Package.resolved" "$d" --scope app
d=$(new_tree); mkdir -p "$d/App/App.xcodeproj/project.xcworkspace"; printf '{"pins":[{"identity":"some-analytics"}]}\n' >"$d/App/App.xcodeproj/project.xcworkspace/Package.resolved"
expect fail "app scope: an unlisted dependency in the Xcode project's Package.resolved" "$d" --scope app
d=$(new_tree); mkdir -p "$d/App"; printf '<plist><dict><key>com.apple.developer.networking.wifi-info</key><true/></dict></plist>\n' >"$d/App/App.entitlements"
expect fail "app scope: an unlisted entitlement" "$d" --scope app
d=$(new_tree); mkdir -p "$d/App"; printf '<plist><dict><key>com.apple.developer.networking.wifi-info</key><true/></dict></plist>\n' >"$d/App/App.entitlements"
expect pass "package scope: does not read the app's entitlements" "$d" --scope package
d=$(new_tree); allow_networking "$d" Tools/Missing.swift
expect fail "app scope: an allowed networking entry naming a missing file" "$d" --scope app
d=$(new_tree); allow_networking "$d" Tools/Missing.swift
expect pass "package scope: does not read the allowed networking entries" "$d" --scope package
# The example apps under Examples/ (issue #206, part 5) are read by the app's scope and hold its rules.
ex=Examples/ExampleCamera/ExampleCamera
d=$(new_tree); mkdir -p "$d/$ex"; printf 'import SwiftUI\nstruct A {}\n' >"$d/$ex/A.swift"
expect pass "app scope: a clean example app" "$d" --scope app
d=$(new_tree); mkdir -p "$d/$ex"; printf 'let s = URLSession.shared\n' >"$d/$ex/A.swift"
expect fail "app scope: networking in an example app" "$d" --scope app
d=$(new_tree); mkdir -p "$d/$ex"; printf 'Text(error.localizedDescription)\n' >"$d/$ex/A.swift"
expect fail "app scope: system error text in an example app" "$d" --scope app
d=$(new_tree); mkdir -p "$d/$ex"; printf 'let s = URLSession.shared\n' >"$d/$ex/A.swift"
expect pass "package scope: does not read an example app" "$d" --scope package
d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'print("x")\n' >"$d/Sources/NopeCore/A.swift"
expect fail "no scope: fails when only the package fails" "$d"
d=$(new_tree); mkdir -p "$d/App/NopeUI"; printf 'print("x")\n' >"$d/App/NopeUI/A.swift"
expect fail "no scope: fails when only the app fails" "$d"
d=$(new_tree); mkdir -p "$d/Sources/NopeCore"; printf 'print("x")\n' >"$d/Sources/NopeCore/A.swift"
expect pass "--scope=app is read like --scope app" "$d" --scope=app
d=$(new_tree)
expect fail "an unknown scope" "$d" --scope everything
d=$(new_tree)
expect fail "--scope with no value" "$d" --scope=

finish_cases
if [[ $failures -ne 0 ]]; then echo "$failures case(s) failed"; exit 1; fi
echo "all security check tests passed"
