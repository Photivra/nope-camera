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
for f in build-site.py check-site.sh site_checks.py site_manual.py site_release_guard.py test-check-site.sh test_check_site.py; do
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

# A rules file the script can't use is a full run.
change docs/guide.md
cp "$repo/scripts/ci-scope-rules.txt" "$work/rules.txt"
echo "bogus line with three words" >>"$repo/scripts/ci-scope-rules.txt"
scope "a bad line in the rules file" true "$start" "$tip"
cp "$work/rules.txt" "$repo/scripts/ci-scope-rules.txt"
echo "unknown docs/*" >>"$repo/scripts/ci-scope-rules.txt"
scope "an unknown group in the rules file" true "$start" "$tip"
printf '# only comments\n' >"$repo/scripts/ci-scope-rules.txt"
scope "a rules file with no rules" true "$start" "$tip"
rm "$repo/scripts/ci-scope-rules.txt"
scope "no rules file" true "$start" "$tip"
cp "$work/rules.txt" "$repo/scripts/ci-scope-rules.txt"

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
required "several work jobs passed" pass "Ran and passed." oldest-os success true success success success
required "not needed" pass "Not needed for this change: only documents, store text or the site changed" docs success false skipped
required "not needed, several jobs" pass "Not needed for this change" oldest-os success false skipped skipped skipped
required "the work failed" fail "failed" unit-tests success true failure
required "the work was canceled" fail "failed" unit-tests success true cancelled
required "one of several failed" fail "failed" oldest-os success true success failure success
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

# Decision 86 (`oldest-os`, --runner-setup): a job whose Simulator could not be made ready, with no
# test started, passes with a warning on an ordinary pull request and fails on a release pull
# request, on a push to main and without an event.
pr=(NOPE_CI_EVENT=pull_request NOPE_CI_BASE_REF=main NOPE_CI_HEAD_REF=feature)
setup() { # setup <name> <want> <text> <event variables…> -- <setup states> <work results…>
  local name=$1 want=$2 text=$3 vars=()
  shift 3
  while [[ $1 != -- ]]; do vars+=("$1"); shift; done
  shift
  local states=$1
  shift
  env ${vars[@]+"${vars[@]}"} bash -c "$(declare -f required bad ok); repo='$repo' work='$work' failures=0; required \"\$@\"; exit \$failures" \
    _ "$name" "$want" "$text" --runner-setup "$states" oldest-os success true "$@" || failures=$((failures + 1))
}
setup "86: setup failed on an ordinary pull request passes with a warning" pass "::warning::oldest-os: runner problem" \
  "${pr[@]}" -- "ready,failed,ready" success failure success
setup "86: the warning names the runner problem in the summary" pass "passed with a warning" \
  "${pr[@]}" -- "failed,failed,failed" failure failure failure
setup "86: a pull request to int-1.1.0 is ordinary" pass "passed with a warning" \
  NOPE_CI_EVENT=pull_request NOPE_CI_BASE_REF=int-1.1.0 NOPE_CI_HEAD_REF=n110-U2 -- ",failed," success failure success
setup "86: setup failed on the release pull request (int-*) fails" fail "A release pull request and a push to main need" \
  NOPE_CI_EVENT=pull_request NOPE_CI_BASE_REF=main NOPE_CI_HEAD_REF=int-1.1.0 -- "ready,failed,ready" success failure success
setup "86: setup failed on a release-* pull request fails" fail "Runner problem, not a test failure" \
  NOPE_CI_EVENT=pull_request NOPE_CI_BASE_REF=main NOPE_CI_HEAD_REF=release-1.1.0 -- "failed,," failure success success
setup "86: setup failed on a release/* pull request fails" fail "Runner problem, not a test failure" \
  NOPE_CI_EVENT=pull_request NOPE_CI_BASE_REF=main NOPE_CI_HEAD_REF=release/1.1.0 -- "failed,," failure success success
setup "86: setup failed on a push to main fails" fail "Runner problem, not a test failure" \
  NOPE_CI_EVENT=push NOPE_CI_BASE_REF= NOPE_CI_HEAD_REF= -- "ready,ready,failed" success success failure
