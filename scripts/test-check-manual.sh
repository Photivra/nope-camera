#!/usr/bin/env bash
# Tests for scripts/check-manual.sh and scripts/build-manual.py (docs/design/manual-1.1.md, 8.6,
# step 6): a small fixture manual that passes, and, for each rule, a copy with one change that
# must fail with that rule's message. Each case runs in its own temporary copy.
set -euo pipefail

scripts="$(cd "$(dirname "$0")" && pwd)"
check="$scripts/check-manual.sh"
build="$scripts/build-manual.py"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
base="$work/base"
failures=0
count=0

# The fixture: three topics (a task, a reference, a topic behind a pending gate), the catalogs,
# settings, claims and tests they name, one captured picture, and the app's file built from it.
python3 -I - "$base" <<'PY'
import hashlib, json, os, sys
root = sys.argv[1]
def write(path, text):
    full = os.path.join(root, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "wb" if isinstance(text, bytes) else "w") as handle:
        handle.write(text)
def catalog(strings):
    out = {}
    for key, value in strings.items():
        entry = {"comment": "Fixture."}
        if isinstance(value, dict):
            entry["localizations"] = {"en": value}
        elif value is not None:
            entry["localizations"] = {"en": {"stringUnit": {"state": "translated", "value": value}}}
        out[key] = entry
    return json.dumps({"sourceLanguage": "en", "version": "1.0", "strings": out})
write("App/NopeUIResources/Localizable.xcstrings", catalog({
    "Formats": None, "Location": None, "Done": None, "Fixture: Standard": "Standard",
    "%lld photos": {"variations": {"plural": {"one": {"stringUnit": {"state": "translated", "value": "%lld photo"}}}}},
    "Photo %@": None}))
write("App/NopeUIResources/Honesty.xcstrings", catalog({"Nothing in the file can track you.": None}))
write("App/Shared/Localizable.xcstrings", catalog({"Formats": "Formats"}))
write("App/Shared/Honesty.xcstrings", catalog({}))
write("App/NopeApp/AppShortcuts.xcstrings", catalog({"Take a photo": None}))
write("App/NopeWatch/Localizable.xcstrings", catalog({"Take Photo": None}))
write("App/NopeUI/SettingsSearch.swift", '''enum SettingsID: String {
    case formats = "settings.formats"
    case fastShutter = "settings.fastShutter"
}
struct CameraPointer {
    static let other = CameraPointer(id: "other")
    static let all: [CameraPointer] = {
        [CameraPointer(
            id: "selfTimer", place: .aboveShutter)]
    }()
}
enum SettingsSearch {
    struct Availability: Equatable {
        var offersPinch = false
    }
}
''')
write("App/NopeUI/QuickControls.swift", 'static func grid() -> QuickControlItem {\n    QuickControlItem(\n        id: "grid", title: Text("Grid"))\n}\n')
write("App/NopeUI/OverlaySettingsView.swift", 'return QuickControlItem(\n    id: "level", title: Text("Level"))\nreturn StatePill(id: "pill", label: Text("Pill"))\n')
write("App/NopeUI/FormatChip.swift", "struct FormatDetailsSheet: View {}\n")
write("App/NopeUI/LensRow.swift", 'Text(verbatim: "Q")\n')
write("App/NopeUI/ManualToolsSheet.swift", '.accessibilityIdentifier("manualTools.metering")\n')
write("App/NopeAppUnitTests/ManualCoverageTests.swift", 'static let awaitingTopics: Set<String> = [\n    // None.\n]\nstatic let awaitingScreens: Set<String> = []\n')
write("App/NopeUI/DriveStrip.swift", "enum DriveWord: CaseIterable {\n    case single\n    case burst\n}\n")
write("App/NopeUI/CameraWarnings.swift", "static let builders: [Builder] = [\n    signing,\n    storage,\n]\n")
write("App/NopeUI/Logic/HelpScreen.swift", 'enum HelpScreen: String {\n    case comparison = "screen.comparison"\n}\n')
write("App/NopeApp/Intents/TakePhotoIntent.swift", "struct TakePhotoIntent: AppIntent {}\n")
write("App/Shared/SeriesActivity.swift", "struct StopSeriesIntent: LiveActivityIntent {}\n")
write("App/NopeWatch/RemoteShutterView.swift", 'Button {}.accessibilityIdentifier("WatchShutter")\n')
write("docs/store/README.md", "| C1 | A claim | Status | Proof | Where |\n")
write("scripts/check-fixture.sh", "#!/usr/bin/env bash\n")
write("scripts/run-fixture.sh", "#!/usr/bin/env bash\n")
write("Config/Base.xcconfig", "MARKETING_VERSION = 1.1.0\n")
write("Tests/NopeCoreTests/AlphaTests.swift", "final class AlphaTests { func testSteps() {} }\n")
write("App/NopeAppUITests/BetaUITests.swift", "final class BetaUITests {}\n")
write("manual/manual.json", json.dumps({"groups": [
    {"id": "start", "title": "Start here", "subtitle": "", "topics": ["alpha"]},
    {"id": "more", "title": "More", "subtitle": "Beta and gamma", "topics": ["beta", "gamma", "delta"]}],
    "removed": {}}, indent=2))
write("manual/gates.json", json.dumps({
    "g": {"state": "pending", "decides": "A research step"},
    "part": {"state": "pending", "decides": "Another research step"}}, indent=2))
write("manual/facts.json", json.dumps({
    "x.default": {"text": "Off", "compare": "A new NopeSettings()'s value"}}, indent=2))
write("manual/shots.json", json.dumps({"devices": {"iphone": "A Simulator"}, "shots": {
    "pic": {"device": "iphone", "state": "The camera", "crop": "The status line", "shows": ["Photo Format"]}}}, indent=2))
write("App/NopeAppUITests/ManualShotsUITests.swift", "extension BetaUITests {\n    func testManualShotPic() {}\n}\n")
write("manual/settings.json", json.dumps({"settings.formats": {"title": "Formats", "place": "Photos"}}, indent=2))
write("manual/released-ids.txt", "# Released identifiers.\nalpha\nalpha#how\n")
png, heic = b"png bytes", b"heic bytes"
write("manual/shots/pic.png", png)
write("App/NopeUIResources/Manual/images/pic.heic", heic)
write("manual/shots/manifest.json", json.dumps({"appVersion": "1.1.0", "shots": {"pic": {
    "png": hashlib.sha256(png).hexdigest(), "heic": hashlib.sha256(heic).hexdigest(),
    "crop": {"x": 0, "y": 120, "width": 1206, "height": 180}}}}))
