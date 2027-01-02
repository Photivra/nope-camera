#!/usr/bin/env bash
# Tests for scripts/coverage_gate.py: each case feeds a small llvm-cov summary and checks pass or fail.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
gate="$here/scripts/coverage_gate.py"
failures=0

expect() { # expect pass|fail "name" file lines-covered lines-total regions-covered regions-total [roots...]
  local want=$1 name=$2 file=$3 d got roots=(NopeCore NopeCapture NopeSigning)
  [[ $# -gt 7 ]] && roots=("${@:8}")
  d=$(mktemp -d); mkdir -p "$d/scripts" "$d/Sources/NopeCore"
  cp "$here/scripts/coverage-exclusions.txt" "$d/scripts/"
  mkdir -p "$d/Sources/NopeCapture" "$d/Sources/NopeSigning"
  # Every listed exclusion must exist, so create each one.
  grep -vE '^\s*(#|$)' "$here/scripts/coverage-exclusions.txt" | while IFS= read -r excluded; do mkdir -p "$d/$(dirname "$excluded")"; touch "$d/$excluded"; done
  mkdir -p "$d/$(dirname "$file")"; touch "$d/$file"
  json=$(printf '{"data":[{"files":[{"filename":"%s","summary":{"lines":{"covered":%s,"count":%s},"regions":{"covered":%s,"count":%s},"branches":{"covered":0,"count":0}}}]}]}' \
    "$d/$file" "$4" "$5" "$6" "$7")
  if python3 -I "$gate" "$d" "${roots[@]}" <<<"$json" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}

expect pass "fully covered file" Sources/NopeCore/A.swift 10 10 4 4
expect fail "uncovered line" Sources/NopeCore/A.swift 9 10 4 4
expect fail "uncovered branch arm" Sources/NopeCore/A.swift 10 10 3 4
expect pass "excluded hardware adapter" Sources/NopeCapture/SystemCameraAuthorization.swift 0 8 0 3
expect pass "the app's interface is not gated" App/NopeUI/V.swift 0 10 0 4 NopeCore App/NopeUI/Logic
expect pass "the app's logic fully covered" App/NopeUI/Logic/L.swift 10 10 4 4 App/NopeUI/Logic
expect fail "the app's logic below 100%" App/NopeUI/Logic/L.swift 9 10 4 4 App/NopeUI/Logic
expect pass "a view beside the logic does not count" App/NopeUI/V.swift 0 10 0 4 App/NopeUI/Logic
expect pass "the app's configuration fully covered" App/NopeUI/Configs/C.swift 10 10 4 4 App/NopeUI/Logic App/NopeUI/Configs
expect fail "the app's configuration below 100%" App/NopeUI/Configs/C.swift 10 10 3 4 App/NopeUI/Logic App/NopeUI/Configs

# A file the report leaves out passes only when it holds declarations only.
missing_case() { # missing_case pass|fail "name" <Swift source>
  local want=$1 name=$2 d got json
  d=$(mktemp -d); mkdir -p "$d/scripts" "$d/Sources/NopeCore"; : >"$d/scripts/coverage-exclusions.txt"
  touch "$d/Sources/NopeCore/Measured.swift"; printf '%s\n' "$3" >"$d/Sources/NopeCore/Missing.swift"
  json=$(printf '{"data":[{"files":[{"filename":"%s","summary":{"lines":{"covered":1,"count":1},"regions":{"covered":1,"count":1},"branches":{"covered":0,"count":0}}}]}]}' \
    "$d/Sources/NopeCore/Measured.swift")
  if python3 -I "$gate" "$d" NopeCore <<<"$json" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}
missing_case fail "an unreported file with a function" 'func one() -> Int { 1 }'
missing_case fail "an unreported file with a generic function over several lines" 'public func one<Value>(
    _ value: Value
) -> Int where Value: Sendable {
    1
}'
missing_case fail "an unreported file with a failable initializer" 'struct A { init?(_ value: Int) { return nil } }'
missing_case fail "an unreported file with a computed property" 'extension Int { var two: Int { 2 } }'
missing_case fail "an unreported file with a protocol and its default" 'protocol A { func one() -> Int }
extension A { func one() -> Int { 1 } }'
missing_case pass "an unreported protocol" '/// `func one() { }` in a comment.
public protocol A: Sendable {
    var two: Int { get }
    func one() -> Int
    init(_ value: Int)
}'
missing_case pass "an unreported enumeration of cases" 'enum A: String { case one = "func one() { }", two }'
missing_case pass "an unreported struct of stored values" 'struct A { let one: Int; var two: String }'

# A gated root that holds a Swift file the report doesn't name fails: a wrong path reads nothing.
d=$(mktemp -d); mkdir -p "$d/scripts" "$d/App/NopeUI/Logic"; : >"$d/scripts/coverage-exclusions.txt"; touch "$d/App/NopeUI/Logic/L.swift"
if python3 -I "$gate" "$d" App/NopeUI/Logic <<<'{"data":[{"files":[]}]}' >/dev/null 2>&1; then
  echo "FAIL a gated root with no reported file (expected fail, got pass)"; failures=$((failures + 1))
else echo "ok   a gated root with no reported file"; fi
rm -rf "$d"

# check-coverage.sh needs --app while App/NopeUI/Logic or App/NopeUI/Configs holds a Swift file,
# and not otherwise.
app_case() { # app_case pass|fail "name" folder-with-a-Swift-file|no
  local want=$1 name=$2 d got
  d=$(mktemp -d); mkdir -p "$d/scripts" "$d/derived/Build/ProfileData"
  cp "$here/scripts/check-coverage.sh" "$d/scripts/"
  if [[ $3 != no ]]; then mkdir -p "$d/App/NopeUI/$3"; touch "$d/App/NopeUI/$3/L.swift"; fi
  # Without a profile the package part stops with "no Coverage.profdata": the --app rule comes first.
  out=$(bash "$d/scripts/check-coverage.sh" "$d/derived" 2>&1 || true)
  if [[ $out == *"pass the app's unit-test derived data with --app"* ]]; then got=fail; else got=pass; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}
app_case fail "no --app while the app has gated logic" Logic
app_case fail "no --app while the app has a gated configuration" Configs
app_case pass "no --app while the app has no gated logic" no

# With the profiles of two runs, the newest is read, whichever the file system lists first.
for newest in A B; do
  d=$(mktemp -d); mkdir -p "$d/scripts" "$d/bin" "$d/derived/Build/ProfileData/A" "$d/derived/Build/ProfileData/B" "$d/derived/Build/Products"
  cp "$here/scripts/check-coverage.sh" "$here/scripts/coverage_gate.py" "$d/scripts/"
  for m in NopeCore NopeCapture NopeDevelop NopeSigning NopeWatchLink; do touch "$d/derived/Build/Products/$m.o"; done
  touch -t 202601010000 "$d/derived/Build/ProfileData/"{A,B}/Coverage.profdata
  touch -t 202601020000 "$d/derived/Build/ProfileData/$newest/Coverage.profdata"
  # xcrun is replaced by one that notes the profile it is given.
  printf '#!/bin/sh\nfor a in "$@"; do case "$a" in *Coverage.profdata) echo "$a" >"%s/read";; esac; done\n' "$d" >"$d/bin/xcrun"
  chmod +x "$d/bin/xcrun"
  PATH="$d/bin:$PATH" bash "$d/scripts/check-coverage.sh" "$d/derived" >/dev/null 2>&1 || true
  if [[ $(cat "$d/read" 2>/dev/null) == "$d/derived/Build/ProfileData/$newest/Coverage.profdata" ]]; then echo "ok   the newest profile is read ($newest)"
  else echo "FAIL the newest profile is read ($newest)"; failures=$((failures + 1)); fi
  rm -rf "$d"
done

if [[ $failures -ne 0 ]]; then echo "$failures case(s) failed"; exit 1; fi
echo "all coverage gate tests passed"
