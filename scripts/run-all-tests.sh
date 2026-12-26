#!/usr/bin/env bash
# Runs every test that GitHub Actions runs, in CI's order, in this working tree on a Mac
# (docs/TESTING.md, "Run every test locally before CI"; issue #187):
#
#   scripts/run-all-tests.sh [--site] [--oldest-os] [--only STEP | --from STEP] [--dry-run]
#   scripts/run-all-tests.sh --affected BASE [--dry-run]
#                                       only what the changes since BASE can affect (below)
#   scripts/run-all-tests.sh --list     the steps in order, and the CI jobs each one stands for
#   scripts/run-all-tests.sh --jobs     every CI job and the step that runs it, or why none does;
#                                       a row whose workflow is - is a step with no CI job
#
# The steps, with the CI jobs they stand for (.github/workflows/build.yml unless named):
#   repo-checks     every `run:` command of repo-checks.yml, in its order (repo-checks)
#   unit-tests      the coverage gate's and the tag dumper's tests, the NopeKit unit tests with
#                   coverage on build.yml's iPhone Simulator, scripts/check-coverage.sh, and the store page
#                   tool's tests (swift test --package-path Tools/StorePage) (unit-tests-run, unit-tests)
#   file-compat     scripts/check-file-compat.sh on the unit tests' fixtures, when c2patool and
#                   exiftool are installed (scripts/install-file-validators.sh); otherwise skipped
#   package-consumer
#                   Tools/PackageConsumer built for a generic iOS device with plain imports of the
#                   package's six products (package-consumer; issue #202). No Simulator
#   example-app     Examples/ExampleCamera built for a generic iOS device, then
#                   scripts/check-brand.sh --products on the built app (example-app; issue #206).
#                   No Simulator. The brand check fails until #380 (docs/TESTING.md)
#   ui-build        build-for-testing of the app and its UI tests, and the launch screen checks of
#                   the built app (ui-build)
#   ui-tests        every iPhone shard (scripts/run-ui-test-shard.sh; ui-tests-shard, ui-tests)
#   ui-tests-ipad   every iPad shard, with the test the iPad jobs skip left out, read from
#                   build.yml (ui-tests-ipad-shard, ui-tests-ipad)
#   ui-tests-watch  the watch app's build and UI tests, every shard in one run
#                   (scripts/run-watch-ui-tests.sh; ui-build-watch, ui-tests-watch-run,
#                   ui-tests-watch-again, ui-tests-watch)
#   docs            scripts/check-docs.sh (docs-run, docs)
#   site            with --site: the site's tools, scripts/test-check-site.sh and
#                   scripts/check-site.sh --preview (pages.yml, build)
#   unit-tests-ios26, ui-tests-ios26, ui-tests-watch-watchos26
#                   with --oldest-os: the iOS 26 and watchOS 26 jobs, each when its Simulator
#                   runtime is installed on the Mac (it isn't downloaded here); otherwise skipped.
#                   No CI job: the release's iOS 26 run (docs/RELEASING.md, issue #280)
# --only STEP runs one step; --from STEP runs that step and the ones after it (a step that
# --site or --oldest-os adds runs only with that option, unless it is the step named). The UI test
# steps use the build of an earlier ui-build in the same output directory.
#
# The devices, the runner's Xcode and the iPad skip are read from build.yml, so a change there
# reaches this script. scripts/test-run-all-tests.sh (in repo-checks) fails when a CI job has no
# step here, or a step has no job.
#
# Differences from CI, on purpose: no second run after an infrastructure failure
# (NOPE_UI_TEST_SECOND_RUN=0). Each UI test runs once here as on CI, with no retry (issue #333):
# a test that passes only on a second try counts as a failure. The wait for a runner's runtime remount is off
# (SIMULATOR_RUNTIME_SETTLE_SECONDS=0). The build uses the published C2PA library that
# Package.swift pins by checksum, as the owner's Mac proof does; the c2pa-lib job builds it from
# source and is run by hand when a change touches the library.
#
# --affected BASE is for the runs while a change is built (docs/TESTING.md, "Run the tests a change
# affects"). The repository checks, the unit tests, file-compat, package-consumer, example-app and
# docs always run. The UI steps
# run what scripts/affected_tests.py chooses from the paths changed since BASE (committed or not)
# and scripts/affected-tests-rules.txt: every shard when a shared path changed; otherwise only
# the chosen iPhone and iPad tests in one run each, and the watch tests only when a watch path
# changed; no UI step when nothing the UI tests use changed. It never stands in for the full run
# on the final commit, which is the one the Mac proof records.
#
# It stops at the first failure, with the step's name and the paths of its log and result bundle,
# prints a table of the steps and their times at the end, and exits 0 only when every step that
# ran passed (a skipped step is listed as skipped). It posts nothing to GitHub. It is not the
# owner's Mac proof (scripts/owner-mac-ui-proof.sh), which runs in a clean checkout of a pushed
# commit and posts a status; the two share scripts/ui-test-run-lib.sh.
#
# Output: NOPE_RUN_ALL_DIR (default build/run-all-tests): logs/<step>.log, the result bundles and
# the derived data of each build. Run it when the Mac is otherwise idle: the UI tests are
# sensitive to load. --dry-run prints the commands without running them.
set -euo pipefail

