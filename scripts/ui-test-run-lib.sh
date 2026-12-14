#!/usr/bin/env bash
# Shared by scripts/run-ui-test-shard.sh and scripts/run-watch-ui-tests.sh: runs xcodebuild
# test-without-building, retries a failed UI test once in the same run, says whether a failed run
# is a test failure or an infrastructure failure, runs an infrastructure failure's unfinished
# tests once more, and writes the job summary and the per-test result file (docs/TESTING.md,
# "Infrastructure and test failures" and "Flaky tests").
#
# How often a test runs, by the environment:
#   (default on GitHub Actions, or NOPE_UI_TEST_RETRY=1)
#                             -retry-tests-on-failure -test-iterations 2: a test that fails runs
#                             once more in the same xcodebuild run. A pass on that retry passes
#                             the job and is recorded as "flaky". UI tests only; unit tests never
#                             retry (they don't use this file).
#   (default elsewhere, or NOPE_UI_TEST_RETRY=0)
#                             no retry: each test runs once (a run on a Mac, and always
#                             scripts/run-all-tests.sh and the owner's Mac proof, where a test
#                             that passes only on a second try counts as a failure)
#   NOPE_UI_TEST_REPEAT=<n>   each test runs n times (1 to 20), with no retry and no second run
#                             (the on-demand workflow, .github/workflows/ui-tests-on-demand.yml);
#                             the job passes only when every run of every test passed
#   NOPE_UI_TEST_SECOND_RUN=0 no second run after an infrastructure failure
#
# A run is classified from its xcodebuild log, by each test's result in it (below):
#   passed          no test failed, and xcodebuild succeeded
#   test            a test's result is failed (with NOPE_UI_TEST_REPEAT, also flaky), or a test
#                   was cut short with no sign that the Simulator died
#   infrastructure  no test failed, and no test started, or the Simulator's host process
#                   (SimLaunchHost) left a new crash report, or the log has "simulator runtime is
#                   not available" or "(ipc/mig) server died"; preparing the Simulator failing
#                   counts too
#
# A test's result in one xcodebuild run, from its runs in the log in order (each "started"
# without a result is "interrupted"): passed or skipped when every run was; failed when none
# passed and one failed; interrupted when every run was cut short; flaky when it both passed and
# failed or was cut short (with the retry: failed, then passed on the retry).
#
# One retry in all: a test cut short in the first run of a job runs again in the second run,
# and that is its retry, so a later run of it there isn't counted (retry_not_counted). A test
# that already ran twice in the first run isn't run a third time.
#
# The caller sets: xcodebuild_args (array, without -resultBundlePath and the tests), tests
# (array of -only-testing arguments, may be empty for a whole scheme), result (the result
# bundle), job_label, device_label, shard_label, and defines prepare (boots and prepares the
# Simulator; non-zero when that fails), reboot (shuts the Simulator down before prepare runs
# again) and, optionally, readd (adds back a Simulator runtime and device that the job added with
# scripts/add-simulator-runtime.sh, before prepare runs again). It then calls run_classified.
# The caller's udid, when set, names the Simulator for setup_state (below).
#
# When preparing the Simulator failed on its second try, run_classified writes the step output
# setup=failed or setup=ready (GITHUB_OUTPUT) from setup_state, which scripts/ci-required.sh
# --setup-outcome reads: "failed" only when the Simulator's device isn't listed as available or
# its runtime isn't ready (scripts/wait-for-simulator-runtimes.sh --not-ready); otherwise
# preparing failed in installing or launching the app, and that is a test failure, not a setup
# failure. A caller may define its own setup_state.
#
#   scripts/ui-test-run-lib.sh --classify <log> <xcodebuild status> <host crashed: 0|1> [no-credit file]
#   scripts/ui-test-run-lib.sh --passed-tests <log>      -skip-testing arguments of the tests
#                                                        that passed, were skipped or were flaky
#   scripts/ui-test-run-lib.sh --results <log> <attempt> [no-credit file]
#                                                        the log's per-test results, JSON Lines
#   scripts/ui-test-run-lib.sh --iteration-args          the xcodebuild arguments for the
#                                                        environment above, one per line
#   scripts/ui-test-run-lib.sh --only-testing "<ids>" [repository root]
#                                                        -only-testing arguments of test
#                                                        identifiers (Target/Class/testName,
#                                                        separated by spaces or commas)
#   scripts/ui-test-run-lib.sh --recorded-runtime <platform> <version> <name>
#                                                        the device type of a runtime this job
#                                                        added (scripts/add-simulator-runtime.sh)
#   scripts/ui-test-run-lib.sh --simulator-host-crashed <reports dir> <marker file>
set -euo pipefail

