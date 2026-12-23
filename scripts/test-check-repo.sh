#!/usr/bin/env bash
# Tests for scripts/check-repo.sh, the copyright years (issue #209) and the bundled third-party
# license texts, and for scripts/set-copyright-year.sh: each case builds a small repository and checks pass or fail. A
# passing tree, in the first year and with a range, and one failing tree for each file whose year
# or form differs.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-repo.sh"
set_year="$here/scripts/set-copyright-year.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
holder="Example Holder, LLC"

# new_tree <name> <release date> <last year>: a repository whose required files exist and whose
# four copyright places end in <last year> ("2026" writes the one-year form).
new_tree() {
  local d="$work/$1" years_hyphen=2026 years_dash=2026 f
  [[ $3 == 2026 ]] || { years_hyphen="2026-$3"; years_dash="2026–$3"; }
  mkdir -p "$d/Config" "$d/store/metadata/en-US" "$d/App/NopeUIResources"
  for f in TRADEMARKS.md CONTRIBUTING.md SECURITY.md THIRD_PARTY.md AGENTS.md; do echo "# $f" >"$d/$f"; done
  printf '                    GNU GENERAL PUBLIC LICENSE\n                       Version 3, 29 June 2007\n' >"$d/LICENSE"
  printf '@AGENTS.md\n' >"$d/CLAUDE.md"
  printf '# Example\n' >"$d/llms.txt"
  printf 'MARKETING_VERSION = 1.1.0\n' >"$d/Config/Base.xcconfig"
  printf '# Changelog\n\n## [Unreleased]\n\n## [1.1.0] - %s\n\n## [1.0.0] - 2026-11-23\n' "$2" >"$d/CHANGELOG.md"
  printf 'Example\nCopyright (C) %s %s\n\nMore text.\nThe brand files are Copyright (C) %s Example\nHolder, LLC, all rights reserved.\n' "$years_hyphen" "$holder" "$years_hyphen" >"$d/NOTICE"
  cp "$d/NOTICE" "$d/App/NopeUIResources/NOTICE.txt"
  printf '%s %s\n' "$years_dash" "$holder" >"$d/store/metadata/en-US/copyright.txt"
  printf '# Example\n\n## License\n\n© %s %s\n\nThe source code is licensed.\n' "$years_dash" "$holder" >"$d/README.md"
  mkdir -p "$d/c2pa-lib"
  printf '# Crates\n\n| Crate | Version | License | Source |\n|---|---|---|---|\n| abnf | 0.13.0 | MIT | x |\n| Rust standard library (std) | 1.99.1 | MIT | y |\n' >"$d/c2pa-lib/CRATES.md"
  printf 'Licenses\n\nabnf 0.13.0: MIT. Texts [1].\n\nRust 1.99.1 (https://www.rust-lang.org): its standard library.\n' >"$d/App/NopeUIResources/C2PA-LIBRARY-LICENSES.txt"
  printf '{"pins":[{"identity":"swift-crypto","state":{"revision":"da9d","version":"4.5.2"}}],"version":3}\n' >"$d/Package.resolved"
  printf 'Third-party software\n\nswift-crypto 4.5.2 (https://github.com/apple/swift-crypto). Apache-2.0.\n' >"$d/App/NopeUIResources/THIRD-PARTY-NOTICES.txt"
  git -C "$d" init -q && git -C "$d" add -A
  echo "$d"
}

expect() { # expect pass|fail "name" <tree> [text the output must contain]
  local want=$1 name=$2 got
  if (cd "$3" && "$check") >"$work/out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]] && { [[ -z ${4:-} ]] || grep -qF -- "$4" "$work/out"; }; then echo "ok   $name"; else
    echo "FAIL $name (expected $want${4:+ with \"$4\"}, got $got)"; sed 's/^/     /' "$work/out"; failures=$((failures + 1)); fi
}

d=$(new_tree first 2026-12-20 2026); expect pass "the first year alone, released in 2026" "$d"
d=$(new_tree range 2027-01-15 2027); expect pass "a range, released in 2027" "$d"

