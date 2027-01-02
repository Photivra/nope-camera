#!/usr/bin/env bash
# Tests for scripts/ui-content-key.sh, scripts/check-owner-mac-proof.sh and
# scripts/owner-mac-ui-proof.sh (its checks, --dry-run and full runs): each case builds a small
# repository with stand-ins for gh, xcodebuild and the Simulator scripts, and checks the result.
# Nothing is built, tested on a Simulator or posted.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
failures=0
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The proof's records of full runs go here, never to the home folder.
export NOPE_PROOF_RECORDS=$work/records

expect() { # expect <want: pass|fail> <name> <command…>
  local want=$1 name=$2 got
  shift 2
  if "$@" >"$work/out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else echo "FAIL $name (expected $want, got $got)"; sed 's/^/     /' "$work/out"; failures=$((failures + 1)); fi
}
expect_output() { # expect_output <name> <text>: the last command's output has the text
  if grep -qF -- "$2" "$work/out"; then echo "ok   $1"; else echo "FAIL $1 (no \"$2\" in the output)"; sed 's/^/     /' "$work/out"; failures=$((failures + 1)); fi
}

g() { git -C "$repo" -c user.name=Test -c user.email=test@example.com "$@"; }

# A repository with the UI test inputs, the scripts under test and the allow-list.
repo=$work/repo
mkdir -p "$repo/App" "$repo/Sources" "$repo/Tests" "$repo/Config" "$repo/scripts" "$repo/docs" "$repo/.github/workflows"
echo app >"$repo/App/A.swift"; echo src >"$repo/Sources/S.swift"; echo test >"$repo/Tests/T.swift"
echo cfg >"$repo/Config/Base.xcconfig"; echo pkg >"$repo/Package.swift"; echo '{}' >"$repo/Package.resolved"
echo doc >"$repo/docs/D.md"; echo 'name: build' >"$repo/.github/workflows/build.yml"
printf '# comment\nbshack  # the owner\n' >"$repo/.github/owner-mac-proof-allowed.txt"
cp "$here/ui-content-key.sh" "$here/check-owner-mac-proof.sh" "$here/owner-mac-ui-proof.sh" "$repo/scripts/"
# Stand-ins for the Simulator scripts. Each logs what it ran to $FAKE_LOG.
# run-ui-test-shard.sh <shard> <device> …: fails for "<lane>:<shard>" in FAKE_FAIL_SHARDS; for
# one in FAKE_ABORT it ends its lane (the parent shell); for one in FAKE_NO_RECORD it makes the
# lane's passed list unwritable; with FAKE_SHARD_SLEEP it records its pid in FAKE_PIDS and sleeps.
# Each writes its per-test results beside its result bundle: shard <n> has the test T<n>/test<n>,
# failed when the shard fails. With --only it logs "<lane> only <ids>" and fails for "<lane>:only".
cat >"$repo/scripts/run-ui-test-shard.sh" <<'EOF2'
#!/usr/bin/env bash
# stand-in
if [[ $1 == --only ]]; then
  case $3 in iPhone*) lane=iphone ;; *) lane=ipad ;; esac
  echo "$lane only $2" >>"$FAKE_LOG"
  for f in ${FAKE_FAIL_SHARDS:-}; do [[ $f != "$lane:only" ]] || exit 1; done
  exit 0
fi
case $2 in iPhone*) lane=iphone ;; *) lane=ipad ;; esac
echo "$lane $1" >>"$FAKE_LOG"
result=passed
for f in ${FAKE_FAIL_SHARDS:-}; do [[ $f != "$lane:$1" ]] || result=failed; done
[[ -n ${FAKE_NO_ROWS:-} ]] || printf '{"test": "NopeAppUITests/T%s/test%s()", "result": "%s"}\n' "$1" "$1" "$result" >"${4%.xcresult}-results.jsonl"
if [[ -n ${FAKE_SHARD_SLEEP:-} ]]; then echo $$ >>"$FAKE_PIDS"; exec sleep "$FAKE_SHARD_SLEEP"; fi
for f in ${FAKE_ABORT:-}; do [[ $f != "$lane:$1" ]] || kill -TERM "$PPID"; done
for f in ${FAKE_NO_RECORD:-}; do
  [[ $f != "$lane:$1" ]] || { rm -f "results/passed-$lane.txt"; mkdir "results/passed-$lane.txt"; }