scripts=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$scripts/.." && pwd)
workflows="$root/.github/workflows"
build_yml="$workflows/build.yml"

usage() { echo "usage: $0 [--site] [--oldest-os] [--only STEP | --from STEP] [--dry-run] | --affected BASE [--dry-run] | --list | --jobs" >&2; exit 2; }

steps=(repo-checks unit-tests file-compat package-consumer example-app ui-build ui-tests ui-tests-ipad ui-tests-watch docs)
site_steps=(site)
oldest_steps=(unit-tests-ios26 ui-tests-ios26 ui-tests-watch-watchos26)

# Every CI job (workflow, job id), the steps that stand for it ("-" for none), and a note: what
# the job is, or why no step runs it.
jobs_table() {
  cat <<'TABLE'
repo-checks.yml	repo-checks	repo-checks	the repository checks
build.yml	c2pa-lib	-	builds the C2PA library from source, or reuses it when its inputs are unchanged, and checks it for networking code; run by hand when a change touches the library (docs/TESTING.md, "The C2PA library and the networking check")
build.yml	release-checks	-	the Release builds of the signing link check and the app, checked for networking code, Debug-only tools and the notices, and the normal build that fetches the published library; run by hand before a release (docs/SECURITY_AUDIT.md)
build.yml	scope	-	decides which jobs a change needs; not a test
build.yml	unit-tests-run	unit-tests	unit tests with the coverage gate
build.yml	unit-tests	unit-tests	the reporting job: passes when unit-tests-run and release-checks passed, or when the scope says the change doesn't need it
build.yml	package-consumer	package-consumer	Tools/PackageConsumer built for a generic iOS device with plain imports (issue #202)
build.yml	example-app	example-app	the example app built for a generic iOS device and the brand check of its products (issue #206)
build.yml	ui-build	ui-build	build-for-testing and the built app's launch screen checks
build.yml	ui-tests-shard	ui-tests	the iPhone shards
build.yml	ui-tests-smoke	ui-tests	the smoke tests, run in place of the shards when a proof from the owner's Mac covers the change; the ui-tests step runs every one of them
build.yml	ui-tests-targeted	-	only a test-only fix after a failed CI run (issue #329): the chosen tests; on the Mac, scripts/owner-mac-ui-proof.sh --after does the same
build.yml	ui-tests-hot	ui-tests	only a hot release (issue #384): the smoke tests and the tests the change can affect; the ui-tests and ui-tests-ipad steps run every one of them
build.yml	ui-tests	ui-tests	passes when the iPhone shards pass, or with a Mac proof and the smoke tests
build.yml	ui-tests-ipad-shard	ui-tests-ipad	the iPad shards
build.yml	ui-tests-ipad	ui-tests-ipad	passes when the iPad shards pass
build.yml	ui-build-watch	ui-tests-watch	builds the watch app and its UI tests once for the watch shards
build.yml	ui-tests-watch-run	ui-tests-watch	the watch shards
build.yml	ui-tests-watch-again	ui-tests-watch	a watch shard on a second runner when its first was lost
build.yml	ui-tests-watch	ui-tests-watch	passes when every watch shard passes
-	release-ios26	unit-tests-ios26,ui-tests-ios26,ui-tests-watch-watchos26	no CI job: the release's iOS 26 run on the Mac (docs/RELEASING.md); the CI jobs were removed because the runner's Xcode didn't recognize the 26.5 runtime (issue #280)
build.yml	file-compat	file-compat	the external file validators
build.yml	docs-run	docs	the DocC build and docs/api
build.yml	docs	docs	the reporting job: passes when docs-run passed, or when the scope says the change doesn't need it
pages.yml	build	site	the site's build and checks
pages.yml	dependency-review	-	GitHub's review of a pull request's site dependencies; it runs on GitHub only
pages.yml	deploy	-	publishes the site; not a test
TABLE
}

site= oldest= only= from= dry_run= affected=
while [[ $# -gt 0 ]]; do
  case $1 in
    --site) site=1; shift ;;
    --oldest-os) oldest=1; shift ;;
    --only) [[ $# -ge 2 ]] || usage; only=$2; shift 2 ;;
    --from) [[ $# -ge 2 ]] || usage; from=$2; shift 2 ;;
    --dry-run) dry_run=1; shift ;;
    --affected) [[ $# -ge 2 ]] || usage; affected=$2; shift 2 ;;
    --list)
      for step in "${steps[@]}" "${site_steps[@]}" "${oldest_steps[@]}"; do
        printf '%s\t%s\n' "$step" "$(jobs_table | awk -F'\t' -v s="$step" '("," $3 ",") ~ ("," s ",") { printf "%s%s:%s", sep, $1, $2; sep = " " }')"
      done
      exit 0 ;;
    --jobs) jobs_table; exit 0 ;;
    *) usage ;;
  esac
done
[[ -z $only || -z $from ]] || { echo "error: --only and --from can't be used together" >&2; exit 2; }
[[ -z $affected || -z "$only$from$site$oldest" ]] || { echo "error: --affected can't be used with --only, --from, --site or --oldest-os" >&2; exit 2; }
all=("${steps[@]}" "${site_steps[@]}" "${oldest_steps[@]}")
known() { local s; for s in "${all[@]}"; do [[ $s == "$1" ]] && return 0; done; return 1; }
for named in $only $from; do
  known "$named" || { echo "error: no step '$named'; the steps are: ${all[*]}" >&2; exit 2; }
done

# The steps of this run, in order.
plan=("${steps[@]}")
[[ -z $site ]] || plan+=("${site_steps[@]}")
[[ -z $oldest ]] || plan+=("${oldest_steps[@]}")
if [[ -n $only ]]; then
  plan=("$only")
elif [[ -n $from ]]; then
  known_in_plan=
  for s in "${plan[@]}"; do [[ $s == "$from" ]] && known_in_plan=1; done
  [[ -n $known_in_plan ]] || plan+=("$from")
  rest=() on=
  for s in "${plan[@]}"; do [[ $s == "$from" ]] && on=1; [[ -z $on ]] || rest+=("$s"); done
  plan=("${rest[@]}")
fi

# --affected: the UI steps follow scripts/affected_tests.py's choice.
selected_ids=
if [[ -n $affected ]]; then
  git -C "$root" rev-parse --verify --quiet "$affected^{commit}" >/dev/null \
    || { echo "error: --affected $affected is not a commit" >&2; exit 2; }
  choice=$(cd "$root" && python3 -I scripts/affected_tests.py select "$affected") \
    || { echo "error: scripts/affected_tests.py failed" >&2; exit 1; }
  mode=$(sed -n 's/^mode=//p' <<<"$choice")
  watch=$(sed -n 's/^watch=//p' <<<"$choice")
  count=$(sed -n 's/^count=//p' <<<"$choice")
  sed -n 's/^why /  /p' <<<"$choice"
  case $mode in
    full) echo "Affected since $affected: a shared path changed, so every UI test runs." ;;
    none) plan=(repo-checks unit-tests file-compat package-consumer example-app docs)
      echo "Affected since $affected: no UI test uses what changed; the UI steps are skipped." ;;
    some) selected_ids=$(sed -n 's/^ids=//p' <<<"$choice")
      plan=(repo-checks unit-tests file-compat package-consumer example-app)
      [[ -z $selected_ids ]] || plan+=(ui-build ui-tests ui-tests-ipad)
      [[ $watch != true ]] || plan+=(ui-tests-watch)
      plan+=(docs)
      echo "Affected since $affected: $count UI tests on iPhone and on iPad$([[ $watch == true ]] && echo ', and the watch tests')." ;;
    *) echo "error: scripts/affected_tests.py gave no mode" >&2; exit 1 ;;
  esac
