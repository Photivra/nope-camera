#!/usr/bin/env bash
# Tests for scripts/hot_release.py and scripts/hot-release-probe.sh (issue #384): a small repository
# with an app, its test lists and the repository's own rules, changes that do and don't qualify,
# and a stand-in for gh that serves the pull request's labels. Nothing reaches GitHub.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
failures=0
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; [[ -z ${2:-} ]] || printf '%s\n' "$2" | sed 's/^/     /'; failures=$((failures + 1)); }
check() { if [[ $2 == "$3" ]]; then ok "$1"; else bad "$1" "got:  $2"$'\n'"want: $3"; fi; }

repo=$work/repo
mkdir -p "$repo/scripts" "$repo/Config" "$repo/security" "$repo/Sources/NopeCapture" "$repo/App/NopeUI/Configs" "$repo/App/NopeWatch" "$repo/App/NopeAppUITests"
cp "$here/hot-release-probe.sh" "$here/hot_release.py" "$here/hot-release-rules.txt" "$here/affected_tests.py" "$here/shard_times.py" "$repo/scripts/"
cat >"$repo/scripts/affected-tests-rules.txt" <<'EOF'
none *.md
tests App/NopeUI/Level* Level*
tests App/NopeUI/New* New*
tests App/NopeWatch/* @watch
full *
EOF
printf '# smoke\n\nSmokeUITests/testLaunch\n' >"$repo/scripts/ui-smoke-tests.txt"
# Level: two long tests on both devices and one on iPhone only. Other: never chosen.
cat >"$repo/scripts/ui-test-shards.txt" <<'EOF'
1 1 SmokeUITests/testLaunch 10 10
1 1 LevelUITests/testLong 3000 1000
1 1 LevelUITests/testLonger 3500 1500e
1 - LevelUITests/testOnPhone 20 -
1 1 OtherUITests/testOther 30 30
EOF
suite() { printf 'final class %s: XCTestCase {\n' "$1"; shift; printf '    func %s() {}\n' "$@"; echo '}'; }
suite SmokeUITests testLaunch >"$repo/App/NopeAppUITests/SmokeUITests.swift"
suite LevelUITests testLong testLonger testOnPhone >"$repo/App/NopeAppUITests/LevelUITests.swift"
suite OtherUITests testOther >"$repo/App/NopeAppUITests/OtherUITests.swift"
suite NewUITests testUnlisted >"$repo/App/NopeAppUITests/NewUITests.swift"
printf '// Shared.\nMARKETING_VERSION = 1.2.0\nCURRENT_PROJECT_VERSION = 9\nSWIFT_VERSION = 6.0\n' >"$repo/Config/Base.xcconfig"
for file in App/NopeUI/LevelView.swift App/NopeUI/NewView.swift App/NopeUI/CameraScreen.swift App/NopeUI/Configs/MetadataConfig.swift \
  App/NopeWatch/WatchRow.swift Sources/NopeCapture/Backend.swift security/allowed.txt CHANGELOG.md AGENTS.md; do echo one >"$repo/$file"; done
g() { git -C "$repo" -c user.name=t -c user.email=t@example.invalid -c core.hooksPath=/dev/null "$@"; }
g init -q; g add -A; g commit -qm base
base=$(g rev-parse HEAD)

release() { # release <version> <file>...: a commit on the base with that version and the files changed; sets head
  g checkout -q -f "$base"
  sed "s/^MARKETING_VERSION = .*/MARKETING_VERSION = $1/; s/^CURRENT_PROJECT_VERSION = .*/CURRENT_PROJECT_VERSION = 10/; s/^SWIFT_VERSION = .*/SWIFT_VERSION = ${SWIFT:-6.0}/" \
    "$repo/Config/Base.xcconfig" >"$work/config"
  cat "$work/config" >"$repo/Config/Base.xcconfig"
  shift
  for file in "$@"; do echo two >>"$repo/$file"; done
  g add -A; g commit -qm change
  head=$(g rev-parse HEAD)
}
decide() { (cd "$repo" && python3 -I scripts/hot_release.py decide "$base" "$head"); }
line() { sed -n "s/^$1=//p"; }
expect_no() { # expect_no <name> <text in the reason>
  local out
  out=$(decide)
  if [[ $(line hot <<<"$out") == false && $(line why <<<"$out") == *"$2"* && $(line matrix <<<"$out") == '{"include": []}' ]]; then ok "$1"
  else bad "$1" "$out"; fi
}

