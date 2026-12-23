#!/usr/bin/env bash
# Tests for scripts/check-honesty-review.sh (issue #404): small String Catalogs, a passing and a
# failing case for each rule.
set -euo pipefail

check="$(cd "$(dirname "$0")" && pwd)/check-honesty-review.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
unset GITHUB_BASE_REF GITHUB_HEAD_REF NOPE_RELEASE_CHECK

# tree <honesty comment> [<other table's comment>]: a repository with one string in each table.
tree() {
  rm -rf "${work:?}/repo"; mkdir -p "$work/repo/App/NopeUIResources"
  python3 -I - "$work/repo/App/NopeUIResources" "$1" "${2:-A button.}" <<'PY'
import json, pathlib, sys
folder = pathlib.Path(sys.argv[1])
for name, key, comment in (("Honesty", "Claim", sys.argv[2]), ("Localizable", "Label", sys.argv[3])):
    strings = {key: {"comment": comment}, "No comment": {}}
    (folder / f"{name}.xcstrings").write_text(json.dumps({"sourceLanguage": "en", "strings": strings, "version": "1.0"}))
PY
}
expect() { # expect pass|fail <name> <text in the output> [VAR=value…]
  local want=$1 name=$2 text=$3 got out
  shift 3
  if out=$(env "$@" "$check" --root "$work/repo" 2>&1); then got=pass; else got=fail; fi
  if [[ $got == "$want" && $out == *"$text"* ]]; then echo "ok   $name"
  else echo "FAIL $name (expected $want with \"$text\", got $got)"; echo "     $out"; failures=$((failures + 1)); fi
}
release=(GITHUB_BASE_REF=main GITHUB_HEAD_REF=int-1.3.0)

tree "A claim. Draft for the Honesty review."
expect pass "a draft outside a release" "1 string(s) wait for the maintainer's review, 1 of them in Honesty.xcstrings"
for branch in int-1.3.0 release-1.3.0 release/1.3.0; do
  expect fail "a draft in the release from $branch" "1 string(s) in Honesty.xcstrings still wait" GITHUB_BASE_REF=main GITHUB_HEAD_REF="$branch"
done
expect fail "a draft in a check asked for before the release" "still wait" NOPE_RELEASE_CHECK=1
expect pass "a draft in another pull request to main" "1 string(s) wait" GITHUB_BASE_REF=main GITHUB_HEAD_REF=fix-int-1
expect pass "a draft in a pull request to the release branch" "1 string(s) wait" GITHUB_BASE_REF=int-1.3.0 GITHUB_HEAD_REF=release-notes
list=$("$check" --list --root "$work/repo")
if [[ $list == "App/NopeUIResources/Honesty.xcstrings: 'Claim'" ]]; then echo "ok   --list names the string"; else
  echo "FAIL --list names the string: $list"; failures=$((failures + 1)); fi

tree "A claim. Approved by the maintainer, 2026-12-21."
expect pass "an approved string in a release" "0 string(s) wait" "${release[@]}"
tree "A claim. Draft wording. Approved by the maintainer, 2026-12-21."
expect fail "a string marked draft and approved" "'Claim' is marked draft and approved"
tree "A claim. Approved by the maintainer."
expect fail "an approval without a date" "'Claim' is approved without a date"
tree "A claim." "A label. Draft wording for the Honesty review."
expect pass "a draft in another table doesn't stop a release" "1 string(s) wait for the maintainer's review, 0 of them" "${release[@]}"
rm "$work/repo/App/NopeUIResources/"*.xcstrings
expect fail "no catalogs" "no String Catalog found"
status=0; "$check" --other >/dev/null 2>&1 || status=$?
if [[ $status -eq 2 ]]; then echo "ok   a wrong command line is refused"; else echo "FAIL a wrong command line is refused"; failures=$((failures + 1)); fi

if [[ $failures -ne 0 ]]; then echo "$failures Honesty review test(s) failed"; exit 1; fi
echo "all Honesty review check tests passed"
