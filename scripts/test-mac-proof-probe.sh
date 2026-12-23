#!/usr/bin/env bash
# Tests for scripts/mac-proof-probe.sh and scripts/ui-smoke-tests.sh: each probe case uses a small
# repository and a stand-in for gh, and checks the two output lines. Nothing is built or posted.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
failures=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; [[ -z ${2:-} ]] || printf '%s\n' "$2" | sed 's/^/     /'; failures=$((failures + 1)); }
g() { git -C "$repo" -c user.name=Test -c user.email=test@example.com "$@"; }

repo=$work/repo
mkdir -p "$repo/App" "$repo/scripts" "$repo/.github"
echo app >"$repo/App/A.swift"
printf 'bshack\n' >"$repo/.github/owner-mac-proof-allowed.txt"
cp "$here/ui-content-key.sh" "$here/check-owner-mac-proof.sh" "$here/mac-proof-probe.sh" "$here/ui-smoke-tests.sh" "$repo/scripts/"
git init -q "$repo"
g add -A && g commit -qm one
head_sha=$(g rev-parse HEAD)
key=$(cd "$repo" && scripts/ui-content-key.sh)
pr_head=$(printf '%040d' 5 | tr 0 a)

# Stand-in for gh: the statuses of $GH_STATUS_SHA, and the pull requests of a pushed commit.
cat >"$work/gh" <<'EOF'
#!/usr/bin/env bash
[[ -z ${GH_FAIL:-} ]] || exit 1
case "$*" in
  "api repos/Photivra/nope-camera/commits/$GH_STATUS_SHA/statuses?per_page=100") printf '%s' "$GH_STATUSES" ;;
  "api repos/Photivra/nope-camera/commits/"*"/statuses?per_page=100") printf '[]' ;;
  "api -H Accept: application/vnd.github.raw+json repos/Photivra/nope-camera/contents/.github/owner-mac-proof-allowed.txt?ref=$NOPE_BASE_SHA")
    echo "${GH_BASE_ALLOWED:-bshack}" ;;
  "api repos/Photivra/nope-camera/commits/"*"/pulls --jq "*) printf '%s\n' "${GH_PR_HEAD:-}" ;;
  "api repos/Photivra/nope-camera/pulls/7/commits?per_page=100 --jq .[].sha") printf '%s\n' ${GH_PR_COMMITS:-} ;;
  *) echo "unexpected gh call: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$work/gh"
valid() { printf '[{"id":1,"state":"success","context":"ui-tests (owner Mac)","description":"iPhone, iPad and watch UI tests passed; key %s","created_at":"2026-12-11T10:00:00Z","creator":{"login":"bshack"}}]' "$1"; }

probe() { # probe <name> <want mac_proof> <want proof_sha> <event> <head sha> [VAR=value…]
  local name=$1 want=$2 want_sha=$3 event=$4 sha=$5 out
  shift 5
  local base=
  [[ $event != pull_request ]] || base=2222222222222222222222222222222222222222
  out=$(cd "$repo" && env NOPE_GH="$work/gh" GITHUB_REPOSITORY=Photivra/nope-camera NOPE_CI_EVENT="$event" \
    GITHUB_EVENT_NAME="$event" NOPE_BASE_SHA="$base" \
    NOPE_HEAD_SHA="$sha" GITHUB_STEP_SUMMARY="$work/summary" "$@" scripts/mac-proof-probe.sh 2>&1) || { bad "$name: exited non-zero" "$out"; return; }
  if [[ $out == "mac_proof=$want"$'\n'"proof_sha=$want_sha" ]]; then ok "$name"; else bad "$name" "$out"; fi
}