fi

out=${NOPE_RUN_ALL_DIR:-$root/build/run-all-tests}
mkdir -p "$out/logs"
out=$(cd "$out" && pwd)
cd "$root"

# Each UI test runs once here (see the top of this file): the UI test scripts run with this.
ui=(env NOPE_UI_TEST_SECOND_RUN=0 SIMULATOR_RUNTIME_SETTLE_SECONDS=0)
export SIMULATOR_ADDED_RUNTIMES_FILE="$out/added-runtimes"
: >"$SIMULATOR_ADDED_RUNTIMES_FILE"

device() { "$scripts/run-ui-test-shard.sh" --device-for "$1" "$2" | sed -n "s/^$3=//p"; }

rows=() failed_step= failed_log= failed_bundle=
seconds_text() { local s=$1; if (( s >= 3600 )); then printf '%dh %02dm %02ds' $((s / 3600)) $((s % 3600 / 60)) $((s % 60)); elif (( s >= 60 )); then printf '%dm %02ds' $((s / 60)) $((s % 60)); else printf '%ds' "$s"; fi; }

# One part of a step: runs a command with its output in the part's log, and adds a row.
part() { # part <label> <result bundle or -> <command…>
  local label=$1 bundle=$2 log started status=0
  shift 2
  log="$out/logs/${label//[^A-Za-z0-9._-]/-}.log"
  if [[ -n $dry_run ]]; then
    printf '%-28s %s\n' "$label" "$(printf '%q ' "$@")"
    return 0
  fi
  printf '%-28s ' "$label"
  started=$SECONDS
  "$@" >"$log" 2>&1 || status=$?
  local took=$((SECONDS - started))
  if [[ $status -eq 0 ]]; then
    echo "passed in $(seconds_text $took)"
    rows+=("$label	passed	$took")
    return 0
  fi
  echo "FAILED in $(seconds_text $took) (status $status)"
  rows+=("$label	failed	$took")
  failed_step=$label failed_log=$log failed_bundle=$bundle
  return 1
}
skip() { # skip <label> <why>
  printf '%-28s skipped: %s\n' "$1" "$2"
  rows+=("$1	skipped	0")
}
needs() { # needs <path> <what made it>
  [[ -n $dry_run || -e $1 ]] && return 0
  echo "error: $1 is missing; run $2 first (--from $2)" >&2
  failed_step=$2 failed_log= failed_bundle=
  return 1
}
installed_runtime() { # installed_runtime <platform> <version>
  xcrun simctl list runtimes -j 2>/dev/null | python3 -c '
import json, sys
for r in json.load(sys.stdin).get("runtimes", []):
    if r.get("platform") == sys.argv[1] and r.get("version") == sys.argv[2] and r.get("isAvailable"):
        sys.exit(0)
sys.exit(1)' "$1" "$2"
}