setup "86: setup failed without an event fails" fail "Runner problem, not a test failure" \
  -- "ready,ready,failed" success success failure
setup "86: a test failure fails an ordinary pull request" fail "The work jobs' results are" \
  "${pr[@]}" -- "ready,ready,ready" success failure success
setup "86: a test failure beside a setup failure fails" fail "The work jobs' results are" \
  "${pr[@]}" -- "failed,ready,ready" failure failure success
setup "86: a setup failure beside a skipped job fails" fail "The work jobs' results are" \
  "${pr[@]}" -- "failed,," failure skipped success
setup "86: a setup failure beside a canceled job fails" fail "The work jobs' results are" \
  "${pr[@]}" -- "failed,," failure cancelled success
setup "86: a setup state on a job that passed changes nothing" pass "Ran and passed." \
  "${pr[@]}" -- "failed,failed,failed" success success success
NOPE_CI_EVENT=pull_request required "86: not needed stays not needed" pass "Not needed for this change" \
  --runner-setup ",," oldest-os success false skipped skipped skipped
setup "86: too few setup states fails" fail "setup states" \
  "${pr[@]}" -- "failed,ready" success failure success

# --setup-outcome: what each oldest-OS job records.
outcome() { # outcome <name> <want> <arguments…> (run in $work/outcome)
  local name=$1 want=$2 got
  shift 2
  : >"$work/outcome-output"
  got=$(cd "$work/outcome" && GITHUB_OUTPUT="$work/outcome-output" "$repo/scripts/ci-required.sh" --setup-outcome "$@" 2>&1) || got="exit $?: $got"
  if [[ $got == "setup=$want" && $(cat "$work/outcome-output") == "setup=$want" ]]; then ok "setup outcome: $name ($want)"
  else bad "setup outcome: $name" "expected setup=$want, got $got"; fi
}
mkdir -p "$work/outcome"
outcome "the Simulator couldn't be added" failed failure skipped "" r.xcresult
outcome "the unit tests said setup failed" failed success failure failed -
outcome "the unit tests failed with a test started" ready success failure "" -
outcome "the tests passed" ready success success "" r.xcresult
outcome "a step before failed and the tests were skipped (a build error)" ready success skipped "" r.xcresult
outcome "UI: no bundle and no per-test result" failed success failure "" r.xcresult
outcome "UI: the lib said setup failed" failed success failure failed r.xcresult
outcome "UI: no bundle, but the lib said the Simulator was ready (the app didn't install)" ready success failure ready r.xcresult
: >"$work/outcome/r-results.jsonl"
outcome "UI: no bundle and an empty per-test result file" failed success failure "" r.xcresult
echo '{"test": "A/testB", "result": "interrupted"}' >"$work/outcome/r-results.jsonl"
outcome "UI: no bundle but a test started" ready success failure "" r.xcresult
rm "$work/outcome/r-results.jsonl"; mkdir "$work/outcome/r.xcresult"
outcome "UI: a bundle: xcodebuild ran on a prepared Simulator" ready success failure "" r.xcresult
if (cd "$work/outcome" && "$repo/scripts/ci-required.sh" --setup-outcome success failure "") >/dev/null 2>&1; then
  bad "setup outcome: too few arguments are refused"
else ok "setup outcome: too few arguments are refused"; fi