probe "a pull request with a valid proof" true "$head_sha" pull_request "$head_sha" GH_STATUS_SHA="$head_sha" GH_STATUSES="$(valid "$key")"
probe "a pull request with no proof" false "" pull_request "$head_sha" GH_STATUS_SHA="$head_sha" GH_STATUSES="[]"
probe "a proof by a login the base's list doesn't have" false "" pull_request "$head_sha" GH_BASE_ALLOWED=someone GH_STATUS_SHA="$head_sha" GH_STATUSES="$(valid "$key")"
probe "a proof for other content" false "" pull_request "$head_sha" GH_STATUS_SHA="$head_sha" GH_STATUSES="$(valid "$(printf '%064d' 7)")"
probe "a push takes the proof of its merged pull request" true "$pr_head" push "$head_sha" GH_PR_HEAD="$pr_head" GH_STATUS_SHA="$pr_head" GH_STATUSES="$(valid "$key")"
probe "a push with no merged pull request" false "" push "$head_sha" GH_PR_HEAD= GH_STATUS_SHA="$pr_head" GH_STATUSES="$(valid "$key")"
probe "a push whose pull request has no proof" false "" push "$head_sha" GH_PR_HEAD="$pr_head" GH_STATUS_SHA="$pr_head" GH_STATUSES="[]"
older=$(printf '%040d' 3 | tr 0 b)
probe "a proof on an earlier commit of the pull request" true "$older" pull_request "$head_sha" NOPE_CI_PR=7 GH_PR_COMMITS="$older $pr_head $head_sha" GH_STATUS_SHA="$older" GH_STATUSES="$(valid "$key")"
probe "an earlier commit's proof for other content" false "" pull_request "$head_sha" NOPE_CI_PR=7 GH_PR_COMMITS="$older $head_sha" GH_STATUS_SHA="$older" GH_STATUSES="$(valid "$(printf '%064d' 7)")"
probe "no pull request number: only the head is tried" false "" pull_request "$head_sha" GH_PR_COMMITS="$older $head_sha" GH_STATUS_SHA="$older" GH_STATUSES="$(valid "$key")"
probe "gh fails" false "" pull_request "$head_sha" GH_FAIL=1 GH_STATUS_SHA="$head_sha" GH_STATUSES="$(valid "$key")"
probe "another event" false "" workflow_dispatch "$head_sha" GH_STATUS_SHA="$head_sha" GH_STATUSES="$(valid "$key")"
probe "no head commit" false "" pull_request "" GH_STATUS_SHA="$head_sha" GH_STATUSES="$(valid "$key")"
if grep -qF "A valid proof from the owner's Mac" "$work/summary"; then ok "the summary says when the shards are skipped"; else bad "the summary says when the shards are skipped" "$(cat "$work/summary")"; fi

# --- scripts/ui-smoke-tests.sh
smoke() { (cd "$repo" && scripts/ui-smoke-tests.sh "$@") >"$work/out" 2>&1; }
expect() { # expect <pass|fail> <name> <args…>
  local want=$1 name=$2 got
  shift 2
  if smoke "$@"; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then ok "smoke: $name"; else bad "smoke: $name (expected $want, got $got)" "$(cat "$work/out")"; fi
}
expect pass "no proof needs no smoke tests" require true false skipped
expect pass "a proof and passed smoke tests" require true true success
expect fail "a proof and failed smoke tests" require true true failure
expect fail "a proof and skipped smoke tests" require true true skipped
expect fail "a proof and no smoke result" require true true ""
expect pass "a light run needs no smoke tests, even with a proof" require false true skipped
expect fail "a failed scope job (no app output) with a proof still needs the smoke tests" require "" true skipped
printf '1 1 NopeAppUITests/testA 10e 10e\n1 1 OverlayUITests/testB 10e 10e\n' >"$repo/scripts/ui-test-shards.txt"
printf '# comment\nNopeAppUITests/testA\nOverlayUITests/testB\n' >"$repo/scripts/ui-smoke-tests.txt"
expect pass "listed tests pass the check" check
expect pass "ids" ids
if [[ $(cat "$work/out") == "NopeAppUITests/NopeAppUITests/testA,NopeAppUITests/OverlayUITests/testB" ]]; then ok "smoke: ids are Target/Class/test, comma-separated"; else bad "smoke: ids are Target/Class/test" "$(cat "$work/out")"; fi
printf 'NopeAppUITests/testC\n' >>"$repo/scripts/ui-smoke-tests.txt"
expect fail "a test not in the shards list" check
printf 'NopeAppUITests/testA\nNopeAppUITests/testA\n' >"$repo/scripts/ui-smoke-tests.txt"
expect fail "a test listed twice" check
printf '# none\n' >"$repo/scripts/ui-smoke-tests.txt"
expect fail "an empty list" check
for i in $(seq 1 21); do echo "1 1 NopeAppUITests/t$i 1e 1e"; done >"$repo/scripts/ui-test-shards.txt"
for i in $(seq 1 21); do echo "NopeAppUITests/t$i"; done >"$repo/scripts/ui-smoke-tests.txt"
expect fail "more than 20 tests" check
expect fail "usage" bogus

