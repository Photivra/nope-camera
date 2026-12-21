#!/usr/bin/env bash
# Tests for scripts/check-brand.sh (issue #206, part 2): each case builds a small tree and checks
# pass or fail, in the source mode and in the products mode.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-brand.sh"
failures=0

expect() { # expect pass|fail "name" dir [--products]
  local want=$1 name=$2 dir=$3 got
  if [[ ${4:-} == --products ]]; then set -- "$check" --products "$dir"; else set -- "$check" "$dir"; fi
  if "$@" >"$dir.out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else
    echo "FAIL $name (expected $want, got $got)"; sed 's/^/     /' "$dir.out"; failures=$((failures + 1)); fi
  rm -rf "$dir" "$dir.out"
}
# tree <path> <content>: a new tree with one file in it.
tree() {
  local d; d=$(mktemp -d)
  mkdir -p "$d/$(dirname "$1")"
  printf '%b' "$2" >"$d/$1"
  echo "$d"
}

# The source mode.
expect pass "a clean library" "$(tree Sources/NopeCore/A.swift 'let name = brand.fullName\nlet nope = 1\nlet x = nope.description\n')"
expect pass "the tagline's capital Nope." "$(tree Sources/NopeCore/A.swift 'let tagline = "Processing? Nope."\n')"
expect pass "a notice file keeps the copyright holder" "$(tree Sources/NopeCore/Resources/NOTICE.txt 'Photivra Nope Camera\n')"
expect pass "a licence file keeps the copyright holder" "$(tree Sources/NopeCore/Resources/LICENSE-x.txt 'Photivra\n')"
expect pass "a DocC article is documentation" "$(tree Sources/NopeCore/NopeCore.docc/NopeCore.md 'Photivra Nope Camera\n')"
d=$(tree App/NopeUI/Configs/BrandConfig.swift 'let name = "Photivra Nope Camera"\n'); mkdir -p "$d/Sources/NopeCore"
expect pass "a name outside Sources" "$d"
expect fail "the company name" "$(tree Sources/NopeSigning/A.swift 'static let name = "Photivra Nope Camera"\n')"
expect fail "the product name alone" "$(tree Sources/NopeCore/A.swift 'let n = "nope camera"\n')"
expect fail "the web address" "$(tree Sources/NopeCore/A.swift 'let u = "https://nope.photivra.com/privacy/"\n')"
expect fail "the subsystem" "$(tree Sources/NopeCapture/A.swift 'Logger(subsystem: "com.photivra.nope", category: "x")\n')"
expect fail "the feedback address" "$(tree Sources/NopeCore/A.swift 'let a = "hello@photivra.com"\n')"
expect fail "the short name in a string" "$(tree Sources/NopeCore/A.swift 'Text(verbatim: "nope.")\n')"
expect fail "the short name in a sentence" "$(tree Sources/NopeCore/Resources/Localizable.xcstrings '"Take a photo with nope. now"\n')"
expect fail "the short name at the end of a line" "$(tree Sources/NopeCore/A.swift '// drawn as nope.\n')"
expect fail "a name in a resource" "$(tree Sources/NopeCore/Resources/Manual/en.lproj/manual.json '{"t": "Photivra"}\n')"
d=$(tree Examples/ExampleCamera/ExampleCamera/A.swift 'let name = "Example Camera"\n'); mkdir -p "$d/Sources/NopeCore"
expect pass "an example app with its own name" "$d"
d=$(tree Examples/ExampleCamera/ExampleCamera/Localizable.xcstrings '"About Photivra"\n'); mkdir -p "$d/Sources/NopeCore"
expect fail "an example app that names Photivra" "$d"
d=$(tree Examples/ExampleCamera/ExampleCamera/A.swift 'Text(verbatim: "nope.")\n'); mkdir -p "$d/Sources/NopeCore"
expect fail "an example app with the short name" "$d"
d=$(mktemp -d); expect fail "no Sources folder" "$d"

# The products mode.
expect pass "a clean product" "$(tree Example.app/Example 'Example Camera\n')" --products
expect pass "the product's notice files" "$(tree Example.app/NopeUIResources.bundle/NOTICE.txt 'Photivra Nope Camera\n')" --products
expect fail "the name in UTF-8" "$(tree Example.app/Example 'xx Photivra Nope Camera xx\n')" --products
expect fail "the address in an Info.plist" "$(tree Example.app/Frameworks/C2PAC.framework/Info.plist 'com.photivra.nope.C2PAC\n')" --products
expect fail "the name in UTF-16" "$(tree Example.app/en.lproj/Localizable.strings 'N\0o\0p\0e\0 \0C\0a\0m\0e\0r\0a\0')" --products
expect fail "the name in big-endian UTF-16" "$(tree Example.app/x.strings '\0P\0H\0O\0T\0I\0V\0R\0A')" --products
d=$(mktemp -d); rmdir "$d"
if "$check" --products "$d" >/dev/null 2>&1; then echo "FAIL a missing products folder (expected fail)"; failures=$((failures + 1)); else echo "ok   a missing products folder"; fi

# The repository itself: the check reads the real Sources folder without an error of its own.
status=0; "$check" "$here" >/dev/null 2>&1 || status=$?
if [[ $status -le 1 ]]; then echo "ok   the repository's Sources are read"; else
  echo "FAIL the repository's Sources are read (exit $status)"; failures=$((failures + 1)); fi

if [[ $failures -gt 0 ]]; then echo "$failures failure(s)"; exit 1; fi
echo "all check-brand tests passed"