done
for f in ${FAKE_FAIL_SHARDS:-}; do [[ $f != "$lane:$1" ]] || exit 1; done
exit 0
EOF2
# prepare-simulator.sh --find: fails with FAKE_NO_WATCH set.
cat >"$repo/scripts/prepare-simulator.sh" <<'EOF2'
#!/usr/bin/env bash
[[ $1 == --find && -z ${FAKE_NO_WATCH:-} ]] || exit 1
echo "name=Apple Watch"; echo "udid=FAKE-WATCH-UDID"
EOF2
# run-watch-ui-tests.sh: fails with FAKE_FAIL_WATCH set.
cat >"$repo/scripts/run-watch-ui-tests.sh" <<'EOF2'
#!/usr/bin/env bash
echo watch >>"$FAKE_LOG"
printf '{"test": "NopeWatchUITests/W/testWatch()", "result": "passed"}\n' >"${3%.xcresult}-results.jsonl"
[[ -z ${FAKE_FAIL_WATCH:-} ]]
EOF2
printf '#!/usr/bin/env bash\nexit 0\n' >"$repo/scripts/check-launch-screen.sh"
chmod +x "$repo/scripts/run-ui-test-shard.sh" "$repo/scripts/prepare-simulator.sh" \
  "$repo/scripts/run-watch-ui-tests.sh" "$repo/scripts/check-launch-screen.sh"
# Stand-in for scripts/ui-test-shards.sh: "check" passes; "count" prints FAKE_SHARDS, or fails
# when it is "fail".
cat >"$repo/scripts/ui-test-shards.sh" <<'EOF2'
#!/usr/bin/env bash
case $1 in
  check) exit 0 ;;
  count) [[ ${FAKE_SHARDS:-6} != fail ]] || exit 1; echo "${FAKE_SHARDS:-6}" ;;
esac
EOF2
chmod +x "$repo/scripts/ui-test-shards.sh"
git init -q "$repo"
g add -A && g commit -qm one
key() { (cd "$repo" && scripts/ui-content-key.sh "$@"); }

# --- scripts/ui-content-key.sh
k1=$(key)
expect pass "the key is 64 hex digits" bash -c "[[ $k1 =~ ^[0-9a-f]{64}$ ]]"
expect pass "the key is the same when run again" test "$(key)" = "$k1"
echo changed >"$repo/docs/D.md"; echo 'name: changed' >"$repo/.github/workflows/build.yml"
g commit -qam docs
expect pass "a docs and workflow change keeps the key" test "$(key)" = "$k1"
expect pass "a given commit's key" test "$(key HEAD~1)" = "$k1"
echo changed >"$repo/App/A.swift"; g commit -qam app
k2=$(key)
expect pass "an App change changes the key" test "$k2" != "$k1"
echo '# x' >>"$repo/scripts/run-ui-test-shard.sh"; g commit -qam script
k3=$(key)
expect pass "a scripts change changes the key" test "$k3" != "$k2"
for f in owner-mac-ui-proof check-owner-mac-proof ui-content-key; do echo '# x' >>"$repo/scripts/$f.sh"; done
echo '# x' >"$repo/scripts/test-owner-mac-proof.sh"; g add -A; g commit -qm "proof scripts"
expect pass "a change to a proof script keeps the key" test "$(key)" = "$k3"
for f in mac-proof-probe.sh test-mac-proof-probe.sh ui-smoke-tests.sh ui-smoke-tests.txt \
  test-affected-tests.sh affected_tests.py affected-tests-rules.txt; do echo '# x' >"$repo/scripts/$f"; done
g add -A; g commit -qm "probe, smoke and affected-tests scripts"
expect pass "a change to the probe, smoke or affected-tests scripts keeps the key" test "$(key)" = "$k3"
for f in build-site.py check-site.sh preview-site.sh site_api.py site_checks.py site_manual.py \
  site_release_guard.py site_style_chart.py test-check-site.sh test_check_site.py test_site_api.py test_site_style_chart.py site_file_data.py test_site_file_data.py check-store.sh test-check-store.sh; do echo '# x' >"$repo/scripts/$f"; done
g add -A; g commit -qm "site and store scripts"
expect pass "a change to the site or store scripts keeps the key (issue #280)" test "$(key)" = "$k3"
echo '# x' >"$repo/scripts/site_checks_extra.py"; g add -A; g commit -qm "another script"
expect pass "a new script whose name starts like a site script changes the key" test "$(key)" != "$k3"
g rm -q scripts/site_checks_extra.py; g commit -qm "remove it"
mkdir -p "$repo/Vendor"; echo v >"$repo/Vendor/V.swift"; g add -A; g commit -qm vendor
expect pass "adding Vendor changes the key" test "$(key)" != "$k3"
g rm -q Package.resolved; g commit -qm resolved
expect_output_key() { key --inputs >"$work/out"; expect_output "$1" "$2"; }
expect_output_key "a missing path counts as -" "Package.resolved -"
expect fail "a commit that doesn't exist" key 0000000000000000000000000000000000000000
expect fail "two commits" key HEAD HEAD~1