lib_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# The retry is on by default only on GitHub Actions (GITHUB_ACTIONS is set there); a run on a Mac
# runs each test once unless NOPE_UI_TEST_RETRY=1 asks for the retry. NOPE_UI_TEST_RETRY, when
# set, decides either way.
if [[ -z ${NOPE_UI_TEST_RETRY:-} ]]; then
  if [[ -n ${GITHUB_ACTIONS:-} ]]; then NOPE_UI_TEST_RETRY=1; else NOPE_UI_TEST_RETRY=0; fi
fi
export NOPE_UI_TEST_RETRY

# Reads xcodebuild logs. Modes: results <log> <attempt> [no-credit file]; finals <log> [no-credit
# file] (Target/Class/test and result, one per line); classify-failed <log> [no-credit file] (the
# tests whose result fails the run). The no-credit file lists, as Class/test, the tests whose
# first run in this log is their retry, so a later run of them isn't counted. NOPE_UI_TEST_REPEAT and NOPE_UI_TEST_RETRY say how the run was made.
log_py() {
  python3 - "$@" <<'PY'
import json, os, re, sys

mode, log = sys.argv[1], sys.argv[2]
pattern = re.compile(r"^Test Case '-\[(\S+?)\.(\S+) (\S+)\]' (started|passed|failed|skipped)(?: \(([\d.]+) seconds\))?")
failure = re.compile(r"error: -\[(\S+?)\.(\S+) (\S+)\] : (.*)$")
runs, order, targets, messages, open_run = {}, [], {}, {}, {}
for line in open(log, errors="replace"):
    line = line.rstrip("\n")
    match = failure.search(line)
    # An expected failure (XCTExpectFailure, as in tapIfStillThere) doesn't fail its test, so it
    # is never a test's first failure. XCTest starts its message with "Expected failure:"; a real
    # failure whose own text mentions an expected failure further on still counts.
    if match and not match.group(4).lstrip().startswith("Expected failure:"):
        messages.setdefault(match.group(2) + "/" + match.group(3), match.group(4).strip()[:300])
        continue
    match = pattern.match(line)
    if not match:
        continue
    name = match.group(2) + "/" + match.group(3)
    if name not in runs:
        runs[name] = []
        order.append(name)
        targets[name] = match.group(1)
    if match.group(4) == "started":
        runs[name].append(["interrupted", 0.0])
        open_run[name] = True
    else:
        outcome = [match.group(4), float(match.group(5) or 0)]
        if open_run.get(name):
            runs[name][-1] = outcome
        else:
            runs[name].append(outcome)
        open_run[name] = False

no_credit = set()
if len(sys.argv) > 3 + (mode == "results") and sys.argv[-1]:
    path = sys.argv[-1]
    if os.path.exists(path):
        no_credit = {line.strip() for line in open(path) if line.strip()}

repeat = os.environ.get("NOPE_UI_TEST_REPEAT", "")
run_mode = "repeat" if repeat else ("once" if os.environ.get("NOPE_UI_TEST_RETRY", "0") == "0" else "retry")

def verdict(name):
    outcomes = [o for o, _ in runs[name]]
    truncated = name in no_credit and len(outcomes) > 1
    if truncated:
        outcomes = outcomes[:1]
    good = [o for o in outcomes if o in ("passed", "skipped")]
    if len(good) == len(outcomes):
        result = "skipped" if all(o == "skipped" for o in outcomes) else "passed"
    elif not good:
        result = "failed" if "failed" in outcomes else "interrupted"
    else:
        result = "flaky"
    return result, truncated

def fails_run(result):
    return result == "failed" or (result == "flaky" and run_mode == "repeat")

if mode == "finals":
    for name in order:
        print(targets[name] + "/" + name, verdict(name)[0])
elif mode == "classify-failed":
    for name in order:
        if fails_run(verdict(name)[0]):
            print(name)
elif mode == "results":
    attempt = int(sys.argv[3])
    common = {
        "attempt": attempt,
        "mode": run_mode,
        "job": os.environ.get("NOPE_JOB_LABEL", ""),
        "device": os.environ.get("NOPE_DEVICE_LABEL", ""),
        "shard": os.environ.get("NOPE_SHARD_LABEL", ""),
        "runner_image": " ".join(filter(None, [os.environ.get("ImageOS"), os.environ.get("ImageVersion")])),
        "run_id": os.environ.get("GITHUB_RUN_ID", ""),
        "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT", ""),
        "sha": os.environ.get("NOPE_HEAD_SHA") or os.environ.get("GITHUB_SHA", ""),
    }
    for name in order:
        result, truncated = verdict(name)
        row = {"test": name, "result": result,
               "seconds": round(sum(s for _, s in runs[name]), 3),
               "iterations": [o for o, _ in runs[name]], **common}
        if any(o in ("failed", "interrupted") for o, _ in runs[name]):
            row["first_failure"] = messages.get(name) or (
                "failed with no message in the log" if any(o == "failed" for o, _ in runs[name]) else "cut short with no result")
        if truncated:
            row["retry_not_counted"] = True
        print(json.dumps(row))
