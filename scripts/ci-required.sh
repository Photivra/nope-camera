#!/usr/bin/env bash
# Decides a reporting job of .github/workflows/build.yml (`unit-tests`, `docs`, `ui-tests`,
# `ui-tests-ipad`, `ui-tests-watch`, `oldest-os`) from the scope job and the jobs that do its work
# (docs/TESTING.md, "Which changes run which jobs"):
#
#   scripts/ci-required.sh [--or-owner-mac-proof | --runner-setup <setup states>] <check name> <scope result> <scope app> <work result>…
#   scripts/ci-required.sh --setup-outcome <setup step outcome> <tests step outcome> <tests step setup output> <result bundle or ->
#
# <scope result> is the scope job's result and <scope app> its output "app" ("true", "false", or
# empty when the job failed). Each <work result> is a job result: success, failure, cancelled or
# skipped. The check:
#
#   - fails when any work job failed or was canceled;
#   - passes ("Ran and passed") when every work job passed;
#   - passes ("Not needed for this change") when the scope job succeeded with app=false and no
#     work job failed, was canceled or ran in part: each was skipped or passed;
#   - fails otherwise, for example when work was skipped on a full run because a job before it
#     failed.
#
# With --or-owner-mac-proof (the three UI checks), every case except "Not needed" is decided by
# scripts/check-owner-mac-proof.sh with the combined result ("success", or the first other
# result), which passes on "success" and otherwise only with a valid proof from the owner's Mac.
#
# With --runner-setup (the `oldest-os` check, decision 86; docs/TESTING.md, "Continuous
# integration"), <setup states> has one comma-separated state per work job, in the same order:
# "failed" when that job's Simulator could not be made ready after its second try and no test
# started, anything else (or nothing) otherwise. When every work job that didn't pass failed that
# way, and the others passed:
#
#   - on an ordinary pull request the check passes with a warning that names the runner problem;
#   - on a release pull request (to main from a branch named release-*, release/* or int-*, as in
#     scripts/ci-scope.sh), on a push to main and on any other event it fails, as before.
#
# The event comes from NOPE_CI_EVENT, NOPE_CI_BASE_REF and NOPE_CI_HEAD_REF (github.event_name,
# github.base_ref, github.head_ref); without them it is not a pull request, so it fails. A work job
# whose test started and failed always fails the check.
#
# --setup-outcome runs as the last step of each oldest-OS job (`if: always()`) and writes
# "setup=failed" or "setup=ready" to the step's outputs (GITHUB_OUTPUT) and standard output. It is
# "failed" when the step that adds the Simulator (scripts/add-simulator-runtime.sh) failed, or when
# the tests step failed and either said "setup=failed" itself (scripts/run-unit-tests-oldest-os.sh,
# scripts/ui-test-run-lib.sh) or, for a UI test job that didn't say "setup=ready" (the lib says it
# when preparing failed with the Simulator's runtime and device ready), left no result bundle and
# no per-test result: scripts/ui-test-run-lib.sh
# runs xcodebuild, which writes the bundle, only after the Simulator is prepared, and moves a first
# run's bundle aside before it prepares the Simulator a second time, so neither is there when the
# Simulator couldn't be prepared on the second try, and no row is there when no test started.
#
# It writes one line to the job summary (GITHUB_STEP_SUMMARY, optional) and standard output.
set -euo pipefail