d=$(new_tree stale 2027-01-15 2026)
expect fail "every place still ends in 2026 after a 2027 release" "$d" "NOTICE ends the copyright in 2026"

# One failing tree for each file whose year differs.
d=$(new_tree notice-second 2027-01-15 2027); sed -i.bak 's/are Copyright (C) 2026-2027/are Copyright (C) 2026/' "$d/NOTICE" && cp "$d/NOTICE" "$d/App/NopeUIResources/NOTICE.txt"
expect fail "NOTICE's second mention keeps the old year" "$d" "NOTICE writes different copyright years: 2026, 2026-2027"
d=$(new_tree notice 2027-01-15 2027); sed -i.bak 's/2026-2027/2026-2028/' "$d/NOTICE" && cp "$d/NOTICE" "$d/App/NopeUIResources/NOTICE.txt"
expect fail "NOTICE's year differs" "$d" "the copyright lines differ"
d=$(new_tree store 2027-01-15 2027); printf '2026–2028 %s\n' "$holder" >"$d/store/metadata/en-US/copyright.txt"
expect fail "copyright.txt's year differs" "$d" "copyright.txt ends the copyright in 2028"
d=$(new_tree readme 2027-01-15 2027); sed -i.bak 's/© 2026–2027/© 2026/' "$d/README.md"
expect fail "README.md's year differs" "$d" "README.md ends the copyright in 2026"
d=$(new_tree bundled 2027-01-15 2027); sed -i.bak 's/2026-2027/2026/' "$d/App/NopeUIResources/NOTICE.txt"
expect fail "the bundled NOTICE.txt differs" "$d" "NOTICE.txt is not a copy of NOTICE"
d=$(new_tree holder 2027-01-15 2027); printf '2026–2027 Other Holder\n' >"$d/store/metadata/en-US/copyright.txt"
expect fail "copyright.txt names another holder" "$d" "the copyright lines differ"

# Lines in another form.
d=$(new_tree notice-dash 2027-01-15 2027); sed -i.bak 's/2026-2027/2026–2027/' "$d/NOTICE" && cp "$d/NOTICE" "$d/App/NopeUIResources/NOTICE.txt"
expect fail "an en dash in NOTICE" "$d" "NOTICE has no copyright line"
d=$(new_tree notice-spaced 2027-01-15 2027); sed -i.bak 's/2026-2027/2026 - 2027/' "$d/NOTICE" && cp "$d/NOTICE" "$d/App/NopeUIResources/NOTICE.txt"
expect fail "spaces around NOTICE's hyphen" "$d" "NOTICE has no copyright line"
d=$(new_tree store-hyphen 2027-01-15 2027); printf '2026-2027 %s\n' "$holder" >"$d/store/metadata/en-US/copyright.txt"
expect fail "a hyphen in copyright.txt" "$d" "copyright.txt has no copyright line"
d=$(new_tree store-sign 2026-12-20 2026); printf '© 2026 %s\n' "$holder" >"$d/store/metadata/en-US/copyright.txt"
expect fail "the sign in copyright.txt" "$d" "copyright.txt has no copyright line"
d=$(new_tree readme-none 2026-12-20 2026); sed -i.bak '/^© /d' "$d/README.md"
expect fail "README.md without the line" "$d" "README.md has no copyright line"
d=$(new_tree same-year 2026-12-20 2026); sed -i.bak 's/^© 2026 /© 2026–2026 /' "$d/README.md"
expect fail "a range that ends in its first year" "$d" "README.md has no copyright line"
d=$(new_tree first-year 2026-12-20 2026); printf '2025–2026 %s\n' "$holder" >"$d/store/metadata/en-US/copyright.txt"
expect fail "a first year other than 2026" "$d" "copyright.txt has no copyright line"
d=$(new_tree undated 2026-12-20 2026); sed -i.bak 's/^## \[1.*//' "$d/CHANGELOG.md"; printf 'MARKETING_VERSION = \n' >"$d/Config/Base.xcconfig"
expect fail "no dated release in CHANGELOG.md" "$d" "CHANGELOG.md has no dated release"