PY
}

# Whether an xcodebuild log shows the run ending before any test started.
no_test_started() {
  ! grep -qE "^Test Case '.*' started" "$1"
}

# Whether the Simulator's host process left a crash report newer than the marker file. Every
# booted Simulator runs under SimLaunchHost, so its crash ends them all.
simulator_host_crashed() {
  [[ -d $1 ]] && [[ -n $(find "$1" -maxdepth 1 -name 'SimLaunchHost*.ips' -newer "$2" 2>/dev/null | head -1) ]]
}

# classify <log> <xcodebuild status> <host crashed: 0|1> [no-credit file]
classify() {
  local log=$1 status=$2 crashed=$3
  if [[ -n $(log_py classify-failed "$log" "${4:-}") ]]; then echo test; return; fi
  if [[ $status -eq 0 ]]; then echo passed; return; fi
  if no_test_started "$log" || [[ $crashed -eq 1 ]] \
      || grep -qE "simulator runtime is not available|\(ipc/mig\) server died" "$log"; then
    echo infrastructure
    return
  fi
  echo test
}

# The -skip-testing arguments that keep a second run from repeating finished tests: those that
# passed, were skipped or were flaky (they passed on their retry).
passed_tests() { # passed_tests <log>
  log_py finals "$1" | awk '$2 == "passed" || $2 == "skipped" || $2 == "flaky" { print "-skip-testing:" $1 }'
}

# Target/Class/test of the tests that were cut short in a log, split by how often they ran:
# "once" (the second run is their retry) or "twice" (they already had their retry).
cut_short_tests() { # cut_short_tests <log> once|twice
  python3 - "$1" "$2" <<'PY'
import re, sys
pattern = re.compile(r"^Test Case '-\[(\S+?)\.(\S+) (\S+)\]' (started|passed|failed|skipped)")
last, starts, order = {}, {}, []
for line in open(sys.argv[1], errors="replace"):
    match = pattern.match(line)
    if not match:
        continue
    name = "/".join(match.group(1, 2, 3))
    if name not in last:
        order.append(name)
    last[name] = match.group(4)
    if match.group(4) == "started":
        starts[name] = starts.get(name, 0) + 1
for name in order:
    if last[name] == "started" and (starts[name] >= 2) == (sys.argv[2] == "twice"):
        print(name)
PY
}

results() { # results <log> <attempt> [no-credit file]
  log_py results "$@"
}