write("manual/en-US/alpha.md", '''---
id: alpha
title: Alpha task
summary: Do the alpha task in three steps, with one picture, from the camera screen.
kind: task
keywords: alpha, first
index: Alpha = q.grid; First (see); Steps, of alpha > #how
settings: settings.formats
controls: q.grid, watch.shutter
screens: settings.formats, sheet.formatDetails
needs: offersPinch
since: 1.1.0
tests: AlphaTests/testSteps
---

A short opening paragraph that says what the task is for.

## How to do it {#how}

1. Open **{ui:Formats}**, then
   go on.

   ![The top of the camera, with the status line across it.](shot:pic)
   The status line.

2. Tap **{ui:Done}** on **{ui:watch:Take Photo}**.
3. Open [Settings](settings:settings.formats).

> **Good to know.** It is {fact:x.default} at first. See [Beta](topic:beta#more).

::: gate part
- A bullet about {ui:A string that does not exist yet} in a pending part.
:::
''')
write("manual/en-US/beta.md", '''---
id: beta
title: Beta reference
summary: What beta does, where it is, what it changes, and what it leaves as it was.
kind: reference
index: Beta
claims: C1
since: 1.0.0
tests: BetaUITests
---

Nothing is tracked here, says claim C1.

## More {#more}

- **{ui:Fixture: Standard}**. The default. Back to [Alpha](topic:alpha).
- {ui:Nothing in the file can track you.}
''')
write("manual/en-US/gamma.md", '''---
id: gamma
title: Gamma behind a gate
summary: A topic that waits for its research step before it is in the app or on the site.
kind: reference
index: Gamma
settings: settings.notYet
gate: g
since: 1.1.0
tests: GammaTests
---

It uses {ui:A key that is not there yet}.
''')
PY
python3 -I "$build" --root "$base" >/dev/null

# expect pass|fail "name" "message the output must contain, or empty" "shell run in the copy" [check arguments]
expect() {
  local want=$1 name=$2 message=$3 change=$4 d got output; shift 4
  count=$((count + 1))
  d="$work/case$count"
  cp -R "$base" "$d"
  if ! (cd "$d" && eval "$change") >"$work/change.log" 2>&1; then
    echo "FAIL $name (the change did not apply: $(tail -n 1 "$work/change.log"))"; failures=$((failures + 1)); return
  fi
  if output=$("$check" --root "$d" "$@" 2>&1); then got=pass; else got=fail; fi
  if [[ $got != "$want" ]]; then
    echo "FAIL $name (expected $want, got $got)"; printf '       %s\n' "${output//$'\n'/$'\n'       }"; failures=$((failures + 1))
  elif [[ -n $message && $output != *"$message"* ]]; then
    echo "FAIL $name (no \"$message\" in the output)"; printf '       %s\n' "${output//$'\n'/$'\n'       }"; failures=$((failures + 1))
  else
    echo "ok   $name"
  fi
  rm -rf "$d"
}

# sub FILE OLD NEW: replace text that must be there.
sub() {
  python3 -I -c '
import sys
path, old, new = sys.argv[1:4]
text = open(path).read()
if old not in text:
    sys.exit(f"{old!r} is not in {path}")
open(path, "w").write(text.replace(old, new, 1))' "$@"
}
rebuild() { python3 -I "$build" --root . >/dev/null; }
json_set() { # json_set FILE PYTHON-EXPRESSION-ON-d
  python3 -I -c '
import json, sys
path, expression = sys.argv[1:3]
d = json.load(open(path))
exec(expression)
json.dump(d, open(path, "w"), indent=2)' "$@"
}
alpha=manual/en-US/alpha.md
beta=manual/en-US/beta.md
gamma=manual/en-US/gamma.md

# Passing cases.
expect pass "the fixture manual" "2 topic(s) in the output" true
expect pass "a pending topic and a pending part are in no output" "" \
  "grep -q '\"alpha\"' App/NopeUIResources/Manual/en.lproj/manual.json && ! grep -q '\"id\":\"gamma\"\\|pending part' App/NopeUIResources/Manual/en.lproj/manual.json"
expect pass "a shipped gate puts its part in the output" "" \
  "json_set manual/gates.json 'd[\"part\"][\"state\"] = \"shipped\"' && sub $alpha 'A string that does not exist yet' 'Formats' && rebuild && grep -q 'in a pending part' App/NopeUIResources/Manual/en.lproj/manual.json"
expect pass "a link to a topic that is only planned is plain text before the release" "" \
  "sub $beta '[Alpha](topic:alpha)' '[Delta](topic:delta)' && rebuild && ! grep -q '\"topic\":\"delta\"' App/NopeUIResources/Manual/en.lproj/manual.json"
expect pass "the app's file is compact JSON with one topic on each line" "" \
  "python3 -I -c 'import json, sys; d = json.load(open(\"App/NopeUIResources/Manual/en.lproj/manual.json\")); sys.exit(any(\"text\" in t for t in d[\"topics\"]))' && [[ \$(grep -c '^{\"id\":' App/NopeUIResources/Manual/en.lproj/manual.json) == 2 ]]"
expect pass "a group with no topic in the output is left out of the app's file" "" \
  "json_set manual/manual.json 'd[\"groups\"].append({\"id\": \"later\", \"title\": \"Later\", \"topics\": [\"epsilon\"]})' && rebuild && ! grep -q '\"later\"' App/NopeUIResources/Manual/en.lproj/manual.json"
expect pass "a link to a heading in a pending part is plain text" "" \
  "sub $beta \$'- {ui:Nothing in the file can track you.}\\n' \$'- {ui:Nothing in the file can track you.}\\n\\n::: gate part\\n## Later {#later}\\n\\nLater text.\\n:::\\n' && sub $alpha '(topic:beta#more)' '(topic:beta#later)' && rebuild && ! grep -q '\"anchor\":\"later\"' App/NopeUIResources/Manual/en.lproj/manual.json"
expect fail "no app folder: the committed file is missing" "missing: run scripts/build-manual.py" "rm -rf App/NopeUIResources/Manual manual/shots/manifest.json"
expect pass "a removed topic that shipped is listed with its replacement" "" \
  "printf 'old-topic\n' >>manual/released-ids.txt && json_set manual/manual.json 'd[\"removed\"] = {\"old-topic\": \"beta\"}'"
