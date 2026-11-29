#!/usr/bin/env bash
# Tests for scripts/check-archive.sh: each case builds a small archive tree (plists, and binaries
# whose UUID a fake dwarfdump reads from their first line) and checks pass or fail.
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
binary() { mkdir -p "$(dirname "$1")"; echo "$2" >"$1"; }
dsym() { binary "$1/dSYMs/$2.dSYM/Contents/Resources/DWARF/$2" "$3"; }

# A passing archive: the app and its watch app, each with one framework at its own minimum.
new_archive() {
  local a="$work/$1.xcarchive" app
  app="$a/Products/Applications/nope.app"
  plist "$app" 26.0
  plist "$app/Frameworks/C2PAC.framework" 26.0 C2PAC
  binary "$app/Frameworks/C2PAC.framework/C2PAC" "11111111-1111-1111-1111-111111111111"
  plist "$app/Watch/NopeWatch.app" 26.0
  plist "$app/Watch/NopeWatch.app/Frameworks/Kit.framework" 26.0 Kit
  binary "$app/Watch/NopeWatch.app/Frameworks/Kit.framework/Kit" "22222222-2222-2222-2222-222222222222"
  dsym "$a" C2PAC "11111111-1111-1111-1111-111111111111"
  dsym "$a" Kit "22222222-2222-2222-2222-222222222222"
  echo "$a"
}

expect() { # expect pass|fail "name" <archive>
  local want=$1 name=$2 got
  if "$check" "$3" >"$work/out" 2>&1; then got=pass; else got=fail; fi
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

if [[ $failures -ne 0 ]]; then echo "$failures archive check test(s) failed"; exit 1; fi
echo "all archive check tests passed"