if [[ ${1:-} == --setup-outcome ]]; then
  [[ $# -eq 5 ]] || {
    echo "usage: $0 --setup-outcome <setup step outcome> <tests step outcome> <tests step setup output> <result bundle or ->" >&2
    exit 2
  }
  setup_step=$2 tests_step=$3 tests_setup=$4 bundle=$5 outcome=ready
  if [[ $setup_step == failure ]]; then
    outcome=failed
  elif [[ $tests_step == failure ]]; then
    if [[ $tests_setup == failed ]]; then
      outcome=failed
    elif [[ $tests_setup == ready ]]; then
      # The tests step said its Simulator was ready (scripts/ui-test-run-lib.sh): a failure to
      # install or launch the app is a test failure, whatever the result bundle shows.
      outcome=ready
    elif [[ $bundle != - && ! -e $bundle ]]; then
      rows=${bundle%.xcresult}-results.jsonl
      [[ -s $rows ]] && grep -q '"test"' "$rows" || outcome=failed
    fi
  fi
  echo "setup=$outcome"
  [[ -z ${GITHUB_OUTPUT:-} ]] || echo "setup=$outcome" >>"$GITHUB_OUTPUT"
  exit 0
fi

proof=0 runner_setup='' has_runner_setup=0
if [[ ${1:-} == --or-owner-mac-proof ]]; then proof=1; shift
elif [[ ${1:-} == --runner-setup ]]; then
  [[ $# -ge 2 ]] || { echo "usage: $0 --runner-setup <setup states> <check name> ..." >&2; exit 2; }
  has_runner_setup=1 runner_setup=$2; shift 2
fi
[[ $# -ge 4 ]] || {
  echo "usage: $0 [--or-owner-mac-proof | --runner-setup <setup states>] <check name> <scope result> <scope app> <work result>..." >&2
  exit 2
}
check=$1 scope_result=$2 scope_app=$3
shift 3
[[ $check =~ ^[A-Za-z0-9._-]+$ ]] || { echo "error: the check name must be letters, digits, '.', '_' or '-'" >&2; exit 2; }

say() { printf '%s\n' "$@" | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"; }

all_success=1 any_broken=0 all_light=1 combined=success
for result in "$@"; do
  case $result in
    success) ;;
    skipped) all_success=0 ;;
    failure | cancelled) all_success=0 any_broken=1 all_light=0 ;;
    *) all_success=0 all_light=0 ;;
  esac
  if [[ $result != success && $combined == success ]]; then
    # Only a known result is passed on; anything else counts as a failure.
    case $result in skipped | failure | cancelled) combined=$result ;; *) combined=failure ;; esac
  fi
done

if [[ $scope_result == success && $scope_app == false && $any_broken == 0 && $all_light == 1 ]]; then
  say "### $check: passed" "" "Not needed for this change: only documents, store text or the site changed (the scope job's summary lists the paths)." ""
  exit 0
fi

if ((proof)); then
  exec "$(cd "$(dirname "$0")" && pwd)/check-owner-mac-proof.sh" "$check" "$combined"
fi

if ((all_success)); then
  say "### $check: passed" "" "Ran and passed." ""
  exit 0
fi

if ((has_runner_setup)); then
  IFS=, read -r -a states <<<"$runner_setup,"
  (( ${#states[@]} == $# )) || {
    say "### $check: failed" "" "There are ${#states[@]} setup states ($runner_setup) for $# work jobs." ""
    exit 1
  }
  setup_failed=0 other=0 i=0
  for result in "$@"; do
    if [[ $result == failure && ${states[$i]} == failed ]]; then setup_failed=$((setup_failed + 1))
    elif [[ $result != success ]]; then other=1; fi
    i=$((i + 1))
  done
  if ((setup_failed > 0 && other == 0)); then
    event=${NOPE_CI_EVENT:-} base_ref=${NOPE_CI_BASE_REF:-} head_ref=${NOPE_CI_HEAD_REF:-}
    if [[ $event == pull_request && ! ($base_ref == main && ($head_ref == release-* || $head_ref == release/* || $head_ref == int-*)) ]]; then
      echo "::warning::$check: runner problem. In $setup_failed job(s) the Simulator could not be made ready after a second try, and no test started. The other jobs passed. This passes on an ordinary pull request; a release pull request and main need these tests to run."
      say "### $check: passed with a warning" "" "Runner problem, not a test failure: in $setup_failed job(s) the Simulator could not be made ready after a second try, and no test started (results: $*; setup: $runner_setup). The other jobs passed. A release pull request and a push to main fail on this." ""
      exit 0
    fi
    say "### $check: failed" "" "Runner problem, not a test failure: in $setup_failed job(s) the Simulator could not be made ready after a second try, and no test started (results: $*; setup: $runner_setup). A release pull request and a push to main need the tests to run on the oldest supported OS, so this fails; run the failed jobs again." ""
    exit 1
  fi
fi

say "### $check: failed" "" "The work jobs' results are: $*. They must all pass, unless the scope job said the change doesn't need them (its result: $scope_result, app: ${scope_app:-none})." ""
exit 1