# The bundled third-party license texts cover c2pa-lib/CRATES.md and Package.resolved.
d=$(new_tree crate-missing 2026-12-20 2026); printf '| zip | 9.5.1 | MIT | z |\n' >>"$d/c2pa-lib/CRATES.md"
expect fail "a crate in CRATES.md without its license entry" "$d" "C2PA-LIBRARY-LICENSES.txt has no entry for zip 9.5.1"
d=$(new_tree std-missing 2026-12-20 2026); sed -i.bak 's/^Rust 1.99.1 /Rust 1.98.0 /' "$d/App/NopeUIResources/C2PA-LIBRARY-LICENSES.txt"
expect fail "the Rust standard library at another version" "$d" "has no entry for Rust 1.99.1"
d=$(new_tree crate-prefix 2026-12-20 2026); sed -i.bak 's/| abnf | 0.13.0 |/| abnf | 0.13 |/' "$d/c2pa-lib/CRATES.md"
expect fail "a crate whose version is only a prefix of the entry's" "$d" "C2PA-LIBRARY-LICENSES.txt has no entry for abnf 0.13"
d=$(new_tree pin-version 2026-12-20 2026); sed -i.bak 's/"4.5.2"/"4.6.0"/' "$d/Package.resolved"
expect fail "a Swift package pinned at a version the notices don't name" "$d" "THIRD-PARTY-NOTICES.txt has no entry for swift-crypto 4.6.0"
d=$(new_tree notices-gone 2026-12-20 2026); rm "$d/App/NopeUIResources/THIRD-PARTY-NOTICES.txt"
expect fail "the bundled THIRD-PARTY-NOTICES.txt is missing" "$d" "missing or empty: App/NopeUIResources/THIRD-PARTY-NOTICES.txt"

# Unit tests keep settings in memory: a real UserDefaults store in Tests/ fails, the in-memory
# store's own file may name one.
d=$(new_tree memory-store 2026-12-20 2026); mkdir -p "$d/Tests/NopeCoreTests"
printf 'let store = UserDefaults(suiteName: "x")!\n' >"$d/Tests/NopeCoreTests/MemoryDefaults.swift"; git -C "$d" add -A
expect pass "the in-memory store's file names a real suite" "$d"
d=$(new_tree real-suite 2026-12-20 2026); mkdir -p "$d/Tests/NopeCoreTests"
printf 'let store = UserDefaults(suiteName: "x")!\n' >"$d/Tests/NopeCoreTests/SomeTests.swift"; git -C "$d" add -A
expect fail "a unit test with a real UserDefaults suite" "$d" "a unit test uses a real UserDefaults store"
d=$(new_tree standard-store 2026-12-20 2026); mkdir -p "$d/App/NopeAppUnitTests"
printf 'UserDefaults.standard.set(1, forKey: "x")\n' >"$d/App/NopeAppUnitTests/SomeTests.swift"; git -C "$d" add -A
expect fail "a unit test with the standard store" "$d" "a unit test uses a real UserDefaults store"
d=$(new_tree app-memory-store 2026-12-20 2026); mkdir -p "$d/App/NopeAppUnitTests"
printf 'let store = UserDefaults(suiteName: "x")!\n' >"$d/App/NopeAppUnitTests/MemoryDefaults.swift"; git -C "$d" add -A
expect pass "the app's in-memory store's file names a real suite" "$d"
d=$(new_tree package-standard-store 2026-12-20 2026); mkdir -p "$d/Tests/NopeCoreTests"
printf 'UserDefaults.standard.set(1, forKey: "x")\n' >"$d/Tests/NopeCoreTests/SomeTests.swift"; git -C "$d" add -A
expect fail "a package unit test with the standard store" "$d" "a unit test uses a real UserDefaults store"