expect pass "load_manual gives the site the removed topics and the settings' places" "" \
  "json_set manual/manual.json 'd[\"removed\"] = {\"old-topic\": \"beta\"}' && python3 -I -c 'import importlib.util, sys; spec = importlib.util.spec_from_file_location(\"m\", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m); documents, report, contexts = m.load_manual(\".\"); c = contexts[\"en-US\"]; sys.exit(not (c.removed == {\"old-topic\": \"beta\"} and c.settings_places[\"settings.formats\"][\"place\"] == \"Photos\" and not report.errors))' $scripts/manual_tool.py"
expect pass "the release check, with every gate decided and every topic and picture there" "(release)" \
  "json_set manual/gates.json 'd[\"g\"][\"state\"] = \"shipped\"; d[\"part\"][\"state\"] = \"shipped\"' && sub $alpha 'A string that does not exist yet' 'Formats' && sub $gamma 'settings: settings.notYet' 'settings: settings.fastShutter' && json_set manual/settings.json 'd[\"settings.fastShutter\"] = {\"title\": \"Fast Shutter\", \"place\": \"Camera\"}' && sub $gamma '{ui:A key that is not there yet}' '{ui:Done}' && sub $gamma 'tests: GammaTests' 'tests: AlphaTests' && json_set manual/manual.json 'd[\"groups\"][1][\"topics\"].remove(\"delta\")' && rebuild" --release

expect pass "--record-released records the identifiers once the release check passes" "" \
  "json_set manual/gates.json 'd[\"g\"][\"state\"] = \"shipped\"; d[\"part\"][\"state\"] = \"shipped\"' && sub $alpha 'A string that does not exist yet' 'Formats' && sub $gamma 'settings: settings.notYet' 'settings: settings.fastShutter' && json_set manual/settings.json 'd[\"settings.fastShutter\"] = {\"title\": \"Fast Shutter\", \"place\": \"Camera\"}' && sub $gamma '{ui:A key that is not there yet}' '{ui:Done}' && sub $gamma 'tests: GammaTests' 'tests: AlphaTests' && json_set manual/manual.json 'd[\"groups\"][1][\"topics\"].remove(\"delta\")' && rebuild && python3 -I $build --root . --record-released >/dev/null && grep -qx 'beta#more' manual/released-ids.txt && grep -qx 'gamma' manual/released-ids.txt && [[ \$(grep -cx 'alpha' manual/released-ids.txt) == 1 ]]" --release
expect pass "--record-released refuses while the release check fails" "" \
  "! python3 -I $build --root . --record-released >record.log && grep -q 'released-ids.txt is unchanged' record.log && ! grep -qx 'beta' manual/released-ids.txt"
expect pass "build-manual.py runs isolated, ignoring PYTHONPATH" "" \
  "mkdir planted && printf 'raise SystemExit(\"planted module loaded\")\\n' >planted/json.py && PYTHONPATH=planted python3 $build --root . >/dev/null"

# The committed file (8.6, step 1).
expect fail "the committed file differs from what manual/ builds" "run scripts/build-manual.py" "sub $beta 'What beta does' 'What beta now does'"
expect fail "the committed file with other line ends" "is not what manual/ builds" "python3 -I -c 'p = \"App/NopeUIResources/Manual/en.lproj/manual.json\"; d = open(p, \"rb\").read(); open(p, \"wb\").write(d.replace(b\"\\n\", b\"\\r\\n\"))'"
expect fail "a stale file of a language that is no longer built" "no folder of manual/ builds it any more" "mkdir -p App/NopeUIResources/Manual/es.lproj && cp App/NopeUIResources/Manual/en.lproj/manual.json App/NopeUIResources/Manual/es.lproj/"
expect fail "the committed file is missing" "missing: run scripts/build-manual.py" "rm App/NopeUIResources/Manual/en.lproj/manual.json"

# The header (8.2).
expect fail "an unknown header key" "unknown header line" "sub $beta 'index: Beta' \$'index: Beta\\ncolor: red'"
expect fail "a required header key is missing" "the header has no tests" "sub $beta \$'tests: BetaUITests\\n' ''"
expect fail "a key given twice" "is given twice" "sub $beta 'index: Beta' \$'index: Beta\\nindex: Other'"
expect fail "the id is not the file's name" "is not the file's name" "sub $beta 'id: beta' 'id: bet'"
expect fail "an unknown kind" "kind is one of" "sub $beta 'kind: reference' 'kind: tutorial'"
expect fail "a summary over 150 characters" "characters; it has 70 to 150" "sub $beta 'what it leaves as it was.' 'what it leaves as it was, and then a great deal more that nobody needs to read in a one-line summary.'"
expect fail "a summary under 70 characters" "the summary has 25 characters; it has 70 to 150" "sub $beta 'summary: What beta does, where it is, what it changes, and what it leaves as it was.' 'summary: What beta does, in short.'"
expect pass "a summary of exactly 70 characters" "" "sub $beta 'summary: What beta does, where it is, what it changes, and what it leaves as it was.' 'summary: What beta does, where it is, and what it changes in each of the shots.' && rebuild"
expect fail "a summary of two sentences" "one sentence" "sub $beta 'what it leaves as it was.' 'what it leaves as it was. Then more.'"
expect fail "a malformed since" "since is a version" "sub $beta 'since: 1.0.0' 'since: soon'"
expect fail "an unknown platform" "unknown platform" "sub $beta 'index: Beta' \$'index: Beta\\nplatforms: phone'"
expect fail "an unknown setting in the header" "unknown setting 'settings.nothing'" "sub $alpha 'settings: settings.formats' 'settings: settings.nothing'"
expect fail "an unknown device capability" "is not a property of SettingsSearch.Availability" "sub $alpha 'needs: offersPinch' 'needs: hasJetpack'"
expect fail "an unknown claim" "unknown claim 'C99'" "sub $beta 'claims: C1' 'claims: C99'"
expect fail "a test file that doesn't exist" "no file GoneTests.swift" "sub $beta 'tests: BetaUITests' 'tests: GoneTests'"
expect fail "a test name that is a file outside a test folder" "no file AppModel.swift in a test folder" "mkdir -p App/NopeApp && touch App/NopeApp/AppModel.swift && sub $beta 'tests: BetaUITests' 'tests: AppModel'"
expect pass "a repository check script as a test" "" "sub $beta 'tests: BetaUITests' 'tests: BetaUITests, scripts/check-fixture.sh'"
expect fail "a check script that doesn't exist" "there is no scripts/check-gone.sh" "sub $beta 'tests: BetaUITests' 'tests: scripts/check-gone.sh'"
expect fail "a script that is not a check" "is a test file name, File/testName or scripts/check-*.sh" "sub $beta 'tests: BetaUITests' 'tests: scripts/run-fixture.sh'"
expect fail "a check that is not a shell script" "is a test file name, File/testName or scripts/check-*.sh" "sub $beta 'tests: BetaUITests' 'tests: scripts/check-fixture.py'"
expect fail "a test method that doesn't exist" "has no func testGone()" "sub $alpha 'AlphaTests/testSteps' 'AlphaTests/testGone'"
expect fail "an empty item in a list" "has an empty item" "sub $alpha 'keywords: alpha, first' 'keywords: alpha, , first'"