# --- scripts/check-owner-mac-proof.sh
head_sha=$(g rev-parse HEAD)
key=$(key)
cat >"$work/gh" <<'EOF'
#!/usr/bin/env bash
# Stand-in for gh: prints $GH_STATUSES for the statuses call, records a status post in
# $GH_POSTS, fails with GH_FAIL set.
[[ -z ${GH_FAIL:-} ]] || exit 1
case "$*" in
  "api repos/Photivra/nope-camera/commits/$NOPE_HEAD_SHA/statuses?per_page=100") printf '%s' "$GH_STATUSES" ;;
  "api -H Accept: application/vnd.github.raw+json repos/Photivra/nope-camera/contents/.github/owner-mac-proof-allowed.txt?ref=$NOPE_BASE_SHA")
    [[ -n ${GH_BASE_ALLOWED:-} ]] && printf "$GH_BASE_ALLOWED" ;;
  "api user --jq .login") echo "${GH_LOGIN:-bshack}" ;;
  "api repos/Photivra/nope-camera/commits/"*" --silent") [[ -z ${GH_NO_COMMIT:-} ]] ;;
  "api repos/Photivra/nope-camera/statuses/"*) [[ -z ${GH_FAIL_POST:-} ]] && echo "$*" >>"${GH_POSTS:-/dev/null}" ;;
  *) echo "unexpected gh call: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$work/gh"
status() { # status <state> <login> <key> [created at] [context]
  printf '{"id":1,"state":"%s","context":"%s","description":"iPhone, iPad and watch UI tests passed; key %s","created_at":"%s","creator":{"login":"%s"}}' \
    "$1" "${5:-ui-tests (owner Mac)}" "$3" "${4:-2026-11-24T10:00:00Z}" "$2"
}
check() { # check <shards result> <statuses JSON>
  (cd "$repo" && GH_STATUSES=$2 NOPE_GH="$work/gh" GITHUB_REPOSITORY=Photivra/nope-camera \
    GITHUB_EVENT_NAME=${EVENT:-push} NOPE_BASE_SHA=${BASE:-} NOPE_HEAD_SHA=$head_sha GITHUB_STEP_SUMMARY="$work/summary" scripts/check-owner-mac-proof.sh ui-tests "$1")
}
valid=$(status success bshack "$key")
other=$(printf '%064d' 7)

expect pass "shards passed, no status needed" check success "[]"
expect_output "it says the shards passed" "passed on GitHub's runners"
expect fail "shards failed, no status" check failure "[]"
expect_output "it says there is no status" "no \"ui-tests (owner Mac)\" status"
expect pass "shards failed, a valid proof" check failure "[$valid]"
expect_output "it says the proof passed" "passed with a proof from the owner's Mac"
expect pass "the job summary says which path passed" grep -qF "passed with a proof from the owner's Mac" "$work/summary"
expect pass "shards cancelled, a valid proof" check cancelled "[$valid]"
expect fail "shards cancelled, no proof" check cancelled "[]"
expect fail "shards skipped, no proof" check skipped "[]"
expect fail "a proof for other content" check failure "[$(status success bshack "$other")]"
expect_output "it names the key that differs" "is not this commit's $key"
expect fail "a proof by a login not in the list" check failure "[$(status success someone "$key")]"
expect pass "a login in another case" check failure "[$(status success BShack "$key")]"
expect fail "a pending proof" check failure "[$(status pending bshack "$key")]"
expect fail "a newer failure withdraws the proof" check failure "[$(status failure bshack "$key" 2026-11-24T11:00:00Z),$valid]"
expect pass "a newer success after a failure" check failure "[$(status failure bshack "$key" 2026-11-24T09:00:00Z),$valid]"
expect fail "a success with another context" check failure "[$(status success bshack "$key" "" other)]"
expect fail "a description without a key" check failure '[{"id":1,"state":"success","context":"ui-tests (owner Mac)","description":"passed","created_at":"x","creator":{"login":"bshack"}}]'
expect fail "a response that isn't JSON" check failure "not json"
export GH_FAIL=1; expect fail "gh fails" check failure "[$valid]"; unset GH_FAIL
# A pull request: the logins are the base commit's, whatever its own list says.
export EVENT=pull_request BASE=2222222222222222222222222222222222222222
export GH_BASE_ALLOWED='# comment\nbshack # the owner\n'
expect pass "a pull request with a login in the base's list" check failure "[$valid]"
expect fail "a pull request with a login not in the base's list" check failure "[$(status success someone "$key")]"
export GH_BASE_ALLOWED='someone\n'
expect fail "a pull request with a login only in its own list" check failure "[$valid]"
expect_output "it names the login and the list" "created by bshack, who is not in .github/owner-mac-proof-allowed.txt"
export GH_BASE_ALLOWED=
expect fail "a base without a list" check failure "[$valid]"
expect_output "it says the base's list couldn't be read" "couldn't be read at the base commit $BASE"
export BASE=
expect fail "a pull request without a base commit" check failure "[$valid]"
expect_output "it says there is no base commit" "NOPE_BASE_SHA isn't a commit id"
unset EVENT BASE GH_BASE_ALLOWED
g mv .github/owner-mac-proof-allowed.txt .github/moved.txt
expect fail "outside a pull request, no list" check failure "[$valid]"
expect_output "it says the list is missing" "owner-mac-proof-allowed.txt is missing"
g mv .github/moved.txt .github/owner-mac-proof-allowed.txt
expect fail "no head commit" bash -c "cd '$repo' && GITHUB_REPOSITORY=Photivra/nope-camera NOPE_HEAD_SHA= NOPE_GH='$work/gh' scripts/check-owner-mac-proof.sh ui-tests failure"
expect fail "usage" bash -c "cd '$repo' && scripts/check-owner-mac-proof.sh ui-tests"