# UI test targets hold only tests that launch the app (issue #336).
d=$(new_tree ui-launch 2026-12-20 2026); mkdir -p "$d/App/NopeAppUITests"
printf 'import XCTest\nfinal class LaunchUITests: XCTestCase {\n    func testIt() { XCUIApplication().launch() }\n}\n' >"$d/App/NopeAppUITests/LaunchUITests.swift"
printf 'extension LaunchUITests {\n    func testMore() {}\n}\n' >"$d/App/NopeAppUITests/MoreUITests.swift"; git -C "$d" add -A
expect pass "a UI test class that launches the app" "$d"
d=$(new_tree ui-no-launch 2026-12-20 2026); mkdir -p "$d/App/NopeWatchUITests"
printf 'import XCTest\nclass MathTests: XCTestCase {\n    func testSum() { XCTAssertEqual(1 + 1, 2) }\n}\n' >"$d/App/NopeWatchUITests/MathTests.swift"; git -C "$d" add -A
expect fail "a UI test class that never launches the app" "$d" "MathTests.swift: a UI test class that never uses XCUIApplication"
d=$(new_tree ui-no-launch-why 2026-12-20 2026); mkdir -p "$d/App/NopeAppUITests"
printf 'import XCTest\n/// Launches no app: the rule takes an audit type only this target has.\nfinal class RuleTests: XCTestCase {\n    func testRule() {}\n}\n' >"$d/App/NopeAppUITests/RuleTests.swift"; git -C "$d" add -A
expect pass "a UI test class that launches no app and says why" "$d"
d=$(new_tree ui-no-launch-empty-why 2026-12-20 2026); mkdir -p "$d/App/NopeAppUITests"
printf 'import XCTest\n/// Launches no app:\nfinal class RuleTests: XCTestCase {\n    func testRule() {}\n}\n' >"$d/App/NopeAppUITests/RuleTests.swift"; git -C "$d" add -A
expect fail "a Launches no app comment with no reason" "$d" "RuleTests.swift: a UI test class that never uses XCUIApplication"

# Fixed waits in UI tests are each explained (issue #334).
d=$(new_tree sleep-explained 2026-12-20 2026); mkdir -p "$d/App/NopeAppUITests"
printf '    // The message must stay.\n    // Fixed wait: nothing leaves on a timer, so time has to pass.\n    Thread.sleep(forTimeInterval: 5)\n    /// A doc line naming `Thread.sleep(forTimeInterval:)`.\n' >"$d/App/NopeAppUITests/AUITests.swift"; git -C "$d" add -A
expect pass "an explained fixed wait, and one named in a comment" "$d"
d=$(new_tree sleep-bare 2026-12-20 2026); mkdir -p "$d/App/NopeWatchUITests"
printf '    // The animation ends.\n    _ = XCTWaiter().wait(for: [XCTestExpectation(description: "x")], timeout: 2)\n' >"$d/App/NopeWatchUITests/BUITests.swift"; git -C "$d" add -A
expect fail "a fixed wait with no reason" "$d" "BUITests.swift:2:"
d=$(new_tree sleep-reason-below 2026-12-20 2026); mkdir -p "$d/App/NopeAppIntentsUITests"
printf '    try? await Task.sleep(for: .seconds(2))\n    // Fixed wait: a reason below the line doesn\x27t count.\n' >"$d/App/NopeAppIntentsUITests/CUITests.swift"; git -C "$d" add -A
expect fail "a reason below the wait doesn't count" "$d" "CUITests.swift:1:"
d=$(new_tree sleep-unit-test 2026-12-20 2026); mkdir -p "$d/App/NopeAppUnitTests"
printf '    try await Task.sleep(for: .milliseconds(300))\n' >"$d/App/NopeAppUnitTests/DTests.swift"; git -C "$d" add -A
expect pass "a unit test target's sleep is not a UI test's fixed wait" "$d"