# --- build.yml: the jobs the proof replaces skip on it, and the smoke tests stand in for them.
workflow=$here/../.github/workflows/build.yml
# Read with <<<, not a pipe: grep -q stops at its first match, and with pipefail the closed pipe then
# fails the check when awk hasn't finished writing.
job_text() { awk -v j="  $1:" '$0 == j { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$workflow"; }
for job in ui-tests-shard ui-tests-ipad-shard ui-tests-targeted ui-tests-hot ui-tests-watch-run ui-tests-watch-again; do
  if grep -q "^    if:.*needs.scope.outputs.mac_proof != 'true'" <<<"$(job_text "$job")"; then ok "build.yml: $job is skipped with a Mac proof"
  else bad "build.yml: $job is skipped with a Mac proof"; fi
done
for job in scope ui-tests ui-tests-ipad ui-tests-watch; do
  if grep -qF 'NOPE_BASE_SHA: ${{ github.event.pull_request.base.sha }}' <<<"$(job_text "$job")"; then ok "build.yml: $job reads the logins at the base commit"
  else bad "build.yml: $job reads the logins at the base commit"; fi
done
if grep -qF 'name: ui-tested-base' <<<"$(job_text scope)"; then ok "build.yml: scope records the base branch's commit"
else bad "build.yml: scope records the base branch's commit"; fi
for job in unit-tests-run ui-build; do
  if grep -q 'mac_proof' <<<"$(job_text "$job")"; then bad "build.yml: $job still runs with a Mac proof"
  else ok "build.yml: $job still runs with a Mac proof"; fi
done
if grep -q "^    if:.*needs.scope.outputs.mac_proof == 'true'" <<<"$(job_text ui-tests-smoke)" \
   && grep -qF 'scripts/ui-smoke-tests.sh ids' <<<"$(job_text ui-tests-smoke)"; then ok "build.yml: the smoke job runs the smoke list with a Mac proof"
else bad "build.yml: the smoke job runs the smoke list with a Mac proof"; fi
if grep -qF 'needs: [scope, ui-tests-shard, ui-tests-smoke, ui-tests-targeted, ui-tests-hot]' <<<"$(job_text ui-tests)" \
   && grep -qF 'run: scripts/ui-smoke-tests.sh require "$SCOPE_APP" "$MAC_PROOF" "$SMOKE"' <<<"$(job_text ui-tests)"; then ok "build.yml: ui-tests requires the smoke tests with a Mac proof"
else bad "build.yml: ui-tests requires the smoke tests with a Mac proof"; fi
if grep -qF 'run: scripts/mac-proof-probe.sh >> "$GITHUB_OUTPUT"' <<<"$(job_text scope)"; then ok "build.yml: the scope job runs the probe"
else bad "build.yml: the scope job runs the probe"; fi

if ((failures > 0)); then echo "$failures failed"; exit 1; fi
echo "all passed"