# --- scripts/owner-mac-ui-proof.sh (checks and --dry-run only)
proof() { (cd "$repo" && NOPE_GH="$work/gh" NOPE_PROOF_DIR="$work/proof-tree" scripts/owner-mac-ui-proof.sh "$@"); }
expect pass "dry run on a clean tree" proof --dry-run
expect_output "it prints the status it would post" "gh api repos/Photivra/nope-camera/statuses/$head_sha -f state=success -f context=\"ui-tests (owner Mac)\" -f description=\"iPhone, iPad and watch UI tests passed; key $key\""
expect_output "it says nothing was posted" "Dry run: nothing was built, tested or posted."
expect pass "the dry run made no worktree" test ! -e "$work/proof-tree"
echo dirty >>"$repo/App/A.swift"
expect fail "a changed file" proof --dry-run
expect_output "it says the tree has changes" "the working tree has changes"
g checkout -q -- App/A.swift
touch "$repo/App/New.swift"
expect fail "an untracked file" proof --dry-run
rm "$repo/App/New.swift"
export GH_LOGIN=someone; expect fail "a login not in the list" proof --dry-run; unset GH_LOGIN
export GH_NO_COMMIT=1; expect fail "a commit GitHub doesn't have" proof --dry-run; unset GH_NO_COMMIT
expect fail "an unknown option" proof --post

# Past the dry run, with a stand-in xcodebuild: it reports its version, and a build-for-testing
# logs the scheme to $FAKE_LOG and fails when it is FAKE_FAIL_BUILD. Shard counts that can't be
# read stop the proof before any build, and nothing is posted.
mkdir -p "$work/bin"
cat >"$work/bin/xcodebuild" <<'EOF2'
#!/usr/bin/env bash
if [[ $1 == build-for-testing ]]; then
  scheme=$(printf '%s\n' "$@" | sed -n '/^-scheme$/{n;p;}')
  echo "xcodebuild stand-in: build-for-testing $scheme"
  echo "build $scheme" >>"$FAKE_LOG"
  [[ $scheme != "${FAKE_FAIL_BUILD:-}" ]]
  exit
fi
[[ $1 == -version ]] || { echo "xcodebuild stand-in: unexpected call $*" >&2; exit 1; }
# Like the real one: two lines, and more than a pipe buffer, so a reader that stops after the
# first line (head -1) breaks the pipe and, with pipefail, stops the proof (exit 141).
echo "Xcode ${FAKE_XCODE_VERSION:-27.2}"
echo "Build version 27C52"
head -c 200000 /dev/zero | tr '\0' ' '
echo
EOF2
chmod +x "$work/bin/xcodebuild"
real_proof() { (cd "$repo" && PATH="$work/bin:$PATH" NOPE_GH="$work/gh" NOPE_PROOF_DIR="$work/proof-tree-$FAKE_SHARDS" scripts/owner-mac-ui-proof.sh); }
for FAKE_SHARDS in fail 0 x; do
  export FAKE_SHARDS
  expect fail "shard count \"$FAKE_SHARDS\" stops the proof" real_proof
  expect_output "it says the counts couldn't be read ($FAKE_SHARDS)" "the shard counts couldn't be read; nothing was posted"
  cp "$work/out" "$work/proof-out"
  expect fail "no build ran and nothing was posted ($FAKE_SHARDS)" grep -qE "xcodebuild stand-in|Posted" "$work/proof-out"
done
unset FAKE_SHARDS

