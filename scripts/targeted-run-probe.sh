#!/usr/bin/env bash
# Decides, in build.yml's scope job, whether a pull request's new head is a test-only fix after
# its previous head's CI run failed on tests, so that the UI checks run only the fixed tests
# (issue #329; docs/TESTING.md, "A test-only fix after a failed run"):
#
#   scripts/targeted-run-probe.sh
#
# It prints four lines for the job's outputs:
#
#   targeted=true|false
#   targeted_base=<commit>        the previous head whose run is the base, or empty
#   targeted_ids=<ids>            the iPhone and iPad UI tests to run (Target/Class/test,...)
#   targeted_watch=true|false     whether the watch UI tests run
#
# The base is the pull request's previous head (NOPE_CI_BEFORE, github.event.before of a push to
# the pull request). Its newest `build` run for the pull request must have completed and failed, with
# every job that failed a UI shard (`ui-tests <n>/<m>`, `ui-tests-ipad <n>/<m>`, the watch jobs)
# or a check that reports one, and no job canceled. Each failed shard's per-test results (its
# artifact test-results-…) must name the tests that failed. scripts/test_only_fix.py decide then
# makes the call: only test sources changed, the same app, every failed test in a changed file.
# A pull request's run tests its merge with the base branch, so the base branch must also be where it
# was: the run's artifact ui-tested-base, written by its scope job, names the base branch's commit
# in the merge it tested, which must be the first parent of the merge checked out now.
# A hot release run (scripts/hot-release-probe.sh) isn't a base: it never ran every UI test.
# A failed unit-test job isn't a base: its failed tests aren't recorded per test, so the full run
# follows. The unit tests and everything else always run in full; only the UI shards are replaced.
# Anything that goes wrong prints targeted=false, and the full run follows.
#
# Environment: NOPE_CI_EVENT (github.event_name), NOPE_CI_BEFORE (github.event.before),
# NOPE_HEAD_SHA (the pull request's head), GITHUB_REPOSITORY, GH_TOKEN (actions: read), NOPE_GH
# (the gh command, default gh; the tests use a stand-in), GITHUB_STEP_SUMMARY (optional).
# Run it in the repository's top directory, in a checkout of the pull request's merge commit with its
# history.
set -uo pipefail

scripts=$(cd "$(dirname "$0")" && pwd)
gh=${NOPE_GH:-gh}
summary=${GITHUB_STEP_SUMMARY:-/dev/null}
event=${NOPE_CI_EVENT:-}
base=${NOPE_CI_BEFORE:-}
head=${NOPE_HEAD_SHA:-}
repo=${GITHUB_REPOSITORY:-}
work=$(mktemp -d) || work=

answer() { # answer <true|false> <reason> [ids] [watch]
  echo "targeted=$1"
  echo "targeted_base=$([[ $1 == true ]] && echo "$base")"
  echo "targeted_ids=${3:-}"
  echo "targeted_watch=${4:-true}"
  printf '### Test-only fix\n\n%s\n\n' "$2" >>"$summary"
  [[ -z $work ]] || rm -rf "$work"
  exit 0
}

[[ -n $work ]] || answer false "No temporary folder."
[[ $event == pull_request ]] || answer false "Not a pull request: the full run."
[[ $base =~ ^[0-9a-f]{40}$ && $base != 0000000000000000000000000000000000000000 ]] \
  || answer false "No previous head to compare with: the full run."
