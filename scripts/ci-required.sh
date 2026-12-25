#!/usr/bin/env bash
# Decides a reporting job of .github/workflows/build.yml (`unit-tests`, `docs`, `ui-tests`,
# `ui-tests-ipad`, `ui-tests-watch`) from the scope job and the jobs that do its work
# (docs/TESTING.md, "Which changes run which jobs"):
#
#   scripts/ci-required.sh [--or-owner-mac-proof] <check name> <scope result> <scope app> <work result>…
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
# On a hot release run (docs/TESTING.md, "Hot release runs") NOPE_HOT_NOTE holds what the check ran and
# skipped. A check whose work then passed says that it was reduced, with that note, and the proof
# isn't asked for; every other result is decided as above.
#
# With a plan (docs/TESTING.md, "Draft pull requests and tests that already passed")
# NOPE_PLAN_NOTE says what the UI check rests on. It is written whatever the result, and nothing else
# changes.
#
# It writes one line to the job summary (GITHUB_STEP_SUMMARY, optional) and standard output.
set -euo pipefail

proof=0
if [[ ${1:-} == --or-owner-mac-proof ]]; then proof=1; shift; fi
[[ $# -ge 4 ]] || {
  echo "usage: $0 [--or-owner-mac-proof] <check name> <scope result> <scope app> <work result>..." >&2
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

if ((proof && all_success)) && [[ -n ${NOPE_HOT_NOTE:-} ]]; then
  say "### $check: passed, reduced for a hot release" "" "$NOPE_HOT_NOTE" "" "This is not a full pass: the full UI suite runs on main after the merge." ""
  exit 0
fi

[[ $proof == 0 || -z ${NOPE_PLAN_NOTE:-} ]] || say "### $check: what ran" "" "$NOPE_PLAN_NOTE" ""

if ((proof)); then
  exec "$(cd "$(dirname "$0")" && pwd)/check-owner-mac-proof.sh" "$check" "$combined"
fi

if ((all_success)); then
  say "### $check: passed" "" "Ran and passed." ""
  exit 0
fi

say "### $check: failed" "" "The work jobs' results are: $*. They must all pass, unless the scope job said the change doesn't need them (its result: $scope_result, app: ${scope_app:-none})." ""
exit 1
