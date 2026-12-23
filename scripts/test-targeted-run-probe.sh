#!/usr/bin/env bash
# Tests for scripts/targeted-run-probe.sh (issue #329): a small repository with a failed UI test and
# a fix of it, and a stand-in for gh that serves the previous head's run, its jobs and the failed
# shards' per-test results. A passing and a failing case for each rule. Nothing reaches GitHub.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
failures=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; [[ -z ${2:-} ]] || printf '%s\n' "$2" | sed 's/^/     /'; failures=$((failures + 1)); }

# The repository: a UI test that fails, then its fix.
repo=$work/repo
mkdir -p "$repo/scripts" "$repo/App/NopeApp" "$repo/App/NopeAppUITests"
cp "$here/targeted-run-probe.sh" "$here/test_only_fix.py" "$here/affected_tests.py" "$here/ui-content-key.sh" "$repo/scripts/"
printf 'tests App/NopeAppUITests/* @self\nfull *\n' >"$repo/scripts/affected-tests-rules.txt"
echo "struct App {}" >"$repo/App/NopeApp/App.swift"
printf 'final class ViewerUITests: XCTestCase {\n    func testCloses() { XCTAssert(false) }\n}\n' >"$repo/App/NopeAppUITests/ViewerUITests.swift"
g() { git -C "$repo" -c user.name=t -c user.email=t@example.invalid "$@"; }
g init -q -b start; g add -A; g commit -qm base
base=$(g rev-parse HEAD)
sed -i.orig 's/false/true/' "$repo/App/NopeAppUITests/ViewerUITests.swift"; rm -f "$repo/App/NopeAppUITests/"*.orig
g commit -qam fix
fix=$(g rev-parse HEAD)
# CI checks out the pull request's merge with its base branch, main_now.
g checkout -q -b main "$base~0"; g commit -q --allow-empty -m "on the base branch"
main_now=$(g rev-parse HEAD)
g merge -q --no-ff -m merge "$fix"

# The failed shard's per-test results, as its artifact holds them.
mkdir -p "$work/artifact"
printf '{"test": "NopeAppUITests/ViewerUITests/testCloses()", "result": "failed"}\n' >"$work/artifact/ui-tests-results.jsonl"
(cd "$work/artifact" && python3 -I -c 'import zipfile; z = zipfile.ZipFile("../shard.zip", "w"); z.write("ui-tests-results.jsonl"); z.close()')

# The base branch's commit in the merge that the failed run tested, as its scope job recorded it.
tested_base() { # tested_base <text>
  printf '%s\n' "$1" >"$work/artifact/ui-tested-base.txt"
  (cd "$work/artifact" && python3 -I -c 'import zipfile; z = zipfile.ZipFile("../base.zip", "w"); z.write("ui-tested-base.txt"); z.close()')
}
tested_base "$main_now"

# Stand-in for gh. FAKE_RUN is the run's "<status> <conclusion>" (or "none" for no run); FAKE_JOBS
# the jobs as "name=conclusion" words; FAKE_NO_ARTIFACT, FAKE_FAIL_RUNS, FAKE_FAIL_JOBS and
# FAKE_FAIL_DOWNLOAD make those calls fail or come back empty.
cat >"$work/gh" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  "api repos/Photivra/nope-camera/actions/workflows/build.yml/runs?head_sha="*)
    [[ -z ${FAKE_FAIL_RUNS:-} ]] || exit 1
    if [[ ${FAKE_RUN:-} == none ]]; then echo '{"workflow_runs": []}'; exit; fi
    read -r status conclusion <<<"${FAKE_RUN:-completed failure}"
    printf '{"workflow_runs": [{"id": 7, "run_number": 2, "status": "%s", "conclusion": "%s"}, {"id": 6, "run_number": 1, "status": "completed", "conclusion": "success"}]}\n' "$status" "$conclusion" ;;
  "api repos/Photivra/nope-camera/actions/runs/7/jobs?filter=latest&per_page=100")
    [[ -z ${FAKE_FAIL_JOBS:-} ]] || exit 1
    python3 -I -c 'import json, sys; print(json.dumps({"jobs": [{"name": w.split("=")[0], "conclusion": w.split("=")[1]} for w in sys.argv[1:]]}))' ${FAKE_JOBS} ;;
  "api repos/Photivra/nope-camera/actions/runs/7/artifacts?name="*" --jq .artifacts[0].archive_download_url // empty")
    [[ -z ${FAKE_ASKED:-} ]] || { a=${2#*name=}; echo "${a%% *}" >>"$FAKE_ASKED"; }
    if [[ $2 == *"name=ui-tested-base" ]]; then
      [[ -n ${FAKE_NO_BASE:-} ]] || echo "https://api.github.com/repos/Photivra/nope-camera/actions/artifacts/8/zip"
      exit
    fi
    [[ -n ${FAKE_NO_ARTIFACT:-} ]] || echo "https://api.github.com/repos/Photivra/nope-camera/actions/artifacts/9/zip" ;;
  "api repos/Photivra/nope-camera/actions/artifacts/8/zip")
    [[ -z ${FAKE_FAIL_BASE_DOWNLOAD:-} ]] || exit 1
    cat "${FAKE_ZIP%shard.zip}base.zip" ;;
  "api repos/Photivra/nope-camera/actions/artifacts/9/zip")
    [[ -z ${FAKE_FAIL_DOWNLOAD:-} ]] || exit 1
    cat "$FAKE_ZIP" ;;
  *) echo "unexpected gh call: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$work/gh"