# repo-checks: every run command of repo-checks.yml, in its order. Only one-line commands are
# supported; a block (`run: |`) fails the step, and scripts/test-run-all-tests.sh with it.
repo_check_commands() {
  python3 - "$workflows/repo-checks.yml" <<'PY'
import re, sys
for number, line in enumerate(open(sys.argv[1]), 1):
    match = re.match(r"^\s+(?:- )?run: (.*)$", line.rstrip("\n"))
    if not match:
        continue
    command = match.group(1).strip()
    if command in ("|", ">", "|-", ">-") or not command:
        print(f"error: repo-checks.yml line {number}: a run block; only one-line commands can be run here", file=sys.stderr)
        sys.exit(1)
    print(command)
PY
}
step_repo_checks() {
  local commands
  commands=$(repo_check_commands) || return 1
  if [[ -n $dry_run ]]; then
    while IFS= read -r command; do printf '%-28s %s\n' repo-checks "$command"; done <<<"$commands"
    return 0
  fi
  part repo-checks - run_repo_checks "$commands"
}
# Each command runs in a shell of its own, as each step does on GitHub (bash -eo pipefail), so a
# failure anywhere in a command, such as in the first part of an `a && b` list, fails it. The pull
# request's base and head are CI's; locally the sign-off check has no range.
run_repo_checks() { # run_repo_checks <commands, one per line>
  local command
  while IFS= read -r command; do
    echo "+ $command"
    env -u BASE_SHA -u HEAD_SHA bash -eo pipefail -c "$command" || return 1
  done <<<"$1"
}