# Identifiers and their namespaces.
expect pass "an A to Z entry carries its identifier into the app's file" "" "grep -q '{\"entry\":\"Alpha\",\"topic\":\"alpha\",\"id\":\"q.grid\"}' App/NopeUIResources/Manual/en.lproj/manual.json"
expect fail "an identifier in no namespace" "is in no namespace" "sub $alpha 'controls: q.grid' 'controls: zoom.burst'"
expect pass "a drive mode, a camera control, a Siri action, a warning chip and a Help screen" "" "sub $alpha 'controls: q.grid' 'controls: q.grid, drive.burst, camera.selfTimer, intent.takePhoto, warning.storage' && sub $alpha 'screens: settings.formats' 'screens: settings.formats, screen.comparison' && rebuild"
expect fail "an unknown drive mode" "unknown identifier 'drive.astro'" "sub $alpha 'controls: q.grid' 'controls: drive.astro'"
expect fail "an unknown camera control" "unknown identifier 'camera.zoom'" "sub $alpha 'controls: q.grid' 'controls: camera.zoom'"
expect fail "a camera control that is not a pointer of CameraPointer.all" "unknown identifier 'camera.other'" "sub $alpha 'controls: q.grid' 'controls: camera.other'"
expect fail "an intent that is not an AppIntent" "unknown identifier 'intent.stopSeries'" "sub $alpha 'controls: q.grid' 'controls: intent.stopSeries'"
expect fail "a warning chip that is not a builder" "unknown identifier 'warning.heat'" "sub $alpha 'controls: q.grid' 'controls: warning.heat'"
expect pass "a Manual Tools row" "" "sub $alpha 'controls: q.grid' 'controls: q.grid, manualTools.metering' && rebuild"
expect fail "an unknown Manual Tools row" "unknown identifier 'manualTools.locks'" "sub $alpha 'controls: q.grid' 'controls: manualTools.locks'"
expect fail "a row of the sheet's former name" "is in no namespace" "sub $alpha 'controls: q.grid' 'controls: proTools.metering'"

# Former names (docs/design/release-1.1-final.md, section 16): "Pro Tools" is now "Manual Tools".
expect fail "a former name in a topic" "'Pro Tools' is now 'Manual Tools'" "sub $beta 'The default.' 'The default, in Pro Tools.'"
expect fail "a former name in a topic's title" "'Pro Tools' is now 'Manual Tools'" "sub $beta 'title: Beta reference' 'title: Pro Tools reference'"
expect pass "a former name as a keyword and a (see) entry" "" "sub $beta 'index: Beta' \$'keywords: pro tools\\nindex: Beta; Pro Tools (see)' && rebuild"
expect fail "a former name as an A to Z entry that isn't (see)" "only as a (see) entry" "sub $beta 'index: Beta' 'index: Beta; Pro Tools'"
expect fail "code that shows a former name" "shows 'Pro Tools'" "echo 'Text(\"Pro Tools\", bundle: .module)' >App/NopeUI/Fixture.swift"
expect fail "code that shows a former name as a default value" "shows 'Pro Tools'" "echo 'String(localized: \"key\", defaultValue: \"Open Pro Tools\")' >App/NopeApp/Fixture.swift"
expect pass "a marked input label, a translator's comment and a test may name it" "" "printf '// manual-check: former name\\nText(String(localized: \"key\", defaultValue: \"Pro Tools\"))\\nText(\"Done\", comment: \"Closes Pro Tools.\")\\n' >App/NopeUI/Fixture.swift && echo 'Text(\"Pro Tools\")' >App/NopeAppUITests/OldUITests.swift"
expect pass "a name the code draws, {code:Q}" "" "sub $beta 'The default.' 'The default, in {code:Q}.' && rebuild && grep -q 'in Q\.' App/NopeUIResources/Manual/en.lproj/manual.json"
expect fail "an unknown code name" "is not a name of CODE_NAMES" "sub $beta 'The default.' 'The default, in {code:Zoom}.'"
expect fail "a code name the code no longer draws" "no longer draws" "sub $beta 'The default.' 'The default, in {code:Q}.' && echo 'Text(\"Quick\")' >App/NopeUI/LensRow.swift"
expect fail "the release check while a topic is awaited" "awaitingTopics still lists 1 identifier" "sub App/NopeAppUnitTests/ManualCoverageTests.swift '// None.' '\"settings.formats\",'" --release
expect fail "an unknown Help screen" "unknown identifier 'screen.share'" "sub $alpha 'screens: settings.formats' 'screens: settings.formats, screen.share'"
expect fail "an unknown Q tile" "unknown identifier 'q.zoom'" "sub $alpha 'controls: q.grid' 'controls: q.zoom'"
expect pass "a Q tile made outside QuickControls.swift" "" "sub $alpha 'controls: q.grid' 'controls: q.grid, q.level' && rebuild"
expect fail "an id that is not a QuickControlItem's" "unknown identifier 'q.pill'" "sub $alpha 'controls: q.grid' 'controls: q.pill'"
expect fail "an unknown sheet" "unknown identifier 'sheet.formats'" "sub $alpha 'sheet.formatDetails' 'sheet.formats'"
expect fail "an unknown watch control" "unknown identifier 'watch.delay'" "sub $alpha 'watch.shutter' 'watch.delay'"
expect fail "an A to Z entry with an unknown identifier" "unknown identifier 'q.zoom'" "sub $alpha 'Alpha = q.grid' 'Alpha = q.zoom'"
expect pass "an A to Z entry into a pending part may name an identifier that doesn't exist yet" "" "sub $alpha \$'::: gate part\\n' \$'::: gate part\\n## Later {#later}\\n\\n' && sub $alpha 'index: Alpha = q.grid;' 'index: Alpha = q.grid; Later thing > #later = q.notYet;'"
expect fail "an A to Z entry with a malformed identifier" "is not a dotted identifier" "sub $alpha 'Alpha = q.grid' 'Alpha = grid'"