# The signing tests that run the save pipeline run one at a time (issue #379).
d=$(new_tree save-serialized 2026-12-21 2026); mkdir -p "$d/Tests/NopeSigningTests"
printf 'import Testing\nextension SavePipelineTests {\nstruct STests {\n    @Test func save() { _ = PhotoSaver.self }\n}\n}\n' >"$d/Tests/NopeSigningTests/STests.swift"
printf 'import Testing\nstruct OtherTests {\n    @Test func sign() {}\n}\n' >"$d/Tests/NopeSigningTests/OtherTests.swift"
printf 'struct Helper { let developer = RAWDeveloper.self }\n' >"$d/Tests/NopeSigningTests/Helper.swift"; git -C "$d" add -A
expect pass "save pipeline tests inside the serialized suite, and helpers and other tests outside it" "$d"
d=$(new_tree save-parallel 2026-12-21 2026); mkdir -p "$d/Tests/NopeSigningTests"
printf 'import Testing\n@Suite(.serialized)\nstruct STests {\n    @Test func save() { _ = PhotoEncoder.self }\n}\n' >"$d/Tests/NopeSigningTests/STests.swift"; git -C "$d" add -A
expect fail "save pipeline tests outside the serialized suite" "$d" "STests.swift: tests that run the save pipeline go inside"

# The example app (Examples/ExampleCamera) bundles the notices with its own name: the two bundled
# files name the app once, in their opening.
named_notices() { # named_notices <tree>: the two bundled files name the app once, in their opening
  sed -i.bak '1s/.*/Third-party software in Photivra Nope Camera/' "$1/App/NopeUIResources/THIRD-PARTY-NOTICES.txt"
  sed -i.bak '1s/.*/Photivra Nope Camera signs photos with the C2PA library./' "$1/App/NopeUIResources/C2PA-LIBRARY-LICENSES.txt"
  mkdir -p "$1/Examples/ExampleCamera"
}
d=$(new_tree example-standard-store 2026-12-20 2026); named_notices "$d"; mkdir -p "$d/Examples/ExampleCamera/ExampleCameraTests"
printf 'UserDefaults.standard.set(1, forKey: "x")\n' >"$d/Examples/ExampleCamera/ExampleCameraTests/SomeTests.swift"; git -C "$d" add -A
expect fail "the example app's unit test with the standard store" "$d" "a unit test uses a real UserDefaults store"

# The example app's notices are made from the bundled ones, with its own name in their opening.
d=$(new_tree example-notices 2026-12-20 2026); named_notices "$d"
expect pass "the example app's notices can be made" "$d"
d=$(new_tree example-notices-twice 2026-12-20 2026); named_notices "$d"
printf 'Photivra Nope Camera again.\n' >>"$d/App/NopeUIResources/THIRD-PARTY-NOTICES.txt"
expect fail "a notice file that names the app twice" "$d" "the example app's notices can't be made"

# scripts/set-copyright-year.sh writes all four places, from CHANGELOG.md or a year given.
d=$(new_tree set 2027-01-15 2026)
"$set_year" --root "$d" >"$work/set.out" 2>&1 || { echo "FAIL set-copyright-year.sh failed"; cat "$work/set.out"; failures=$((failures + 1)); }
expect pass "set-copyright-year.sh takes the year from CHANGELOG.md" "$d"
grep -qx "Copyright (C) 2026-2027 $holder" "$d/NOTICE" || { echo "FAIL NOTICE has the range with a hyphen"; failures=$((failures + 1)); }
grep -qx "2026–2027 $holder" "$d/store/metadata/en-US/copyright.txt" || { echo "FAIL copyright.txt has the range with an en dash"; failures=$((failures + 1)); }
grep -qx "© 2026–2027 $holder" "$d/README.md" || { echo "FAIL README.md has the range with an en dash"; failures=$((failures + 1)); }
grep -qx "The brand files are Copyright (C) 2026-2027 Example" "$d/NOTICE" || { echo "FAIL NOTICE's second mention has the range"; failures=$((failures + 1)); }
grep -qx "More text." "$d/NOTICE" || { echo "FAIL the rest of NOTICE is kept"; failures=$((failures + 1)); }
"$set_year" --root "$d" 2026 >/dev/null
expect fail "set-copyright-year.sh with another year than the release's" "$d" "ends the copyright in 2026"
grep -qx "The brand files are Copyright (C) 2026 Example" "$d/NOTICE" || { echo "FAIL 2026 writes the one-year form in the second mention"; failures=$((failures + 1)); }
grep -qx "Copyright (C) 2026 $holder" "$d/NOTICE" || { echo "FAIL 2026 writes the one-year form"; failures=$((failures + 1)); }
for bad in 2025 27 abcd "2026 2027"; do
  if "$set_year" --root "$d" "$bad" >/dev/null 2>&1; then echo "FAIL set-copyright-year.sh accepted '$bad'"; failures=$((failures + 1)); else echo "ok   set-copyright-year.sh refuses '$bad'"; fi