# The Xcode version: 27.2 (CI's) and anything newer get past the check, to the shard counts; an
# older one, or a version that can't be read, stops the proof before it makes a worktree.
for FAKE_XCODE_VERSION in 27.3 28.0 27.1 26.4 beta; do
  rm -rf "$work/proof-tree-fail"; git -C "$repo" worktree prune
  export FAKE_XCODE_VERSION FAKE_SHARDS=fail
  expect fail "Xcode $FAKE_XCODE_VERSION: the proof stops" real_proof
  case $FAKE_XCODE_VERSION in
    27.3 | 28.0) expect_output "Xcode $FAKE_XCODE_VERSION is accepted (it reaches the shard counts)" "the shard counts couldn't be read; nothing was posted" ;;
    *) expect_output "Xcode $FAKE_XCODE_VERSION is refused" "error: the proof needs Xcode 27.2 or later, this is Xcode $FAKE_XCODE_VERSION" ;;
  esac
done
unset FAKE_XCODE_VERSION FAKE_SHARDS

# Full runs with the stand-ins: 3 iPhone and 3 iPad shards, no stagger between the lanes.
runs=0
start_proof() { # start_proof: replaces the shell with one proof run (call it in a subshell)
  cd "$repo"
  PATH="$work/bin:$PATH" NOPE_GH="$work/gh" GH_POSTS="$work/posts" FAKE_LOG="$work/log" \
    FAKE_SHARDS=3 NOPE_PROOF_LANE_STAGGER=0 NOPE_PROOF_DIR="$work/run-$runs" exec scripts/owner-mac-ui-proof.sh
}
full_proof() { # full_proof: one proof run; its log in $work/log, its status posts in $work/posts
  runs=$((runs + 1))
  : >"$work/log"; : >"$work/posts"
  (start_proof)
}
posts() { wc -l <"$work/posts" | tr -d ' '; }
ran_everything() { # every shard of both lanes and the watch tests ran, each once
  local want
  want=$(printf '%s\n' "build NopeApp" "build NopeWatch" "iphone 1" "iphone 2" "iphone 3" "ipad 1" "ipad 2" "ipad 3" watch | LC_ALL=C sort)
  [[ $(LC_ALL=C sort "$work/log") == "$want" ]]
}

expect pass "a full run where everything passes" full_proof
expect_output "it says it posted" "Posted \"ui-tests (owner Mac)\" (success) on $head_sha"
expect pass "exactly one status was posted" test "$(posts)" = 1
expect pass "the post is the success status with the key" grep -qF "statuses/$head_sha -f state=success -f context=ui-tests (owner Mac) -f description=iPhone, iPad and watch UI tests passed; key $key" "$work/posts"
expect pass "every shard and the watch tests ran" ran_everything
expect pass "the worktree was removed" test ! -e "$work/run-$runs"

no_post() { expect pass "nothing was posted ($1)" test "$(posts)" = 0; }

export FAKE_FAIL_SHARDS="iphone:2"
expect fail "an iPhone shard fails" full_proof
expect_output "it lists the iPhone shard" "  iphone shard 2"
expect_output "it says nothing was posted" "these failed; nothing was posted"
no_post "iPhone shard"
expect pass "both lanes still ran every shard, and the watch tests ran" ran_everything
expect pass "the worktree is kept" test -d "$work/run-$runs/results"
export FAKE_FAIL_SHARDS="ipad:1 ipad:3"
expect fail "two iPad shards fail" full_proof
expect_output "it lists the first iPad shard" "  ipad shard 1"
expect_output "it lists the second iPad shard" "  ipad shard 3"
no_post "iPad shards"
expect pass "both lanes still ran every shard (iPad)" ran_everything
unset FAKE_FAIL_SHARDS

export FAKE_FAIL_BUILD=NopeWatch
expect fail "the watch build fails" full_proof
expect_output "it lists the watch build" "  the watch tests: the NopeWatch build failed"
no_post "watch build"
unset FAKE_FAIL_BUILD

export FAKE_FAIL_WATCH=1
expect fail "the watch tests fail" full_proof
expect_output "it lists the watch tests" "  the watch tests"
no_post "watch tests"
unset FAKE_FAIL_WATCH

export FAKE_NO_WATCH=1 FAKE_FAIL_SHARDS="ipad:2"
expect fail "the watch Simulator lookup fails" full_proof
expect_output "it lists the missing watch Simulator" "  the watch tests: no watch Simulator for"
expect_output "it lists the failed shard with it" "  ipad shard 2"
no_post "watch lookup"
unset FAKE_NO_WATCH FAKE_FAIL_SHARDS