# The xcodebuild arguments that say how often each test runs (see the top of this file).
iteration_args() {
  local repeat=${NOPE_UI_TEST_REPEAT:-}
  if [[ -n $repeat ]]; then
    if ! [[ $repeat =~ ^[0-9]+$ ]] || (( 10#$repeat < 1 || 10#$repeat > 20 )); then
      echo "error: NOPE_UI_TEST_REPEAT must be a whole number from 1 to 20, not '$repeat'" >&2
      return 2
    fi
    (( 10#$repeat == 1 )) || printf '%s\n' -test-iterations "$((10#$repeat))"
  elif [[ $NOPE_UI_TEST_RETRY != 0 ]]; then
    printf '%s\n' -retry-tests-on-failure -test-iterations 2
  fi
}

# -only-testing arguments of test identifiers. Each must be Target/Class/testName, of a target
# in App/ whose Swift files have that class and test; nothing in them is evaluated.
only_testing() { # only_testing "<ids>" [repository root]
  local ids=$1 root=${2:-$lib_dir/..} id target class test count=0 list=()
  ids=${ids//,/ }
  # Split on white space only, into an array: no pattern in an identifier is expanded.
  read -r -d '' -a list <<<"$ids" || true
  for id in ${list[@]+"${list[@]}"}; do
    if ! [[ $id =~ ^([A-Za-z_][A-Za-z0-9_]*)/([A-Za-z_][A-Za-z0-9_]*)/(test[A-Za-z0-9_]*)$ ]]; then
      echo "error: '$id' is not a test identifier of the form Target/Class/testName" >&2
      return 2
    fi
    target=${BASH_REMATCH[1]} class=${BASH_REMATCH[2]} test=${BASH_REMATCH[3]}
    if [[ ! -d $root/App/$target ]]; then
      echo "error: $id: there is no test target App/$target" >&2
      return 2
    fi
    if ! grep -rqE "(class|extension) $class([^A-Za-z0-9_]|\$)" "$root/App/$target" --include='*.swift' \
        || ! grep -rqE "func $test\(\)" "$root/App/$target" --include='*.swift'; then
      echo "error: $id: no class $class with a test $test in App/$target" >&2
      return 2
    fi
    echo "-only-testing:$id"
    count=$((count + 1))
  done
  (( count > 0 )) || { echo "error: no test identifiers given" >&2; return 2; }
}

# The device type of a runtime this job added with scripts/add-simulator-runtime.sh, from the
# file it records them in, or nothing.
recorded_runtime() { # recorded_runtime <platform> <version> <name>
  local file=${SIMULATOR_ADDED_RUNTIMES_FILE:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/nope-simulator-added-runtimes}
  [[ -s $file ]] || return 0
  awk -F'\t' -v p="$1" -v v="$2" -v n="$3" '$1 == p && $2 == v && $4 == n { type = $3 } END { if (type != "") print type }' "$file"
}

case ${1:-} in
  --classify) [[ ($# -eq 4 || $# -eq 5) && -f $2 ]] || { echo "usage: $0 --classify <log> <status> <host crashed> [no-credit file]" >&2; exit 2; }
    shift; classify "$@"; exit ;;
  --passed-tests) [[ -f ${2:-} ]] || { echo "usage: $0 --passed-tests <log>" >&2; exit 2; }
    passed_tests "$2"; exit ;;
  --results) [[ ($# -eq 3 || $# -eq 4) && -f $2 ]] || { echo "usage: $0 --results <log> <attempt> [no-credit file]" >&2; exit 2; }
    shift; results "$@"; exit ;;
  --iteration-args) iteration_args; exit ;;
  --only-testing) [[ $# -ge 2 && $# -le 3 ]] || { echo "usage: $0 --only-testing \"<ids>\" [repository root]" >&2; exit 2; }
    shift; only_testing "$@"; exit ;;
  --recorded-runtime) [[ $# -eq 4 ]] || { echo "usage: $0 --recorded-runtime <platform> <version> <name>" >&2; exit 2; }
    recorded_runtime "$2" "$3" "$4"; exit ;;
  --simulator-host-crashed) [[ $# -eq 3 && -f $3 ]] || { echo "usage: $0 --simulator-host-crashed <reports dir> <marker file>" >&2; exit 2; }
    simulator_host_crashed "$2" "$3"; exit ;;
esac

# The default: nothing to add back. A caller whose job added a runtime defines its own.
readd() { :; }

# Prints "ready" when the Simulator named by udid is listed as available and its runtime is
# ready, "failed" otherwise (no udid, simctl gave no answer, the device isn't available, or the
# runtime isn't ready).
setup_state() {
  local runtime
  runtime=$("$lib_dir/with-timeout.sh" 60 xcrun simctl list devices available -j 2>/dev/null | python3 -c '
import json, sys
try:
    devices = json.load(sys.stdin)["devices"]
except Exception:
    sys.exit()
for runtime, listed in devices.items():
    if any(d.get("udid") == sys.argv[1] for d in listed):
        print(runtime); break
' "${udid:-}" 2>/dev/null) || runtime=""
  if [[ -n ${udid:-} && -n $runtime ]] && "$lib_dir/wait-for-simulator-runtimes.sh" --not-ready "$runtime" >/dev/null 2>&1; then
    echo ready
  else
    echo failed
  fi
}

# After preparing the Simulator failed on its second try: writes setup=<state> to the step's
# outputs and summarizes the job. With the Simulator ready, the app couldn't be installed or
# launched: a test failure. Otherwise an infrastructure failure. Exits 1 either way.
prepare_failed() { # prepare_failed <summary text>
  local state
  state=$(setup_state)
  [[ -z ${GITHUB_OUTPUT:-} ]] || echo "setup=$state" >>"$GITHUB_OUTPUT"
  if [[ $state == ready ]]; then
    summarize test "$1 The Simulator's runtime and device were ready, so installing or launching the app failed."
  else
    summarize infrastructure "$1"
  fi
  exit 1
}

# Logs the Simulator runtimes and every device, unavailable ones included, so the log shows the
# state of a runtime the job downloaded when preparing fails or the Simulator goes away.
log_simulator_state() { # log_simulator_state <why>
  echo "::group::Simulator runtimes and devices ($1)"
  echo "\$ xcrun simctl runtime list"
  "$lib_dir/with-timeout.sh" 60 xcrun simctl runtime list 2>&1 || echo "(simctl runtime list failed or gave no result within 60 seconds)"
  echo "\$ xcrun simctl list devices"
  "$lib_dir/with-timeout.sh" 60 xcrun simctl list devices 2>&1 || echo "(simctl list devices failed or gave no result within 60 seconds)"
  echo "::endgroup::"
}

# Before preparing again: shut the Simulator down, and add back a runtime and device the job
# added (readd), so a runtime or device that went away is added, not looked up.
reprepare() {
  reboot
  if ! readd; then
    echo "::warning::Adding the Simulator runtime and device back failed."
  fi
  prepare
}

# One xcodebuild run. Sets run_status; the log is in $log.
run_tests() { # run_tests [extra xcodebuild args…]
  rm -rf "$result"
  set +e
  xcodebuild test-without-building "${xcodebuild_args[@]}" ${tests[@]+"${tests[@]}"} \
    ${iterations[@]+"${iterations[@]}"} ${@+"$@"} -resultBundlePath "$result" 2>&1 | tee "$log"
  run_status=${PIPESTATUS[0]}
  set -e
}

# The shard's tests (its -only-testing arguments, less those of any -skip-testing argument)
# whose last row in the result file isn't passed, skipped or flaky, as Target/Class/test. Nothing
# for a job that runs a whole scheme.
unfinished_tests() { # unfinished_tests <results file> [xcodebuild arguments…]
  python3 - "$@" <<'PY'
import json, sys
path, args = sys.argv[1], sys.argv[2:]
last = {}
for line in open(path):
    if line.strip():
        row = json.loads(line); last[row["test"]] = row["result"]
skip = {a.split(":", 1)[1] for a in args if a.startswith("-skip-testing:")}
for arg in args:
    if not arg.startswith("-only-testing:"):
        continue
    name = arg.split(":", 1)[1]
    parts = name.split("/")
    if len(parts) != 3 or name in skip or "/".join(parts[:2]) in skip:
        continue
    if last.get("/".join(parts[1:])) not in ("passed", "skipped", "flaky"):
        print(name)
PY
}

# Writes the job summary (the step summary on GitHub, and the log), and the number of flaky
# tests as the step output "flaky".
summarize() { # summarize <classification> <text>
  local heading lists flaky=0
  if [[ -s $results_file ]]; then
    flaky=$(python3 -c '
import json, sys
last = {}
for line in open(sys.argv[1]):
    if line.strip():
        row = json.loads(line); last[row["test"]] = row
print(sum(1 for row in last.values() if row["result"] == "flaky" and row.get("mode") == "retry"))
' "$results_file")
  fi
  case $1 in
    passed) heading="Passed"; [[ $flaky -eq 0 ]] || heading="Passed with $flaky flaky test(s)" ;;
    test) heading="Test failure" ;;
    *) heading="Infrastructure failure" ;;
  esac
  {
    echo "### $job_label: $heading"
    echo
    echo "$2"
    if [[ -s $results_file ]]; then
      lists=$(python3 -c '
import json, sys
last = {}
for line in open(sys.argv[1]):
    if line.strip():
        row = json.loads(line); last[row["test"]] = row
bad = [r for r in last.values() if r["result"] in ("failed", "interrupted")]
flaky = [r for r in last.values() if r["result"] == "flaky"]
def why(r):
    return r.get("first_failure", "")
if bad:
    print()
    for r in bad:
        note = "; its run in the second run counted, not a later one" if r.get("retry_not_counted") else ""
        print("- `" + r["test"] + "`: " + r["result"] + " (attempt " + str(r["attempt"]) + ", runs: "
              + ", ".join(r.get("iterations", [])) + note + "): " + why(r))
if flaky and any(r.get("mode") == "repeat" for r in flaky):
    print()
    print("Passed some runs and failed others:")
    print()
    for r in flaky:
        runs = r.get("iterations", [])
        print("- `" + r["test"] + "`: " + str(runs.count("passed")) + " of " + str(len(runs)) + " passed; first failure: " + why(r))
elif flaky:
    print()
    print("Flaky: failed, then passed when run once more (docs/TESTING.md, \"Flaky tests\"):")
    print()
    for r in flaky:
        print("- `" + r["test"] + "`: " + why(r))
' "$results_file")
      [[ -z $lists ]] || echo "$lists"
    fi
    echo
  } | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
  [[ -z ${GITHUB_OUTPUT:-} ]] || echo "flaky=$flaky" >>"$GITHUB_OUTPUT"
}

# Runs the tests, classifies the result, and runs an infrastructure failure's unfinished tests
# once more. Exits 0 when every test passed (with the retry: on its first run or its retry), 1
# otherwise, 2 for a bad NOPE_UI_TEST_REPEAT.
run_classified() {
  export NOPE_JOB_LABEL=$job_label NOPE_DEVICE_LABEL=$device_label NOPE_SHARD_LABEL=$shard_label
  local reports=${NOPE_CRASH_REPORTS:-$HOME/Library/Logs/DiagnosticReports}
  local marker crashed class prepared_twice=0 note="" second_run=${NOPE_UI_TEST_SECOND_RUN:-1} arg
  local no_credit exhausted=()
  iterations=()
  local listed
  listed=$(iteration_args) || exit 2
  while IFS= read -r arg; do [[ -n $arg ]] && iterations+=("$arg"); done <<<"$listed"
  [[ -z ${NOPE_UI_TEST_REPEAT:-} ]] || second_run=0
  log=$(mktemp); marker=$(mktemp); no_credit=$(mktemp)
  results_file=${NOPE_TEST_RESULTS:-${result%.xcresult}-results.jsonl}
  : >"$results_file"
  trap 'rm -f "$log" "$marker" "$no_credit"' EXIT

  if ! prepare; then
    log_simulator_state "preparing the Simulator failed"
    echo "::warning::Infrastructure: preparing the Simulator failed; rebooting it and preparing once more."
    prepared_twice=1 note="Preparing the Simulator failed once and was run again. "
    if ! reprepare; then
      log_simulator_state "preparing the Simulator failed twice"
      prepare_failed "Preparing the Simulator failed twice; no test ran. The Simulator's runtimes and devices are in the log."
    fi
  fi

  run_tests
  results "$log" 1 >>"$results_file"
  crashed=0; simulator_host_crashed "$reports" "$marker" && crashed=1
  class=$(classify "$log" "$run_status" "$crashed")
  [[ $class != infrastructure ]] || log_simulator_state "the run ended with an infrastructure failure"

  if [[ $class == infrastructure && $prepared_twice -eq 0 && $second_run != 0 ]]; then
    local skip=()
    while IFS= read -r arg; do [[ -n $arg ]] && skip+=("$arg"); done < <(passed_tests "$log")
    if [[ ${#tests[@]} -gt 0 && ${#skip[@]} -ge ${#tests[@]} ]]; then
      # Every test has its result; only xcodebuild's own ending failed.
      summarize passed "xcodebuild ended with status $run_status after every test had passed or been skipped."
      exit 0
    fi
    local finished=${#skip[@]}
    # A test cut short once runs again, and that is its retry; one that already ran twice doesn't.
    cut_short_tests "$log" once | sed 's|^[^/]*/||' >"$no_credit"
    while IFS= read -r arg; do [[ -n $arg ]] && exhausted+=("$arg"); done < <(cut_short_tests "$log" twice)
    for arg in ${exhausted[@]+"${exhausted[@]}"}; do skip+=("-skip-testing:$arg"); done
    echo "::warning::Infrastructure failure (no test failed); rebooting the Simulator and running the tests without a result once more. $finished finished test(s) are not run again."
    note="The first run ended with an infrastructure failure; the $finished test(s) it finished were kept and the others ran once more. "
    rm -rf "${result%.xcresult}-interrupted.xcresult"
    mv "$result" "${result%.xcresult}-interrupted.xcresult" 2>/dev/null || true
    touch "$marker"
    if ! reprepare; then
      log_simulator_state "preparing the Simulator for the second run failed"
      prepare_failed "${note}Preparing the Simulator for the second run failed. The Simulator's runtimes and devices are in the log."
    fi
    run_tests ${skip[@]+"${skip[@]}"}
    results "$log" 2 "$no_credit" >>"$results_file"
    crashed=0; simulator_host_crashed "$reports" "$marker" && crashed=1
    class=$(classify "$log" "$run_status" "$crashed" "$no_credit")
    if [[ $class == infrastructure ]]; then
      log_simulator_state "the second run ended with an infrastructure failure"
      note="${note}The second run ended with an infrastructure failure too. "
    fi
    if [[ ${#exhausted[@]} -gt 0 && $class == passed ]]; then
      class=infrastructure
      note="${note}$(printf '`%s` ' "${exhausted[@]}")was cut short in its run and in its retry, and isn't run a third time. "
    fi
  elif [[ $class == infrastructure ]]; then
    note="${note}The run then ended with an infrastructure failure. "
  fi

  # A run with the retry whose tests all passed, at least one of them on its retry, while
  # xcodebuild ended with a failure status (it does after a retried failure): it passes when every
  # test of the shard has a result. Without the retry, or with no flaky test, a failure status is
  # a failure.
  if [[ $class == test && ${#tests[@]} -gt 0 && -z ${NOPE_UI_TEST_REPEAT:-} && $NOPE_UI_TEST_RETRY != 0 ]] \
      && [[ -z $(log_py classify-failed "$log" "$no_credit") ]] \
      && python3 -c '
import json, sys
last = {}
for line in open(sys.argv[1]):
    if line.strip():
        row = json.loads(line); last[row["test"]] = row["result"]
results = last.values()
sys.exit(0 if "flaky" in results and "interrupted" not in results else 1)' "$results_file" \
      && [[ -z $(unfinished_tests "$results_file" "${tests[@]}" "${xcodebuild_args[@]}") ]]; then
    class=passed
    note="${note}xcodebuild ended with status $run_status after every test had a result. "
  fi

  case $class in
    passed) summarize passed "${note}Every test passed."; exit 0 ;;
    test) summarize test "${note}A test failed, or ended without a result with no sign that the Simulator died."; exit 1 ;;
    *) summarize infrastructure "${note}No test failed."; exit 1 ;;
  esac
}
