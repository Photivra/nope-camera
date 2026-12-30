#!/usr/bin/env bash
# Tests for scripts/ci-scope.sh, scripts/ci-scope-rules.txt and scripts/ci-required.sh, and a
# check that every job of .github/workflows/build.yml follows the scope rule (docs/TESTING.md,
# "Which changes run which jobs"). Each scope case makes commits in a small repository and checks
# the script's output and summary. Nothing is built and nothing is sent to GitHub: the labels are
# read from a stand-in for gh.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
failures=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; shift; for line in "$@"; do echo "     $line"; done; failures=$((failures + 1)); }

# --- A repository to make changes in ------------------------------------------------------------
repo=$work/repo
mkdir -p "$repo/scripts" "$repo/docs" "$repo/Sources/NopeKit" "$repo/store" "$repo/site"
cp "$here/ci-scope.sh" "$here/ci-scope-rules.txt" "$repo/scripts/"
echo doc >"$repo/docs/guide.md"; echo src >"$repo/Sources/NopeKit/A.swift"
echo store >"$repo/store/description.txt"; echo site >"$repo/site/index.html"
echo readme >"$repo/README.md"
g() { git -C "$repo" -c user.name=Test -c user.email=test@example.com -c commit.gpgsign=false "$@"; }
g init -q -b main
g add -A && g commit -q -m base
start=$(g rev-parse HEAD)

# change <file>…: on a new commit from the start, writes each file (creating its folder). Prints
# nothing; sets `tip`.
change() {
  g checkout -q --detach "$start"
  local f
  for f in "$@"; do mkdir -p "$repo/$(dirname "$f")"; echo "changed $RANDOM" >>"$repo/$f"; done
  g add -A && g commit -q -m change
  tip=$(g rev-parse HEAD)
}

# scope <name> <want: true|false> <base> <head> [VAR=value…]: runs the script as a pull request
# from "feature" to "int-1.1.0" unless the variables say otherwise, and checks its output.
scope() {
  local name=$1 want=$2 base=$3 head=$4 out
  shift 4
  : >"$work/summary"
  out=$(cd "$repo" && env -u NOPE_CI_PR -u NOPE_CI_FULL_LABEL NOPE_CI_EVENT=pull_request NOPE_CI_BASE_REF=int-1.1.0 \
    NOPE_CI_HEAD_REF=feature GITHUB_STEP_SUMMARY="$work/summary" "$@" scripts/ci-scope.sh "$base" "$head" 2>"$work/stderr") || true
  if [[ $out == "app=$want" ]]; then ok "$name: app=$want"; else bad "$name" "expected app=$want, got: $out" "$(cat "$work/summary")"; fi
}
summary_has() { # summary_has <name> <text>
  if grep -qF -- "$2" "$work/summary"; then ok "$1"; else bad "$1" "no \"$2\" in the summary:" "$(cat "$work/summary")"; fi
}
summary_lacks() {
  if grep -qF -- "$2" "$work/summary"; then bad "$1" "\"$2\" is in the summary"; else ok "$1"; fi
}

# --- ci-scope.sh: the groups ----------------------------------------------------------------------
change docs/guide.md README.md docs/design/new.svg llms.txt
scope "documents only" false "$start" "$tip"
summary_has "the summary lists a path with its group" "docs  docs/guide.md"
summary_has "the summary gives the reason" "Light run: only documents, store text or the site changed."
summary_has "the summary counts the groups" "Changed paths: 4 (app: 0, ci: 0, docs: 4, store: 0, site: 0, none: 0)"

change store/description.txt; scope "store text only" false "$start" "$tip"
change site/index.html; scope "site only" false "$start" "$tip"
change docs/a.md store/b.txt site/c.html; scope "documents, store text and the site" false "$start" "$tip"

change Sources/NopeKit/A.swift
scope "app code only" true "$start" "$tip"
summary_has "the summary says why the run is full" "Full run: 1 changed paths are app code, CI and scripts, or in no group (app: 1, ci: 0, none: 0)."

