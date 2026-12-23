#!/usr/bin/env bash
# The workflow rules for the App Store Connect API key (issues #160 and #161) and for
# pull_request_target (issue #270), and their tests.
# Runs on every pull request in repo-checks.
# Usage: scripts/test-workflows.sh            the tests, then every file in .github/workflows/
#        scripts/test-workflows.sh --check <workflow.yml>...   only the rules, on those files
#
# Every workflow file is checked for:
#   - every `uses:` pinned to a full commit SHA (AGENTS.md, "Keep the repository clean");
#   - the word `secrets` (`secrets.X`, `secrets[...]`, `toJSON(secrets)`, `secrets: inherit`)
#     only inside a job that runs in the `app-store` environment;
#   - no download handed straight to a shell (`curl ... | sh`, `bash <(curl ...)`,
#     `sh -c "$(curl ...)"`): a tool's installer is a pinned release checked before it runs, as in
#     scripts/install-rustup.sh (issue #407).
# A release workflow (one with a job in the `app-store` environment, or named testflight.yml or
# store-page.yml) is also checked for:
#   - `workflow_dispatch` as its only trigger: no pull_request, pull_request_target, push,
#     schedule or other event can start it;
#   - top-level permissions of exactly `contents: read`;
#   - no `${{ ... }}` expression inside a `run:` script, so inputs reach scripts only as
#     environment variables and are never spliced into a command line;
#   - no build or package command (`swift build`, `run`, `test` or `package`) in a step that names a
#     secret: a tool is built in an earlier step, so no manifest, plug-in or package code runs with
#     the key;
#   - no command tracing (`set -x`, `set -o xtrace`, `bash -x`) and no step debug switches;
#   - in each `app-store` job: only GitHub's own checkout and download-artifact actions, and every
#     checkout of `main` (`ref: main`) without stored credentials.
# A workflow started by `pull_request_target` (which runs with the base repository's token, also
# for a pull request from a fork) is checked for:
#   - `pull_request_target` as its only trigger, with `types: [opened]` only;
#   - top-level permissions of exactly `pull-requests: write`, and no job that sets its own;
#   - no action at all, and no `run:` script that fetches code (git clone, fetch, pull, checkout or
#     switch, gh pr checkout or diff, gh repo clone, refs/pull/, a .patch or .diff file), so the
#     pull request's code is never fetched or run;
#   - no `${{ ... }}` expression inside a `run:` script, comment lines included, so the pull
#     request's title, branch or author reach scripts only as environment variables.
# The rules apply when `pull_request_target` appears anywhere outside a comment, so a trigger in a
# form the reader doesn't parse fails the trigger rule.
# The files are read line by line by indentation, which is enough for the plain block style these
# workflows use; a form the reader doesn't understand fails rather than passes.
#
# The tests also run scripts/archive-app.sh and scripts/export-and-upload.sh against a fake
# xcodebuild: the archive's arguments (Release, the App Store bundle identifier, the build number,
# the source commit, signing off), the refusal of a tree with uncommitted changes, and the key
# file's permissions and its removal after a failed export.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"

