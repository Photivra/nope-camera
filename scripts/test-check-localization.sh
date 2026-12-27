#!/usr/bin/env bash
# Tests for scripts/check-localization.sh: each case writes one catalog and checks pass or fail.
# The translator comment check, scripts/catalog_comments.py, has its own unit tests.
set -euo pipefail

check="$(cd "$(dirname "$0")" && pwd)/check-localization.sh"
failures=0

python3 "$(dirname "$check")/test_catalog_comments.py"

# catalog "<comment>" "<english value>" "<state>" [extra-locale]
# An empty English value leaves the entry without one: the key is the English text.
# A value starting with "set:" is an App Shortcuts string set, its phrases separated by "|".
# A value starting with "plural:" is a set of plural cases, "one=...|other=...".
# An extra locale gets a copy of the English value, as a translation that must not be there.
catalog() {
  python3 -I -c '
import json, sys
comment, value, state, extra = sys.argv[1:5]
def localization(value):
    if value.startswith("set:"):  # an App Shortcuts string set: phrases separated by "|"
        return {"stringSet": {"state": state, "values": [v for v in value[4:].split("|")]}}
    if value.startswith("plural:"):  # plural cases: "one=...|other=..."
        cases = dict(case.split("=", 1) for case in value[7:].split("|"))
        return {"variations": {"plural": {form: {"stringUnit": {"state": state, "value": text}}
                                          for form, text in cases.items()}}}
    return {"stringUnit": {"state": state, "value": value}}
loc = {}
if value:
    loc["en"] = localization(value)
if extra:
    loc[extra] = localization(value or "Text")
entry = {"comment": comment}
if loc:
    entry["localizations"] = loc
print(json.dumps({"sourceLanguage": "en", "version": "1.0", "strings": {"key": entry}}))
' "$@"
}

expect() { # expect pass|fail "name" comment english state [extra-locale]
  local want=$1 name=$2 d got; shift 2
  d=$(mktemp -d); catalog "$1" "$2" "$3" "${4:-}" >"$d/Localizable.xcstrings"
  if "$check" "$d" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}

expect pass "key is the English text" "Button title." "" translated
expect pass "English value that differs from the key" "Button title." "Allow" translated
expect pass "English value needing review" "Button title." "Allow" needs_review
expect fail "missing translator comment" "" "Allow" translated
expect fail "missing translator comment, key only" "" "" translated
expect fail "a language that does not ship" "Button title." "Allow" translated es
expect fail "a language that does not ship, key only" "Button title." "" translated de
expect fail "new, unreviewed state" "Button title." "Allow" new
expect fail "blank English value" "Button title." " " translated
expect pass "phrase set" "Siri phrase." "set:Take a photo|Take a picture" translated
expect fail "phrase set with an empty phrase" "Siri phrase." "set:Take a photo|" translated
expect fail "phrase set with no phrases" "Siri phrase." "set:" translated
expect fail "phrase set, new state" "Siri phrase." "set:Take a photo" new
expect pass "plural cases" "Count." "plural:one=%lld Photo|other=%lld Photos" translated
expect fail "plural case with an empty value" "Count." "plural:one=%lld Photo|other=" translated
expect fail "plural cases, new state" "Count." "plural:one=%lld Photo|other=%lld Photos" new

# The app's name in the interface's catalogs (issue #183) and in App/Shared (issue #227):
# name_case pass|fail "name" "<key>" [value] [dir]
# A value starting with "device:" is an iPhone variant (the other devices keep the key); one
# starting with "subst:" is "<value>|<plural case>", the case a substitution named "photos".
name_case() {
  local want=$1 name=$2 key=$3 value=${4:-} dir=${5:-App/NopeUIResources} d got
  d=$(mktemp -d); mkdir -p "$d/$dir"
  python3 -I -c '
import json, sys
key, value = sys.argv[1:3]
entry = {"comment": "Text."}
if value.startswith("device:"):
    entry["localizations"] = {"en": {"variations": {"device": {
        "iphone": {"stringUnit": {"state": "translated", "value": value[7:]}},
        "other": {"stringUnit": {"state": "translated", "value": key}}}}}}
elif value.startswith("subst:"):
    text, case = value[6:].split("|", 1)
    entry["localizations"] = {"en": {
        "stringUnit": {"state": "translated", "value": text},
        "substitutions": {"photos": {"argNum": 1, "formatSpecifier": "lld", "variations": {"plural": {
            "other": {"stringUnit": {"state": "translated", "value": case}}}}}}}}
elif value:
    entry["localizations"] = {"en": {"stringUnit": {"state": "translated", "value": value}}}
print(json.dumps({"sourceLanguage": "en", "version": "1.0", "strings": {key: entry}}))
' "$key" "$value" >"$d/$dir/Honesty.xcstrings"
  if "$check" "$d" >/dev/null 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; failures=$((failures + 1)); fi
  rm -rf "$d"
}