change docs/guide.md Sources/NopeKit/A.swift; scope "documents and app code" true "$start" "$tip"
change docs/guide.md .gitignore; scope "a path in no group" true "$start" "$tip"
summary_has "a path in no group is shown as none" "none  .gitignore"
change .github/workflows/build.yml; scope "a CI file" true "$start" "$tip"
change scripts/check-repo.sh; scope "a script" true "$start" "$tip"
change scripts/preview-site.sh; scope "the site's preview script alone" false "$start" "$tip"
summary_has "the preview script is in the site group" "site  scripts/preview-site.sh"
change scripts/preview-site.sh scripts/check-repo.sh; scope "the site's preview script and another script" true "$start" "$tip"
# The scripts that only the website or the store text use (issue #280).
for f in build-site.py check-site.sh site_api.py site_checks.py site_manual.py site_release_guard.py site_style_chart.py site_file_data.py test-check-site.sh test_check_site.py test_site_api.py test_site_style_chart.py test_site_file_data.py; do
  change "scripts/$f"; scope "the site script $f alone" false "$start" "$tip"
  summary_has "$f is in the site group" "site  scripts/$f"
done
for f in check-store.sh test-check-store.sh; do
  change "scripts/$f"; scope "the store script $f alone" false "$start" "$tip"
  summary_has "$f is in the store group" "store scripts/$f"
done
change scripts/build-site.py scripts/test_check_site.py site/index.html store/description.txt
scope "site scripts with the site and store text (as in #278)" false "$start" "$tip"
change scripts/build-site.py Sources/NopeKit/A.swift; scope "a site script and an app file" true "$start" "$tip"
change scripts/check-store.sh scripts/check-repo.sh; scope "a store script and another script" true "$start" "$tip"
change scripts/site_checks_extra.py; scope "a new script whose name starts like a site script" true "$start" "$tip"
change docs/Localizable.xcstrings; scope "a string catalog under docs/" true "$start" "$tip"
change docs/api/NopeKit/index.md; scope "docs/api" true "$start" "$tip"
change docs/design/tokens.md; scope "the design tokens the unit tests read" true "$start" "$tip"
change LICENSE; scope "LICENSE, which a unit test compares" true "$start" "$tip"
change manual/facts.json; scope "the manual's facts, which a unit test reads" true "$start" "$tip"
change manual/en-US/take-a-photo.md; scope "a manual topic, Markdown the app's Help is built from" true "$start" "$tip"
change NOTICE; scope "NOTICE, which a unit test compares" true "$start" "$tip"
change docs/NopeKit.docc/Intro.md; scope "a .docc catalog outside Sources/" true "$start" "$tip"
change docs/Media.xcassets/Contents.json; scope "an asset catalog outside App/" true "$start" "$tip"
change Package.resolved; scope "Package.resolved" true "$start" "$tip"
change docs/Sources/notes.md docs/about-Sources.md docs/App/x.md; scope "documents whose paths contain Sources and App" false "$start" "$tip"
change Sources/NopeKit/README.md; scope "a Markdown file in Sources/" true "$start" "$tip"
# What the package-consumer and example-app jobs read (issues #202, #206): each is a full run,
# so the jobs run for it.
change Package.swift; scope "Package.swift" true "$start" "$tip"
change Tools/PackageConsumer/Sources/PackageConsumer/ConsumerCamera.swift; scope "the outside consumer's source" true "$start" "$tip"
change Tools/PackageConsumer/Package.swift; scope "the outside consumer's manifest" true "$start" "$tip"
change Examples/ExampleCamera/ExampleCamera/ExampleApp.swift; scope "the example app's source" true "$start" "$tip"
summary_has "the example app is in the app group" "app   Examples/ExampleCamera/ExampleCamera/ExampleApp.swift"
change Examples/ExampleCamera/README.md; scope "a Markdown file in Examples/" true "$start" "$tip"
summary_has "a Markdown file in Examples/ is in the app group" "app   Examples/ExampleCamera/README.md"
change Examples/ExampleCamera/ExampleCamera.xcodeproj/project.pbxproj; scope "the example's project" true "$start" "$tip"
change scripts/check-brand.sh; scope "the brand check" true "$start" "$tip"
change scripts/third_party_notices.py; scope "the notices script the example's build runs" true "$start" "$tip"
change docs/Examples/notes.md; scope "a document whose path contains Examples" false "$start" "$tip"

