#!/usr/bin/env bash
# Tests for scripts/check-package-adoption.sh: each case builds a small tree that passes, changes
# one thing, and checks pass or fail.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-package-adoption.sh"
failures=0
project=App/App.xcodeproj/project.xcworkspace/xcshareddata/swiftpm
consumer=Tools/PackageConsumer
guide=docs/BUILDING-YOUR-OWN-CAMERA.md
quick_start=$consumer/Sources/PackageConsumer/QuickStart.swift
docc=Sources/NopeCore/NopeCore.docc
example=Examples/Camera/Camera.swift

# resolved <originHash>: a Package.resolved with the two pins every case starts from.
resolved() {
  printf '{\n  "originHash" : "%s",\n  "pins" : [\n' "$1"
  printf '    {"identity" : "swift-asn1", "kind" : "remoteSourceControl", "location" : "https://github.com/apple/swift-asn1.git", "state" : {"revision" : "aaaa", "version" : "1.7.4"}},\n'
  printf '    {"identity" : "swift-crypto", "kind" : "remoteSourceControl", "location" : "https://github.com/apple/swift-crypto.git", "state" : {"revision" : "bbbb", "version" : "5.4.0"}}\n'
  printf '  ],\n  "version" : 3\n}\n'
}

# tree: a new tree that passes.
tree() {
  local d; d=$(mktemp -d)
  mkdir -p "$d/$project" "$d/$consumer/Sources/PackageConsumer" "$d/security" "$d/docs" "$d/Config" "$d/scripts" "$d/$docc" "$d/Examples/Camera"
  cat >"$d/Package.swift" <<'SWIFT'
let package = Package(
    name: "NopeKit",
    products: [
        .library(name: "NopeCore", targets: ["NopeCore"]),
        .library(name: "NopeSigning", targets: ["NopeSigning"]),
    ],
    dependencies: [
        // .package(url: "https://example.com/commented-out.git", exact: "1.0.0"),
        .package(url: "https://github.com/apple/swift-asn1.git", from: "1.7.4"),
        .package(url: "https://github.com/apple/swift-crypto.git", from: "5.4.0"),
    ]
)
SWIFT
  resolved root >"$d/Package.resolved"
  resolved project >"$d/$project/Package.resolved"
  resolved consumer >"$d/$consumer/Package.resolved"
  printf '# Floors\nswift-asn1 1.7.4\nswift-crypto 5.4.0\n' >"$d/security/dependency-floors.txt"
  printf '| Item | Version | License |\n|---|---|---|\n| swift-asn1 (`SwiftASN1`) | 1.7.4 (tested) | Apache-2.0 |\n| swift-crypto (`Crypto`) | 5.4.0 (tested) | Apache-2.0 |\n' >"$d/THIRD_PARTY.md"
  printf '// A header.\n\n// quick-start:begin\nimport NopeCore\n\nlet camera = 1\n// quick-start:end\n' >"$d/$quick_start"
  printf '# Name\n\n## Quick start\n\nText.\n\n```swift\nimport NopeCore\n\nlet camera = 1\n```\n\n## More\n\n```swift\nlet format = 1\nswitch format {\n    case 1: one()\n    default: other()\n}\n// …\nlet last = 2\n```\n' >"$d/$guide"
  printf '# Short form\n\n```swift\nlet last = 2\n```\n' >"$d/$docc/BuildingYourOwnCamera.md"
  printf 'struct Camera {\n    let format = 1\n    switch format {\n        case 1: one()\n        default: other()\n    }\n    let between = 1\n    let last = 2\n}\n' >"$d/$example"
  printf '# Package\n\n### The stable tier, by top-level declaration\n\n- **NopeCore** (2): `Lens`, `make()`.\n- **NopeSigning** (1): `Signer`.\n\n### Next\n\n- **NopeOther** (1): `Other`.\n' >"$d/docs/PACKAGE.md"
  {
    printf '# The baseline.\nNopeCore\tLens\t: Sendable\nNopeCore\tLens\tstruct Lens\nNopeCore\tLens/id\tlet id: String\n'
    printf 'NopeCore\tmake()\tfunc make()\nNopeSigning\tSigner\tstruct Signer\nPackage.swift\tproduct\tNopeCore\n'
  } >"$d/scripts/package-api-baseline.txt"
  printf 'version: 1\nbuilder:\n  configs:\n    - platform: ios\n      documentation_targets: [NopeCore, NopeSigning]\n' >"$d/.spi.yml"
  printf '# Upgrading\n\n## 1.2 to 1.3\n\nText.\n' >"$d/docs/UPGRADING.md"
  printf 'MARKETING_VERSION = 1.3.0\n' >"$d/Config/Base.xcconfig"
  echo "$d"
}