# --- A change that qualifies ---------------------------------------------------------------------
release 1.2.1 App/NopeUI/LevelView.swift CHANGELOG.md
out=$(decide)
check "an interface fix in a patch version is hot" "$(line hot <<<"$out")/$(line why <<<"$out")" "true/"
check "the watch tests don't run" "$(line watch <<<"$out")" false
check "iPhone runs in two parts of about an hour, iPad in one without the iPhone-only test" \
  "$(line matrix <<<"$out" | python3 -I -c 'import json, sys
for job in json.load(sys.stdin)["include"]: print(job["device"], job["part"], job["ids"].replace("NopeAppUITests/", ""))')" \
  "iPhone 18 Pro 1 LevelUITests/testLonger
iPhone 18 Pro 2 LevelUITests/testLong,LevelUITests/testOnPhone,SmokeUITests/testLaunch
iPad Air 11-inch (M4) 1 LevelUITests/testLong,LevelUITests/testLonger,SmokeUITests/testLaunch"
if [[ $(line note_iphone <<<"$out") == "4 of 5 UI tests ran on iPhone 18 Pro"*" Skipped: 1." ]]; then ok "the iPhone note counts what was skipped"; else bad "the iPhone note counts what was skipped" "$out"; fi
if [[ $(line note_ipad <<<"$out") == "3 of 4 UI tests ran on iPad"*" Skipped: 1." ]]; then ok "the iPad note counts what was skipped"; else bad "the iPad note counts what was skipped" "$out"; fi
if [[ $(line note_watch <<<"$out") == "Every watch UI test was skipped"* ]]; then ok "the watch note says it was skipped"; else bad "the watch note says it was skipped" "$out"; fi
hot_head=$head

release 1.2.4 App/NopeWatch/WatchRow.swift
out=$(decide)
check "a watch fix runs every watch test" "$(line hot <<<"$out")/$(line watch <<<"$out")/$(line note_watch <<<"$out")" "true/true/Every watch UI test ran."
check "and only the smoke tests on iPhone and iPad" "$(line matrix <<<"$out" | grep -o 'UITests/test[A-Za-z]*' | sort | uniq -c | awk '{ print $1, $2 }')" "2 UITests/testLaunch"

# --- Changes that don't ----------------------------------------------------------------------------
release 1.3.0 App/NopeUI/LevelView.swift; expect_no "a minor version" "goes from 1.2.0 to 1.3.0"
release 2.2.1 App/NopeUI/LevelView.swift; expect_no "a major version" "goes from 1.2.0 to 2.2.1"
release 1.2.0 App/NopeUI/LevelView.swift; expect_no "the same version" "goes from 1.2.0 to 1.2.0"
release 1.2 App/NopeUI/LevelView.swift; expect_no "a version that isn't MAJOR.MINOR.PATCH" "no single MARKETING_VERSION"
SWIFT=5.0 release 1.2.1 App/NopeUI/LevelView.swift; expect_no "another build setting" "changes more than the version"
for file in Sources/NopeCapture/Backend.swift security/allowed.txt App/NopeUI/Configs/MetadataConfig.swift AGENTS.md scripts/ui-smoke-tests.txt; do
  release 1.2.1 App/NopeUI/LevelView.swift "$file"; expect_no "a change to $file" "doesn't allow \"$file\""