export FAKE_ABORT="ipad:2"
expect fail "a lane that stops early" full_proof
expect_output "it says the lane stopped" "the ipad lane stopped with status"
expect_output "it lists a shard the lane didn't run" "  ipad shard 3: no result"
expect_output "it lists the shard it stopped in" "  ipad shard 2: no result"
expect fail "the iPhone lane was unaffected" grep -q "iphone" "$work/run-$runs/results/failures.txt"
expect pass "the iPhone lane passed every shard" test "$(grep -c . "$work/run-$runs/results/passed-iphone.txt")" = 3
no_post "lane stopped"
unset FAKE_ABORT

export FAKE_NO_RECORD="iphone:3"
expect fail "a lane that can't record its passes" full_proof
expect_output "it says the lane failed" "the iphone lane stopped with status 1"
expect_output "it lists a pass it couldn't record" "  iphone shard 3: no result"
no_post "unrecorded pass"
unset FAKE_NO_RECORD

export FAKE_FAIL_BUILD=NopeApp
expect fail "a failed build stops the proof" full_proof
expect_output "the exit message says nothing was posted" "the proof stopped (exit 1); nothing was posted. The worktree is $work/run-$runs"
no_post "build"
expect fail "no shard ran after the failed build" grep -q "iphone\|ipad" "$work/log"
unset FAKE_FAIL_BUILD

export GH_FAIL_POST=1
expect fail "every test passed but the post fails" full_proof
expect_output "it says the status couldn't be posted" "the status couldn't be posted; nothing was posted"
expect pass "the worktree is kept (post failed)" test -d "$work/run-$runs/results"
unset GH_FAIL_POST

# Ctrl-C while both lanes run: the proof ends, its lanes and their shards end with it, and nothing
# is posted. Job control gives the proof its own process group, so it doesn't ignore SIGINT.
# INT, TERM, QUIT, HUP, and INT then TERM (a second signal during the cleanup doesn't cut it short).
interrupt() { # interrupt <want exit status> <signal…>: sends the signals 0.1 s apart
  local want=$1 pid sig i status=0 alive=
  shift
  runs=$((runs + 1))
  : >"$work/pids"; : >"$work/log"; : >"$work/posts"
  set -m
  FAKE_SHARD_SLEEP=60 FAKE_PIDS="$work/pids" start_proof >"$work/out" 2>&1 &
  pid=$!
  set +m
  for (( i = 0; i < 100; i++ )); do [[ $(wc -l <"$work/pids") -lt 2 ]] || break; sleep 0.1; done
  if [[ $(wc -l <"$work/pids") -eq 2 ]]; then
    for sig in "$@"; do kill "-$sig" "$pid"; sleep 0.1; done
    wait "$pid" || status=$?
  else
    echo "the lanes didn't start" >>"$work/out"
    kill -KILL -- "-$pid" 2>/dev/null || true; wait "$pid" || true; status=lanes
  fi
  echo "exit $status (expected $want)" >>"$work/out"
  while read -r i; do
    if kill -0 "$i" 2>/dev/null; then echo "shard $i still runs" >>"$work/out"; kill "$i" || true; alive=1; fi
  done <"$work/pids"
  [[ $status == "$want" && -z $alive && $(grep -v '^build' "$work/log" | LC_ALL=C sort) == $'ipad 1\niphone 1' ]]
}
for signals in "130 INT" "143 TERM" "131 QUIT" "129 HUP" "130 INT TERM"; do
  # shellcheck disable=SC2086 # split into the status and the signals
  set -- $signals
  name="${*:2}"
  if interrupt "$@"; then echo "ok   $name stops the proof and both lanes"; else echo "FAIL $name stops the proof and both lanes"; sed 's/^/     /' "$work/out"; failures=$((failures + 1)); fi
  expect_output "it says nothing was posted ($name)" "nothing was posted. The worktree is"
  no_post "$name"
done

NOPE_PROOF_LANE_STAGGER=x expect fail "a stagger that isn't a number" proof --dry-run
expect_output "it says the stagger must be a number" "NOPE_PROOF_LANE_STAGGER must be a whole number"
git -C "$repo" worktree prune

# --- The record of a full run and the targeted run of a test-only fix (--after, issue #329)
cp "$here/test_only_fix.py" "$here/affected_tests.py" "$here/changed_tests.py" "$here/affected-tests-rules.txt" "$repo/scripts/"
mkdir -p "$repo/App/NopeAppUITests"
printf 'final class T2: XCTestCase {\n    func test2() { XCTAssert(false) }\n}\n' >"$repo/App/NopeAppUITests/T2.swift"
g add -A && g commit -qm "a UI test"
base=$(g rev-parse HEAD)
record=$NOPE_PROOF_RECORDS/$base
export FAKE_FAIL_SHARDS="iphone:2"
expect fail "a full run with a failed test" full_proof
expect pass "it wrote a record of the run" test -f "$record"
expect pass "the record says the run finished" grep -qx "complete yes" "$record"
expect pass "the record names the failed test" grep -qx "failed NopeAppUITests/T2/test2" "$record"
expect pass "the record names only that test" test "$(grep -c '^failed ' "$record")" = 1
unset FAKE_FAIL_SHARDS
cp "$record" "$work/base-record"