expect() { # expect pass|fail "name" dir ["text the output must hold"]
  local want=$1 name=$2 dir=$3 text=${4:-} got
  if "$check" "$dir" >"$dir.out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]] && { [[ -z $text ]] || grep -qF -- "$text" "$dir.out"; }; then echo "ok   $name"; else
    echo "FAIL $name (expected $want${text:+ with '$text'}, got $got)"; sed 's/^/     /' "$dir.out"; failures=$((failures + 1)); fi
  rm -rf "${dir:?}" "${dir:?}.out"
}

# change <dir> <file> <perl expression>: edits a file in place.
change() { perl -0pi -e "$3" "$1/$2"; }

# remove <dir> <file>: deletes one file of a tree.
remove() { rm "${1:?}/${2:?}"; }

d=$(tree); expect pass "the tree every case starts from" "$d"

# 1. The Package.resolved files.
d=$(tree); change "$d" "$project/Package.resolved" 's/"5\.4\.0"/"5.5.0"/'
expect fail "the Xcode project pins another version" "$d" "$project/Package.resolved pins other"
d=$(tree); change "$d" "$consumer/Package.resolved" 's/bbbb/cccc/'
expect fail "the outside-consumer project pins another revision" "$d" "$consumer/Package.resolved pins other"
d=$(tree); change "$d" "$project/Package.resolved" 's/ *\{"identity" : "swift-asn1"[^\n]*\n//'
expect fail "a Package.resolved lacks a pin" "$d" "pins other"
d=$(tree); remove "$d" "$consumer/Package.resolved"
expect fail "the outside-consumer project has no Package.resolved" "$d" "missing: $consumer/Package.resolved"
d=$(tree); remove "$d" Package.resolved
expect fail "no root Package.resolved" "$d" "missing: Package.resolved"
d=$(tree); echo '{"pins":[{"identity":"swift-asn1"}]}' >"$d/$project/Package.resolved"
expect fail "a Package.resolved without versions" "$d" "can't be read"
d=$(tree); mkdir -p "$d/.build/x" "$d/DerivedData-unit/x"
echo '{"pins":[]}' >"$d/.build/x/Package.resolved"; echo '{"pins":[]}' >"$d/DerivedData-unit/x/Package.resolved"
expect pass "build folders are not read" "$d"

# 2. Package.swift's requirements.
d=$(tree); change "$d" Package.swift 's/from: "5\.4\.0"/exact: "5.4.0"/'
expect fail "an exact requirement" "$d" "requires swift-crypto by 'exact: \"5.4.0\"'"
d=$(tree); change "$d" Package.swift 's/from: "5\.4\.0"/branch: "main"/'
expect fail "a branch requirement" "$d" "requires swift-crypto by"
d=$(tree); change "$d" Package.swift 's/from: "5\.4\.0"/revision: "bbbb"/'
expect fail "a revision requirement" "$d" "requires swift-crypto by"
d=$(tree); change "$d" Package.swift 's/from: "5\.4\.0"/.upToNextMajor(from: "5.4.0")/'
expect pass "up to the next major version" "$d"
d=$(tree); change "$d" Package.swift 's/from: "5\.4\.0"/.upToNextMinor(from: "5.4.0")/'
expect pass "up to the next minor version" "$d"
d=$(tree); change "$d" Package.swift 's/from: "5\.4\.0"/"5.4.0"..<"5.9.0"/'
expect pass "a half-open range" "$d"
d=$(tree); change "$d" Package.swift 's/url: "https:\/\/github\.com\/apple\/swift-crypto\.git", from: "5\.4\.0"/\n            url: "https:\/\/github.com\/apple\/swift-crypto.git",\n            from: "5.4.0"\n        /'
expect pass "a requirement written over several lines" "$d"
d=$(tree); change "$d" Package.swift 's/url: "https:\/\/github\.com\/apple\/swift-crypto\.git", from: "5\.4\.0"/\n            url: "https:\/\/github.com\/apple\/swift-crypto.git",\n            exact: "5.4.0"\n        /'
expect fail "an exact requirement written over several lines" "$d" "requires swift-crypto by 'exact: \"5.4.0\"'"
d=$(tree); change "$d" Package.swift 's/from: "5\.4\.0"/from: "5.1.2"/'
expect fail "a lower bound under the floor" "$d" "allows swift-crypto below 5.4.0"
d=$(tree); change "$d" Package.swift 's/from: "1\.7\.4"/from: "1.8.0"/'
expect fail "a range above the tested version" "$d" "range for swift-asn1 doesn't hold the tested version 1.7.4"
d=$(tree); change "$d" Package.swift 's/from: "5\.4\.0"/.upToNextMinor(from: "5.3.0")/'; change "$d" security/dependency-floors.txt 's/5\.4\.0/5.3.0/'
expect fail "a range below the tested version" "$d" "range for swift-crypto doesn't hold the tested version 5.4.0"
d=$(tree); change "$d" security/dependency-floors.txt 's/swift-asn1 1\.7\.4\n//'
expect fail "a dependency without a floor" "$d" "no line for swift-asn1"
d=$(tree); remove "$d" security/dependency-floors.txt
expect fail "no floors file" "$d" "missing: security/dependency-floors.txt"
d=$(tree); change "$d" Package.swift 's/\n        \.package\(url: "https:\/\/github\.com\/apple\/swift-asn1[^\n]*//'
expect pass "a pinned package that Package.swift doesn't declare" "$d"
d=$(tree); change "$d" Package.swift 's/swift-asn1\.git/swift-other.git/'; echo 'swift-other 1.0.0' >>"$d/security/dependency-floors.txt"
expect fail "a declared package without a pin" "$d" "no pin for swift-other"
d=$(tree); change "$d" Package.swift 's/\n        \.package\(url[^\n]*//g'
expect fail "no dependency declared by its address" "$d" "declares no dependency"