done
release 1.2.1 Sources/NopeCapture/Backend.swift security/allowed.txt; expect_no "two refused paths are counted" "and 1 more"
release 1.2.1 $'Sources/a\nhot=true'; expect_no "a path name with a line break stays on one line" 'a\nhot=true'
release 1.2.1 App/NopeUI/LevelView.swift; g mv Sources/NopeCapture/Backend.swift App/NopeUI/LevelBackend.swift; g commit -qm move
head=$(g rev-parse HEAD); expect_no "a refused file moved to an allowed place" 'doesn'"'"'t allow "Sources/NopeCapture/Backend.swift"'
release 1.2.1 App/NopeUI/CameraScreen.swift; expect_no "a change that can affect every screen" "can affect every screen"
release 1.2.1 App/NopeUI/NewView.swift; expect_no "a chosen test that is in no shard" "NewUITests/testUnlisted isn't in"
head=1111111111111111111111111111111111111111; expect_no "a commit git doesn't have" "couldn't be read"

# --- Broken lists: the full run ------------------------------------------------------------------
# The rules are the base commit's. rules_at_base <name> <rules, or "-" for no file> <text in the reason>
rules_at_base() {
  local first=$base
  g checkout -q -f "$first"
  if [[ $2 == - ]]; then g rm -q scripts/hot-release-rules.txt; else printf '%s' "$2" >"$repo/scripts/hot-release-rules.txt"; g add -A; fi
  g commit -qm rules
  base=$(g rev-parse HEAD)
  release 1.2.1 App/NopeUI/LevelView.swift
  expect_no "$1" "$3"
  base=$first
}
rules_at_base "no rules file" - "can't be read"
rules_at_base "a rules file without rules" $'# none\n' "has no rules"
rules_at_base "a rule of another kind" $'permit *\n' "line 1 isn't"
# A change to the rules doesn't decide its own run.
release 1.2.1 Sources/NopeCapture/Backend.swift
printf 'allow *\n' >"$repo/scripts/hot-release-rules.txt"; g commit -qam "allow everything"; head=$(g rev-parse HEAD)
expect_no "a change that also edits the rules" 'doesn'"'"'t allow "Sources/NopeCapture/Backend.swift" and 1 more'

# The decision reads the test lists of the checkout, as CI's merge commit holds them; the rules
# refuse a change to the smoke list and to the affected-tests rules.
broken() { # broken <name> <file> <new content, or "-" for no file> <text in the reason>
  g checkout -q -f "$hot_head"; head=$hot_head
  if [[ $3 == - ]]; then rm "${repo:?}/${2:?}"; else printf '%s' "$3" >"$repo/$2"; fi
  expect_no "$1" "$4"
  g checkout -q -f "$hot_head"
}
broken "no smoke list" scripts/ui-smoke-tests.txt - "couldn't be read"
broken "a shard list that can't be read" scripts/ui-test-shards.txt $'x\n' "isn't a test line"
broken "no test for the iPad" scripts/ui-test-shards.txt \
  $'1 - SmokeUITests/testLaunch 1 -\n1 - LevelUITests/testLong 1 -\n1 - LevelUITests/testLonger 1 -\n1 - LevelUITests/testOnPhone 1 -\n' "no UI test is chosen for iPad"
broken "no affected-tests rules" scripts/affected-tests-rules.txt - "can affect every screen"

# --- check, and the command line -----------------------------------------------------------------
rules_check() { printf '%s\n' "$1" >"$repo/scripts/hot-release-rules.txt"; python3 -I "$repo/scripts/hot_release.py" check --root "$repo" 2>&1; }
check "check passes rules that match" "$(rules_check $'refuse Nowhere/*\nallow App/*')" "Hot release rules checked: 2 rules"
if out=$(rules_check 'allow Gone/*'); then bad "check finds an allowed pattern that matches nothing" "$out"
else check "check finds an allowed pattern that matches nothing" "$out" "error: scripts/hot-release-rules.txt: 'allow Gone/*' matches no file"; fi
if out=$(rules_check allow); then bad "check finds a line that isn't a rule" "$out"; else ok "check finds a line that isn't a rule"; fi
g checkout -q -f "$hot_head"
status=0; python3 -I "$here/hot_release.py" decide one >/dev/null 2>&1 || status=$?
check "a wrong command line is refused" "$status" 2