# A moved file counts at its old and new path.
g checkout -q --detach "$start"; mkdir -p "$repo/Sources/Moved"; g mv docs/guide.md Sources/Moved/guide.md
g commit -q -m move; tip=$(g rev-parse HEAD)
scope "a file moved from docs/ to Sources/" true "$start" "$tip"
summary_has "the moved file's old path is listed" "docs  docs/guide.md"
summary_has "the moved file's new path is listed" "app   Sources/Moved/guide.md"

g checkout -q --detach "$start"; g rm -q docs/guide.md; g commit -q -m delete; tip=$(g rev-parse HEAD)
scope "a deleted document" false "$start" "$tip"
g checkout -q --detach "$start"; g rm -q Sources/NopeKit/A.swift; g commit -q -m delete; tip=$(g rev-parse HEAD)
scope "a deleted source file" true "$start" "$tip"

# --- ci-scope.sh: when the diff can't decide ------------------------------------------------------
g checkout -q --detach "$start"; g commit -q --allow-empty -m empty; tip=$(g rev-parse HEAD)
scope "an empty diff" true "$start" "$tip"
summary_has "an empty diff says so" "Full run: the diff is empty."
change docs/guide.md
scope "a missing base commit" true 0123456789abcdef0123456789abcdef01234567 "$tip"
summary_has "a missing base says so" "Full run: the base commit is missing."
scope "a missing head commit" true "$start" 0123456789abcdef0123456789abcdef01234567
scope "a base that is an option" true --output=/dev/null "$tip"
g checkout -q --orphan unrelated; g rm -rq --cached . >/dev/null; echo x >"$repo/docs/other.md"; g add docs/other.md
g commit -q -m unrelated; other=$(g rev-parse HEAD); g checkout -q -f --detach "$start"
scope "a base with no common ancestor" true "$other" "$tip"
scope "no arguments" true "" "" ; (cd "$repo" && NOPE_CI_EVENT=pull_request scripts/ci-scope.sh >"$work/out" 2>/dev/null) || true
if [[ $(cat "$work/out") == app=true ]]; then ok "no arguments at all: app=true"; else bad "no arguments at all" "$(cat "$work/out")"; fi

# The rules are the base commit's. rules_scope <name> <want> <text in the summary> <rules, or "-" for
# no file>: a documents change on a base with those rules.
rules_scope() {
  local first=$start
  g checkout -q --detach "$first"
  if [[ $4 == - ]]; then g rm -q scripts/ci-scope-rules.txt; else printf '%b' "$4" >"$repo/scripts/ci-scope-rules.txt"; g add -A; fi
  g commit -q -m rules
  start=$(g rev-parse HEAD)
  change docs/guide.md
  scope "$1" "$2" "$start" "$tip"
  summary_has "$1: the summary says why" "$3"
  start=$first
}
rules_scope "good rules at the base" false "Light run" 'docs docs/*\n'
rules_scope "a bad line in the rules file" true "isn't \"<group> <pattern>\"" 'docs docs/*\nbogus line with three words\n'
rules_scope "an unknown group in the rules file" true "isn't \"<group> <pattern>\"" 'docs docs/*\nunknown docs/*\n'
rules_scope "a rules file with no rules" true "has no rules" '# only comments\n'
rules_scope "no rules file" true "the base commit's rules file scripts/ci-scope-rules.txt can't be read" -
# A change to the rules doesn't decide its own run.
change Sources/NopeKit/A.swift
printf 'docs *\n' >"$repo/scripts/ci-scope-rules.txt"; g commit -q -a --amend -m "app code and a rule for it"; tip=$(g rev-parse HEAD)
scope "a change that also edits the rules" true "$start" "$tip"
summary_has "the edited rules file is a script" "ci    scripts/ci-scope-rules.txt"
g checkout -q --detach "$start"

# --- ci-scope.sh: the events, branches and labels -------------------------------------------------
change docs/guide.md
scope "a push" true "$start" "$tip" NOPE_CI_EVENT=push
summary_has "a push says why" "Full run: the event isn't a pull request"
scope "no event" true "$start" "$tip" NOPE_CI_EVENT=
for branch in release-1.1.0 release/1.1.0 int-1.1.0; do
  scope "the release pull request from $branch" true "$start" "$tip" NOPE_CI_BASE_REF=main NOPE_CI_HEAD_REF="$branch"