step_unit_tests() {
  local destination derived="$out/DerivedData-unit"
  destination=$(device iPhone 27 destination)
  rm -rf "$out/unit-tests.xcresult" "$out/unit-tests-app.xcresult" "$out/compat-fixtures"
  part "unit-tests: coverage gate tests" - scripts/test-check-coverage.sh || return 1
  part "unit-tests: tag dumper test" - scripts/test-dump-tags.sh || return 1
  # At most 6 tests at once, as in build.yml (docs/TESTING.md, "Six tests at once").
  part "unit-tests: NopeKit" "$out/unit-tests.xcresult" env TEST_RUNNER_NOPE_COMPAT_FIXTURES="$out/compat-fixtures" \
    TEST_RUNNER_SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH=6 \
    xcodebuild test -scheme NopeKit-Package -destination "$destination" -derivedDataPath "$derived" \
    -resultBundlePath "$out/unit-tests.xcresult" -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO \
    'OTHER_SWIFT_FLAGS=$(inherited) -Xllvm -instrprof-atomic-counter-update-all' || return 1
  # The app's own unit tests (decision 209): NopeUI's tests, unhosted, from the app's project.
  part "unit-tests: app" "$out/unit-tests-app.xcresult" \
    xcodebuild test -project App/NopeCamera.xcodeproj -scheme NopeUI -destination "$destination" \
    -derivedDataPath "$out/DerivedData-unit-app" -resultBundlePath "$out/unit-tests-app.xcresult" \
    -enableCodeCoverage YES CODE_SIGNING_ALLOWED=NO \
    'OTHER_SWIFT_FLAGS=$(inherited) -Xllvm -instrprof-atomic-counter-update-all' || return 1
  part "unit-tests: coverage gate" - scripts/check-coverage.sh "$derived" --app "$out/DerivedData-unit-app" || return 1
  part "unit-tests: store page tool" - swift test --package-path Tools/StorePage
}

step_file_compat() {
  if ! command -v c2patool >/dev/null || ! command -v exiftool >/dev/null; then
    skip file-compat "c2patool and exiftool aren't on PATH (scripts/install-file-validators.sh <dir>)"
    return 0
  fi
  needs "$out/compat-fixtures" unit-tests || return 1
  part file-compat - scripts/check-file-compat.sh --require "c2patool exiftool" "$out/compat-fixtures"
}

# Tools/PackageConsumer builds from its own folder, as build.yml's job does (working-directory).
step_package_consumer() {
  part package-consumer - in_folder Tools/PackageConsumer xcodebuild build -quiet -scheme PackageConsumer \
    -destination generic/platform=iOS -derivedDataPath "$out/DerivedData-package-consumer" CODE_SIGNING_ALLOWED=NO
}
in_folder() { # in_folder <folder> <command…>: runs the command in that folder of the repository
  local folder=$1
  shift
  (cd "$root/$folder" && "$@")
}

# The example app and the brand check of its built products, as build.yml's example-app job.
step_example_app() {
  local derived="$out/DerivedData-example-app"
  part "example-app: build" - xcodebuild build -quiet -project Examples/ExampleCamera/ExampleCamera.xcodeproj \
    -scheme ExampleCamera -destination generic/platform=iOS -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO || return 1
  part "example-app: brand check" - scripts/check-brand.sh --products "$derived/Build/Products/Debug-iphoneos/ExampleCamera.app"
}

products="$out/DerivedData-ui/Build/Products"
step_ui_build() {
  local destination
  destination=$(device iPhone 27 destination)
  part ui-build - xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeApp \
    -destination "$destination" -derivedDataPath "$out/DerivedData-ui" CODE_SIGNING_ALLOWED=NO || return 1
  part "ui-build: launch screen checks" - scripts/check-launch-screen.sh "$products/Debug-iphonesimulator/nope.app"
}

# The -skip-testing arguments of build.yml's iPad shard job.
ipad_skips() {
  awk '/^  ui-tests-ipad-shard:$/ { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$build_yml" \
    | grep -oE -- '-skip-testing:[A-Za-z0-9_/]+' || true
}

