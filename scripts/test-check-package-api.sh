#!/usr/bin/env bash
# Tests for scripts/check-package-api.sh (issue #202): each case builds a small tree with an API
# export in docs/api/ and a Package.swift, records a baseline from a first export, changes the
# export, and checks pass or fail.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-package-api.sh"
failures=0

# entry <name> <access> <declaration> [conformances]: one docs/api entry, as docs_tool.py writes it.
entry() {
  printf '## `%s`\n\n%s, declared in `Sources/NopeCore/A.swift`\n\n' "$1" "$2"
  [[ -n ${4:-} ]] && printf 'Conforms to: %s.\n\n' "$4"
  printf '```swift\n%s\n```\n\nWhat it does.\n\nStability: stable since 1.2.\n\n' "$3"
}

# The export every case starts from.
base_export() {
  printf '# NopeCore API\n\nGenerated.\n\n'
  entry Probe public 'struct Probe' '`Equatable`, `Sendable`'
  entry 'Probe/finish()' public 'func finish()'
  entry 'Probe/measure(_:)' public 'func measure(_ seconds: Double) -> Double'
  entry Helper 'public (SPI, not promised)' 'enum Helper'
  entry 'Helper/run()' 'public (SPI, not promised)' 'static func run()'
  entry Inner internal 'struct Inner'
}

manifest='let package = Package(
    name: "NopeKit",
    platforms: [.iOS(.v26), .watchOS(.v26)],
    products: [
        .library(name: "NopeCore", targets: ["NopeCore"]),
    ]
)'

# tree: a new tree with the base export, the manifest and a recorded baseline.
tree() {
  local d; d=$(mktemp -d)
  mkdir -p "$d/docs/api"
  base_export >"$d/docs/api/NopeCore.md"
  printf '%s\n' "$manifest" >"$d/Package.swift"
  "$check" --write "$d" >/dev/null
  echo "$d"
}

expect() { # expect pass|fail "name" dir
  local want=$1 name=$2 dir=$3 got
  if "$check" "$dir" >"$dir.out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else
    echo "FAIL $name (expected $want, got $got)"; sed 's/^/     /' "$dir.out"; failures=$((failures + 1)); fi
  rm -rf "$dir" "$dir.out"
}

# change <dir> <perl expression>: edits the export in place.
change() { perl -0pi -e "$2" "$1/docs/api/NopeCore.md"; }

d=$(tree); expect pass "the export matches its baseline" "$d"

d=$(tree); change "$d" 's/## `Probe\/finish\(\)`.*?(?=## `Probe\/measure)//s'
expect fail "a removed stable function" "$d"

d=$(tree); change "$d" 's/-> Double/-> Float/'
expect fail "a changed stable declaration" "$d"

d=$(tree); change "$d" 's/`Equatable`, //'
expect fail "a removed conformance of a stable type" "$d"

d=$(tree); printf '%s' "$(entry 'Probe/reset()' public 'func reset()')" >>"$d/docs/api/NopeCore.md"
expect fail "an added stable function, until the baseline is recorded" "$d"

d=$(tree); change "$d" 's/## `Probe\/finish\(\)`\n\npublic,/## `Probe\/finish()`\n\npublic (SPI, not promised),/'
expect fail "a stable function moved to the not-promised tier" "$d"

d=$(tree); change "$d" 's/## `Helper\/run\(\)`.*?(?=## `Inner)//s'
expect pass "a removed not-promised function" "$d"

d=$(tree); change "$d" 's/enum Helper/struct Helper/'
expect pass "a changed not-promised declaration" "$d"

d=$(tree); change "$d" 's/struct Inner/enum Inner/'
expect pass "a changed internal declaration" "$d"

d=$(tree); change "$d" 's/What it does\./What it does, said another way./g'
expect pass "a changed doc comment" "$d"

d=$(tree); perl -0pi -e 's/\.v26\), \.watchOS/.v27), .watchOS/' "$d/Package.swift"
expect fail "a raised minimum platform" "$d"

d=$(tree); perl -0pi -e 's/        \.library\(name: "NopeCore", targets: \["NopeCore"\]\),\n//' "$d/Package.swift"
expect fail "a removed product" "$d"

d=$(tree); rm "$d/scripts/package-api-baseline.txt"
expect fail "no baseline" "$d"

d=$(tree); rm "$d/docs/api/NopeCore.md"
expect fail "no API export" "$d"

d=$(tree); printf '%s' "$(entry 'Probe/reset()' public 'func reset()')" >>"$d/docs/api/NopeCore.md"
"$check" --write "$d" >/dev/null
expect pass "an added stable function, once the baseline is recorded" "$d"

if [[ $failures -ne 0 ]]; then echo "$failures case(s) failed"; exit 1; fi
echo "all package API check tests passed"