done
scope "a release-named branch to another base" false "$start" "$tip" NOPE_CI_BASE_REF=int-1.1.0 NOPE_CI_HEAD_REF=release-1.1.0
scope "a documents pull request to main" false "$start" "$tip" NOPE_CI_BASE_REF=main NOPE_CI_HEAD_REF=plan-1.1.0
scope "a branch that only contains int-" false "$start" "$tip" NOPE_CI_BASE_REF=main NOPE_CI_HEAD_REF=docs-int-1
scope "the label ci:full in the event" true "$start" "$tip" NOPE_CI_FULL_LABEL=true
summary_has "the label says why" "Full run: the pull request has the label ci:full."
scope "no ci:full label in the event" false "$start" "$tip" NOPE_CI_FULL_LABEL=false

# The labels read again: a stand-in for gh prints FAKE_LABELS, or fails when it is "fail".
cat >"$work/gh" <<'EOF'
#!/usr/bin/env bash
[[ ${FAKE_LABELS:-} != fail ]] || exit 1
[[ $1 == api && $2 == repos/Photivra/nope-camera/issues/7/labels?per_page=100 ]] || { echo "unexpected: $*" >&2; exit 1; }
printf '%b' "${FAKE_LABELS:-}"
EOF
chmod +x "$work/gh"
live=(NOPE_GH="$work/gh" GITHUB_REPOSITORY=Photivra/nope-camera NOPE_CI_PR=7)
scope "the label ci:full added after the event" true "$start" "$tip" "${live[@]}" FAKE_LABELS='documentation\nci:full\n'
scope "other labels only" false "$start" "$tip" "${live[@]}" FAKE_LABELS='documentation\nci:fullish\n'
scope "no labels" false "$start" "$tip" "${live[@]}" FAKE_LABELS=
scope "labels that can't be read" true "$start" "$tip" "${live[@]}" FAKE_LABELS=fail
summary_has "unreadable labels say so" "Full run: the pull request's labels couldn't be read."
scope "a pull request number that isn't a number" true "$start" "$tip" "${live[@]}" NOPE_CI_PR='7;x' FAKE_LABELS=

# --- ci-scope.sh: untrusted path names ------------------------------------------------------------
g checkout -q --detach "$start"
# shellcheck disable=SC2016 # the $(…) and `…` are meant literally: they must never run.
nasty1='docs/a file with spaces $(touch PWNED) `touch PWNED2`; rm -rf x.md'
nasty2=$'docs/line\nbreak\n```\napp=true.md'
nasty3='docs/-dash *star* ?q [b] "quote" '"'single'"'.md'
for f in "$nasty1" "$nasty2" "$nasty3"; do printf 'x\n' >"$repo/$f"; done
g add -A && g commit -q -m nasty; tip=$(g rev-parse HEAD)
scope "paths with spaces, a newline and shell characters" false "$start" "$tip"
if [[ -e $repo/PWNED || -e $repo/PWNED2 ]]; then bad "a path name is never run"; else ok "a path name is never run"; fi
summary_has "a path with a newline is listed escaped, on one line" "docs  \$'docs/line\\nbreak\\n"
if [[ $(grep -c '^```' "$work/summary") == 2 ]]; then ok "a path can't close the code block"; else bad "a path can't close the code block" "$(cat "$work/summary")"; fi
if grep -q '^app=' "$work/summary"; then bad "a path can't start a line app="; else ok "a path can't start a line app="; fi
g checkout -q --detach "$start"; printf 'x\n' >"$repo/$nasty2"; echo y >>"$repo/Sources/NopeKit/A.swift"
g add -A && g commit -q -m nasty-app; tip=$(g rev-parse HEAD)
scope "a newline path with app code" true "$start" "$tip"