done
d=$(new_tree set-no-readme 2027-01-15 2026); sed -i.bak '/^© /d' "$d/README.md"
if "$set_year" --root "$d" >/dev/null 2>&1; then echo "FAIL set-copyright-year.sh ran without README.md's line"; failures=$((failures + 1)); else echo "ok   set-copyright-year.sh refuses a README.md without the line"; fi

# Every commit in the range is signed off, by its own trailer or by a later signed-off commit that
# names it by its full SHA.
commit() { # commit <tree> <message>: an empty commit with that message
  git -C "$1" -c user.name=Example -c user.email=example@example.com commit -q --allow-empty -m "$2"
}
signature="Signed-off-by: Example <example@example.com>"
expect_range() { # expect_range pass|fail "name" <tree> [text]: the check over every commit after the first
  BASE_SHA=$(git -C "$3" rev-list --max-parents=0 HEAD) HEAD_SHA=$(git -C "$3" rev-parse HEAD) expect "$@"
}
d=$(new_tree signed 2026-12-20 2026); commit "$d" "Base"; commit "$d" "Signed"$'\n\n'"$signature"
expect_range pass "a commit with its own sign-off" "$d"
commit "$d" "Unsigned"; unsigned=$(git -C "$d" rev-parse HEAD)
expect_range fail "a commit without a sign-off" "$d" "commit $unsigned has no Signed-off-by trailer"
commit "$d" "Sign off"$'\n\n'"Signs-off-commit: ${unsigned:0:12}"$'\n'"$signature"
expect_range fail "a later sign-off that names a short SHA" "$d" "commit $unsigned has no Signed-off-by trailer"
commit "$d" "Sign off"$'\n\n'"Signs-off-commit: $unsigned"
expect_range fail "a later sign-off that isn't signed off itself" "$d" "commit $unsigned has no Signed-off-by trailer"
commit "$d" "Sign off"$'\n\n'"Signs-off-commit: $unsigned"$'\n'"$signature"
expect_range fail "the unsigned later commit still needs its own sign-off" "$d" "commit $(git -C "$d" rev-parse HEAD~1) has no Signed-off-by trailer"
if grep -q "commit $unsigned has" "$work/out"; then echo "FAIL a later signed-off commit signs off the one it names"; failures=$((failures + 1)); fi
d=$(new_tree signed-later 2026-12-20 2026); commit "$d" "Base"; commit "$d" "Unsigned"; unsigned=$(git -C "$d" rev-parse HEAD)
commit "$d" "Sign off"$'\n\n'"Signs-off-commit: $unsigned"$'\n'"$signature"
expect_range pass "a commit signed off by a later commit" "$d"
missing=0123456789abcdef0123456789abcdef01234567
BASE_SHA=$missing HEAD_SHA=$(git -C "$d" rev-parse HEAD) expect fail "a base commit the checkout doesn't have" "$d" "can't be listed"
BASE_SHA=$(git -C "$d" rev-parse HEAD) HEAD_SHA=$missing expect fail "a head commit the checkout doesn't have" "$d" "can't be listed"

if [[ $failures -ne 0 ]]; then echo "$failures repository check test(s) failed"; exit 1; fi
echo "all repository check tests passed"
