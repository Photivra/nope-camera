#!/usr/bin/env bash
# Tests for scripts/run-all-tests.sh (in repo-checks):
#
# 1. It can't drift from CI: every job of build.yml, repo-checks.yml and pages.yml has a step in
#    the script or a stated reason why none runs it, every step names a job that exists, and the
#    step for repo-checks runs exactly the `run:` commands of repo-checks.yml. The iPad skip and
#    the devices come from build.yml.
# 2. It runs: in a copy of the repository's workflows with stand-ins for xcodebuild, xcrun and
#    the scripts it calls, the steps run in order, a failure stops the run with the step's name
#    and log (also when a step fails before any part runs), each repo-checks command runs in a
#    shell of its own, --only and --from choose steps, --site and --oldest-os add theirs, and each UI test
#    runs once (no retry, no second run).
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
runner="$here/run-all-tests.sh"
failures=0
check() { # check "name" "got" "want"
  if [[ $2 == "$3" ]]; then echo "ok   $1"; else echo "FAIL $1: got [$2], want [$3]"; failures=$((failures + 1)); fi
}

# The job ids of a workflow (the keys under `jobs:`).
job_ids() { awk '/^jobs:/ { on = 1; next } /^[^ #]/ { on = 0 } on && /^  [A-Za-z0-9_-]+:$/ { sub(/^  /, ""); sub(/:$/, ""); print }' "$1"; }

# 1. Drift.
table=$("$runner" --jobs)
listed_steps=$("$runner" --list | cut -f1)
for workflow in build.yml repo-checks.yml pages.yml; do
  while IFS= read -r job; do
    row=$(awk -F'\t' -v w="$workflow" -v j="$job" '$1 == w && $2 == j' <<<"$table")
    if [[ -z $row ]]; then
      echo "FAIL $workflow job $job has no step in run-all-tests.sh and no reason why not"; failures=$((failures + 1))
    elif [[ $(cut -f3 <<<"$row") == - && -z $(cut -f4 <<<"$row") ]]; then
      echo "FAIL $workflow job $job is left out with no reason"; failures=$((failures + 1))
    fi
  done < <(job_ids "$root/.github/workflows/$workflow")
done
echo "ok   every CI job has a step or a reason (checked above)"
while IFS=$'\t' read -r workflow job steps reason; do
  if [[ $workflow == - ]]; then
    # A step with no CI job (the release's iOS 26 run) says why.
    [[ -n $reason ]] || { echo "FAIL run-all-tests.sh lists $job with no CI job and no reason"; failures=$((failures + 1)); }
  elif ! job_ids "$root/.github/workflows/$workflow" | grep -qx -- "$job"; then
    echo "FAIL run-all-tests.sh names $workflow job $job, which doesn't exist"; failures=$((failures + 1))
  fi
  [[ $steps == - ]] && continue
  for step in ${steps//,/ }; do
    grep -qx -- "$step" <<<"$listed_steps" || { echo "FAIL $workflow job $job names step $step, which doesn't exist"; failures=$((failures + 1)); }
  done
done <<<"$table"
echo "ok   every job named has a workflow, every step named exists (checked above)"
while IFS= read -r step; do
  awk -F'\t' '{ print $3 }' <<<"$table" | tr ',' '\n' | grep -qx -- "$step" \
    || { echo "FAIL step $step stands for no CI job"; failures=$((failures + 1)); }
done <<<"$listed_steps"
echo "ok   every step stands for a CI job (checked above)"

# The repo-checks step runs repo-checks.yml's commands, all of them, in order.
want=$(sed -nE 's/^ +(- )?run: (.*)$/\2/p' "$root/.github/workflows/repo-checks.yml")
got=$("$runner" --dry-run --only repo-checks | sed -E 's/^repo-checks +//')
check "the repo-checks step runs repo-checks.yml's commands" "$got" "$want"
check "repo-checks.yml has only one-line commands" "$(grep -cE '^ +(- )?run: *[|>]' "$root/.github/workflows/repo-checks.yml" || true)" 0
check "repo-checks runs this test" "$(grep -c 'run: scripts/test-run-all-tests.sh$' "$root/.github/workflows/repo-checks.yml")" 1
# The iPad shards skip what build.yml's iPad jobs skip: nothing when the job has no skip.
want=$(awk '/^  ui-tests-ipad-shard:$/ { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$root/.github/workflows/build.yml" | grep -oE -- '-skip-testing:[A-Za-z0-9_/]+' || true)
got=$("$runner" --dry-run --only ui-tests-ipad | sed -n 1p | grep -oE -- '-skip-testing:[A-Za-z0-9_/]+' || true)
check "the iPad shards skip build.yml's iPad skip" "$got" "$want"
check "the unit tests use build.yml's Simulator" \
  "$("$runner" --dry-run --only unit-tests | grep -cF -- "-destination $(printf '%q' "$(sed -nE 's/^  SIMULATOR: (.*)$/\1/p' "$root/.github/workflows/build.yml")")")" 2
check "the unit tests step runs the store page tool's tests" \
  "$("$runner" --dry-run --only unit-tests | grep -c -- 'swift test --package-path Tools/StorePage')" 1
check "build.yml's unit-tests-run job runs the store page tool's tests" \
  "$(awk '/^  unit-tests-run:$/ { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$root/.github/workflows/build.yml" | grep -c 'run: swift test --package-path Tools/StorePage$')" 1
check "the unit tests run with build.yml's coverage flag" \
  "$("$runner" --dry-run --only unit-tests | grep -c -- '-enableCodeCoverage YES')" 2
check "the package's tests run at most 6 at once, here, in build.yml and on the oldest iOS" \
  "$("$runner" --dry-run --only unit-tests | grep -c -- 'TEST_RUNNER_SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH=6 xcodebuild test -scheme NopeKit-Package ')$(awk '/^      - name: Build and test NopeKit$/ { on = 1; next } /^      - name: / { on = 0 } on' "$root/.github/workflows/build.yml" | grep -c '^          TEST_RUNNER_SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH: "6"$')$(grep -c '^    TEST_RUNNER_SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH=6 \\$' "$root/scripts/run-unit-tests-oldest-os.sh")" 111
check "the unit tests step runs the app's unit tests" \
  "$("$runner" --dry-run --only unit-tests | grep -c -- '-project App/NopeCamera.xcodeproj -scheme NopeUI')" 1
check "build.yml's unit-tests-run job runs the app's unit tests" \
  "$(awk '/^  unit-tests-run:$/ { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$root/.github/workflows/build.yml" | grep -c '^ *-scheme NopeUI$')" 1