# --- ci-scope.sh: more than 200 paths -------------------------------------------------------------
g checkout -q --detach "$start"; mkdir -p "$repo/docs/many"
for i in $(seq 1 250); do echo "$i" >"$repo/docs/many/$i.md"; done
g add -A && g commit -q -m many; tip=$(g rev-parse HEAD)
scope "250 documents" false "$start" "$tip"
listed=$(awk '/^```text/{f=1; next} /^```/{f=0} f' "$work/summary" | wc -l | tr -d ' ')
if [[ $listed == 200 ]]; then ok "at most 200 paths are listed"; else bad "at most 200 paths are listed" "listed $listed"; fi
summary_has "the paths not listed are counted" "50 more paths aren't listed."
summary_has "every path is counted" "Changed paths: 250"

# --- ci-scope.sh: the output is one line ----------------------------------------------------------
change docs/guide.md
lines=$(cd "$repo" && NOPE_CI_EVENT=pull_request GITHUB_STEP_SUMMARY="$work/summary" scripts/ci-scope.sh "$start" "$tip" | wc -l | tr -d ' ')
if [[ $lines == 1 ]]; then ok "the output is one line"; else bad "the output is one line" "got $lines lines"; fi
(cd "$repo" && env -u GITHUB_STEP_SUMMARY NOPE_CI_EVENT=pull_request scripts/ci-scope.sh "$start" "$tip" >"$work/out" 2>"$work/stderr")
if [[ $(cat "$work/out") == app=false ]] && grep -qF "CI scope: light run" "$work/stderr"; then
  ok "without GITHUB_STEP_SUMMARY the summary goes to standard error"
else
  bad "without GITHUB_STEP_SUMMARY the summary goes to standard error" "$(cat "$work/out")"
fi

# --- ci-required.sh -------------------------------------------------------------------------------
cp "$here/ci-required.sh" "$repo/scripts/"
cat >"$repo/scripts/check-owner-mac-proof.sh" <<'EOF'
#!/usr/bin/env bash
echo "proof check: $*"
[[ $2 == success ]]
EOF
chmod +x "$repo/scripts/check-owner-mac-proof.sh"

# required <name> <want: pass|fail> <text in the output> <arguments…>
required() {
  local name=$1 want=$2 text=$3 got
  shift 3
  : >"$work/summary"
  if (cd "$repo" && GITHUB_STEP_SUMMARY="$work/summary" scripts/ci-required.sh "$@") >"$work/out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got != "$want" ]]; then
    bad "required: $name" "expected $want, got $got" "$(cat "$work/out")"
  elif ! grep -qF -- "$text" "$work/out"; then
    bad "required: $name" "no \"$text\" in the output" "$(cat "$work/out")"
  else
    ok "required: $name ($want)"
  fi
}
required "the work passed" pass "Ran and passed." unit-tests success true success
required "the work passed, no scope output" pass "Ran and passed." unit-tests failure "" success
required "several work jobs passed" pass "Ran and passed." unit-tests success true success success
required "not needed" pass "Not needed for this change: only documents, store text or the site changed" docs success false skipped
required "not needed, several jobs" pass "Not needed for this change" unit-tests success false skipped skipped
required "the work failed" fail "failed" unit-tests success true failure
required "the work was canceled" fail "failed" unit-tests success true cancelled
required "one of several failed" fail "failed" unit-tests success true success failure
required "skipped on a full run" fail "failed" unit-tests success true skipped
required "skipped when the scope failed" fail "failed" unit-tests failure "" skipped
required "skipped when the scope was canceled" fail "failed" unit-tests cancelled "" skipped
required "skipped with app=false from a failed scope" fail "failed" unit-tests failure false skipped
required "failed although the scope said app=false" fail "failed" unit-tests success false failure
required "canceled although the scope said app=false" fail "failed" unit-tests success false cancelled
required "an unknown result" fail "failed" unit-tests success true neutral
required "an unknown result with app=false" fail "failed" unit-tests success false neutral
required "an unknown scope output" fail "failed" unit-tests success maybe skipped
required "the summary gets the line" pass "Ran and passed." docs success true success
if grep -qF "Ran and passed." "$work/summary"; then ok "required: the line is in the job summary"; else bad "required: the line is in the job summary"; fi
required "too few arguments" fail "usage" unit-tests success true
required "a check name with spaces" fail "check name" "unit tests" success true success