shards() { # shards <iPhone|iPad> <label>
  local kind=$1 label=$2 name count n skips=()
  needs "$products" ui-build || return 1
  name=$(device "$kind" 27 name) || name=
  [[ -n $name ]] || { echo "error: build.yml names no $kind 27 Simulator" >&2; return 1; }
  count=$("$scripts/ui-test-shards.sh" count "$(tr '[:upper:]' '[:lower:]' <<<"$kind")") || count=
  [[ $count =~ ^[1-9][0-9]*$ ]] || { echo "error: scripts/ui-test-shards.sh gave no $kind shard count" >&2; return 1; }
  if [[ $kind == iPad ]]; then
    while IFS= read -r arg; do [[ -n $arg ]] && skips+=("$arg"); done < <(ipad_skips)
  fi
  if [[ -n $selected_ids ]]; then
    local ids=$selected_ids
    # The tests that run on iPhone only (issue #332) aren't run on iPad here either.
    if [[ $kind == iPad ]]; then
      ids=$("$scripts/ui-test-shards.sh" ipad-ids "$selected_ids" "$root") \
        || { echo "error: scripts/ui-test-shards.sh ipad-ids failed" >&2; return 1; }
    fi
    if [[ -z $ids ]]; then
      skip "$label affected" "every affected UI test runs on iPhone only (scripts/ui-test-shards.txt)"
      return
    fi
    part "$label affected" "$out/$label-affected.xcresult" \
      "${ui[@]}" "$scripts/run-ui-test-shard.sh" --only "$ids" "$name" "$products" "$out/$label-affected.xcresult" ${skips[@]+"${skips[@]}"}
    return
  fi
  for ((n = 1; n <= count; n++)); do
    part "$label $n/$count" "$out/$label-$n.xcresult" \
      "${ui[@]}" "$scripts/run-ui-test-shard.sh" "$n" "$name" "$products" "$out/$label-$n.xcresult" ${skips[@]+"${skips[@]}"} || return 1
  done
}
step_ui_tests() { shards iPhone ui-tests; }
step_ui_tests_ipad() { shards iPad ui-tests-ipad; }

watch_tests() { # watch_tests <label> <destination>
  local label=$1 destination=$2 udid derived="$out/DerivedData-$1"
  if [[ -n $dry_run ]]; then
    udid='<udid>'
  else
    udid=$("${ui[@]}" "$scripts/prepare-simulator.sh" --start "$destination" | sed -n 's/^udid=//p' | head -1)
    [[ -n $udid ]] || { echo "error: no Simulator for $destination" >&2; failed_step=$label; return 1; }
  fi
  part "$label: build" - xcodebuild build-for-testing -project App/NopeCamera.xcodeproj -scheme NopeWatch \
    -destination "id=$udid" -derivedDataPath "$derived" CODE_SIGNING_ALLOWED=NO || return 1
  # The iOS app the ui-build step built, as the watch app's companion (issue #373), as CI does.
  if [[ -d $products/Debug-iphonesimulator/nope.app ]]; then
    mkdir -p "$derived/Build/Products/Debug-iphonesimulator"
    ln -sfn "$products/Debug-iphonesimulator/nope.app" "$derived/Build/Products/Debug-iphonesimulator/nope.app"
  fi
  part "$label" "$out/$label.xcresult" "${ui[@]}" "$scripts/run-watch-ui-tests.sh" "$destination" "$derived" "$out/$label.xcresult"
}
step_ui_tests_watch() { watch_tests ui-tests-watch "$(device watch 27 destination)"; }

step_docs() { part docs - scripts/check-docs.sh "$out/DerivedData-docs"; }

step_site() {
  part "site: tools" - bash -c 'cd site && npm ci --ignore-scripts' || return 1
  part "site: check tests" - scripts/test-check-site.sh || return 1
  part "site: build and checks" - scripts/check-site.sh --preview
}