# A run that doesn't finish, or whose failed shard names no test, isn't a base.
export FAKE_ABORT="ipad:2"
expect fail "a lane that stops early (record)" full_proof
expect pass "its record says the run didn't finish" grep -qx "complete no" "$record"
unset FAKE_ABORT
export FAKE_FAIL_SHARDS="iphone:1" FAKE_NO_ROWS=1
expect fail "a failed shard with no per-test result" full_proof
expect pass "its record says the run didn't finish (no rows)" grep -qx "complete no" "$record"
unset FAKE_FAIL_SHARDS FAKE_NO_ROWS
export FAKE_FAIL_BUILD=NopeWatch
expect fail "the watch build fails (record)" full_proof
expect pass "its record says the run didn't finish (watch build)" grep -qx "complete no" "$record"
unset FAKE_FAIL_BUILD
export NOPE_PROOF_RECORDS=$work/records-file; : >"$NOPE_PROOF_RECORDS"
expect pass "a full run whose record can't be written still posts" full_proof
expect_output "it warns that the record couldn't be written" "warning: the record couldn't be written"
export NOPE_PROOF_RECORDS=$work/records
cp "$work/base-record" "$record"

# The fix: only the failed test's file changes.
sed -i.orig 's/XCTAssert(false)/XCTAssert(true)/' "$repo/App/NopeAppUITests/T2.swift"; rm -f "$repo/App/NopeAppUITests/T2.swift.orig"
g commit -qam "fix the test"
fix=$(g rev-parse HEAD)
fix_key=$(key)
after_proof() { # after_proof <base>: one targeted run
  runs=$((runs + 1))
  : >"$work/log"; : >"$work/posts"
  (cd "$repo" && PATH="$work/bin:$PATH" NOPE_GH="$work/gh" GH_POSTS="$work/posts" FAKE_LOG="$work/log" \
    FAKE_SHARDS=3 NOPE_PROOF_DIR="$work/run-$runs" scripts/owner-mac-ui-proof.sh --after "$1")
}
expect pass "dry run of a targeted run" proof --dry-run --after "$base"
expect_output "it names the base" "Targeted:    a test-only fix of $base"
expect_output "it lists the tests" "these 1 tests on iPhone 18 Pro and on iPad Air 11-inch (M4): NopeAppUITests/T2/test2"
expect pass "a targeted run where the tests pass" after_proof "$base"
expect pass "it ran the chosen tests on both devices, and no shard or watch test" \
  test "$(LC_ALL=C sort "$work/log" | tr '\n' ';')" = "build NopeApp;ipad only NopeAppUITests/T2/test2;iphone only NopeAppUITests/T2/test2;"
expect pass "it posted the status with the fix's own key" grep -qF "statuses/$fix -f state=success -f context=ui-tests (owner Mac) -f description=Targeted after ${base:0:12}: 1 UI tests passed; key $fix_key" "$work/posts"
expect pass "the worktree was removed (targeted)" test ! -e "$work/run-$runs"
valid_targeted=$(printf '{"id":2,"state":"success","context":"ui-tests (owner Mac)","description":"Targeted after %s: 1 UI tests passed; key %s","created_at":"2026-12-16T10:00:00Z","creator":{"login":"bshack"}}' "${base:0:12}" "$fix_key")
expect pass "the UI checks accept the targeted proof" bash -c "cd '$repo' && GITHUB_EVENT_NAME=push GH_STATUSES='[$valid_targeted]' NOPE_GH='$work/gh' GITHUB_REPOSITORY=Photivra/nope-camera NOPE_HEAD_SHA=$fix scripts/check-owner-mac-proof.sh ui-tests failure"

export FAKE_FAIL_SHARDS="ipad:only"
expect fail "a targeted run where a test fails" after_proof "$base"
expect_output "it lists the failed device" "  the chosen tests on iPad Air 11-inch (M4)"
no_post "targeted failure"
unset FAKE_FAIL_SHARDS

expect fail "a base with no record" proof --dry-run --after "$fix"
expect_output "it says there is no record" "no record of a full run of $fix"
sed -i.orig 's/^complete yes$/complete no/' "$record"; rm -f "$record.orig"
expect fail "a base whose run didn't finish" proof --dry-run --after "$base"
expect_output "it says the run didn't finish" "the full run of $base didn't finish"
cp "$work/base-record" "$record"
expect fail "a base that isn't a commit" proof --dry-run --after 0000000
expect_output "it says it isn't a commit" "0000000 is not a commit here"

