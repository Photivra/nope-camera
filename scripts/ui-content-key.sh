#!/usr/bin/env bash
# Prints the content key of a commit's UI test inputs, for a proof from the owner's Mac
# (docs/TESTING.md, "When the GitHub UI runners are failing: a proof from the owner's Mac"):
#
#   scripts/ui-content-key.sh [<commit>]            the key (64 hex digits), default HEAD
#   scripts/ui-content-key.sh --inputs [<commit>]   the lines the key is the SHA-256 of
#   scripts/ui-content-key.sh --without-tests [--inputs] [<commit>]
#                                                   the same without the test sources (below)
#
# The inputs are the git object ids of everything the UI tests build from or run with: the tree
# ids of the app and its tests, the package and its pinned dependencies, the configuration and
# the vendored and built-from-source libraries ("-" for a path the commit doesn't have), and the
# blob id of every file under scripts/ except the proof scripts (owner-mac-ui-proof.sh,
# check-owner-mac-proof.sh, test-owner-mac-proof.sh, mac-proof-probe.sh, test-mac-proof-probe.sh
# and this one), the smoke list and its script (ui-smoke-tests.sh and .txt), and the local
# affected-tests choice (affected_tests.py, test_affected_tests.py, affected-tests-rules.txt,
# test-affected-tests.sh), the comparison of changed test sources (changed_tests.py, test_changed_tests.py), the
# test-only fix choice (test_only_fix.py, test-test-only-fix.sh; issue #329), the UI test plan
# (ui_test_plan.py, test_ui_test_plan.py), the check of main's run (main_passed.py, test_main_passed.py), the hot release choice (hot_release.py,
# hot-release-rules.txt, hot-release-probe.sh, test-hot-release.sh; issue #384), and
# the scripts that only the website and the store text use (build-site.py, check-site.sh,
# preview-site.sh, site_api.py, site_checks.py, site_manual.py, site_release_guard.py, site_style_chart.py, site_file_data.py, test-check-site.sh,
# test_check_site.py, check-store.sh, test-check-store.sh; issue #280). None of them changes what
# the full UI suite runs. The workflow files, the documentation and these scripts are not inputs,
# so a change to them alone keeps the key.
# --without-tests leaves out the test sources, the same paths scripts/test_only_fix.py allows in a
# test-only fix (issue #329): Tests/, the app's unit tests App/NopeAppUnitTests, the UI test folders App/NopeAppUITests,
# App/NopeAppIntentsUITests and App/NopeWatchUITests, and the test lists
# scripts/ui-test-shards.txt and scripts/audit-coverage-baseline.txt. App/ is then listed entry by
# entry, so the rest of the app still counts. Two commits with the same key without tests build
# the same app.
# The lines are collected first and then hashed, so a failing git call never hashes part of them.
# Run it in the repository's top directory.
set -euo pipefail
mode=key without_tests=
if [[ ${1:-} == --without-tests ]]; then without_tests=1; shift; fi
if [[ ${1:-} == --inputs ]]; then mode=inputs; shift; fi
[[ $# -le 1 ]] || { echo "usage: $0 [--without-tests] [--inputs] [<commit>]" >&2; exit 2; }
rev=${1:-HEAD}
git rev-parse --verify --quiet "$rev^{commit}" >/dev/null || { echo "error: $rev is not a commit" >&2; exit 2; }

paths=(App Sources Tests Config Vendor Tools c2pa-lib Package.swift Package.resolved)
not_inputs='^scripts/(owner-mac-ui-proof|check-owner-mac-proof|test-owner-mac-proof|ui-content-key|mac-proof-probe|test-mac-proof-probe|ui-smoke-tests|test-affected-tests)\.sh$|^scripts/(ui-smoke-tests|affected-tests-rules|hot-release-rules)\.txt$|^scripts/(affected_tests|test_affected_tests|changed_tests|test_changed_tests|test_only_fix|hot_release|ui_test_plan|test_ui_test_plan|main_passed|test_main_passed|sdk_metadata_keys|test_sdk_metadata_keys)\.py$|^scripts/(test-test-only-fix|hot-release-probe|test-hot-release)\.sh$|^scripts/(preview-site|check-site|test-check-site|check-store|test-check-store)\.sh$|^scripts/(build-site|site_api|site_checks|site_manual|site_release_guard|site_style_chart|site_file_data|test_check_site|test_site_api|test_site_style_chart|test_site_file_data)\.py$'

test_sources='^(Tests|App/NopeAppUnitTests|App/NopeAppUITests|App/NopeAppIntentsUITests|App/NopeWatchUITests)$|^scripts/(ui-test-shards|audit-coverage-baseline)\.txt$'

inputs() {
  local path id skip=$not_inputs
  if [[ -n $without_tests ]]; then
    echo "nope-ui-content-key v2 without tests"
    skip="$not_inputs|$test_sources"
  else
    echo "nope-ui-content-key v2"
  fi
  for path in "${paths[@]}"; do
    if [[ -n $without_tests && $path =~ ^(App|Tests)$ ]]; then
      [[ $path == App ]] || continue
      # Each entry of App/ but the UI test folders. A failing git call ends the script.
      git -c core.quotePath=false ls-tree --full-tree "$rev" -- App/ \
        | awk -F'\t' -v skip="$skip" '$2 !~ skip { print $2, $1 }'
      continue
    fi
    id=$(git rev-parse --verify --quiet "$rev:$path") || id=-
    echo "$path $id"
  done
  git -c core.quotePath=false ls-tree -r --full-tree "$rev" -- scripts \
    | awk -F'\t' -v skip="$skip" '$2 !~ skip { print $2, $1 }'
}

lines=$(inputs)
if [[ $mode == inputs ]]; then printf '%s\n' "$lines"; exit 0; fi
if command -v sha256sum >/dev/null; then printf '%s\n' "$lines" | sha256sum | cut -d' ' -f1; else printf '%s\n' "$lines" | shasum -a 256 | cut -d' ' -f1; fi