# The words of a setting's place (manual/settings.json).
expect fail "a setting in the output with no entry" "no entry for settings.formats" "echo '{}' >manual/settings.json"
expect fail "an entry that is no SettingsID" "is no SettingsID raw value" "json_set manual/settings.json 'd[\"settings.gone\"] = {\"title\": \"Gone\", \"place\": \"Camera\"}'"
expect fail "an entry no topic names" "is named by no topic" "json_set manual/settings.json 'd[\"settings.fastShutter\"] = {\"title\": \"Fast Shutter\", \"place\": \"Camera\"}'"
expect fail "an entry with an empty place" "needs its title and its place" "json_set manual/settings.json 'd[\"settings.formats\"][\"place\"] = \" \"'"
expect fail "an entry without its place" "needs its title and its place" "json_set manual/settings.json 'del d[\"settings.formats\"][\"place\"]'"

# Related topics.
expect pass "related: adds to the topics the body links to" "" "sub $beta 'Back to [Alpha](topic:alpha).' 'Back to Alpha.' && sub $beta 'index: Beta' \$'index: Beta\\nrelated: alpha, gamma, delta' && rebuild && python3 -I -c 'import json, sys; d = json.load(open(\"App/NopeUIResources/Manual/en.lproj/manual.json\")); sys.exit(next(t for t in d[\"topics\"] if t[\"id\"] == \"beta\")[\"related\"] != [\"alpha\"])'"
expect fail "related: an unknown topic" "related: unknown topic 'nowhere'" "sub $beta 'index: Beta' \$'index: Beta\\nrelated: nowhere'"
expect fail "related: the topic itself" "names the topic itself" "sub $beta 'index: Beta' \$'index: Beta\\nrelated: beta'"
expect fail "related: a topic in no output, at the release" "related: 'delta' is in no output" "sub $beta 'index: Beta' \$'index: Beta\\nrelated: delta'" --release