proof=(--or-owner-mac-proof)
required "UI: not needed, no proof asked for" pass "Not needed for this change" "${proof[@]}" ui-tests success false skipped
if grep -qF "proof check" "$work/out"; then bad "UI: the proof check isn't run when not needed"; else ok "UI: the proof check isn't run when not needed"; fi
required "UI: the shards passed" pass "proof check: ui-tests success" "${proof[@]}" ui-tests success true success
required "UI: a shard failed goes to the proof check" fail "proof check: ui-tests-ipad failure" "${proof[@]}" ui-tests-ipad success true failure
required "UI: skipped on a full run goes to the proof check" fail "proof check: ui-tests-watch skipped" "${proof[@]}" ui-tests-watch success true skipped
required "UI: canceled with app=false goes to the proof check" fail "proof check: ui-tests cancelled" "${proof[@]}" ui-tests success false cancelled
required "UI: an unknown result goes as failure" fail "proof check: ui-tests failure" "${proof[@]}" ui-tests success true neutral
required "UI: the scope failed and the shards passed" pass "proof check: ui-tests success" "${proof[@]}" ui-tests failure "" success

# A hot release run: a pass says that it was reduced and what it skipped; nothing else changes.
hot() { NOPE_HOT_NOTE="16 of 836 UI tests ran." required "$@"; }
hot "UI: a hot run that passed says it was reduced" pass "passed, reduced for a hot release" "${proof[@]}" ui-tests success true success
for text in "16 of 836 UI tests ran." "This is not a full pass"; do
  if grep -qF "$text" "$work/summary" && ! grep -qF "proof check" "$work/out"; then ok "UI: the hot run's summary says: $text"; else bad "UI: the hot run's summary says: $text"; fi
done
hot "UI: a hot run that failed goes to the proof check" fail "proof check: ui-tests failure" "${proof[@]}" ui-tests success true failure
hot "UI: hot tests that didn't run go to the proof check" fail "proof check: ui-tests-ipad skipped" "${proof[@]}" ui-tests-ipad success true skipped
hot "a check other than the UI's ignores the note" pass "Ran and passed." docs success true success

# A run with a UI test plan: the note is written whatever the result, and decides nothing.
planned() { NOPE_PLAN_NOTE="3 of 858 UI tests ran now." required "$@"; }
planned "UI: a planned run that passed goes to the proof check" pass "proof check: ui-tests success" "${proof[@]}" ui-tests success true success
if grep -qF "3 of 858 UI tests ran now." "$work/summary"; then ok "UI: the summary says what a planned run rests on"; else bad "UI: the summary says what a planned run rests on"; fi
planned "UI: a planned run that failed goes to the proof check" fail "proof check: ui-tests failure" "${proof[@]}" ui-tests success true failure
if grep -qF "3 of 858 UI tests ran now." "$work/summary"; then ok "UI: so does the summary of one that failed"; else bad "UI: so does the summary of one that failed"; fi
planned "a check other than the UI's ignores the plan" pass "Ran and passed." docs success true success
if grep -qF "3 of 858" "$work/summary"; then bad "the other check's summary has no plan"; else ok "the other check's summary has no plan"; fi