# --- The repository's own rules ------------------------------------------------------------------
rule() { python3 -I -c '
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, sys.argv[1])
import hot_release
print(hot_release.allowed(hot_release.read_rules(sys.argv[1] + "/.."), sys.argv[2]))' "$here" "$1"; }
for path in Sources/NopeCapture/AVFoundationCaptureBackend.swift Sources/NopeCore/MetadataPolicy.swift Sources/NopeCore/PhotoSaver.swift \
  Sources/NopeSigning/Signer.swift Sources/NopeDevelop/Developer.swift security/allowed-entitlements.txt Package.swift Package.resolved \
  Vendor/c2pa-swift/Package.swift c2pa-lib/Cargo.lock App/NopeApp.entitlements App/NopeApp-Info.plist App/NopeApp/InfoPlist.xcstrings \
  App/NopeApp/NopeApp.swift App/NopeCamera.xcodeproj/project.pbxproj App/NopeWatch/PrivacyInfo.xcprivacy App/NopeUI/PrivacySettingsView.swift \
  App/NopeUI/WhenSharingSettingRow.swift App/NopeUI/HonestyScreen.swift App/NopeUI/Configs/FilesConfig.swift App/NopeUI/FirstRunView.swift \
  App/NopeUIResources/Honesty.xcstrings .github/workflows/build.yml scripts/hot_release.py AGENTS.md; do
  check "the rules refuse $path" "$(rule "$path")" False
done
for path in App/NopeUI/LevelView.swift App/NopeWatch/WatchRow.swift App/NopeAppUITests/LevelUITests.swift Tests/NopeCoreTests/LevelTests.swift \
  manual/en/level.md docs/TESTING.md CHANGELOG.md; do
  check "the rules allow $path" "$(rule "$path")" True
done

# --- The probe -----------------------------------------------------------------------------------
cat >"$work/gh" <<'EOF'
#!/usr/bin/env bash
[[ $* == "api repos/Photivra/nope-camera/issues/12/labels?per_page=100 --jq .[].name" && -z ${FAKE_FAIL:-} ]] || exit 1
printf '%s\n' ${FAKE_LABELS-hot-release}
EOF
chmod +x "$work/gh"
head=$hot_head
probe() {
  (cd "$repo" && NOPE_CI_EVENT=${EVENT:-pull_request} NOPE_CI_BASE_REF=${BASE_REF:-main} NOPE_CI_PR=${PR-12} BASE_SHA=$base \
    NOPE_HEAD_SHA=${HEAD_SHA:-$head} GITHUB_REPOSITORY=${REPO-Photivra/nope-camera} NOPE_GH="$work/gh" \
    GITHUB_STEP_SUMMARY="$work/summary" scripts/hot-release-probe.sh)
}
expect() { # expect <name> <want hot> <text in the summary>
  : >"$work/summary"
  local out
  out=$(probe)
  if [[ $(line hot <<<"$out") == "$2" && $(grep -c '' <<<"$out") -eq 6 ]] && grep -qF -- "$3" "$work/summary" \
    && { [[ $2 == true ]] || ! grep -qE '^hot_[a-z_]+=.' <<<"$out"; }; then ok "probe: $1"
  else bad "probe: $1" "$out"$'\n'"$(cat "$work/summary")"; fi
}
expect "the label and a change that qualifies" true "A hot release run: reduced, by the label hot-release."
out=$(probe)
if [[ $(line hot_matrix <<<"$out") == '{"include": [{"device": "iPhone 18 Pro"'* && $(line hot_watch <<<"$out") == false ]]; then ok "probe: it gives the jobs and the watch choice"
else bad "probe: it gives the jobs and the watch choice" "$out"; fi
if [[ -n $(line hot_note_iphone <<<"$out") && -n $(line hot_note_ipad <<<"$out") && -n $(line hot_note_watch <<<"$out") ]]; then ok "probe: it gives each check's note"
else bad "probe: it gives each check's note" "$out"; fi
FAKE_LABELS="bug" expect "no label" false "hasn't the label hot-release"
FAKE_LABELS="not-hot-release" expect "a label that only contains the name" false "hasn't the label hot-release"
FAKE_LABELS="hot-release ci:full" expect "ci:full wins" false "ci:full asks for the full run"
FAKE_FAIL=1 expect "labels that can't be read" false "couldn't be read"
EVENT=push expect "a push to main" false "Not a pull request"
BASE_REF=int-1.2.0 expect "a pull request to another branch" false "Not a pull request to main"
PR='' expect "no pull request number" false "No pull request to read"
REPO='' expect "no repository" false "No pull request to read"
HEAD_SHA=x expect "no head commit" false "No base or head commit"
release 1.3.0 App/NopeUI/LevelView.swift
expect "the label on a change that doesn't qualify" false "doesn't qualify: a hot release is a later patch version"
echo 'raise SystemExit(3)' >"$repo/scripts/hot_release.py"
expect "a decision that can't run" false "The hot release decision failed"