# The body's subset (8.2).
expect fail "an unknown {ui:} key" "is not a key of the String Catalogs" "sub $alpha '{ui:Done}' '{ui:Gone}'"
expect fail "a {ui:} key with plural variants" "has plural, device or phrase variants" "sub $alpha '{ui:Done}' '{ui:%lld photos}'"
expect fail "a {ui:} key with a placeholder" "has a placeholder" "sub $alpha '{ui:Done}' '{ui:Photo %@}'"
expect fail "an unknown watch {ui:} key" "is not a key of the String Catalogs" "sub $alpha '{ui:watch:Take Photo}' '{ui:watch:Formats}'"
expect pass "a {ui:shortcuts:} key from the App Shortcuts catalog" "" "sub $alpha 'A short opening paragraph' 'Say {ui:shortcuts:Take a photo} in a short opening paragraph' && rebuild"
expect fail "a String Catalog the manual reads is missing" "a String Catalog the manual reads is missing" "rm App/Shared/Honesty.xcstrings"
expect fail "an unknown fact" "unknown fact 'y.default'" "sub $alpha '{fact:x.default}' '{fact:y.default}'"
expect fail "a fact behind a pending gate in text that is in the output" "waits for gate g" "json_set manual/facts.json 'd[\"x.default\"][\"gate\"] = \"g\"'"
expect pass "a fact behind a pending gate in a pending part" "" "json_set manual/facts.json 'd[\"y.gated\"] = {\"text\": \"On\", \"compare\": \"A value\", \"gate\": \"part\"}' && sub $alpha 'in a pending part.' 'in a pending part, {fact:y.gated}.'"
expect fail "a fact used by no topic" "is used by no topic" "json_set manual/facts.json 'd[\"z.unused\"] = d[\"x.default\"]'"
expect fail "a fact without what its test compares" "needs its text and what ManualFactsTests compares" "json_set manual/facts.json 'del d[\"x.default\"][\"compare\"]'"
expect fail "a link to an unknown topic" "link to an unknown topic 'nowhere'" "sub $beta '(topic:alpha)' '(topic:nowhere)'"
expect fail "a link to a missing anchor" "which has no such heading" "sub $alpha '(topic:beta#more)' '(topic:beta#less)'"
expect fail "a link to another site" "never to another site" "sub $beta '(topic:alpha)' '(https://example.com/)'"
expect fail "a settings link to an unknown setting" "unknown setting 'settings.nothing'" "sub $alpha '(settings:settings.formats)' '(settings:settings.nothing)'"
expect fail "raw HTML" "raw HTML is not in the subset" "sub $beta 'Nothing is tracked here' 'Nothing <em>is</em> tracked here'"
expect fail "a table" "tables are not in the subset" "sub $beta \$'## More {#more}\\n' \$'## More {#more}\\n\\n| a | b |\\n'"
expect fail "a nested list" "nested lists" "sub $beta \$'The default. Back to [Alpha](topic:alpha).\\n' \$'The default. Back to [Alpha](topic:alpha).\\n   - nested\\n'"
expect fail "an image from elsewhere" "no other images are in the subset" "sub $beta \$'## More {#more}\\n' \$'## More {#more}\\n\\n![A picture from somewhere else entirely.](https://example.com/a.png)\\nCaption.\\n'"
expect fail "a bare web address" "web addresses are not in the subset" "sub $beta 'says claim C1.' 'says claim C1 at https://example.com/.'"
expect fail "a bullet that goes on without its indent" "a line that goes on a bullet is indented" "sub $beta \$'The default. Back to [Alpha](topic:alpha).\\n' \$'The default. Back to [Alpha](topic:alpha).\\nAnd more.\\n'"
expect fail "a step that goes on without its indent" "a line that goes on a bullet is indented" "sub $alpha \$'3. Open [Settings](settings:settings.formats).\\n' \$'3. Open [Settings](settings:settings.formats).\\nAnd more.\\n'"
expect fail "a note that goes on without its >" "a line that goes on a bullet is indented" "sub $alpha \$'See [Beta](topic:beta#more).\\n' \$'See [Beta](topic:beta#more).\\nAnd more.\\n'"
expect fail "a bullet with +" "bullets start with" "sub $beta '- **{ui:Fixture: Standard}**' '+ **{ui:Fixture: Standard}**'"
expect fail "a step numbered 1)" "bullets start with" "sub $alpha '2. Tap' '2) Tap'"
expect fail "a rule" "there are no rules" "sub $beta \$'## More {#more}\\n' \$'---\\n\\n## More {#more}\\n'"
expect fail "a rule right after a paragraph line" "there are no rules" "sub $beta 'Nothing is tracked here, says claim C1.' \$'Nothing is tracked here, says claim C1.\\n---'"
expect fail "a + bullet right after a paragraph line" "bullets start with" "sub $beta 'Nothing is tracked here, says claim C1.' \$'Nothing is tracked here, says claim C1.\\n+ item'"
expect fail "_emphasis_" "_emphasis_ is not in the subset" "sub $beta 'Nothing is tracked here' 'Nothing is _tracked_ here'"
expect fail "an HTML entity" "HTML entities are not in the subset" "sub $beta 'Nothing is tracked here' 'Nothing is tracked&nbsp;here'"
expect fail "a heading without an anchor" "a heading is ## Title {#anchor}" "sub $beta '## More {#more}' '## More'"
expect fail "a heading of another level" "no other heading level" "sub $beta '## More {#more}' '### More {#more}'"
expect fail "a malformed anchor" "is lowercase words with hyphens" "sub $beta '{#more}' '{#More_Things}' && sub $alpha 'beta#more' 'beta#More_Things'"
expect fail "two headings with one anchor" "two headings have the same anchor" "sub $alpha '> **Good to know.**' \$'## Again {#how}\\n\\n> **Good to know.**'"
expect fail "steps not numbered from 1" "should be numbered 3" "sub $alpha '3. Open' '4. Open'"
expect fail "a task without steps" "a task topic has numbered steps" "sub $beta 'kind: reference' 'kind: task'"
expect fail "more than nine steps" "steps; at most 9" "sub $alpha \$'3. Open [Settings](settings:settings.formats).\\n' \"\$(printf '3. Open [Settings](settings:settings.formats).\\n'; for n in 4 5 6 7 8 9 10; do printf '%s. Step.\\n' \$n; done)\""
expect fail "more than 250 words" "words; a topic has at most 250" "sub $beta 'Nothing is tracked here, says claim C1.' \"\$(for n in \$(seq 1 260); do printf 'word '; done)\""
# The name rule: "nope." alone in the manual's own words fails; quoted, or as a kept item name, it passes.
expect fail "the app named nope. in prose" "not \"nope.\"" "sub $beta 'Nothing is tracked here, says claim C1.' 'nope. tracks nothing here, says claim C1.'"
expect fail "the app named nope. in a heading" "not \"nope.\"" "sub $beta '## More {#more}' '## More in nope. {#more}'"
expect pass "a Siri phrase in quotation marks keeps nope." "" "sub $beta 'Nothing is tracked here, says claim C1.' 'Say “Take a photo with nope.” Nothing is tracked here, says claim C1.' && rebuild"
# The guide's former name (issue #237) may stay only as a keyword or a (see) entry; in prose it fails
# as a former name, not as the app's name.
expect fail "the guide's former name in prose" "'How to Use nope.' is now 'Quick Start'" "sub $beta 'Nothing is tracked here, says claim C1.' 'How to Use nope. is a tour. Nothing is tracked here, says claim C1.'"
expect pass "the guide's former name as a (see) entry" "" "sub $beta 'index: Beta' 'index: Beta; How to Use nope. (see)' && rebuild"
expect fail "code that shows the guide's former name" "shows 'How to Use nope.'" "echo 'Text(\"How to Use nope.\", bundle: .module)' >App/NopeUI/Fixture.swift"
expect fail "a note without its bold label" "a note starts with its label in bold" "sub $alpha '> **Good to know.** It is' '> It is'"
expect fail "a lone bold mark" "is not in the subset" "sub $beta 'Nothing is tracked' '**Nothing is tracked'"
expect fail "a token in a title" "is plain text, with no tokens or marks" "sub $beta 'title: Beta reference' 'title: Beta {ui:Done}'"

# Statements that need a source (8.3).
expect fail "a claim word with no claim and no Honesty string" "marks a statement about processing, privacy or signing" "sub $alpha 'A short opening paragraph' 'Nothing is tracked in this short opening paragraph'"
expect fail "a claim word in typed text beside a Honesty string" "'track' marks a statement" "sub $alpha 'A short opening paragraph that says what the task is for.' 'With **{ui:Location}** on, the app never tracks you. {ui:Nothing in the file can track you.}'"
expect fail "a claim word in a title" "'Sign' marks a statement" "sub $alpha 'title: Alpha task' 'title: Signing alpha'"
expect fail "a claim word in an A to Z entry" "'Track' marks a statement" "sub $alpha 'index: Alpha = q.grid;' 'index: Alpha = q.grid; Tracking, none;'"
expect pass "an entry's identifier is not read as words" "" "sub $alpha 'controls: q.grid, watch.shutter' 'controls: watch.shutter' && sub $alpha 'index: Alpha = q.grid;' 'index: Alpha = settings.signEachPhoto;' && sub App/NopeUI/SettingsSearch.swift '    case formats' \$'    case signEachPhoto = \"settings.signEachPhoto\"\\n    case formats' && rebuild"
expect fail "a claim word in a summary" "'location' marks a statement" "sub $alpha 'summary: Do the alpha task' 'summary: Keep the location in the alpha task'"
expect pass "a claim word inside a Honesty sentence needs no claim" "" "sub $alpha 'A short opening paragraph that says what the task is for.' '{ui:Nothing in the file can track you.}' && rebuild"