rules() {
  python3 -I - "$@" <<'PY'
import os
import re
import sys

RELEASE_NAMES = {"testflight.yml", "store-page.yml"}
ENVIRONMENT = "app-store"
PINNED = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_./-]+@[0-9a-f]{40}(\s+#.*)?$")
ALLOWED_WITH_KEY = {"actions/checkout", "actions/download-artifact"}
FETCHES_CODE = re.compile(r"\bgit\s+(clone|fetch|pull|checkout|switch)\b|\bgh\s+pr\s+(checkout|diff)\b|\bgh\s+repo\s+clone\b|refs/pull/|\.patch\b|\.diff\b")
DOWNLOAD_INTO_SHELL = re.compile(r"\b(curl|wget)\b.*?\|\s*(sudo\s+(-\S+\s+)*)?(\S*/)?(env\s+)?(ba|z|da|k)?sh\b"
                                 r"|\b(ba|z|da|k)?sh\s+(-\S+\s+)*[\"']?(<|\$)\(\s*(curl|wget)\b|sh\.rustup\.rs")
BUILDS = re.compile(r"\bswift\s+(build|run|test|package)\b")
TRACING = re.compile(r"\bset\s+-[a-wyz]*x|\bset\s+-o\s+xtrace|\bbash\s+-[a-wyz]*x\b|ACTIONS_STEP_DEBUG|ACTIONS_RUNNER_DEBUG")


def indent(line):
    return len(line) - len(line.lstrip(" "))


def meaningful(lines):
    """(number, text) of each line that isn't blank or only a comment."""
    return [(n, l.rstrip("\n")) for n, l in enumerate(lines, 1) if l.strip() and not l.strip().startswith("#")]


def block(rows, start):
    """The rows indented deeper than rows[start], which follow it."""
    level = indent(rows[start][1])
    end = start + 1
    while end < len(rows) and indent(rows[end][1]) > level:
        end += 1
    return rows[start + 1:end]


def key_of(text):
    match = re.match(r"^\s*(-\s+)?([A-Za-z0-9_-]+|\"[^\"]+\"|'[^']+'):(\s|$)", text)
    return match.group(2).strip("\"'") if match else None


def value_of(text):
    return text.split(":", 1)[1].split(" #", 1)[0].strip().strip("\"'")


def triggers(rows):
    for i, (_, text) in enumerate(rows):
        if indent(text) == 0 and key_of(text) in ("on", "true"):
            inline = value_of(text)
            if inline.startswith("["):
                return [t.strip().strip("\"'") for t in inline.strip("[]").split(",") if t.strip()]
            if inline:
                return [inline]
            children = block(rows, i)
            if not children:
                return []
            level = indent(children[0][1])
            return [key_of(t) or t.strip() for _, t in children if indent(t) == level]
    return None


def permissions(rows):
    for i, (_, text) in enumerate(rows):
        if indent(text) == 0 and key_of(text) == "permissions":
            inline = value_of(text)
            if inline:
                return inline
            return ", ".join(t.strip() for _, t in block(rows, i))
    return None


def jobs(rows):
    """[(name, rows)] for each job."""
    for i, (_, text) in enumerate(rows):
        if indent(text) == 0 and key_of(text) == "jobs":
            children = block(rows, i)
            if not children:
                return []
            level = indent(children[0][1])
            found = []
            for j, (_, t) in enumerate(children):
                if indent(t) == level and key_of(t):
                    found.append((key_of(t), block(children, j)))
            return found
    return []


def environment(job_rows):
    for i, (_, text) in enumerate(job_rows):
        if key_of(text) == "environment":
            inline = value_of(text)
            if inline:
                return inline
            for _, t in block(job_rows, i):
                if key_of(t) == "name":
                    return value_of(t)
    return None


def steps(job_rows):
    """Each step as its rows, split at the `- ` items of the job's steps list."""
    for i, (_, text) in enumerate(job_rows):
        if key_of(text) == "steps":
            children = block(job_rows, i)
            found, current = [], []
            level = indent(children[0][1]) if children else 0
            for row in children:
                if indent(row[1]) == level and row[1].lstrip().startswith("- "):
                    if current:
                        found.append(current)
                    current = [row]
                else:
                    current.append(row)
            if current:
                found.append(current)
            return found
    return []


def step_value(step, key):
    for _, text in step:
        if key_of(text) == key:
            return value_of(text)
    return None


def run_scripts(rows):
    """(line number, script text) of every run: in the file."""
    found = []
    for i, (n, text) in enumerate(rows):
        if key_of(text) == "run":
            inline = value_of(text)
            if inline and inline not in ("|", ">", "|-", ">-", "|+", ">+"):
                found.append((n, text.split(":", 1)[1]))
            else:
                found.append((n, "\n".join(t for _, t in block(rows, i))))
    return found


def raw_run_lines(lines):
    """(number, text) of every raw line inside a run: script, comment lines included: GitHub
    expands ${{ }} before the shell sees the script, so a comment can carry an expression too.
    A line belongs to the script while it is blank or indented deeper than the `run:` key."""
    found, column = [], None
    for n, line in enumerate(lines, 1):
        text = line.rstrip("\n")
        if column is not None:
            if not text.strip() or indent(text) > column:
                found.append((n, text))
                continue
            column = None
        match = re.match(r"^(\s*(?:-\s+)?)run:(.*)$", text)
        if match:
            column = len(match.group(1))
            found.append((n, match.group(2)))
    return found


def target_problems(lines, rows, found, all_jobs):
    """(line, message) for each rule a pull_request_target workflow breaks."""
    problems = []
    found = found or []
    if found != ["pull_request_target"]:
        problems.append((1, f"a pull_request_target workflow must have no other trigger, found: {', '.join(found)}"))
    for i, (n, text) in enumerate(rows):
        if indent(text) == 0 and key_of(text) in ("on", "true"):
            types = [value_of(t) for _, t in block(rows, i) if key_of(t) == "types"]
            if types != ["[opened]"]:
                problems.append((n, f"pull_request_target must run for `types: [opened]` only, found: {', '.join(types) or 'every type'}"))
    perms = permissions(rows)
    if perms != "pull-requests: write":
        problems.append((1, f"top-level permissions must be exactly `pull-requests: write`, found: {perms or 'none'}"))
    for job, job_rows in all_jobs:
        for n, text in job_rows:
            if key_of(text) == "permissions":
                problems.append((n, f"job {job} sets its own permissions in a pull_request_target workflow"))
    for n, text in rows:
        if key_of(text) == "uses":
            action = value_of(text).split("@", 1)[0]
            problems.append((n, f"{action} in a pull_request_target workflow; no action is allowed there"))
    for n, text in raw_run_lines(lines):
        if "${{" in text:
            problems.append((n, "a ${{ }} expression inside a run: script; pass it through env:"))
        if FETCHES_CODE.search(text):
            problems.append((n, "a pull_request_target workflow fetches code; the pull request's code is never fetched"))
    return problems


def check(path):
    with open(path, encoding="utf-8") as handle:
        lines = handle.readlines()
    rows = meaningful(lines)
    name = os.path.basename(path)
    problems = []

    def problem(line, message):
        problems.append(f"{path}:{line}: {message}")

    all_jobs = jobs(rows)
    key_jobs = {job for job, job_rows in all_jobs if environment(job_rows) == ENVIRONMENT}
    release = name in RELEASE_NAMES or bool(key_jobs)

    for n, text in rows:
        if key_of(text) == "uses":
            target = text.split(":", 1)[1].split("#", 1)[0].strip().strip("\"'")
            if not target.startswith("./") and not PINNED.match(text.split(":", 1)[1].strip()):
                problem(n, f"action not pinned to a commit SHA: {target}")

    # A command may continue on the next line, after a backslash or a pipe.
    command, start = "", 0
    for n, text in rows:
        start = start if command else n
        command += text.strip()
        if command.endswith("\\") or command.endswith("|") and key_of(text) != "run":
            command = command.rstrip("\\") + " "
            continue
        if DOWNLOAD_INTO_SHELL.search(command):
            problem(start, "a download handed straight to a shell; download a pinned release and check it first")
        command = ""

    # The word secrets (secrets.X, secrets['X'], toJSON(secrets), secrets: inherit) only inside
    # app-store jobs; a trailing comment doesn't count.
    job_lines = {}
    for job, job_rows in all_jobs:
        for n, _ in job_rows:
            job_lines[n] = job
    for n, text in rows:
        if re.search(r"\bsecrets\b", text.split(" #", 1)[0]) and job_lines.get(n) not in key_jobs:
            problem(n, "a secret named outside a job in the app-store environment")

    # Any mention of pull_request_target outside a comment applies the rules, so a trigger written
    # in a form the reader doesn't parse (a flow mapping, a sequence) fails rather than passes.
    if any("pull_request_target" in text.split(" #", 1)[0] for _, text in rows):
        found = triggers(rows)
        problems.extend(f"{path}:{line}: {message}" for line, message in target_problems(lines, rows, found, all_jobs))

    if not release:
        return problems

    found = triggers(rows)
    if found is None:
        problem(1, "no `on:` triggers found")
    elif found != ["workflow_dispatch"]:
        problem(1, f"triggers must be workflow_dispatch only, found: {', '.join(found) or 'none'}")

    perms = permissions(rows)
    if perms != "contents: read":
        problem(1, f"top-level permissions must be exactly `contents: read`, found: {perms or 'none'}")

    for n, script in run_scripts(rows):
        if "${{" in script:
            problem(n, "a ${{ }} expression inside a run: script; pass it through env:")
    for n, text in rows:
        if TRACING.search(text):
            problem(n, "command tracing or step debugging turned on")

    for job, job_rows in all_jobs:
        if job not in key_jobs:
            continue
        for step in steps(job_rows):
            code = [(n, text.split(" #", 1)[0]) for n, text in step]
            if any(re.search(r"\bsecrets\b", text) for _, text in code):
                for n, text in code:
                    if BUILDS.search(text):
                        problem(n, f"job {job} builds in a step that names a secret; build in an earlier step")
            uses = step_value(step, "uses")
            if uses is None:
                continue
            action = uses.split("@", 1)[0]
            if action not in ALLOWED_WITH_KEY:
                problem(step[0][0], f"job {job} has the key and uses {action}; only "
                        f"{', '.join(sorted(ALLOWED_WITH_KEY))} are allowed there")
            if action == "actions/checkout":
                if step_value(step, "ref") != "main":
                    problem(step[0][0], f"job {job} has the key and checks out something other than main")
                if step_value(step, "repository") is not None:
                    problem(step[0][0], f"job {job} has the key and checks out another repository")
                if step_value(step, "persist-credentials") != "false":
                    problem(step[0][0], f"job {job} checks out without persist-credentials: false")
    return problems


def main(paths):
    problems = []
    for path in paths:
        problems.extend(check(path))
    for line in problems:
        print(f"workflow rules: {line}")
    if problems:
        return 1
    print(f"workflow rules: {len(paths)} workflow file(s) pass")
    return 0


sys.exit(main(sys.argv[1:]))
PY
}

