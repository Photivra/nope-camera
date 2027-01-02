#!/usr/bin/env bash
# Decides whether a change needs the build, the unit tests, the UI tests and the DocC build of
# .github/workflows/build.yml (docs/TESTING.md, "Which changes run which jobs"):
#
#   scripts/ci-scope.sh <base> <head>
#
# It prints one line, "app=true" (a full run) or "app=false" (a light run), for the scope job's
# output, and writes the changed paths with their groups and the reason to the job summary
# (GITHUB_STEP_SUMMARY, or standard error when that isn't set).
#
# The changed paths are those of `git diff --name-only -z --no-renames <base>...<head>`: the
# changes on <head> since it left <base>, with both names of a moved file. Each path gets the
# group of the first rule in scripts/ci-scope-rules.txt that matches it, or "none". The rules are
# the base commit's, so a change to them counts only once it is merged. The run is light only when every path is in a light group (docs, store, site). It is full when:
#
#   - the event isn't a pull request (a push to main);
#   - the pull request is to main from a branch named release-*, release/* or int-*;
#   - the pull request has the label ci:full (in the event, or read again from GitHub, so that a
#     re-run after adding the label is a full run);
#   - the base or head commit is missing, the diff fails or is empty, the rules can't be read,
#     the labels can't be read, or anything else goes wrong.
#
# Environment (all optional; without them it is a full run, as for a push):
#   NOPE_CI_EVENT       the event name (github.event_name)
#   NOPE_CI_BASE_REF    the pull request's base branch
#   NOPE_CI_HEAD_REF    the pull request's head branch
#   NOPE_CI_FULL_LABEL  "true" when the event's labels include ci:full
#   NOPE_CI_PR          the pull request number, to read its labels again with gh
#   GITHUB_REPOSITORY   owner/name, for that read; GH_TOKEN for gh (pull-requests: read)
#   NOPE_GH             the gh command (default gh; the tests use a stand-in)
#
# Path names come from the pull request and are untrusted: they are read null-separated, only
# compared with the rules' patterns, and shown escaped in a code block (at most 200). Branch names
# are only compared with patterns and never shown. Run it in the repository's top directory.
set -uo pipefail

rules_file=scripts/ci-scope-rules.txt
max_listed=200
summary=${GITHUB_STEP_SUMMARY:-/dev/stderr}

decided=0
# A failure the script didn't foresee still ends in a full run.
trap '[[ $decided == 1 ]] || echo "app=true"' EXIT

work=$(mktemp -d) || { echo "app=true"; decided=1; exit 1; }
trap '[[ $decided == 1 ]] || echo "app=true"; rm -rf "$work"' EXIT