# 3. THIRD_PARTY.md.
d=$(tree); change "$d" THIRD_PARTY.md 's/1\.7\.4 \(tested\)/1.7.3 (tested)/'
expect fail "THIRD_PARTY.md names another version" "$d" "doesn't list swift-asn1 at 1.7.4"
d=$(tree); change "$d" THIRD_PARTY.md 's/\| swift-crypto[^\n]*\n//'
expect fail "THIRD_PARTY.md lacks a pinned package" "$d" "doesn't list swift-crypto at 5.4.0"
d=$(tree); change "$d" THIRD_PARTY.md 's/5\.4\.0 \(tested\)/5.4.01/'
expect fail "a longer version isn't the tested one" "$d" "doesn't list swift-crypto at 5.4.0"

# 4. The quick start.
d=$(tree); change "$d" "$guide" 's/camera = 1/camera = 2/'
expect fail "the guide's code differs" "$d" "quick start differs"
d=$(tree); change "$d" "$quick_start" 's/camera = 1/camera = 2/'
expect fail "the compiled copy differs" "$d" "quick start differs"
d=$(tree); change "$d" "$guide" 's/```swift\n/```swift\n\n/'
expect fail "the guide adds a blank line" "$d" "quick start differs"
d=$(tree); change "$d" "$guide" 's/```swift/```/'
expect fail "the guide's block isn't marked as Swift" "$d" "quick start differs"
d=$(tree); change "$d" "$guide" 's/## Quick start\n//'
expect fail "the guide has no quick start section" "$d" "BUILDING-YOUR-OWN-CAMERA.md has no"
d=$(tree); change "$d" "$quick_start" 's/\/\/ quick-start:begin\n//'
expect fail "the compiled copy has no start marker" "$d" "QuickStart.swift has no"
d=$(tree); remove "$d" "$quick_start"
expect fail "no compiled copy" "$d" "missing: $quick_start"

# 5. .spi.yml.
d=$(tree); change "$d" .spi.yml 's/, NopeSigning//'
expect fail ".spi.yml leaves a product out" "$d" "aren't Package.swift's library products"
d=$(tree); change "$d" .spi.yml 's/NopeSigning/NopeSigning, NopeOther/'
expect fail ".spi.yml names a target that is no product" "$d" "aren't Package.swift's library products"
d=$(tree); change "$d" .spi.yml 's/\[NopeCore, NopeSigning\]/[NopeSigning, NopeCore]/'
expect pass ".spi.yml lists the products in another order" "$d"
d=$(tree); change "$d" .spi.yml 's/ *documentation_targets[^\n]*\n//'
expect fail ".spi.yml has no documentation targets" "$d" "aren't Package.swift's library products"
d=$(tree); printf '# %01500d\n' 0 >>"$d/.spi.yml"
expect fail ".spi.yml is over 1,500 bytes" "$d" "larger than 1,500 bytes"
d=$(tree); remove "$d" .spi.yml
expect fail "no .spi.yml" "$d" "missing: .spi.yml"