[[ $head =~ ^[0-9a-f]{40}$ ]] || answer false "No head commit: the full run."
[[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || answer false "GITHUB_REPOSITORY isn't set: the full run."
git cat-file -e "$base^{commit}" 2>/dev/null || answer false "The previous head isn't in this checkout: the full run."

runs=$("$gh" api "repos/$repo/actions/workflows/build.yml/runs?head_sha=$base&event=pull_request&per_page=20") \
  || answer false "The previous head's runs couldn't be read: the full run."
# The newest run: "<id> <status> <conclusion>".
run=$(python3 -I -c '
import json, sys
runs = json.loads(sys.stdin.read()).get("workflow_runs") or []
if runs:
    newest = max(runs, key=lambda r: (r.get("run_number") or 0, r.get("run_attempt") or 0))
    print(newest.get("id"), newest.get("status"), newest.get("conclusion"))
' <<<"$runs" 2>/dev/null) || run=
read -r run_id run_status run_conclusion <<<"$run"
[[ ${run_id:-} =~ ^[0-9]+$ ]] || answer false "The previous head has no build run: the full run."
[[ $run_status == completed && $run_conclusion == failure ]] \
  || answer false "The previous head's run $run_id is $run_status ($run_conclusion), not a finished failed run: the full run."

jobs=$("$gh" api "repos/$repo/actions/runs/$run_id/jobs?filter=latest&per_page=100") \
  || answer false "The jobs of run $run_id couldn't be read: the full run."
# The artifacts of the failed shards, one per line, or "no <reason>".
artifacts=$(python3 -I -c '
import json, re, sys
jobs = json.loads(sys.stdin.read()).get("jobs") or []
if not jobs:
    print("no the run has no jobs"); sys.exit()
reporting = {"ui-tests", "ui-tests-ipad", "ui-tests-watch"}
names = []
for job in jobs:
    name, conclusion = job.get("name") or "", job.get("conclusion")
    if name.startswith("ui-tests hot ") and conclusion != "skipped":
        print("no it was a hot release run, which skips UI tests"); sys.exit()
    if conclusion in ("success", "skipped"):
        continue
    if conclusion != "failure":
        print(f"no the job {name} is {conclusion}"); sys.exit()
    match = re.fullmatch(r"ui-tests(-ipad|-watch)? (\d+)/\d+( \(second runner\))?", name)
    if match and not (match.group(3) and match.group(1) != "-watch"):
        names.append("test-results-ui-tests" + (match.group(1) or "") + "-" + match.group(2)
                     + ("-second-runner" if match.group(3) else ""))
    elif name not in reporting:
        print(f"no the job {name} failed, and only UI test shards may"); sys.exit()
if not names:
    print("no no UI shard failed"); sys.exit()
print("\n".join(names))
' <<<"$jobs" 2>/dev/null) || artifacts="no the jobs couldn't be read"
[[ $artifacts != no\ * ]] || answer false "Run $run_id isn't a base: ${artifacts#no }: the full run."

fetch() { # fetch <artifact>: unpacks the run's artifact into $work/<artifact>
  local url
  url=$("$gh" api "repos/$repo/actions/runs/$run_id/artifacts?name=$1" --jq '.artifacts[0].archive_download_url // empty') || url=
  [[ -n $url ]] || answer false "Run $run_id has no artifact $1: the full run."
  mkdir -p "$work/$1"
  "$gh" api "${url#https://api.github.com/}" >"$work/$1.zip" && (cd "$work/$1" && unzip -q -o "../$1.zip") \
    || answer false "The artifact $1 couldn't be downloaded: the full run."
}

fetch ui-tested-base
tested=$(cat "$work/ui-tested-base/ui-tested-base.txt" 2>/dev/null) || tested=
now=$(git rev-parse --verify --quiet "HEAD^1^{commit}") || now=
[[ $tested =~ ^[0-9a-f]{40}$ && $tested == "$now" ]] \
  || answer false "The base branch has moved since run $run_id: the full run."

: >"$work/failed"
while IFS= read -r name; do
  fetch "$name"
  file=$(find "$work/$name" -name '*-results.jsonl' | head -1)
  shard_failed=$(python3 -I "$scripts/test_only_fix.py" failed "$file" 2>&1) \
    || answer false "Run $run_id isn't a base: $shard_failed: the full run."
  [[ -n $shard_failed ]] || answer false "The shard of $name failed without a failed test: the full run."
  printf '%s\n' "$shard_failed" >>"$work/failed"
done <<<"$artifacts"

decision=$(python3 -I "$scripts/test_only_fix.py" decide "$base" "$head" "$work/failed")
why=$(sed -n 's/^why=//p' <<<"$decision")
grep -qx "targeted=true" <<<"$decision" || answer false "Not a test-only fix of run $run_id: $why: the full run."
answer true "A test-only fix of run $run_id ($(sort -u "$work/failed" | grep -c .) failed test(s), $why): only the chosen UI tests run." \
  "$(sed -n 's/^ids=//p' <<<"$decision")" "$(sed -n 's/^watch=//p' <<<"$decision")"