# --- The two commits --------------------------------------------------------------------------
base='' head=''
if [[ $# -eq 2 ]]; then
  base=$(git rev-parse --verify --quiet --end-of-options "$1^{commit}" 2>/dev/null) || base=
  head=$(git rev-parse --verify --quiet --end-of-options "$2^{commit}" 2>/dev/null) || head=
fi

# --- The rules, as the base commit has them ---------------------------------------------------
rule_groups=() rule_patterns=() rules_problem=
if [[ -z $base ]]; then
  : # Without a base there are no paths either: path_problem below says why the run is full.
elif ! git show "$base:$rules_file" >"$work/rules" 2>/dev/null; then
  rules_problem="the base commit's rules file $rules_file can't be read"
else
  while IFS= read -r line || [[ -n $line ]]; do
    [[ $line =~ ^[[:space:]]*(#|$) ]] && continue
    if [[ $line =~ ^(app|ci|docs|store|site)\ ([^[:space:]]+)$ ]]; then
      rule_groups+=("${BASH_REMATCH[1]}") rule_patterns+=("${BASH_REMATCH[2]}")
    else
      rules_problem="the rules file has a line that isn't \"<group> <pattern>\""
      break
    fi
  done <"$work/rules"
  [[ -n $rules_problem || ${#rule_patterns[@]} -gt 0 ]] || rules_problem="the rules file has no rules"
fi

# Sets `group` to the group of the path "$1".
classify() {
  local i
  for ((i = 0; i < ${#rule_patterns[@]}; i++)); do
    # The pattern is unquoted on purpose: it is a pattern from the rules file. The path is data.
    # shellcheck disable=SC2053
    if [[ $1 == ${rule_patterns[i]} ]]; then group=${rule_groups[i]}; return; fi
  done
  group=none
}

# --- The changed paths ------------------------------------------------------------------------
paths=() path_problem=
if [[ $# -ne 2 ]]; then
  path_problem="the script needs a base and a head commit"
elif [[ -z $base ]]; then
  path_problem="the base commit is missing"
elif [[ -z $head ]]; then
  path_problem="the head commit is missing"
elif ! git diff --name-only -z --no-renames "$base...$head" -- >"$work/paths" 2>"$work/diff-error"; then
  path_problem="the diff from the base to the head failed (for example, no common ancestor)"
else
  while IFS= read -r -d '' path; do paths+=("$path"); done <"$work/paths"
  [[ ${#paths[@]} -gt 0 ]] || path_problem="the diff is empty"
fi

count_app=0 count_ci=0 count_docs=0 count_store=0 count_site=0 count_none=0
groups=()
if [[ -z $rules_problem ]]; then
  for path in ${paths[@]+"${paths[@]}"}; do
    classify "$path"
    groups+=("$group")
    case $group in
      app) count_app=$((count_app + 1)) ;;
      ci) count_ci=$((count_ci + 1)) ;;
      docs) count_docs=$((count_docs + 1)) ;;
      store) count_store=$((count_store + 1)) ;;
      site) count_site=$((count_site + 1)) ;;
      *) count_none=$((count_none + 1)) ;;
    esac
  done
fi

# --- The labels, read again -------------------------------------------------------------------
# Prints "yes" when the pull request has the label ci:full now, "no" when it hasn't, and fails
# when its labels can't be read.
label_now() {
  local repo=${GITHUB_REPOSITORY:-} pr=${NOPE_CI_PR:-}
  [[ $repo =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ && $pr =~ ^[1-9][0-9]*$ ]] || return 1
  "${NOPE_GH:-gh}" api "repos/$repo/issues/$pr/labels?per_page=100" --jq '.[].name' >"$work/labels" 2>/dev/null || return 1
  if grep -qxF 'ci:full' "$work/labels"; then echo yes; else echo no; fi
}

# --- The decision -----------------------------------------------------------------------------
event=${NOPE_CI_EVENT:-}
base_ref=${NOPE_CI_BASE_REF:-}
head_ref=${NOPE_CI_HEAD_REF:-}
full=1 reason=
if [[ -n $rules_problem ]]; then
  reason="Full run: $rules_problem."
elif [[ $event != pull_request ]]; then
  reason="Full run: the event isn't a pull request (every push to main runs everything)."
elif [[ $base_ref == main && ($head_ref == release-* || $head_ref == release/* || $head_ref == int-*) ]]; then
  reason="Full run: this is a release pull request (to main from a branch named release-*, release/* or int-*)."
elif [[ ${NOPE_CI_FULL_LABEL:-} == true ]]; then
  reason="Full run: the pull request has the label ci:full."
elif [[ -n $path_problem ]]; then
  reason="Full run: $path_problem."
elif ((count_app + count_ci + count_none > 0)); then
  reason="Full run: $((count_app + count_ci + count_none)) changed paths are app code, CI and scripts, or in no group (app: $count_app, ci: $count_ci, none: $count_none)."
elif [[ -n ${NOPE_CI_PR:-} ]] && ! now=$(label_now); then
  reason="Full run: the pull request's labels couldn't be read."
elif [[ ${now:-no} == yes ]]; then
  reason="Full run: the pull request has the label ci:full."
else
  full=0
  reason="Light run: only documents, store text or the site changed. The build, unit tests, UI tests and DocC build are not needed; the required checks report \"Not needed for this change\"."
fi

# --- The summary and the output ---------------------------------------------------------------
{
  if ((full)); then echo "### CI scope: full run"; else echo "### CI scope: light run"; fi
  echo
  echo "$reason"
  echo
  if [[ -n $rules_problem ]]; then
    echo "The changed paths aren't listed: $rules_problem."
  elif [[ -n $path_problem ]]; then
    echo "The changed paths aren't listed: $path_problem."
  else
    echo "Changed paths: ${#paths[@]} (app: $count_app, ci: $count_ci, docs: $count_docs, store: $count_store, site: $count_site, none: $count_none). Each is shown escaped, after its group."
    echo
    echo '```text'
    for ((i = 0; i < ${#paths[@]} && i < max_listed; i++)); do
      printf '%-5s %q\n' "${groups[i]}" "${paths[i]}"
    done
    echo '```'
    if ((${#paths[@]} > max_listed)); then
      echo
      echo "$((${#paths[@]} - max_listed)) more paths aren't listed."
    fi
  fi
  echo
} >>"$summary" 2>/dev/null

if ((full)); then echo "app=true"; else echo "app=false"; fi
decided=1