echo changed-again >"$repo/App/A.swift"; g commit -qam "an app change too"
expect fail "a commit that changes the app isn't a test-only fix" proof --dry-run --after "$base"
expect_output "it says why" "isn't a test-only fix of $base's failed tests: the content key without tests differs from the base's (changed: App/A.swift)"
# A watch test fixed: no iPhone or iPad test runs, the watch tests do.
mkdir -p "$repo/App/NopeWatchUITests"
printf 'final class W: XCTestCase {\n    func testWatch() { XCTAssert(false) }\n}\n' >"$repo/App/NopeWatchUITests/W.swift"
g add -A && g commit -qm "a watch test"
base2=$(g rev-parse HEAD)
printf 'commit %s\nkey x\ncomplete yes\nfailed NopeWatchUITests/W/testWatch\n' "$base2" >"$NOPE_PROOF_RECORDS/$base2"
sed -i.orig 's/XCTAssert(false)/XCTAssert(true)/' "$repo/App/NopeWatchUITests/W.swift"; rm -f "$repo/App/NopeWatchUITests/W.swift.orig"; g commit -qam "fix the watch test"
expect pass "a targeted run of a watch test fix" after_proof "$base2"
expect pass "it ran only the watch tests" test "$(LC_ALL=C sort "$work/log" | tr '\n' ';')" = "build NopeApp;build NopeWatch;watch;"
expect pass "its status says so" grep -qF "description=Targeted after ${base2:0:12}: 0 UI tests and the watch tests passed; key $(key)" "$work/posts"

# A fix in a helper that a test which passed uses too: its result is kept, and counts on the pull request only.
printf 'extension XCTestCase {\n    func helper() { XCTAssert(false) }\n}\n' >"$repo/App/NopeAppUITests/Helper.swift"
printf 'final class T3: XCTestCase {\n    func test3() { helper() }\n    func test4() { helper() }\n}\n' >"$repo/App/NopeAppUITests/T3.swift"
g add -A && g commit -qm "a shared helper"
base3=$(g rev-parse HEAD)
printf 'commit %s\nkey x\ncomplete yes\nfailed NopeAppUITests/T3/test3\n' "$base3" >"$NOPE_PROOF_RECORDS/$base3"
sed -i.orig 's/XCTAssert(false)/XCTAssert(true)/' "$repo/App/NopeAppUITests/Helper.swift"; rm -f "$repo/App/NopeAppUITests/Helper.swift.orig"
g commit -qam "fix the helper"
expect pass "a targeted run of a helper's fix" after_proof "$base3"
expect pass "it ran only the failed test" test "$(LC_ALL=C sort "$work/log" | tr '\n' ';')" = "build NopeApp;ipad only NopeAppUITests/T3/test3;iphone only NopeAppUITests/T3/test3;"
expect pass "its status says that results were kept" grep -qF "description=Test fix after ${base3:0:12}: 1 UI tests passed; key $(key)" "$work/posts"
kept=$(printf '{"id":3,"state":"success","context":"ui-tests (owner Mac)","description":"Test fix after %s: 1 UI tests passed; key %s","created_at":"2026-12-26T10:00:00Z","creator":{"login":"bshack"}}' "${base3:0:12}" "$(key)")
kept_proof() { # kept_proof <event>: the check of that status
  (cd "$repo" && printf '#!/bin/sh\ncase "$*" in *contents*) cat .github/owner-mac-proof-allowed.txt ;; *) printf "%%s" "$KEPT" ;; esac\n' >"$work/gh-kept" && chmod +x "$work/gh-kept" \
    && KEPT="[$kept]" GITHUB_EVENT_NAME=$1 NOPE_BASE_SHA=$([[ $1 == push ]] || g rev-parse HEAD) NOPE_GH="$work/gh-kept" GITHUB_REPOSITORY=Photivra/nope-camera \
      NOPE_HEAD_SHA=$(g rev-parse HEAD) scripts/check-owner-mac-proof.sh ui-tests failure)
}
expect pass "a pull request's checks accept kept results" kept_proof pull_request
expect fail "the run on main doesn't" kept_proof push
expect_output "it says why (kept results)" "which count on a pull request only"
expect fail "--after without a commit" proof --after
expect fail "--after twice" proof --after "$base" --after "$base"
expect fail "--dry-run twice" proof --dry-run --dry-run
git -C "$repo" worktree prune

if [[ $failures -gt 0 ]]; then echo "$failures failure(s)"; exit 1; fi
echo "all owner Mac proof tests passed"