# The structure (8.6, step 3).
expect fail "a topic in no group" "is in no group" "json_set manual/manual.json 'd[\"groups\"][1][\"topics\"].remove(\"beta\")'"
expect fail "a topic in two groups" "is in two groups" "json_set manual/manual.json 'd[\"groups\"][0][\"topics\"].append(\"beta\")'"
expect fail "a group id given twice" "missing, malformed or given twice" "json_set manual/manual.json 'd[\"groups\"][1][\"id\"] = \"start\"'"
expect fail "a screen claimed by two topics" "is claimed by" "sub $beta 'index: Beta' \$'index: Beta\\nscreens: settings.formats'"
expect fail "an A to Z entry given twice" "A to Z entry 'alpha' is also in" "sub $beta 'index: Beta' 'index: Beta; alpha'"
expect fail "an A to Z entry to a missing heading" "points to a heading that isn't there" "sub $alpha '> #how' '> #gone'"
expect fail "a released topic is gone" "shipped and has no topic" "printf 'old-topic\n' >>manual/released-ids.txt"
expect fail "a released anchor is gone" "has no heading #how now" "sub $alpha '{#how}' '{#steps}' && sub $alpha 'of alpha > #how' 'of alpha > #steps'"
expect fail "a removed topic whose replacement is not a topic" "is not a topic" "printf 'old-topic\n' >>manual/released-ids.txt && json_set manual/manual.json 'd[\"removed\"] = {\"old-topic\": \"nothing\"}'"

# Gates (8.5).
expect fail "an unknown gate on a topic" "unknown gate 'nothing'" "sub $gamma 'gate: g' 'gate: nothing'"
expect fail "an unknown gate on a part" "unknown gate 'nothing'" "sub $alpha '::: gate part' '::: gate nothing'"
expect fail "a gate fence indented inside a step" "gate fence goes on a line of its own" "sub $alpha \$'2. Tap' \$'   ::: gate part\\n2. Tap'"
expect fail "a gate fence inside a bullet" "gate fence goes on a line of its own" "sub $beta \$'- {ui:Nothing in the file can track you.}\\n' \$'- {ui:Nothing in the file can track you.}\\n  ::: gate part\\n'"
expect fail "a gate fence inside a note" "gate fence goes on a line of its own" "sub $alpha \$'See [Beta](topic:beta#more).\\n' \$'See [Beta](topic:beta#more).\\n> :::\\n'"
expect fail "a gate fence in running text" "gate fence goes on a line of its own" "sub $beta 'Nothing is tracked here' 'Nothing is ::: tracked here'"
expect fail "a part that is not closed" "is not closed with :::" "sub $alpha \$'pending part.\\n:::\\n' \$'pending part.\\n'"
expect fail "a dropped gate whose topic is still there" "was dropped: delete the topic" "json_set manual/gates.json 'd[\"g\"][\"state\"] = \"dropped\"'"
expect fail "a dropped gate whose part is still there" "was dropped: delete the part" "json_set manual/gates.json 'd[\"part\"][\"state\"] = \"dropped\"'"
expect fail "a gate without what decides it" "needs a state" "json_set manual/gates.json 'del d[\"g\"][\"decides\"]'"
expect fail "a gate that is not an object" "needs a state" "json_set manual/gates.json 'd[\"g\"] = \"pending\"'"
expect fail "gates.json that is not an object" "must hold a JSON object" "echo '[]' >manual/gates.json"
expect fail "groups that are not objects" "is a list of objects" "json_set manual/manual.json 'd[\"groups\"] = [\"start\"]'"
expect fail "pictures that are not an object" "must be an object" "json_set manual/shots.json 'd[\"shots\"] = [\"pic\"]'"
expect fail "a manifest entry that is not an object" "maps each picture to an object" "json_set manual/shots/manifest.json 'd[\"shots\"][\"pic\"] = \"done\"'"
expect fail "the release check with a pending gate" "is still pending" true --release
expect fail "the release check with a planned topic that has no file" "have no file yet" true --release
expect fail "the release check with a link to a heading in a pending part" "a heading in a part that is in no output" "sub $beta \$'- {ui:Nothing in the file can track you.}\\n' \$'- {ui:Nothing in the file can track you.}\\n\\n::: gate part\\n## Later {#later}\\n\\nLater text.\\n:::\\n' && sub $alpha '(topic:beta#more)' '(topic:beta#later)' && rebuild" --release
expect fail "the release check with a link to a topic that is only planned" "link to 'delta', which has no topic file" "sub $beta '[Alpha](topic:alpha)' '[Delta](topic:delta)' && rebuild" --release