# --- build.yml: every job follows the scope rule --------------------------------------------------
# check_workflow <file>: every job but `scope` needs `scope`. A job that does work runs only when
# `!cancelled()` and the scope didn't say app=false; a reporting job runs `if: always()` and
# decides its check with scripts/ci-required.sh. The required checks are reporting jobs.
check_workflow() {
  awk '
    function finish() {
      if (job == "") return
      print job "\037" needs "\037" cond "\037" reports
    }
    /^jobs:/ { in_jobs = 1; next }
    in_jobs && /^[^ #]/ { finish(); job = ""; in_jobs = 0 }
    in_jobs && /^  [A-Za-z0-9_-]+:[[:space:]]*$/ {
      finish(); job = $1; sub(/:$/, "", job); needs = ""; cond = ""; reports = "no"; in_needs = 0; next
    }
    in_jobs && job != "" && /^    needs:/ { needs = $0; sub(/^    needs:[[:space:]]*/, "", needs); in_needs = (needs == ""); next }
    in_jobs && job != "" && in_needs && /^      - / { item = $0; sub(/^      - /, "", item); needs = needs " " item; next }
    in_jobs && job != "" && /^    [a-z]/ { in_needs = 0 }
    in_jobs && job != "" && /^    if:/ { cond = $0; sub(/^    if:[[:space:]]*/, "", cond) }
    in_jobs && job != "" && /scripts\/ci-required\.sh / && !/--setup-outcome/ { reports = "yes" }
    END { finish() }
  ' "$1" >"$work/jobs"
  local problems=() job needs cond reports names=" "
  while IFS=$'\037' read -r job needs cond reports; do
    names+="$job "
    [[ $job == scope ]] && { [[ -z $needs ]] || problems+=("scope must not need another job"); continue; }
    [[ " $(tr -d '[],' <<<"$needs") " == *" scope "* ]] || problems+=("$job doesn't need scope")
    if [[ $reports == yes ]]; then
      [[ $cond == "always()" ]] || problems+=("$job reports with scripts/ci-required.sh but doesn't run if: always()")
    else
      [[ $cond == *"!cancelled()"* && $cond == *"needs.scope.outputs.app != 'false'"* ]] \
        || problems+=("$job does work but its if: doesn't skip it on app=false: ${cond:-none}")
    fi
  done <"$work/jobs"
  [[ $names == *" scope "* ]] || problems+=("there is no scope job")
  local name
  for name in unit-tests docs ui-tests ui-tests-ipad ui-tests-watch; do
    grep -q "^$name"$'\037'".*"$'\037'"yes\$" "$work/jobs" || problems+=("$name must be a reporting job (scripts/ci-required.sh)")
  done
  # The builds with no Simulator (issues #202, #206) are work jobs: they run on every full run.
  for name in package-consumer example-app; do
    grep -q "^$name"$'\037'".*"$'\037'"no\$" "$work/jobs" || problems+=("$name must be a work job of build.yml")
  done
  if ((${#problems[@]} > 0)); then printf '%s\n' "${problems[@]}"; return 1; fi
}

workflow=$root/.github/workflows/build.yml
if out=$(check_workflow "$workflow"); then
  ok "build.yml: every job needs scope and is a work job or a reporting job ($(wc -l <"$work/jobs" | tr -d ' ') jobs)"
else
  bad "build.yml: every job needs scope and is a work job or a reporting job" "$out"
fi

# The check itself finds a job that escapes the rule.
expect_workflow_fails() { # expect_workflow_fails <name> <file>
  if out=$(check_workflow "$2"); then bad "the workflow check finds $1"; else ok "the workflow check finds $1 (${out//$'\n'/; })"; fi
}
cp "$workflow" "$work/no-scope.yml"
printf '\n  extra:\n    name: extra\n    needs: release-checks\n    runs-on: xcode-27\n    steps:\n      - run: true\n' >>"$work/no-scope.yml"
expect_workflow_fails "a job that doesn't need scope" "$work/no-scope.yml"
cp "$workflow" "$work/no-gate.yml"
printf '\n  extra:\n    name: extra\n    needs: [scope, release-checks]\n    runs-on: xcode-27\n    steps:\n      - run: true\n' >>"$work/no-gate.yml"
expect_workflow_fails "a work job without the app=false condition" "$work/no-gate.yml"
cp "$workflow" "$work/list-needs.yml"
printf '\n  extra:\n    name: extra\n    needs:\n      - release-checks\n    if: always()\n    runs-on: xcode-27\n    steps:\n      - run: true\n' >>"$work/list-needs.yml"
expect_workflow_fails "a job whose needs list leaves out scope" "$work/list-needs.yml"
sed 's#scripts/ci-required.sh unit-tests #scripts/check-something.sh unit-tests #' "$workflow" >"$work/no-report.yml"
expect_workflow_fails "a required check that stops reporting" "$work/no-report.yml"
sed "s#if: always()#if: success()#" "$workflow" >"$work/not-always.yml"
expect_workflow_fails "a reporting job that doesn't always run" "$work/not-always.yml"
awk '/^  example-app:$/ { skip = 1 } /^  # The UI tests are built once/ { skip = 0 } !skip' "$workflow" >"$work/no-example.yml"
expect_workflow_fails "a missing example-app job" "$work/no-example.yml"

if ((failures > 0)); then echo "$failures failed"; exit 1; fi
echo "all passed"
