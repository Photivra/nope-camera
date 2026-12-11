#!/usr/bin/env bash
# The UI smoke tests that build.yml runs in place of the shards when a proof from the owner's Mac
# covers the change (scripts/ui-smoke-tests.txt; docs/TESTING.md, "The Mac proof and the smoke
# tests"):
#
#   scripts/ui-smoke-tests.sh check [root]          every listed test is in scripts/ui-test-shards.txt,
#                                                   none twice, at most 20
#   scripts/ui-smoke-tests.sh ids [root]            the tests as Target/Class/test, comma-separated, for
#                                                   scripts/run-ui-test-shard.sh --only (after the check)
#   scripts/ui-smoke-tests.sh require <scope app> <mac proof> <smoke result>
#                                                   in the `ui-tests` job: fails when the scope job found
#                                                   a proof ("true") on a full run (app isn't "false")
#                                                   and the smoke job didn't pass
set -euo pipefail

usage() { echo "usage: $0 check [root] | ids [root] | require <scope app> <mac proof> <smoke result>" >&2; exit 2; }
target=NopeAppUITests
max=20

mode=${1:-}
case $mode in
  require)
    [[ $# -eq 4 ]] || usage
    app=$2 proof=$3 smoke=$4
    if [[ $app == false ]]; then
      echo "A light run (documents, store text or the site only): no UI tests are needed."
      exit 0
    fi
    if [[ $proof != true ]]; then
      echo "No proof from the owner's Mac: the shards decide this check, and the smoke tests aren't needed."
      exit 0
    fi
    if [[ $smoke == success ]]; then
      echo "With a proof from the owner's Mac, the smoke tests passed on GitHub's runner."
      printf '### ui-tests smoke: passed\n\nThe full UI suite passed on the owner'"'"'s Mac for these inputs, and the smoke tests passed here.\n\n' >>"${GITHUB_STEP_SUMMARY:-/dev/null}"
      exit 0
    fi
    echo "::error::A proof from the owner's Mac covers this change, so the smoke tests had to pass on GitHub's runner; their result is '${smoke:-none}'."
    printf '### ui-tests smoke: failed\n\nThe smoke tests are required with a proof from the owner'"'"'s Mac; their result is `%s`.\n\n' "${smoke:-none}" >>"${GITHUB_STEP_SUMMARY:-/dev/null}"
    exit 1
    ;;
  check|ids) root=${2:-.}; [[ $# -le 2 ]] || usage ;;
  *) usage ;;
esac

list="$root/scripts/ui-smoke-tests.txt"
shards="$root/scripts/ui-test-shards.txt"
[[ -f $list ]] || { echo "error: $list not found" >&2; exit 1; }
[[ -f $shards ]] || { echo "error: $shards not found" >&2; exit 1; }

tests=$(grep -vE '^[[:space:]]*(#|$)' "$list" | awk '{ print $1 }')
errors=0
fail() { echo "error: $*" >&2; errors=$((errors + 1)); }
[[ -n $tests ]] || fail "scripts/ui-smoke-tests.txt lists no tests"
count=$(printf '%s\n' "$tests" | grep -c . || true)
((count <= max)) || fail "scripts/ui-smoke-tests.txt lists $count tests; keep it to $max"
while read -r name; do [[ -n $name ]] && fail "$name is listed more than once in scripts/ui-smoke-tests.txt"; done < <(printf '%s\n' "$tests" | sort | uniq -d)
listed=$(grep -vE '^[[:space:]]*(#|$)' "$shards" | awk '{ print $3 }' | sort -u)
while read -r name; do
  [[ -z $name ]] && continue
  grep -qxF "$name" <<<"$listed" || fail "$name is in scripts/ui-smoke-tests.txt but not in scripts/ui-test-shards.txt"
done <<<"$tests"
((errors == 0)) || exit 1

case $mode in
  check) echo "UI smoke tests checked: $count tests" ;;
  ids) printf '%s\n' "$tests" | sed "s|^|$target/|" | paste -sd, - ;;
esac