base_jobs="scope=success unit-tests-run=success ui-build=success ui-tests_1/6=success ui-tests_2/6=failure ui-tests=failure ui-tests_smoke=skipped"
probe() { # probe: the probe's output for the fix after the base, with the variables above
  (cd "$repo" && NOPE_CI_EVENT=${EVENT:-pull_request} NOPE_CI_BEFORE=${BEFORE:-$base} NOPE_HEAD_SHA=${HEAD_SHA:-$fix} \
    GITHUB_REPOSITORY=${REPO-Photivra/nope-camera} NOPE_GH="$work/gh" FAKE_ZIP="$work/shard.zip" \
    FAKE_JOBS="${JOBS:-$base_jobs}" GITHUB_STEP_SUMMARY="$work/summary" scripts/targeted-run-probe.sh)
}
# Job names have spaces; the stand-in takes them with "_" for a space, and the probe sees spaces.
sed -i.orig 's/{"name": w.split("=")\[0\]/{"name": w.split("=")[0].replace("_", " ")/' "$work/gh"
expect() { # expect <name> <want targeted> <text in the summary>
  : >"$work/summary"
  local out
  out=$(probe)
  if grep -qx "targeted=$2" <<<"$out" && grep -qF -- "$3" "$work/summary"; then ok "$1"
  else bad "$1" "$out"$'\n'"$(cat "$work/summary")"; fi
}

expect "a fix of the failed shard's test is targeted" true "A test-only fix of run 7 (1 failed test(s)"
out=$(probe)
[[ $(grep '^targeted_ids=' <<<"$out") == "targeted_ids=NopeAppUITests/ViewerUITests/testCloses" ]] && ok "it names the tests to run" || bad "it names the tests to run" "$out"
[[ $(grep '^targeted_base=' <<<"$out") == "targeted_base=$base" ]] && ok "it names the base" || bad "it names the base" "$out"
[[ $(grep '^targeted_watch=' <<<"$out") == "targeted_watch=false" ]] && ok "the watch tests don't run" || bad "the watch tests don't run" "$out"

EVENT=push expect "a push isn't targeted" false "Not a pull request"
BEFORE=0000000000000000000000000000000000000000 expect "a new pull request isn't targeted" false "No previous head"
HEAD_SHA=x expect "no head commit" false "No head commit"
REPO= expect "no repository" false "GITHUB_REPOSITORY isn't set"
BEFORE=1111111111111111111111111111111111111111 expect "a previous head that isn't in the checkout" false "isn't in this checkout"
FAKE_FAIL_RUNS=1 expect "the runs can't be read" false "runs couldn't be read"
FAKE_RUN=none expect "no run of the previous head" false "has no build run"
FAKE_RUN="in_progress " expect "a run that hasn't finished" false "not a finished failed run"
FAKE_RUN="completed cancelled" expect "a canceled run" false "not a finished failed run"
FAKE_RUN="completed success" expect "a run that passed" false "not a finished failed run"
FAKE_FAIL_JOBS=1 expect "the jobs can't be read" false "couldn't be read"
JOBS="scope=success unit-tests-run=failure unit-tests=failure ui-tests_2/6=failure" expect "a failed unit-test job isn't a base" false "the job unit-tests-run failed, and only UI test shards may"
JOBS="scope=success ui-tests_1/6=cancelled" expect "a canceled job isn't a base" false "the job ui-tests 1/6 is cancelled"
JOBS="scope=success ui-tests_hot_iPhone_18_Pro_1=success ui-tests-watch_1/2=failure ui-tests-watch=failure" expect "a hot release run isn't a base" false "it was a hot release run"
JOBS="ui-tests_hot_iPhone_18_Pro_1=skipped ui-tests_2/6=failure" FAKE_NO_ARTIFACT=1 expect "a skipped hot job doesn't matter" false "has no artifact test-results-ui-tests-2"
JOBS="scope=success docs=failure" expect "no UI shard failed" false "the job docs failed"
JOBS="scope=success ui-tests=failure" expect "only a reporting job failed" false "no UI shard failed"
JOBS="ui-tests-ipad_3/5=failure ui-tests-watch_1/1=failure ui-tests-watch_1/1_(second_runner)=failure ui-tests-ipad=failure" \
  FAKE_NO_ARTIFACT=1 expect "the iPad and watch shards map to their artifacts (none here)" false "has no artifact test-results-ui-tests-ipad-3"