# The iOS and watchOS 26 jobs, when the runtime is installed: the device is created when it
# isn't there (scripts/add-simulator-runtime.sh); the runtime isn't downloaded here.
oldest() { # oldest <iPhone|watch> <label>; sets udid
  local platform name version type
  platform=$(device "$1" 26 platform) name=$(device "$1" 26 name) version=$(device "$1" 26 os) type=$(device "$1" 26 type)
  udid='<udid>'
  [[ -z $dry_run ]] || return 0
  if ! installed_runtime "$platform" "$version"; then
    skip "$2" "the $platform $version Simulator runtime isn't installed (xcodebuild -downloadPlatform $platform -buildVersion $version)"
    return 2
  fi
  udid=$("$scripts/add-simulator-runtime.sh" "$platform" "$version" "$type" "$name" | sed -n 's/^udid=//p' | tail -1)
  [[ -n $udid ]] || { echo "error: no $name Simulator on $platform $version" >&2; failed_step=$2; return 1; }
}
step_unit_tests_ios26() {
  local status=0 udid
  oldest iPhone unit-tests-ios26 || status=$?
  (( status != 2 )) || return 0
  (( status == 0 )) || return 1
  # The same script as build.yml's unit-tests (iOS 26) job.
  part unit-tests-ios26 "$out/unit-tests-ios26.xcresult" "$scripts/run-unit-tests-oldest-os.sh" "$(device iPhone 26 os)" \
    "$(device iPhone 26 type)" "$(device iPhone 26 name)" "$udid" "$out/DerivedData-unit-ios26" "$out/unit-tests-ios26.xcresult"
}
step_ui_tests_ios26() {
  local status=0 udid
  oldest iPhone ui-tests-ios26 || status=$?
  (( status != 2 )) || return 0
  (( status == 0 )) || return 1
  needs "$products" ui-build || return 1
  part ui-tests-ios26 "$out/ui-tests-ios26.xcresult" "${ui[@]}" SIMULATOR_OS="$(device iPhone 26 os)" \
    "$scripts/run-ui-test-shard.sh" 1 "$(device iPhone 26 name)" "$products" "$out/ui-tests-ios26.xcresult"
}
step_ui_tests_watch_watchos26() {
  local status=0 udid
  oldest watch ui-tests-watch-watchos26 || status=$?
  (( status != 2 )) || return 0
  (( status == 0 )) || return 1
  watch_tests ui-tests-watch-watchos26 "$(device watch 26 destination)"
}

if [[ -z $dry_run ]]; then
  echo "Running: ${plan[*]}"
  echo "Logs and result bundles: $out"
  # CI's Xcode is the one build.yml's DEVELOPER_DIR names (Xcode_<version>.app).
  ci_xcode=$(sed -nE 's/^  DEVELOPER_DIR: .*Xcode_([0-9.]+)\.app.*$/\1/p' "$build_yml" | head -1)
  local_xcode=$(xcodebuild -version 2>/dev/null | sed -nE 's/^Xcode ([0-9.]+).*$/\1/p' | head -1)
  if [[ -n $ci_xcode && $local_xcode != "$ci_xcode" ]]; then
    echo "warning: CI uses Xcode $ci_xcode and this Mac's selected Xcode is ${local_xcode:-not found} (xcode-select, or DEVELOPER_DIR)"
  fi
  if pgrep -qf 'xcodebuild|owner-mac-ui-proof' 2>/dev/null; then
    echo "warning: another xcodebuild or proof run is running; the UI tests are sensitive to load"
  fi
  echo
fi
for step in "${plan[@]}"; do
  # A step that fails before it runs a part (a missing input, say) is named by its step.
  "step_${step//-/_}" || { failed_step=${failed_step:-$step}; break; }
done

if [[ -n $dry_run ]]; then exit 0; fi
echo
printf '%-28s %-8s %s\n' Step Result Time
total=0
for row in ${rows[@]+"${rows[@]}"}; do
  IFS=$'\t' read -r label state took <<<"$row"
  total=$((total + took))
  printf '%-28s %-8s %s\n' "$label" "$state" "$(seconds_text "$took")"
done
printf '%-28s %-8s %s\n' total "" "$(seconds_text $total)"
if [[ -n $failed_step ]]; then
  echo
  echo "Failed: $failed_step"
  [[ -z $failed_log ]] || { echo "Log: $failed_log"; echo; tail -n 40 "$failed_log"; }
  [[ -z $failed_bundle || $failed_bundle == - || ! -e $failed_bundle ]] || echo "Result bundle: $failed_bundle"
  exit 1
fi
echo
echo "Every step that ran passed."