# Pictures (11.3).
expect fail "a picture not in shots.json" "is not in manual/shots.json" "sub $alpha '(shot:pic)' '(shot:other)'"
expect pass "a picture of shots.json used by no topic yet, before the release" "is used by no topic yet" "json_set manual/shots.json 'd[\"shots\"][\"spare\"] = d[\"shots\"][\"pic\"]' && printf '    func testManualShotSpare() {}\n' >>App/NopeAppUITests/ManualShotsUITests.swift"
expect fail "the release check with a picture of shots.json used by no topic" "is used by no topic" "json_set manual/shots.json 'd[\"shots\"][\"spare\"] = d[\"shots\"][\"pic\"]' && printf '    func testManualShotSpare() {}\n' >>App/NopeAppUITests/ManualShotsUITests.swift" --release
expect fail "a picture without shows" "needs \"shows\"" "json_set manual/shots.json 'del d[\"shots\"][\"pic\"][\"shows\"]'"
expect fail "a picture whose shows is empty" "needs \"shows\"" "json_set manual/shots.json 'd[\"shots\"][\"pic\"][\"shows\"] = []'"
expect fail "a picture whose shows holds an empty name" "needs \"shows\"" "json_set manual/shots.json 'd[\"shots\"][\"pic\"][\"shows\"] = [\" \"]'"
expect pass "a picture with whole and its reason" "" "json_set manual/shots.json 'd[\"shots\"][\"pic\"][\"whole\"] = \"The topic is about the whole screen\"'"
expect fail "a picture whose whole gives no reason" "is the reason in words" "json_set manual/shots.json 'd[\"shots\"][\"pic\"][\"whole\"] = True'"
expect fail "a picture with an unknown key" "unknown key(s) wide" "json_set manual/shots.json 'd[\"shots\"][\"pic\"][\"wide\"] = 1'"
expect fail "a picture with no picture test" "has no test testManualShotPic" "printf 'extension BetaUITests {}\n' >App/NopeAppUITests/ManualShotsUITests.swift"
expect fail "a watch picture whose test is in the iPhone file" "has no test testManualShotPic in App/NopeWatchUITests/ManualShotsWatchUITests.swift" "json_set manual/shots.json 'd[\"devices\"][\"watch\"] = \"A watch\"; d[\"shots\"][\"pic\"][\"device\"] = \"watch\"'"
expect fail "a picture without a caption" "needs its caption on the next line" "sub $alpha \$'   The status line.\\n' ''"
expect fail "alternative text too short" "alternative text has" "sub $alpha '![The top of the camera, with the status line across it.]' '![Camera.]'"
expect fail "alternative text the same as the caption" "are the same" "sub $alpha '   The status line.' '   The top of the camera, with the status line across it.'"
expect fail "alternative text that says screenshot" "never \"screenshot\"" "sub $alpha 'The top of the camera, with' 'A screenshot of the camera, with'"
expect fail "a picture without its device" "needs a device of" "json_set manual/shots.json 'd[\"shots\"][\"pic\"][\"device\"] = \"ipad\"'"
expect fail "a manifest entry without its crop" "needs its crop" "json_set manual/shots/manifest.json 'del d[\"shots\"][\"pic\"][\"crop\"]'"
expect fail "a crop that is not whole pixels" "needs its crop" "json_set manual/shots/manifest.json 'd[\"shots\"][\"pic\"][\"crop\"][\"width\"] = 10.5'"
expect fail "a captured file that differs from the manifest" "is not the manifest's" "printf 'changed' >manual/shots/pic.png"
expect fail "an app picture not in the manifest" "is not in manual/shots/manifest.json" "printf 'x' >App/NopeUIResources/Manual/images/extra.heic"
expect fail "an app picture over 60 KB" "a picture is at most" "head -c 70000 /dev/zero >App/NopeUIResources/Manual/images/pic.heic && python3 -I -c 'import hashlib, json; p=\"manual/shots/manifest.json\"; d=json.load(open(p)); d[\"shots\"][\"pic\"][\"heic\"]=hashlib.sha256(open(\"App/NopeUIResources/Manual/images/pic.heic\",\"rb\").read()).hexdigest(); json.dump(d, open(p,\"w\"))'"
long_keywords='import re, sys; p=sys.argv[1]; s=open(p).read(); w="word"*int(sys.argv[2]); open(p,"w").write(re.sub("(?m)^keywords: ", "keywords: "+w+", ", s, count=1)) if re.search("(?m)^keywords: ", s) else sys.exit("no keywords line")'
expect pass "a text file over 380 KB and under 400 KB" "" "python3 -I -c \"\$long_keywords\" $alpha 99800 && rebuild"
expect fail "a text file over 400 KB" "the text is at most 409600" "python3 -I -c \"\$long_keywords\" $alpha 103100 && rebuild"
expect fail "the release check with pictures of another version" "captured for 1.0.0" "json_set manual/shots/manifest.json 'd[\"appVersion\"] = \"1.0.0\"'" --release
expect fail "the release check with a picture not captured" "is not captured" "rm manual/shots/manifest.json manual/shots/pic.png App/NopeUIResources/Manual/images/pic.heic && rebuild" --release

# Languages (8.4).
expect fail "a language folder that isn't built yet" "only en-US is built in 1.1.0" "mkdir manual/es-ES && cp manual/en-US/beta.md manual/es-ES/"

# The site (8.6, step 5).
site_page() { # site_page DIR TOPIC HASH
  mkdir -p "$1/help/$2"; printf '<meta name="manual-hash" content="%s">\n' "$3" >"$1/help/$2/index.html"
}
# A topic's hash, from the same parse the site builds from (the app's file, format 2, leaves it out).
hash_of() { python3 -I -c 'import importlib.util, sys; spec = importlib.util.spec_from_file_location("m", sys.argv[2]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m); documents, _, _ = m.load_manual("."); print(next(t["hash"] for t in documents["en-US"]["topics"] if t["id"] == sys.argv[1]))' "$1" "$scripts/manual_tool.py"; }
expect pass "the app's file leaves out what the reader doesn't read" "" "python3 -I -c 'import json, sys; d = json.load(open(\"App/NopeUIResources/Manual/en.lproj/manual.json\")); sys.exit(d[\"format\"] != 2 or any(k in t for t in d[\"topics\"] for k in (\"hash\", \"kind\", \"platforms\", \"since\")))'"
expect pass "a site whose pages match the app's file" "" "site_page site alpha \$(hash_of alpha) && site_page site beta \$(hash_of beta)" --site "$work/case$((count + 1))/site"
expect fail "a site page with another text hash" "its text hash is not the app's" "site_page site alpha \$(hash_of beta) && site_page site beta \$(hash_of beta)" --site "$work/case$((count + 1))/site"
expect fail "a topic with no site page" "no page with a manual-hash" "site_page site alpha \$(hash_of alpha)" --site "$work/case$((count + 1))/site"
expect fail "a site page for a topic the app doesn't have" "a topic page the app's file doesn't have" "site_page site alpha \$(hash_of alpha) && site_page site beta \$(hash_of beta) && site_page site gamma \$(hash_of beta)" --site "$work/case$((count + 1))/site"

# --touched (14.2) lists and never fails.
expect pass "--touched lists the topic whose string changed" "alpha: string 'Done'" \
  "git init -q . && git -c user.name=t -c user.email=t@example.com add -A && git -c user.name=t -c user.email=t@example.com commit -qm base && sub App/NopeUIResources/Localizable.xcstrings '\"Done\": {\"comment\": \"Fixture.\"}' '\"Done\": {\"comment\": \"Fixture, changed.\"}' && git -c user.name=t -c user.email=t@example.com commit -qam change" --touched HEAD~1

gitc() { git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false "$@"; }
pretty_watch() { python3 -I -c 'import json, sys; p = "App/NopeWatch/Localizable.xcstrings"; d = json.load(open(p)); d["strings"]["Take Photo"]["localizations"] = {"en": {"stringUnit": {"state": "translated", "value": sys.argv[1]}}}; json.dump(d, open(p, "w"), indent=2)' "$1"; }
expect pass "--touched lists a watch string whose English value changed under the same key" "alpha: string 'Take Photo' (its English value changed)" \
  "pretty_watch 'Take Photo' && rebuild && git init -q . && gitc add -A && gitc commit -qm base && pretty_watch 'Take a Photo' && rebuild && gitc commit -qam change" --touched HEAD~1
expect pass "--touched lists a control whose code changed" "control q.grid" \
  "git init -q . && gitc add -A && gitc commit -qm base && sub App/NopeUI/QuickControls.swift 'Text(\"Grid\")' 'Text(\"Grid Lines\")' && gitc commit -qam change" --touched HEAD~1

if [[ $failures -ne 0 ]]; then echo "$failures of $count case(s) failed"; exit 1; fi
echo "all $count manual check tests passed"