FAKE_FAIL_DOWNLOAD=1 expect "an artifact that can't be downloaded" false "couldn't be downloaded"
# Each failed shard's artifact, the watch shards' and their second runners' included.
: >"$work/asked"
JOBS="ui-tests_9/9=failure ui-tests-ipad_7/7=failure ui-tests-watch_2/2=failure ui-tests-watch_1/2_(second_runner)=failure ui-tests-watch=failure" \
  FAKE_ASKED="$work/asked" probe >/dev/null
want="ui-tested-base;test-results-ui-tests-9;test-results-ui-tests-ipad-7;test-results-ui-tests-watch-2;test-results-ui-tests-watch-1-second-runner;"
[[ $(tr '\n' ';' <"$work/asked") == "$want" ]] && ok "every failed shard maps to its artifact" || bad "every failed shard maps to its artifact" "$(cat "$work/asked")"
JOBS="ui-tests_2/9_(second_runner)=failure" expect "only the watch shards have a second runner" false "the job ui-tests 2/9 (second runner) failed, and only UI test shards may"

# The base branch: another commit, no record, a record that isn't a commit.
tested_base "$base"
expect "a base branch that moved since the run" false "The base branch has moved since run 7"
tested_base "x"
expect "a record that isn't a commit" false "The base branch has moved since run 7"
tested_base "$main_now"
FAKE_NO_BASE=1 expect "a run without a record of its base" false "has no artifact ui-tested-base"
FAKE_FAIL_BASE_DOWNLOAD=1 expect "a record that can't be downloaded" false "The artifact ui-tested-base couldn't be downloaded"
expect "the same base branch is still targeted" true "A test-only fix of run 7"

# A failed shard whose results name no failed test, or a test cut short.
printf '{"test": "NopeAppUITests/ViewerUITests/testCloses()", "result": "passed"}\n' >"$work/artifact/ui-tests-results.jsonl"
(cd "$work/artifact" && python3 -I -c 'import zipfile; z = zipfile.ZipFile("../shard.zip", "w"); z.write("ui-tests-results.jsonl"); z.close()')
expect "a failed shard without a failed test" false "failed without a failed test"
printf '{"test": "NopeAppUITests/ViewerUITests/testCloses()", "result": "interrupted"}\n' >"$work/artifact/ui-tests-results.jsonl"
(cd "$work/artifact" && python3 -I -c 'import zipfile; z = zipfile.ZipFile("../shard.zip", "w"); z.write("ui-tests-results.jsonl"); z.close()')
expect "a shard with a test cut short" false "was cut short"

# A failed test the fix doesn't touch.
printf '{"test": "NopeAppUITests/HelpUITests/testHelp()", "result": "failed"}\n' >"$work/artifact/ui-tests-results.jsonl"
(cd "$work/artifact" && python3 -I -c 'import zipfile; z = zipfile.ZipFile("../shard.zip", "w"); z.write("ui-tests-results.jsonl"); z.close()')
expect "a failed test the head doesn't change" false "Not a test-only fix of run 7: NopeAppUITests/HelpUITests/testHelp failed but the head doesn't change its file"

if ((failures)); then echo "$failures case(s) failed"; exit 1; fi
echo "all targeted-run probe tests passed"