check "the coverage gate reads the app's unit tests, as build.yml's does" \
  "$("$runner" --dry-run --only unit-tests | grep -c -- 'check-coverage.sh .* --app ')$(grep -c 'run: scripts/check-coverage.sh DerivedData --app DerivedData-app$' "$root/.github/workflows/build.yml")" 11
# The two builds with no Simulator (issues #202 and #206) run what build.yml's jobs run.
job_text() { awk -v j="  $1:" '$0 == j { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$root/.github/workflows/build.yml"; }
check "the package-consumer step builds Tools/PackageConsumer in its folder for a generic iOS device" \
  "$("$runner" --dry-run --only package-consumer | grep -c -- 'in_folder Tools/PackageConsumer xcodebuild build -quiet -scheme PackageConsumer -destination generic/platform=iOS ')" 1
check "build.yml's package-consumer job builds the same scheme in the same folder" \
  "$(job_text package-consumer | grep -c -e 'working-directory: Tools/PackageConsumer$' -e "xcodebuild build -quiet -scheme PackageConsumer -destination 'generic/platform=iOS'$")" 2
check "the example-app step builds the example's scheme for a generic iOS device" \
  "$("$runner" --dry-run --only example-app | grep -c -- 'xcodebuild build -quiet -project Examples/ExampleCamera/ExampleCamera.xcodeproj -scheme ExampleCamera -destination generic/platform=iOS ')" 1
check "build.yml's example-app job builds the same scheme" \
  "$(job_text example-app | grep -c -e 'xcodebuild build -quiet -project Examples/ExampleCamera/ExampleCamera.xcodeproj$' -e "\-scheme ExampleCamera -destination 'generic/platform=iOS'$")" 2
check "the example-app step's brand check reads the built app, as build.yml's job does" \
  "$("$runner" --dry-run --only example-app | grep -c -- 'scripts/check-brand.sh --products .*/Build/Products/Debug-iphoneos/ExampleCamera.app *$')$(job_text example-app | grep -c 'run: scripts/check-brand.sh --products "$RUNNER_TEMP/example-app/Build/Products/Debug-iphoneos/ExampleCamera.app"$')" 11
check "the two builds name no Simulator destination" \
  "$({ "$runner" --dry-run --only package-consumer; "$runner" --dry-run --only example-app; job_text package-consumer; job_text example-app; } | grep -v '^ *#' | grep -ci 'simulator' || true)" 0
check "an unknown step is refused" "$("$runner" --only nonsense >/dev/null 2>&1; echo $?)" 2
check "--only and --from together are refused" "$("$runner" --only docs --from docs >/dev/null 2>&1; echo $?)" 2

# 2. A run, with stand-ins. The copy has the real workflows, run-all-tests.sh and
# run-ui-test-shard.sh (for --device-for); everything it runs records its call in $d/calls and
# fails when $d/fail names its label.
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
mkdir -p "$d/repo/scripts" "$d/repo/.github/workflows" "$d/bin" "$d/repo/site" "$d/repo/Tools/PackageConsumer"
cp "$root/.github/workflows/build.yml" "$root/.github/workflows/pages.yml" "$d/repo/.github/workflows/"
printf '%s\n' 'name: repo checks' 'jobs:' '  repo-checks:' '    steps:' '      - name: One' '        run: scripts/check-one.sh' \
  '      - name: Two' '        run: scripts/check-two.sh --flag' >"$d/repo/.github/workflows/repo-checks.yml"
cp "$runner" "$d/repo/scripts/"
cp "$here/run-ui-test-shard.sh" "$d/repo/scripts/run-ui-test-shard.real.sh"
stub() { # stub <path> [extra shell lines]: records "<name> <args>" and fails when $d/fail matches
  printf '%s\n' '#!/usr/bin/env bash' \
    "line=\"\$(basename \"\$0\") \$*\"; echo \"\$line\" >>'$d/calls'" \
    "{ printf '%s %s ' \"\$(basename \"\$0\")\" \"\${1:-}\"; env | grep -E '^(NOPE_UI_TEST_SECOND_RUN|SIMULATOR_OS)=' | sort | tr '\\n' ' '; echo; } >>'$d/env'" \
    "if [[ -s '$d/fail' ]] && grep -qF -- \"\$(cat '$d/fail')\" <<<\"\$line\"; then echo 'stand-in failure'; exit 1; fi" \
    "${2:-}" >"$1"
  chmod +x "$1"
}
for s in check-one.sh check-two.sh test-check-coverage.sh test-dump-tags.sh check-coverage.sh check-file-compat.sh \
    check-launch-screen.sh run-watch-ui-tests.sh check-docs.sh test-check-site.sh check-site.sh add-simulator-runtime.sh \
    run-unit-tests-oldest-os.sh check-brand.sh check-package-adoption.sh; do
  stub "$d/repo/scripts/$s"
done
stub "$d/repo/scripts/add-simulator-runtime.sh" 'echo udid=OLD-1'
stub "$d/repo/scripts/prepare-simulator.sh" 'echo udid=W-1'
stub "$d/repo/scripts/ui-test-shards.sh" '[[ $1 != count ]] || { [[ $2 == iphone ]] && echo 2 || echo 1; }'
stub "$d/repo/scripts/run-ui-test-shard.sh" "[[ \$1 != --device-for ]] || exec '$d/repo/scripts/run-ui-test-shard.real.sh' \"\$@\""
# The real copy reads build.yml next to it.
# It records the folder of the PackageConsumer build (the package-consumer step runs it there).
xcodebuild_stub_lines=$(printf '%s\n' '[[ $1 != -version ]] || echo "Xcode 27.2"' \
  "[[ \" \$* \" != *' -scheme PackageConsumer '* ]] || pwd -P >>'$d/pwd'")
stub "$d/bin/xcodebuild" "$xcodebuild_stub_lines"
stub "$d/bin/npm"
stub "$d/bin/swift"
stub "$d/bin/xcrun" "[[ \$* != 'simctl list runtimes -j' ]] || cat '$d/runtimes' 2>/dev/null || echo '{\"runtimes\": []}'"
# The file validators (c2patool and exiftool) may or may not be installed here, so the runs see
# a PATH without them: each PATH directory that holds one is replaced by a copy of its links
# without it. The one case of installed validators puts stand-ins first on PATH.
without_validators=
i=0
IFS=: read -ra path_dirs <<<"$PATH"
for dir in "${path_dirs[@]}"; do
  [[ -n $dir ]] || continue
  if [[ -e $dir/c2patool || -e $dir/exiftool ]]; then
    i=$((i + 1)); shadow="$d/path-$i"; mkdir -p "$shadow"
    for file in "$dir"/*; do
      name=$(basename "$file")
      [[ $name == c2patool || $name == exiftool ]] || ln -s "$file" "$shadow/$name" 2>/dev/null || true
    done
    dir=$shadow
  fi
  without_validators+="${without_validators:+:}$dir"
done
run_path=$without_validators
run() { # run [args…]: the exit status and output, with the stand-ins first on PATH
  rm -f "$d/calls" "$d/env"; : >"$d/calls"
  status=0
  output=$(cd "$d/repo" && PATH="$d/bin:$run_path" NOPE_RUN_ALL_DIR="$d/out" scripts/run-all-tests.sh "$@" 2>&1) || status=$?
}
# The calls that do work (not the version check, the device lookups or the runtime list).
calls() { grep -vE '^(xcodebuild -version|run-ui-test-shard.sh --device-for|xcrun simctl list runtimes)' "$d/calls" | cut -d' ' -f1-2 | tr '\n' ';'; }

: >"$d/fail"
mkdir -p "$d/out/DerivedData-ui/Build/Products"
run
check "a full run passes" "$status" 0
check "a full run runs the steps in CI's order" "$(calls)" \
  "check-one.sh ;check-two.sh --flag;test-check-coverage.sh ;test-dump-tags.sh ;xcodebuild test;xcodebuild test;check-coverage.sh $d/out/DerivedData-unit;swift test;xcodebuild build;check-package-adoption.sh ;xcodebuild build;check-brand.sh --products;check-package-adoption.sh ;xcodebuild build-for-testing;check-launch-screen.sh $d/out/DerivedData-ui/Build/Products/Debug-iphonesimulator/nope.app;ui-test-shards.sh count;run-ui-test-shard.sh 1;run-ui-test-shard.sh 2;ui-test-shards.sh count;run-ui-test-shard.sh 1;prepare-simulator.sh --start;xcodebuild build-for-testing;run-watch-ui-tests.sh platform=watchOS;check-docs.sh $d/out/DerivedData-docs;"
check "the summary table lists each part and a total" "$(sed -n '/^Step /,$p' <<<"$output" | grep -cE '^(repo-checks|ui-tests 2/2|ui-tests-ipad 1/1|ui-tests-watch|docs|total) ')" 6
check "the file validators are skipped when they aren't installed" "$(grep -c '^file-compat  *skipped' <<<"$output")" 2
check "a full run says every step passed" "$(tail -1 <<<"$output")" "Every step that ran passed."
check "each UI test runs once: no second run" \
  "$(grep -E '^run-(ui-test-shard|watch-ui-tests)\.sh [0-9p]' "$d/env" | grep -vc 'NOPE_UI_TEST_SECOND_RUN=0' || true)/$(grep -cE '^run-(ui-test-shard|watch-ui-tests)\.sh [0-9p]' "$d/env")" 0/4
check "the other steps keep their environment" "$(grep -E '^(check-one|check-docs)\.sh ' "$d/env" | grep -c NOPE_UI_TEST || true)" 0

echo "run-ui-test-shard.sh 2" >"$d/fail"
run
check "a failure fails the run" "$status" 1
check "a failure stops the run" "$(grep -c 'run-ui-test-shard.sh 1 iPad\|run-watch-ui-tests\|check-docs' "$d/calls" || true)" 0
check "a failure names the step" "$(grep '^Failed: ' <<<"$output")" "Failed: ui-tests 2/2"
check "a failure names its log" "$(grep -c "^Log: $d/out/logs/ui-tests-2-2.log$" <<<"$output")" 1
check "a failure shows the end of its log" "$(grep -c '^stand-in failure$' <<<"$output")" 1
check "a failure's table row" "$(grep -cE '^ui-tests 2/2 +failed ' <<<"$output")" 1

: >"$d/fail"
mkdir -p "$d/out/DerivedData-ui/Build/Products"
run --from ui-tests-ipad
check "--from starts at the step" "$(calls)" \
  "ui-test-shards.sh count;run-ui-test-shard.sh 1;prepare-simulator.sh --start;xcodebuild build-for-testing;run-watch-ui-tests.sh platform=watchOS;check-docs.sh $d/out/DerivedData-docs;"
rm -f "$d/pwd"
run --only package-consumer
check "package-consumer runs one build, then checks that it used the tested versions" "$status/$(calls)" "0/xcodebuild build;check-package-adoption.sh ;"
check "package-consumer builds in Tools/PackageConsumer" "$(cat "$d/pwd")" "$(cd "$d/repo/Tools/PackageConsumer" && pwd -P)"
run --only example-app
check "example-app builds, then checks the built app's brand and the versions it used" "$status/$(calls)" "0/xcodebuild build;check-brand.sh --products;check-package-adoption.sh ;"
check "the brand check reads the example's built app" \
  "$(grep -c "^check-brand.sh --products $d/out/DerivedData-example-app/Build/Products/Debug-iphoneos/ExampleCamera.app$" "$d/calls")" 1
echo "-scheme ExampleCamera" >"$d/fail"
run --only example-app
check "a failed example build stops before the brand check" "$status/$(calls)/$(grep '^Failed: ' <<<"$output")" "1/xcodebuild build;/Failed: example-app: build"
echo "check-brand.sh --products" >"$d/fail"
run --only example-app
check "a brand finding fails example-app, named" "$status/$(grep '^Failed: ' <<<"$output")" "1/Failed: example-app: brand check"
: >"$d/fail"
run --only docs
check "--only runs one step" "$(calls)" "check-docs.sh $d/out/DerivedData-docs;"
run --only site
check "--only runs a step that an option adds" "$(calls)" "npm ci;test-check-site.sh ;check-site.sh --preview;"
run --from docs --site
check "--site adds the site's checks after docs" "$(calls)" "check-docs.sh $d/out/DerivedData-docs;npm ci;test-check-site.sh ;check-site.sh --preview;"
rm -rf "$d/out/DerivedData-ui"
run --only ui-tests
check "the UI shards need a build first" "$status" 1
check "the UI shards name the step to run first" "$(grep -c 'run ui-build first (--from ui-build)' <<<"$output")" 1
mkdir -p "$d/out/DerivedData-ui/Build/Products"
run --from docs --oldest-os
check "--oldest-os without the runtimes: the iOS and watchOS 26 jobs are skipped" "$status/$(grep -c 'skipped: the .* 26.5 Simulator runtime isn.t installed' <<<"$output")" 0/3
echo '{"runtimes": [{"platform": "iOS", "version": "26.5", "isAvailable": true}, {"platform": "watchOS", "version": "26.5", "isAvailable": true}]}' >"$d/runtimes"
run --from docs --oldest-os
check "--oldest-os with the runtimes runs the iOS and watchOS 26 jobs" "$(calls)" \
  "check-docs.sh $d/out/DerivedData-docs;add-simulator-runtime.sh iOS;run-unit-tests-oldest-os.sh 26.5;add-simulator-runtime.sh iOS;run-ui-test-shard.sh 1;add-simulator-runtime.sh watchOS;prepare-simulator.sh --start;xcodebuild build-for-testing;run-watch-ui-tests.sh platform=watchOS;"
check "the iOS 26 shard runs on build.yml's oldest iPhone and OS" "$(grep -c "^run-ui-test-shard.sh 1 iPhone 17 Pro " "$d/calls")/$(grep -c 'SIMULATOR_OS=26.5' "$d/env")" 1/1
check "the iOS 26 unit tests run with build.yml's job script on the iPhone the runtime script gave" \
  "$(grep -c "^run-unit-tests-oldest-os.sh 26.5 iPhone-17-Pro iPhone 17 Pro OLD-1 $d/out/DerivedData-unit-ios26 $d/out/unit-tests-ios26.xcresult$" "$d/calls")" 1
check "no build.yml job runs the iOS 26 unit tests (issue #280)" \
  "$(grep -c 'run-unit-tests-oldest-os.sh' "$root/.github/workflows/build.yml" || true)" 0

# Each repo-checks command runs in a shell of its own: a failure in the first part of an `&&`
# list fails the step, though a later command passes.
cp "$d/repo/.github/workflows/repo-checks.yml" "$d/repo-checks.yml"
printf '%s\n' 'name: repo checks' 'jobs:' '  repo-checks:' '    steps:' '      - name: One' '        run: scripts/check-one.sh && false && scripts/check-one.sh again' \
  '      - name: Two' '        run: scripts/check-two.sh --flag' >"$d/repo/.github/workflows/repo-checks.yml"
run --only repo-checks
check "a failure inside an && list fails repo-checks" "$status/$(grep '^Failed: ' <<<"$output")" "1/Failed: repo-checks"
check "a failed repo-checks command stops the step" "$(calls)" "check-one.sh ;"
printf '%s\n' 'name: repo checks' 'jobs:' '  repo-checks:' '    steps:' '      - name: Block' '        run: |' '          scripts/check-one.sh' >"$d/repo/.github/workflows/repo-checks.yml"
run --only repo-checks
check "a run block fails repo-checks, named" "$status/$(grep '^Failed: ' <<<"$output")" "1/Failed: repo-checks"
check "a run block isn't reported as passed" "$(grep -c 'Every step that ran passed' <<<"$output" || true)" 0
cp "$d/repo-checks.yml" "$d/repo/.github/workflows/repo-checks.yml"
# A step that fails before any part runs still fails the run, with the step's name.
stub "$d/repo/scripts/ui-test-shards.sh" '[[ $1 != count ]] || exit 1'
run --only ui-tests
check "no shard count fails the UI test step, named" "$status/$(grep '^Failed: ' <<<"$output")" "1/Failed: ui-tests"
check "no shard count isn't reported as passed" "$(grep -c 'Every step that ran passed' <<<"$output" || true)" 0
stub "$d/repo/scripts/ui-test-shards.sh" '[[ $1 != count ]] || { [[ $2 == iphone ]] && echo 2 || echo 1; }'

# With the file validators installed (stand-ins here), file-compat checks the unit tests' fixtures.
check "the runs see no file validators" "$(PATH="$d/bin:$run_path" command -v c2patool exiftool || true)" ""
mkdir -p "$d/validators"
stub "$d/validators/c2patool"
stub "$d/validators/exiftool"
rm -rf "$d/out/compat-fixtures"
run_path="$d/validators:$without_validators"
run --only file-compat
check "file-compat needs the unit tests' fixtures" "$status/$(grep '^Failed: ' <<<"$output")" "1/Failed: unit-tests"
mkdir -p "$d/out/compat-fixtures"
run --only file-compat
check "the file validators run when they're installed" "$status/$(calls)" \
  "0/check-file-compat.sh --require;"
check "the installed validators are named to check-file-compat.sh" \
  "$(grep -c "^check-file-compat.sh --require c2patool exiftool $d/out/compat-fixtures$" "$d/calls")" 1
check "the file validators aren't skipped when they're installed" "$(grep -c '^file-compat  *skipped' <<<"$output" || true)" 0
run_path=$without_validators

# --affected on iPad leaves out the tests that run on iPhone only (issue #332): the iPad step runs
# the ids scripts/ui-test-shards.sh ipad-ids gives, and is skipped when it gives none.
printf '%s\n' 'print("mode=some\nwatch=false\ncount=2\nids=NopeAppUITests/A/testOne,NopeAppUITests/A/testTwo")' >"$d/repo/scripts/affected_tests.py"
stub "$d/repo/scripts/ui-test-shards.sh" "[[ \$1 != count ]] || echo 1; [[ \$1 != ipad-ids ]] || cat '$d/ipad-ids'"
git -C "$d/repo" init -q && git -C "$d/repo" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m base
mkdir -p "$d/out/DerivedData-ui/Build/Products"
echo "NopeAppUITests/A/testOne" >"$d/ipad-ids"
run --affected HEAD
check "--affected: iPhone runs every chosen test, iPad the ones ipad-ids keeps" \
  "$status/$(grep -E '^run-ui-test-shard.sh --only' "$d/calls" | cut -d' ' -f1-4 | tr '\n' ';')" \
  "0/run-ui-test-shard.sh --only NopeAppUITests/A/testOne,NopeAppUITests/A/testTwo iPhone;run-ui-test-shard.sh --only NopeAppUITests/A/testOne iPad;"
: >"$d/ipad-ids"
run --affected HEAD
check "--affected: no iPad run when every chosen test is iPhone only" \
  "$status/$(grep -c 'run-ui-test-shard.sh --only' "$d/calls")/$(grep -c '^ui-tests-ipad affected  *skipped: every affected UI test runs on iPhone only' <<<"$output")" "0/1/1"
stub "$d/repo/scripts/ui-test-shards.sh" "[[ \$1 != count ]] || echo 1; [[ \$1 != ipad-ids ]] || exit 1"
run --affected HEAD
check "--affected: a failed ipad-ids fails the iPad step" "$status/$(grep -c 'ipad-ids failed' <<<"$output")" "1/1"

if [[ $failures -ne 0 ]]; then echo "$failures case(s) failed"; exit 1; fi
echo "all run-all-tests tests passed"