# --- build.yml: every job follows the scope rule --------------------------------------------------
# check_workflow <file>: every job but `scope` needs `scope`. A job that does work runs only when
# `!cancelled()` and the scope didn't say app=false; a reporting job runs `if: always()` and
# decides its check with scripts/ci-required.sh. The required checks and `oldest-os` are
# reporting jobs.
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
  for name in unit-tests docs ui-tests ui-tests-ipad ui-tests-watch oldest-os; do
    grep -q "^$name"$'\037'".*"$'\037'"yes\$" "$work/jobs" || problems+=("$name must be a reporting job (scripts/ci-required.sh)")
  done
  if ((${#problems[@]} > 0)); then printf '%s\n' "${problems[@]}"; return 1; fi
}

workflow=$root/.github/workflows/build.yml
if out=$(check_workflow "$workflow"); then
  ok "build.yml: every job needs scope and is a work job or a reporting job ($(wc -l <"$work/jobs" | tr -d ' ') jobs)"
else
  bad "build.yml: every job needs scope and is a work job or a reporting job" "$out"
fi

# Decision 86 in build.yml: each oldest-OS job records its setup outcome in its last step, always,
# and `oldest-os` passes the three outcomes, in the order of its work results, with the event.
job_text() { awk -v j="  $1:" '$0 == j { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$workflow"; }
problems=()
for job in unit-tests-oldest-os ui-tests-oldest-os ui-tests-watch-oldest-os; do
  text=$(job_text "$job")
  grep -qF 'setup: ${{ steps.setup.outputs.setup }}' <<<"$text" || problems+=("$job has no output setup")
  awk '/- name: Record whether the Simulator setup failed/ { on = 1 } on && /id: setup/ { id = 1 } on && /if: always\(\)/ { a = 1 }
       on && /run: scripts\/ci-required\.sh --setup-outcome / { r = 1; exit } END { exit !(id && a && r) }' <<<"$text" \
    || problems+=("$job has no always-run setup step with scripts/ci-required.sh --setup-outcome")
done
text=$(job_text oldest-os)
grep -qF 'SETUP: ${{ needs.unit-tests-oldest-os.outputs.setup }},${{ needs.ui-tests-oldest-os.outputs.setup }},${{ needs.ui-tests-watch-oldest-os.outputs.setup }}' <<<"$text" \
  || problems+=("oldest-os doesn't pass the three setup outcomes in order")
grep -qF 'run: scripts/ci-required.sh --runner-setup "$SETUP" oldest-os "$SCOPE_RESULT" "$SCOPE_APP" "$UNIT" "$UI" "$WATCH"' <<<"$text" \
  || problems+=("oldest-os doesn't decide with --runner-setup and the results in the same order")
for var in NOPE_CI_EVENT NOPE_CI_BASE_REF NOPE_CI_HEAD_REF; do
  grep -q "^          $var: " <<<"$text" || problems+=("oldest-os doesn't pass $var")
done
if ((${#problems[@]} == 0)); then ok "build.yml: the oldest-OS jobs record their setup and oldest-os decides by decision 86"
else bad "build.yml: the oldest-OS jobs record their setup and oldest-os decides by decision 86" "${problems[@]}"; fi

# The check itself finds a job that escapes the rule.
expect_workflow_fails() { # expect_workflow_fails <name> <file>
  if out=$(check_workflow "$2"); then bad "the workflow check finds $1"; else ok "the workflow check finds $1 (${out//$'\n'/; })"; fi
}
cp "$workflow" "$work/no-scope.yml"
printf '\n  extra:\n    name: extra\n    needs: c2pa-lib\n    runs-on: xcode-27\n    steps:\n      - run: true\n' >>"$work/no-scope.yml"
expect_workflow_fails "a job that doesn't need scope" "$work/no-scope.yml"
cp "$workflow" "$work/no-gate.yml"
printf '\n  extra:\n    name: extra\n    needs: [scope, c2pa-lib]\n    runs-on: xcode-27\n    steps:\n      - run: true\n' >>"$work/no-gate.yml"
expect_workflow_fails "a work job without the app=false condition" "$work/no-gate.yml"
cp "$workflow" "$work/list-needs.yml"
printf '\n  extra:\n    name: extra\n    needs:\n      - c2pa-lib\n    if: always()\n    runs-on: xcode-27\n    steps:\n      - run: true\n' >>"$work/list-needs.yml"
expect_workflow_fails "a job whose needs list leaves out scope" "$work/list-needs.yml"
sed 's#scripts/ci-required.sh unit-tests #scripts/check-something.sh unit-tests #' "$workflow" >"$work/no-report.yml"
expect_workflow_fails "a required check that stops reporting" "$work/no-report.yml"
sed "s#if: always()#if: success()#" "$workflow" >"$work/not-always.yml"
expect_workflow_fails "a reporting job that doesn't always run" "$work/not-always.yml"

if ((failures > 0)); then echo "$failures failed"; exit 1; fi
echo "all passed"