# 6. The upgrade guide.
d=$(tree); change "$d" Config/Base.xcconfig 's/1\.3\.0/1.2.0/'; remove "$d" docs/UPGRADING.md
expect pass "1.2 needs no section" "$d"
d=$(tree); change "$d" Config/Base.xcconfig 's/1\.3\.0/1.3.2/'
expect pass "a patch version uses its minor version's section" "$d"
d=$(tree); change "$d" Config/Base.xcconfig 's/1\.3\.0/1.4.0/'
expect fail "a new minor version without a section" "$d" "no section '## … to 1.4'"
d=$(tree); change "$d" Config/Base.xcconfig 's/1\.3\.0/2.0.0/'; change "$d" docs/UPGRADING.md 's/## 1\.2 to 1\.3/## 1.3 to 2.0\n\nText.\n\n## 1.2 to 1.3/'
expect pass "a new major version with its section" "$d"
d=$(tree); change "$d" docs/UPGRADING.md 's/## 1\.2 to 1\.3/## 1.2 to 1.30/'
expect fail "a section for another version" "$d" "no section '## … to 1.3'"
d=$(tree); remove "$d" docs/UPGRADING.md
expect fail "no upgrade guide" "$d" "missing: docs/UPGRADING.md"
d=$(tree); echo 'OTHER = 1' >"$d/Config/Base.xcconfig"
expect fail "no version in Config/Base.xcconfig" "$d" "no MARKETING_VERSION"

# 7. The guide's samples.
d=$(tree); change "$d" "$guide" 's/    default: other\(\)\n//'
expect fail "a sample leaves a line out of the middle" "$d" "$guide:16: this sample isn't copied"
d=$(tree); change "$d" "$guide" 's/let last = 2/let last = 3/'
expect fail "the part after a '// …' line differs" "$d" "this sample isn't copied"
d=$(tree); change "$d" "$guide" 's/\/\/ …\n//'
expect fail "lines are left out without a '// …' line" "$d" "this sample isn't copied"
d=$(tree); change "$d" "$docc/BuildingYourOwnCamera.md" 's/let last = 2/let last = 3/'
expect fail "the short form's sample differs" "$d" "$docc/BuildingYourOwnCamera.md:4: this sample isn't copied"
d=$(tree); change "$d" "$example" 's/default: other/default: another/'
expect fail "the example changed and the guide didn't" "$d" "this sample isn't copied"
d=$(tree); mkdir -p "$d/Examples/DerivedData/x"; mv "$d/$example" "$d/Examples/DerivedData/x/"
expect fail "a build folder's Swift file doesn't count" "$d" "this sample isn't copied"
d=$(tree); printf '\n```sh\nls\n```\n' >>"$d/$guide"
expect pass "a block that isn't Swift is not compared" "$d"
d=$(tree); remove "$d" "$docc/BuildingYourOwnCamera.md"
expect fail "no short form" "$d" "missing: $docc/BuildingYourOwnCamera.md"

# 8. PACKAGE.md's list of the stable tier.
d=$(tree); change "$d" docs/PACKAGE.md 's/\(2\): `Lens`, /(1): /'
expect fail "the list lacks a declaration" "$d" "stable tier of NopeCore: missing ['Lens']"
d=$(tree); change "$d" docs/PACKAGE.md 's/`Signer`/`Signer`, `Gone`/'
expect fail "the list names a declaration that isn't stable" "$d" "stable tier of NopeSigning: missing [], not stable ['Gone']"
d=$(tree); change "$d" docs/PACKAGE.md 's/NopeCore\*\* \(2\)/NopeCore** (3)/'
expect fail "a wrong count" "$d" "says NopeCore has 3"
d=$(tree); change "$d" docs/PACKAGE.md 's/- \*\*NopeSigning[^\n]*\n//'
expect fail "the list lacks a module" "$d" "stable tier of NopeSigning: missing ['Signer']"
d=$(tree); change "$d" docs/PACKAGE.md 's/### The stable tier/### A tier/'
expect fail "no list" "$d" "stable tier of NopeCore: missing"
d=$(tree); remove "$d" scripts/package-api-baseline.txt
expect fail "no baseline" "$d" "missing: scripts/package-api-baseline.txt"

# Usage.
if "$check" /nonexistent-folder >/dev/null 2>&1; then
  echo "FAIL a missing folder"; failures=$((failures + 1))
else echo "ok   a missing folder"; fi

if (( failures )); then echo "$failures test(s) failed"; exit 1; fi
echo "all tests passed"