name_case pass "the full name" "Photivra Nope Camera never connects to the internet."
name_case fail "nope. in a sentence" "nope. never connects to the internet."
name_case fail "nope.'s in a sentence" "Turn it on in nope.'s settings."
name_case fail "nope. in an English value" "Key" "Keep nope. open."
name_case fail "nope. in a device variant" "This device has no camera." "device:This iPhone has no camera that nope. can use."
name_case pass "a quoted Siri phrase" "“Take a photo with nope.” works after you turn on Assistant Access."
name_case fail "a quoted Siri phrase and nope. outside it" "“Take a photo with nope.” works. nope. then asks."
name_case pass "the site's address" "Read the same topics at nope.photivra.com/help."
name_case pass "the name under the icon, allowed" "To take photos, turn on camera access for nope. in the Settings app."
# The guide is Quick Start (issue #237): its former title is no longer an allowed key.
name_case fail "the guide's former title" "How to Use nope."
name_case fail "the guide card's former title" "Guide card: How to use nope." "How to use nope."
name_case pass "the guide's title" "Quick Start"
name_case pass "another word ending in nope" "Synope. Text."
name_case fail "nope. in a substitution's case" "Key %lld" "subst:Paused: %#@photos@.|%arg photos for nope. to save"
name_case pass "outside the name rule's catalogs" "nope. is already taking a photo." "" "App/NopeWatch"

# App/Shared (issue #227; design release-1.1-final, section 10): the code looks its keys up, so
# the rule reads the English text a person sees, with the control's name as its allowed string.
name_case fail "App/Shared: nope. in a sentence" "nope. is already taking a photo." "" "App/Shared"
name_case pass "App/Shared: the full name" "Photivra Nope Camera is already taking a photo." "" "App/Shared"
name_case pass "App/Shared: a key kept for the code, the full name in its value" "nope. is busy. The lens didn't change." "Photivra Nope Camera is busy. The lens didn't change." "App/Shared"
name_case pass "App/Shared: a key kept for the code, the app in its value" "Saving paused. Open nope. to finish." "Saving paused. Open the app to finish." "App/Shared"
name_case fail "App/Shared: nope. in the English value" "Busy." "nope. is busy." "App/Shared"
name_case fail "App/Shared: nope. in a device variant" "This device has no camera." "device:This iPhone has no camera nope. can use." "App/Shared"
name_case fail "App/Shared: a device variant over a key that says nope." "This device has no camera nope. can use." "device:This iPhone has no camera Photivra Nope Camera can use." "App/Shared"
name_case pass "App/Shared: a substitution with the app" "Paused: %lld photos. Open nope. to continue." "subst:Paused: %#@photos@. Open the app to continue.|%arg photos taken" "App/Shared"
name_case fail "App/Shared: nope. in a substitution's value" "Paused: %lld photos." "subst:Paused: %#@photos@. Open nope. to continue.|%arg photos taken" "App/Shared"
name_case pass "App/Shared: the control's name, allowed" "Open nope." "" "App/Shared"
name_case fail "the control's name, allowed only in App/Shared" "Open nope." ""
name_case pass "App/Shared: a quoted Siri phrase" "Say “Take a photo with nope.” to Siri." "" "App/Shared"
name_case fail "App/Shared: a name allowed only in the interface's catalogs" "Reason: nope. isn't allowed to add photos." "" "App/Shared"

# check-localization.sh runs the translator comment check too.
d=$(mktemp -d); mkdir -p "$d/App/NopeUI" "$d/App/NopeUIResources"
echo 'Text("Off", comment: "A state.")' >"$d/App/NopeUI/A.swift"
echo '{"strings": {"Off": {"comment": "Another state."}}}' >"$d/App/NopeUIResources/Localizable.xcstrings"
if "$check" "$d" >/dev/null 2>&1; then echo "FAIL the code's comment differs from the catalog's"; failures=$((failures + 1)); else echo "ok   the code's comment differs from the catalog's"; fi
echo '{"strings": {"Off": {"comment": "A state."}}}' >"$d/App/NopeUIResources/Localizable.xcstrings"
if "$check" "$d" >/dev/null 2>&1; then echo "ok   the code's comment is the catalog's"; else echo "FAIL the code's comment is the catalog's"; failures=$((failures + 1)); fi
rm -rf "$d"

if [[ $failures -ne 0 ]]; then echo "$failures case(s) failed"; exit 1; fi
echo "all localization check tests passed"