# --- build.yml: what a hot run replaces, what it reports, and what it leaves alone ---------------
workflow=$here/../.github/workflows/build.yml
job_text() { awk -v j="  $1:" '$0 == j { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$workflow"; }
holds() { # holds <name> <job> <text>
  if grep -qF -- "$3" <<<"$(job_text "$2")"; then ok "build.yml: $1"; else bad "build.yml: $1"; fi
}
holds "the scope job runs the probe" scope 'run: scripts/hot-release-probe.sh >> "$GITHUB_OUTPUT"'
holds "a hot run isn't a test-only fix too" scope "if: steps.hot.outputs.hot != 'true'"
for job in ui-tests-shard ui-tests-ipad-shard; do holds "$job is skipped on a hot run" "$job" "&& needs.scope.outputs.hot != 'true' &&"; done
for job in ui-build-watch ui-tests-watch-run ui-tests-watch-again; do
  holds "$job runs on a hot run only when the watch tests do" "$job" "&& (needs.scope.outputs.hot != 'true' || needs.scope.outputs.hot_watch == 'true') &&"
done
holds "the hot tests run only on a hot run" ui-tests-hot "&& needs.scope.outputs.hot == 'true' &&"
for job in ui-tests ui-tests-ipad; do
  holds "$job reports the hot tests on a hot run" "$job" "SHARDS: \${{ needs.scope.outputs.hot == 'true' && needs.ui-tests-hot.result || "
  if grep -qE '^    needs: \[.*, ui-tests-hot\]$' <<<"$(job_text "$job")"; then ok "build.yml: $job waits for the hot tests"; else bad "build.yml: $job waits for the hot tests"; fi
done
for pair in ui-tests:iphone ui-tests-ipad:ipad ui-tests-watch:watch; do
  holds "${pair%:*} says what a hot run skipped" "${pair%:*}" "NOPE_HOT_NOTE: \${{ needs.scope.outputs.hot_note_${pair#*:} }}"
done
for job in c2pa-lib release-checks unit-tests-run ui-build file-compat docs-run; do
  if grep -q 'outputs\.hot' <<<"$(job_text "$job")"; then bad "build.yml: $job still runs on a hot run"; else ok "build.yml: $job still runs on a hot run"; fi
done

if ((failures)); then echo "$failures case(s) failed"; exit 1; fi
echo "all hot release tests passed"