if [[ "${1:-}" == "--check" ]]; then
  shift
  rules "$@"
  exit
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
pass() { echo "ok   $1"; }
fail() { echo "FAIL $1"; [[ -f "$work/out" ]] && sed 's/^/     /' "$work/out"; failures=$((failures + 1)); }
sha=3d3c42e5aac5ba805825da76410c181273ba90b1

# 1. The rules, on a passing release workflow and on one change to it per rule.
good() {
  cat <<YAML
name: release
on:
  workflow_dispatch:
    inputs:
      ref:
        type: string
permissions:
  contents: read
jobs:
  build:
    runs-on: macos
    steps:
      - name: Check
        env:
          REF: \${{ inputs.ref }}
        run: |
          echo "\$REF"
      - uses: actions/checkout@$sha # v7.0.1
        with:
          ref: \${{ inputs.ref }}
          persist-credentials: false
  upload:
    needs: build
    runs-on: macos
    environment: app-store
    steps:
      - uses: actions/checkout@$sha # v7.0.1
        with:
          ref: main
          persist-credentials: false
      - uses: actions/download-artifact@9000827ccba6bdab643e8b6fd33ac0654aef8333 # v8.0.2
        with:
          name: archive
      - name: Upload
        env:
          KEY: \${{ secrets.ASC_KEY_P8 }}
        run: scripts/upload.sh
YAML
}

case_file() { # case_file <name> <python expression on s, the file's text>
  good | python3 -I -c "import sys; s = sys.stdin.read(); sys.stdout.write($2)" >"$work/$1.yml"
  echo "$work/$1.yml"
}

expect() { # expect pass|fail "name" <file>
  local want=$1 name=$2 got
  if rules "$3" >"$work/out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then pass "$name"; else fail "$name (expected $want, got $got)"; fi
}

expect pass "a release workflow that follows every rule" "$(case_file good 's')"
expect fail "a pull_request trigger" "$(case_file pr 's.replace("on:\n", "on:\n  pull_request:\n")')"
expect fail "a pull_request_target trigger" "$(case_file prt 's.replace("on:\n", "on:\n  pull_request_target:\n")')"
expect fail "a push trigger" "$(case_file push 's.replace("on:\n", "on:\n  push:\n    branches: [main]\n")')"
expect fail "a schedule trigger" "$(case_file schedule 's.replace("on:\n", "on:\n  schedule:\n    - cron: \"0 0 * * *\"\n")')"
expect fail "triggers written inline" "$(case_file inline 's.replace("on:\n  workflow_dispatch:\n    inputs:\n      ref:\n        type: string\n", "on: [workflow_dispatch, push]\n")')"
expect fail "write permissions" "$(case_file perms 's.replace("contents: read", "contents: write")')"
expect fail "no permissions block" "$(case_file noperms 's.replace("permissions:\n  contents: read\n", "")')"
expect fail "the key job checks out the chosen ref" "$(case_file ref 's.replace("ref: main", "ref: ${{ inputs.ref }}")')"
expect fail "the key job checks out without a ref" "$(case_file noref 's.replace("          ref: main\n", "")')"
expect fail "the key job keeps credentials" "$(case_file creds 's.replace("ref: main\n          persist-credentials: false", "ref: main\n          persist-credentials: true")')"
expect fail "the key job checks out another repository" "$(case_file repo 's.replace("ref: main\n", "ref: main\n          repository: someone/else\n")')"
expect fail "a third-party action in the key job" "$(case_file third 's.replace("      - name: Upload\n", "      - uses: someone/action@'$sha'\n      - name: Upload\n")')"
expect fail "an action pinned to a tag" "$(case_file tag 's.replace("actions/download-artifact@9000827ccba6bdab643e8b6fd33ac0654aef8333", "actions/download-artifact@v8")')"
expect fail "a secret outside the key job" "$(case_file secret 's.replace("REF: ${{ inputs.ref }}", "REF: ${{ secrets.ASC_KEY_ID }}")')"
expect fail "a secret by index outside the key job" "$(case_file index 's.replace("REF: ${{ inputs.ref }}", "REF: ${{ secrets[\x27ASC_KEY_ID\x27] }}")')"
expect fail "every secret as JSON outside the key job" "$(case_file json 's.replace("REF: ${{ inputs.ref }}", "REF: ${{ toJSON(secrets) }}")')"
expect fail "secrets: inherit outside the key job" "$(case_file inherit 's.replace("jobs:\n", "jobs:\n  called:\n    uses: ./.github/workflows/other.yml\n    secrets: inherit\n")')"
expect pass "the word secrets in a trailing comment" "$(case_file comment 's.replace("REF: ${{ inputs.ref }}", "REF: ${{ inputs.ref }} # no secrets here")')"
expect fail "an input spliced into a run script" "$(case_file splice 's.replace("echo \"$REF\"", "echo \"${{ inputs.ref }}\"")')"
expect fail "a build in the step that has the key" "$(case_file build 's.replace("run: scripts/upload.sh", "run: |\n          tool=$(swift build --package-path Tools/A --show-bin-path)\n          \"$tool\"")')"
expect pass "a build in an earlier step of the key job" "$(case_file build-before 's.replace("      - name: Upload\n", "      - name: Build\n        run: swift build --package-path Tools/A\n      - name: Upload\n")')"
expect fail "command tracing" "$(case_file trace 's.replace("echo \"$REF\"", "set -x")')"
expect fail "step debugging" "$(case_file debug 's.replace("REF: ${{ inputs.ref }}", "ACTIONS_STEP_DEBUG: true")')"
expect fail "the environment written as a name" "$(case_file envname 's.replace("environment: app-store", "environment:\n      name: app-store").replace("ref: main", "ref: dev")')"
cat >"$work/plain.yml" <<YAML
name: checks
on:
  pull_request:
permissions:
  contents: read
jobs:
  checks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@$sha # v7.0.1
YAML
expect pass "a pull request workflow without secrets" "$work/plain.yml"
sed 's/runs-on: ubuntu-latest/runs-on: ubuntu-latest\n    env:\n      TOKEN: ${{ secrets.ASC_KEY_P8 }}/' "$work/plain.yml" >"$work/plain-secret.yml"
expect fail "a pull request workflow naming a secret" "$work/plain-secret.yml"

# A download handed straight to a shell, in any workflow (issue #407).
download_case() { # download_case <name> <script line>...: plain.yml with a step that runs those lines
  local name=$1 line; shift
  { cat "$work/plain.yml"; printf '      - name: Install\n        run: |\n'
    for line in "$@"; do printf '          %s\n' "$line"; done; } >"$work/download-$name.yml"
  echo "$work/download-$name.yml"
}
expect fail "a download piped into sh" "$(download_case pipe 'curl -sSf https://example.com/install | sh -s -- -y')"
expect fail "a download piped into sudo bash" "$(download_case sudo 'wget -qO- https://example.com/install | sudo -E bash')"
expect fail "a download piped into /bin/sh" "$(download_case path 'curl https://example.com/install | /bin/sh')"
expect fail "a download piped on the next line" "$(download_case continued 'curl https://example.com/install \' '  | sh')"
expect fail "a download piped into a shell on the next line" "$(download_case pipe-end 'curl https://example.com/install |' '  sh')"
expect fail "a download as a shell's input file" "$(download_case process 'bash <(curl -s https://example.com/install)')"
expect fail "a download as a shell's command" "$(download_case command 'sh -c "$(curl -fsSL https://example.com/install)"')"
expect fail "rustup's unpinned script" "$(download_case rustup 'curl https://sh.rustup.rs -o rustup.sh')"
expect pass "a download piped into another program" "$(download_case jq 'curl https://example.com/list | jq .')"
expect pass "a download into a file" "$(download_case file 'curl -o list.json https://example.com/list')"
expect pass "a repository script that installs a checked release" "$(download_case script 'scripts/install-rustup.sh >> "$GITHUB_PATH"')"
printf 'steps:\n  # curl https://example.com/install | sh\n' | cat "$work/plain.yml" - >"$work/download-comment.yml"
expect pass "a download into a shell in a comment" "$work/download-comment.yml"

# A pull_request_target workflow, and one change to it per rule.
cat >"$work/target.yml" <<YAML
name: outside
on:
  pull_request_target:
    types: [opened]
permissions:
  pull-requests: write
jobs:
  close:
    if: github.event.pull_request.user.login != 'dependabot[bot]'
    runs-on: ubuntu-latest
    steps:
      - name: Close
        env:
          AUTHOR: \${{ github.event.pull_request.user.login }}
        run: |
          echo "\$AUTHOR"
YAML
target_case() { # target_case <name> <python expression on s, the file's text>
  python3 -I -c "import sys; s = open(sys.argv[1]).read(); sys.stdout.write($2)" "$work/target.yml" >"$work/$1.yml"
  echo "$work/$1.yml"
}
expect pass "a pull_request_target workflow that follows every rule" "$work/target.yml"
expect fail "github-script in a pull_request_target workflow" "$(target_case script 's.replace("      - name: Close\n", "      - uses: actions/github-script@'$sha'\n      - name: Close\n")')"
expect fail "pull_request_target written as a flow mapping" "$(target_case flow 's.replace("on:\n  pull_request_target:\n    types: [opened]\n", "on: {pull_request_target: {types: [opened, synchronize]}}\n")')"
expect fail "pull_request_target written as a sequence" "$(target_case seq 's.replace("  pull_request_target:\n    types: [opened]\n", "  - pull_request_target\n")')"
expect fail "an expression in a comment inside a run script" "$(target_case runcomment 's.replace("echo \"$AUTHOR\"", "# ${{ github.event.pull_request.body }}\n          echo \"$AUTHOR\"")')"
expect fail "a run script that fetches the pull request" "$(target_case fetch 's.replace("echo \"$AUTHOR\"", "git fetch origin \"pull/$NUMBER/head\"")')"
expect fail "a run script that checks out the pull request" "$(target_case prcheckout 's.replace("echo \"$AUTHOR\"", "gh pr checkout \"$NUMBER\"")')"
expect pass "env after run in the same step" "$(target_case envafter 's.replace("        env:\n          AUTHOR: ${{ github.event.pull_request.user.login }}\n        run: |\n          echo \"$AUTHOR\"\n", "        run: |\n          echo \"$AUTHOR\"\n        env:\n          AUTHOR: ${{ github.event.pull_request.user.login }}\n")')"
expect fail "a checkout in a pull_request_target workflow" "$(target_case checkout 's.replace("      - name: Close\n", "      - uses: actions/checkout@'$sha'\n      - name: Close\n")')"
expect fail "a third-party action in a pull_request_target workflow" "$(target_case targetthird 's.replace("      - name: Close\n", "      - uses: someone/action@'$sha'\n      - name: Close\n")')"
expect fail "pull_request_target for every type" "$(target_case types 's.replace("    types: [opened]\n", "")')"
expect fail "pull_request_target for synchronize" "$(target_case sync 's.replace("[opened]", "[opened, synchronize]")')"
expect fail "pull_request_target with another trigger" "$(target_case other 's.replace("on:\n", "on:\n  workflow_dispatch:\n")')"
expect fail "pull_request_target with contents: write" "$(target_case targetperms 's.replace("pull-requests: write", "pull-requests: write\n  contents: write")')"
expect fail "pull_request_target with no permissions block" "$(target_case targetnoperms 's.replace("permissions:\n  pull-requests: write\n", "")')"
expect fail "pull_request_target with a job's own permissions" "$(target_case jobperms 's.replace("    runs-on: ubuntu-latest\n", "    runs-on: ubuntu-latest\n    permissions:\n      contents: write\n")')"
expect fail "the pull request's values spliced into a run script" "$(target_case targetsplice 's.replace("echo \"$AUTHOR\"", "echo \"${{ github.event.pull_request.title }}\"")')"
expect fail "a secret in a pull_request_target workflow" "$(target_case targetsecret 's.replace("AUTHOR: ${{", "TOKEN: ${{ secrets.ASC_KEY_P8 }}\n          AUTHOR: ${{")')"

# 2. The repository's workflows.
if rules "$here"/.github/workflows/*.yml >"$work/out" 2>&1; then pass "the repository's workflows"; else fail "the repository's workflows"; fi
# The outside pull request workflow (issue #270): Dependabot is skipped, people with write access
# are skipped, and the reply links CONTRIBUTING.md before the pull request is closed.
outside="$here/.github/workflows/outside-pull-requests.yml"
if grep -qF "if: github.event.pull_request.user.login != 'dependabot[bot]'" "$outside"; then pass "outside-pull-requests.yml skips Dependabot"; else fail "outside-pull-requests.yml skips Dependabot"; fi
if grep -qF 'collaborators/$AUTHOR/permission' "$outside" && grep -qE '^ +admin\|maintain\|write\)$' "$outside"; then
  pass "outside-pull-requests.yml skips people with write access"
else fail "outside-pull-requests.yml skips people with write access"; fi
if grep -qE 'gh pr close "\$NUMBER" --comment ".*/blob/main/CONTRIBUTING\.md' "$outside"; then pass "outside-pull-requests.yml replies with CONTRIBUTING.md and closes"; else fail "outside-pull-requests.yml replies with CONTRIBUTING.md and closes"; fi
# The CodeQL workflow (issue #309; AGENTS.md, "Slower scans stay off the pull request path"): a
# run by hand only, while the weekly and pull request runs are paused (issue #348: CodeQL can't
# trace Xcode 27 builds);
# top-level permissions of exactly actions: read, contents: read and security-events: write, and
# no job that sets its own.
codeql_rules() {
  python3 -I - "$1" <<'PY'
import re, sys
text = open(sys.argv[1], encoding="utf-8").read()
rows = [l for l in text.splitlines() if l.strip() and not l.strip().startswith("#")]
def section(key):
    start = next((i for i, l in enumerate(rows) if re.match(rf"^{key}:\s*$", l)), None)
    if start is None:
        return None
    end = next((i for i in range(start + 1, len(rows)) if not rows[i].startswith(" ")), len(rows))
    return rows[start + 1:end]
problems = []
on = section("on")
if on is None:
    problems.append("no block `on:`")
else:
    triggers = sorted(l.strip().rstrip(":") for l in on if re.match(r"^  \S", l))
    if triggers != ["workflow_dispatch"]:
        problems.append(f"the only trigger must be workflow_dispatch while #348 pauses the others, found: {triggers}")
perms = section("permissions")
if sorted(l.strip() for l in (perms or [])) != ["actions: read", "contents: read", "security-events: write"]:
    problems.append(f"top-level permissions must be exactly actions: read, contents: read, security-events: write, found: {perms}")
if any(re.match(r"^    permissions:", l) for l in rows):
    problems.append("a job sets its own permissions")
for p in problems:
    print(f"codeql.yml: {p}")
sys.exit(1 if problems else 0)
PY
}
codeql="$here/.github/workflows/codeql.yml"
if codeql_rules "$codeql" >"$work/out" 2>&1; then pass "codeql.yml: its triggers and permissions"; else fail "codeql.yml: its triggers and permissions"; fi
cp "$codeql" "$work/codeql-every-pr.yml"
python3 -I -c 'import sys; p = sys.argv[1]; s = open(p).read(); open(p, "w").write(s.replace("  workflow_dispatch:\n", "  workflow_dispatch:\n  pull_request:\n"))' "$work/codeql-every-pr.yml"
if ! codeql_rules "$work/codeql-every-pr.yml" >"$work/out" 2>&1; then pass "codeql.yml on every pull request fails"; else fail "codeql.yml on every pull request fails"; fi
cp "$codeql" "$work/codeql-schedule.yml"
python3 -I -c 'import sys; p = sys.argv[1]; s = open(p).read(); open(p, "w").write(s.replace("  workflow_dispatch:\n", "  workflow_dispatch:\n  schedule:\n    - cron: \"23 6 * * 1\"\n"))' "$work/codeql-schedule.yml"
if ! codeql_rules "$work/codeql-schedule.yml" >"$work/out" 2>&1; then pass "codeql.yml with the paused schedule fails"; else fail "codeql.yml with the paused schedule fails"; fi
cp "$codeql" "$work/codeql-push.yml"
python3 -I -c 'import sys; p = sys.argv[1]; s = open(p).read(); open(p, "w").write(s.replace("  workflow_dispatch:\n", "  workflow_dispatch:\n  push:\n"))' "$work/codeql-push.yml"
if ! codeql_rules "$work/codeql-push.yml" >"$work/out" 2>&1; then pass "codeql.yml with a push trigger fails"; else fail "codeql.yml with a push trigger fails"; fi
cp "$codeql" "$work/codeql-write.yml"
python3 -I -c 'import sys; p = sys.argv[1]; s = open(p).read(); open(p, "w").write(s.replace("  contents: read\n", "  contents: write\n", 1))' "$work/codeql-write.yml"
if ! codeql_rules "$work/codeql-write.yml" >"$work/out" 2>&1; then pass "codeql.yml with contents: write fails"; else fail "codeql.yml with contents: write fails"; fi
rm -f "$work/out"
# The two builds with no Simulator in build.yml (issues #202, #206): on the same GitHub-hosted
# image as the other macOS jobs, with no permissions or secrets of their own, and not required yet:
# no reporting job needs them and scripts/ci-required.sh is never run for them (the release pull
# request makes them required; docs/TESTING.md, "Continuous integration").
build="$here/.github/workflows/build.yml"
job_block() { awk -v j="  $1:" '$0 == j { on = 1; next } /^  [A-Za-z0-9_-]+:$/ { on = 0 } on' "$build"; }
unit_runner=$(job_block unit-tests-run | sed -n 's/^    runs-on: //p')
for job in package-consumer example-app; do
  text=$(job_block "$job")
  if [[ -n $text && $(sed -n 's/^    runs-on: //p' <<<"$text") == "$unit_runner" && $unit_runner == xcode-27 ]]; then
    pass "build.yml's $job runs on the GitHub-hosted image of the other macOS jobs ($unit_runner)"
  else fail "build.yml's $job runs on the GitHub-hosted image of the other macOS jobs"; fi
  if grep -qE '^    permissions:|secrets' <<<"$text"; then fail "build.yml's $job has no permissions or secrets of its own"
  else pass "build.yml's $job has no permissions or secrets of its own"; fi
  if grep -qE "^    needs: .*\b$job\b|^      - $job\$|ci-required\.sh( --[a-z-]+)* $job " "$build"; then
    fail "build.yml's $job is not required yet (no reporting job needs it)"
  else pass "build.yml's $job is not required yet (no reporting job needs it)"; fi
done
# The pinning rule reads the new jobs too: an action by tag in one of them fails.
awk -v sha="$sha" '/^  package-consumer:$/ { on = 1 } /^  example-app:$/ { on = 0 }
  on && index($0, "actions/checkout@" sha) { sub("actions/checkout@" sha, "actions/checkout@v7") } { print }' "$build" >"$work/build-tag.yml"
if ! grep -q 'actions/checkout@v7$\|actions/checkout@v7 ' "$work/build-tag.yml"; then fail "the unpinned case was made"
elif rules "$work/build-tag.yml" >"$work/out" 2>&1; then fail "an action by tag in package-consumer fails"
else pass "an action by tag in package-consumer fails"; fi
rm -f "$work/out"
for name in testflight.yml store-page.yml; do
  if grep -q 'environment: app-store' "$here/.github/workflows/$name"; then pass "$name runs its key job in app-store"; else fail "$name has no app-store job"; fi
done

# 3. scripts/archive-app.sh against a fake xcodebuild, in a copy of the files it reads, in a git
#    repository of its own (scripts/source-commit.sh reads the commit and the tree's state).
repo="$work/repo"
mkdir -p "$repo/scripts" "$repo/Config" "$work/bin"
printf 'MARKETING_VERSION = 1.1.0\n' >"$repo/Config/Base.xcconfig"
cp "$here/scripts/archive-app.sh" "$here/scripts/export-and-upload.sh" "$here/scripts/check-archive.sh" \
  "$here/scripts/source-commit.sh" "$repo/scripts/"
for stub in check-launch-screen.sh check-app-store-id.sh check-no-networking.sh; do
  printf '#!/usr/bin/env bash\necho "%s $*" >>"$CALLS"\n[[ "${FAKE_FAIL:-}" != "${0##*/}" ]]\n' "$stub" >"$repo/scripts/$stub"
done
chmod +x "$repo/scripts/"*.sh
printf 'build/\n' >"$repo/.gitignore"
repo_git() { git -C "$repo" -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false "$@"; }
repo_git init -q
repo_git add -A
repo_git commit -q -m "the files archive-app.sh reads"
repo_commit=$(repo_git rev-parse HEAD)
cat >"$work/bin/xcodebuild" <<'SH'
#!/usr/bin/env bash
# Records its arguments; for "archive", writes an archive tree whose bundles (the app, an
# extension and the watch app) carry the source settings passed, as the Info.plists do
# (FAKE_WATCH_COMMIT gives the watch app another); for "-exportArchive", checks the key file's
# permissions while it exists.
printf '%s\n' "$@" >"$XCODEBUILD_ARGS"
if [[ "$1" == "archive" ]]; then
  path="" build="" commit="" modified=""
  for arg in "$@"; do
    case "$arg" in
      CURRENT_PROJECT_VERSION=*) build="${arg#*=}" ;;
      NOPE_SOURCE_COMMIT=*) commit="${arg#*=}" ;;
      NOPE_SOURCE_MODIFIED=*) modified="${arg#*=}" ;;
    esac
  done
  while [[ $# -gt 0 ]]; do [[ "$1" == "-archivePath" ]] && path="$2"; shift; done
  app="$path/Products/Applications/nope.app"
  mkdir -p "$app/Frameworks/C2PAC.framework" "$app/PlugIns/NopeControls.appex" "$app/Watch/NopeWatch.app"
  python3 -I - "$app" "$build" "$commit" "$modified" "${FAKE_WATCH_COMMIT:-$commit}" <<'PY'
import plistlib, sys
app, build, commit, modified, watch_commit = sys.argv[1:]
source = {"NopeSourceCommit": commit, "NopeSourceModified": modified}
plistlib.dump({"CFBundleIdentifier": "com.photivra.nope", "CFBundleShortVersionString": "1.1.0",
               "CFBundleVersion": build, "MinimumOSVersion": "26.0", **source}, open(app + "/Info.plist", "wb"))
plistlib.dump({"MinimumOSVersion": "26.0", **source}, open(app + "/PlugIns/NopeControls.appex/Info.plist", "wb"))
plistlib.dump({"MinimumOSVersion": "26.0", **source, "NopeSourceCommit": watch_commit},
              open(app + "/Watch/NopeWatch.app/Info.plist", "wb"))
plistlib.dump({"CFBundleExecutable": "C2PAC", "MinimumOSVersion": "26.0"},
              open(app + "/Frameworks/C2PAC.framework/Info.plist", "wb"))
PY
  echo "44444444-4444-4444-4444-444444444444" >"$app/Frameworks/C2PAC.framework/C2PAC"
  # Each bundle's executable, for scripts/check-archive.sh's linked-framework rule (issue #216).
  for executable in nope PlugIns/NopeControls.appex/NopeControls Watch/NopeWatch.app/NopeWatch; do echo "-" >"$app/$executable"; done
  exit 0
fi
key="" ; while [[ $# -gt 0 ]]; do [[ "$1" == "-authenticationKeyPath" ]] && key="$2"; shift; done
mode=$(stat -c '%a' "$key" 2>/dev/null || stat -f '%Lp' "$key")
folder=$(stat -c '%a' "$(dirname "$key")" 2>/dev/null || stat -f '%Lp' "$(dirname "$key")")
echo "key $mode $folder $(head -c 27 "$key")" >"$KEY_SEEN"
echo "$key" >"$KEY_PATH"
exit "${FAKE_EXPORT_STATUS:-0}"
SH
cat >"$work/bin/dsymutil" <<'SH'
#!/usr/bin/env bash
mkdir -p "$3/Contents/Resources/DWARF"
cp "$1" "$3/Contents/Resources/DWARF/$(basename "$1")"
SH
cat >"$work/bin/dwarfdump" <<'SH'
#!/usr/bin/env bash
for id in $(head -n 1 "$2"); do echo "UUID: $id (arm64) $2"; done
SH
cat >"$work/bin/otool" <<'SH'
#!/usr/bin/env bash
echo "$2:"
SH
# No imported symbols, so no bundle needs a privacy manifest (issue #314).
printf '#!/usr/bin/env bash\n' >"$work/bin/nm"
chmod +x "$work/bin/"*
export XCODEBUILD="$work/bin/xcodebuild" DSYMUTIL="$work/bin/dsymutil" DWARFDUMP="$work/bin/dwarfdump" OTOOL="$work/bin/otool" NM="$work/bin/nm"
export XCODEBUILD_ARGS="$work/args" CALLS="$work/calls" KEY_SEEN="$work/key-seen" KEY_PATH="$work/key-path"

if (cd "$repo" && scripts/archive-app.sh build/nope.xcarchive 107) >"$work/out" 2>&1; then
  pass "archive-app.sh archives and checks the archive"
else fail "archive-app.sh archives and checks the archive"; fi
cp "$work/out" "$work/out.first"
for want in archive -configuration Release "generic/platform=iOS" NOPE_BUNDLE_IDENTIFIER=com.photivra.nope \
            CURRENT_PROJECT_VERSION=107 CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO; do
  if grep -qxF -- "$want" "$work/args"; then pass "archive argument $want"; else fail "archive argument $want"; fi
done
if grep -qxF Config/BuildPaths.xcconfig < <(grep -A1 -xF -- -xcconfig "$work/args"); then
  pass "the archive maps build machine paths away (-xcconfig Config/BuildPaths.xcconfig, issue #311)"
else fail "the archive maps build machine paths away (-xcconfig Config/BuildPaths.xcconfig, issue #311)"; fi
if grep -q -- '-allowProvisioningUpdates\|-authenticationKey' "$work/args"; then fail "the archive uses no key"; else pass "the archive uses no key"; fi
if [[ -d "$repo/build/nope.xcarchive/dSYMs/C2PAC.framework.dSYM" ]]; then pass "a dSYM is made for C2PAC.framework"; else fail "a dSYM is made for C2PAC.framework"; fi
if grep -q 'check-launch-screen.sh build/nope.xcarchive/Products/Applications/nope.app' "$work/calls" && grep -q check-app-store-id.sh "$work/calls"; then
  pass "the launch screen and App Store ID checks run on the archive"
else fail "the launch screen and App Store ID checks run on the archive"; fi
if grep -q 'check-no-networking.sh build/nope.xcarchive/Products/Applications/nope.app' "$work/calls"; then
  pass "the networking check runs on the archived app"
else fail "the networking check runs on the archived app"; fi
if (cd "$repo" && FAKE_FAIL=check-no-networking.sh scripts/archive-app.sh build/net.xcarchive 110) >"$work/out" 2>&1; then
  fail "an archive with networking code is refused"
else pass "an archive with networking code is refused"; fi
for bad in 0 -1 abc 1.5 "1 2"; do
  if (cd "$repo" && scripts/archive-app.sh "build/bad.xcarchive" "$bad") >"$work/out" 2>&1; then fail "build number '$bad' refused"; else pass "build number '$bad' refused"; fi
done

# The source commit (issue #203): passed to xcodebuild from a clean tree, checked in every bundle
# of the archive; a tree with uncommitted changes is refused before xcodebuild runs.
for want in "NOPE_SOURCE_COMMIT=$repo_commit" NOPE_SOURCE_MODIFIED=NO; do
  if grep -qxF -- "$want" "$work/args"; then pass "archive argument $want"; else fail "archive argument $want"; fi
done
if grep -q "3 bundle(s) record commit $repo_commit, unmodified" "$work/out.first"; then
  pass "check-archive.sh checks every bundle's commit against the commit archived"
else fail "check-archive.sh checks every bundle's commit against the commit archived"; fi
if (cd "$repo" && FAKE_WATCH_COMMIT=0123456789abcdef0123456789abcdef01234567 \
  scripts/archive-app.sh build/watch.xcarchive 108) >"$work/out" 2>&1; then
  fail "an archive whose watch app records another commit is refused"
else pass "an archive whose watch app records another commit is refused"; fi
dirty() { # dirty "name": archive-app.sh refuses the tree as it is, before xcodebuild runs
  rm -f "$work/args"
  if (cd "$repo" && scripts/archive-app.sh "build/dirty.xcarchive" 109) >"$work/out" 2>&1; then fail "$1"
  elif ! grep -q "uncommitted changes" "$work/out"; then fail "$1 (message)"
  elif [[ -e "$work/args" ]]; then fail "$1 (xcodebuild ran)"
  else pass "$1"; fi
}
printf 'MARKETING_VERSION = 1.1.1\n' >"$repo/Config/Base.xcconfig"
dirty "a changed tracked file is refused"
repo_git add Config/Base.xcconfig
dirty "a staged change is refused"
repo_git reset -q --hard
touch "$repo/scripts/new-file.sh"
dirty "a file git doesn't ignore is refused"
if grep -q 'scripts/new-file.sh' "$work/out"; then pass "the refusal names the file"; else fail "the refusal names the file"; fi
rm "$repo/scripts/new-file.sh"
# What the testflight workflow writes into its checkout before the archive step (the library's
# work folder and its unpacked copy), and Finder's file on a Mac, must be ignored by the
# repository's own .gitignore, or archive-app.sh refuses the tree. A person's own git settings
# are left out, so the result is the runner's.
for made in c2pa-lib-work/C2PAC.xcframework.zip c2pa-lib-work/c2pa-rs/Cargo.lock build/c2pa-lib/C2PAC.xcframework/Info.plist \
            build/nope.xcarchive/Info.plist .DS_Store docs/.DS_Store; do
  if GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$here" -c core.excludesFile=/dev/null check-ignore -q "$made"; then
    pass ".gitignore ignores $made"
  else fail ".gitignore ignores $made"; fi
done
if (cd "$repo" && scripts/source-commit.sh) >"$work/out" 2>&1 \
  && [[ "$(cat "$work/out")" == "NOPE_SOURCE_COMMIT=$repo_commit"$'\n'"NOPE_SOURCE_MODIFIED=NO" ]]; then
  pass "source-commit.sh prints the two settings for a clean tree"
else fail "source-commit.sh prints the two settings for a clean tree"; fi
mkdir -p "$work/no-repo/scripts"
cp "$here/scripts/source-commit.sh" "$work/no-repo/scripts/"
if (cd "$work/no-repo" && GIT_CEILING_DIRECTORIES="$work" scripts/source-commit.sh) >"$work/out" 2>&1; then
  fail "source-commit.sh fails outside a git repository"
else pass "source-commit.sh fails outside a git repository"; fi

# 4. scripts/export-and-upload.sh against the fake: the key file is private while it exists and
#    removed afterward, after a pass and after a failure; a wrong SHA-256 stops before the key is
#    written.
(cd "$repo/build" && tar -cf ../nope.xcarchive.tar nope.xcarchive)
archive_sha=$(shasum -a 256 "$repo/nope.xcarchive.tar" | cut -d ' ' -f 1)
export ASC_KEY_ID=ABCDE12345 ASC_ISSUER_ID=00000000-0000-0000-0000-000000000000 ASC_TEAM_ID=TEAM000000
export ASC_KEY_P8=$'-----BEGIN PRIVATE KEY-----\nTESTONLY\n-----END PRIVATE KEY-----'
mkdir -p "$work/runner-temp"
export WORK_DIR="$work/runner-temp"
for status in 0 1; do
  rm -f "$work/key-seen" "$work/key-path"
  if (cd "$repo" && FAKE_EXPORT_STATUS=$status scripts/export-and-upload.sh nope.xcarchive.tar "$archive_sha") >"$work/out" 2>&1; then got=0; else got=1; fi
  [[ $got == "$status" ]] && pass "export exit status follows xcodebuild ($status)" || fail "export exit status follows xcodebuild ($status)"
  if grep -qx 'key 600 700 -----BEGIN PRIVATE KEY-----' "$work/key-seen" 2>/dev/null; then pass "the key file is mode 600 in a 700 folder ($status)"; else fail "the key file is mode 600 in a 700 folder ($status)"; fi
  if [[ -s "$work/key-path" && ! -e "$(cat "$work/key-path")" && -z "$(ls -A "$work/runner-temp")" ]]; then
    pass "the key file is removed afterward ($status)"
  else fail "the key file is removed afterward ($status)"; fi
  if grep -q TESTONLY "$work/out"; then fail "the key never appears in the output ($status)"; else pass "the key never appears in the output ($status)"; fi
done
grep -qx 'app-store-connect' "$work/args" && fail "export options go in a file, not arguments" || pass "export options go in a file, not arguments"
rm -f "$work/key-seen"
if (cd "$repo" && scripts/export-and-upload.sh nope.xcarchive.tar "$(printf '0%.0s' {1..64})") >"$work/out" 2>&1; then
  fail "a wrong SHA-256 stops the upload"
elif [[ -e "$work/key-seen" || -n "$(ls -A "$work/runner-temp")" ]]; then
  fail "a wrong SHA-256 stops before the key is written"
else pass "a wrong SHA-256 stops the upload before the key is written"; fi
# A bad archive stops before the key is written: a symbolic link out of the archive, a member
# that climbs out with "..", and an archive that check-archive.sh refuses.
bad_archive() { # bad_archive <name> <tarball>
  rm -f "$work/key-seen"
  if (cd "$repo" && scripts/export-and-upload.sh "$2" "$(shasum -a 256 "$repo/$2" | cut -d ' ' -f 1)") >"$work/out" 2>&1; then
    fail "$1 stops the upload"
  elif [[ -e "$work/key-seen" || -n "$(ls -A "$work/runner-temp")" ]]; then
    fail "$1 stops before the key is written"
  else pass "$1 stops the upload before the key is written"; fi
}
cp -R "$repo/build/nope.xcarchive" "$work/linked.xcarchive"
ln -s /etc "$work/linked.xcarchive/Products/outside"
(cd "$work" && tar -cf "$repo/linked.tar" linked.xcarchive)
bad_archive "a symbolic link out of the archive" linked.tar
grep -q 'points outside the archive' "$work/out" && pass "the link is named" || fail "the link is named"
# Python writes the member name as given (GNU tar would strip the "../").
python3 -I -c 'import io, sys, tarfile
with tarfile.open(sys.argv[1], "w") as t:
    t.addfile(tarfile.TarInfo("../x"), io.BytesIO(b""))' "$repo/climb.tar"
bad_archive "a member with .." climb.tar
grep -q 'absolute path or \.\.' "$work/out" && pass "the climbing member is refused by name" || fail "the climbing member is refused by name"
# The same member first in a listing far larger than a pipe buffer (about 400 KB), with a grep
# that stops at its first match and a tar that a broken pipe ends with SIGPIPE, as GNU grep and
# GNU tar do (the Mac's grep reads all of its input, and its bsdtar exits 0 after a broken pipe).
# A piped `tar -tf | grep -q` would then end with 141 and, under pipefail, let the member through.
mkdir -p "$work/early-grep"
cat >"$work/early-grep/tar" <<'SH'
#!/usr/bin/env bash
set -o pipefail
if [[ $1 == -tf ]]; then /usr/bin/tar -tf "$2" | cat; exit; fi
exec /usr/bin/tar "$@"
SH
cat >"$work/early-grep/grep" <<'SH'
#!/usr/bin/env bash
if [[ $1 == -qE ]]; then
  while IFS= read -r line; do [[ $line =~ $2 ]] && exit 0; done
  exit 1
fi
exec /usr/bin/grep "$@"
SH
chmod +x "$work/early-grep/grep" "$work/early-grep/tar"
python3 -I -c 'import io, sys, tarfile
with tarfile.open(sys.argv[1], "w") as t:
    t.addfile(tarfile.TarInfo("../x"), io.BytesIO(b""))
    for i in range(4000):
        t.addfile(tarfile.TarInfo("big/" + "n" * 90 + "/%05d" % i), io.BytesIO(b""))' "$repo/climb-big.tar"
PATH="$work/early-grep:$PATH" bad_archive "a member with .. in a long listing" climb-big.tar
grep -q 'absolute path or \.\.' "$work/out" && pass "the climbing member in a long listing is refused by name" || fail "the climbing member in a long listing is refused by name"
cp -R "$repo/build/nope.xcarchive" "$work/broken.xcarchive"
rm -rf "$work/broken.xcarchive/dSYMs"
(cd "$work" && tar -cf "$repo/broken.tar" broken.xcarchive)
bad_archive "an archive check-archive.sh refuses" broken.tar
if (cd "$repo" && env -u ASC_KEY_P8 scripts/export-and-upload.sh nope.xcarchive.tar "$archive_sha") >"$work/out" 2>&1; then
  fail "a missing secret stops the upload"
else pass "a missing secret stops the upload"; fi

if [[ $failures -ne 0 ]]; then echo "$failures workflow test(s) failed"; exit 1; fi
echo "all workflow tests passed"
