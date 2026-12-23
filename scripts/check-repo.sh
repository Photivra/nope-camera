#!/usr/bin/env bash
# Repository checks: required documents, license text, and sign-off on pull request commits.
set -euo pipefail

fail=0
for f in LICENSE NOTICE TRADEMARKS.md CONTRIBUTING.md SECURITY.md THIRD_PARTY.md CHANGELOG.md AGENTS.md CLAUDE.md README.md llms.txt; do
  if [[ ! -s "$f" ]]; then echo "missing or empty: $f"; fail=1; fi
done

if ! head -n 3 LICENSE | grep -q "GNU GENERAL PUBLIC LICENSE" || ! head -n 3 LICENSE | grep -q "Version 3"; then
  echo "LICENSE is not the GPLv3 text"; fail=1
fi

if ! grep -q "@AGENTS.md" CLAUDE.md; then echo "CLAUDE.md must import AGENTS.md"; fail=1; fi

# llms.txt: every relative link must point to a file in the repository.
while read -r target; do
  if [[ ! -e "$target" ]]; then echo "llms.txt links to a missing file: $target"; fail=1; fi
done < <(grep -oE '\]\([^)#]+\)' llms.txt | sed -E 's/^\]\((.*)\)$/\1/' | grep -vE '^[a-z]+://')
# llms.txt: every Markdown document in docs/ is listed (AGENTS.md, "Agent support"), except the
# generated API files, which are listed by module.
while IFS= read -r doc; do
  if ! grep -qF "]($doc)" llms.txt; then echo "llms.txt doesn't list $doc"; fail=1; fi
done < <(git ls-files 'docs/*.md' | grep -v '^docs/api/')

# Version (AGENTS.md, "Versioning"): the app's marketing version, written into the Software tag,
# the C2PA claim and About, is the newest release in CHANGELOG.md.
version=$(sed -nE 's/^MARKETING_VERSION = ([0-9]+[.][0-9]+[.][0-9]+)$/\1/p' Config/Base.xcconfig)
released=$(sed -nE 's/^## \[([0-9]+[.][0-9]+[.][0-9]+)\].*/\1/p' CHANGELOG.md | head -n 1)
if [[ -z "$version" || "$version" != "$released" ]]; then
  echo "MARKETING_VERSION in Config/Base.xcconfig (${version:-none}) must be the newest release in CHANGELOG.md (${released:-none})"; fail=1
fi

# Copyright years (issue #209; docs/design/release-1.1.md, section 43): NOTICE, its bundled copy,
# store/metadata/en-US/copyright.txt and README.md's "License" name the same holder and the same
# last year, and that year is the year of the newest dated release in CHANGELOG.md. The first
# year is always 2026, and the holder starts with a letter. NOTICE writes the same years wherever
# it says "Copyright (C)" (its copyright line and the sentence on the brand files).
# scripts/set-copyright-year.sh writes all four.
if ! python3 -I - <<'PY'
import re, sys

def read(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    except OSError:
        return None

failures = []
release = re.search(r"^## \[[0-9]+\.[0-9]+\.[0-9]+\] - ([0-9]{4})-[0-9]{2}-[0-9]{2}", read("CHANGELOG.md") or "", re.M)
places = [  # file, the line's form, what the line looks like
    ("NOTICE", r"Copyright \(C\) 2026(?:-([0-9]{4}))? ([^\W\d_].*)", "Copyright (C) 2026-<year> <holder>"),
    ("store/metadata/en-US/copyright.txt", r"2026(?:–([0-9]{4}))? ([^\W\d_].*)", "2026–<year> <holder>"),
    ("README.md", r"© 2026(?:–([0-9]{4}))? ([^\W\d_].*)", "© 2026–<year> <holder>"),
]
found = {}
for path, form, shape in places:
    text = read(path)
    match = next((m for m in (re.fullmatch(form, line.strip()) for line in (text or "").splitlines()) if m), None)
    if not match or (match.group(1) and int(match.group(1)) <= 2026):
        failures.append(f"{path} has no copyright line \"{shape}\" (or \"2026 <holder>\" in 2026)")
        continue
    found[path] = (int(match.group(1) or 2026), match.group(2))
notice_years = sorted(set(re.findall(r"Copyright \(C\) ([0-9]{4}(?:\S*[0-9]{4})?)", read("NOTICE") or "")))
if len(notice_years) > 1:
    failures.append("NOTICE writes different copyright years: " + ", ".join(notice_years))
if read("App/NopeUIResources/NOTICE.txt") != read("NOTICE"):
    failures.append("App/NopeUIResources/NOTICE.txt is not a copy of NOTICE")
if found:
    if len(set(found.values())) > 1:
        failures.append("the copyright lines differ: " + "; ".join(f"{path}: {year} {holder}" for path, (year, holder) in found.items()))
    if not release:
        failures.append("CHANGELOG.md has no dated release to take the copyright year from")
    else:
        for path, (year, _) in found.items():
            if year != int(release.group(1)):
                failures.append(f"{path} ends the copyright in {year}, but the newest release in CHANGELOG.md is from {release.group(1)}")
for failure in failures:
    print(failure)
if failures:
    print("run scripts/set-copyright-year.sh to set the year in every place")
    sys.exit(1)
PY
then fail=1; fi

# Third-party license texts in the app (THIRD_PARTY.md): every crate in c2pa-lib/CRATES.md, the
# Rust standard library among them, is in C2PA-LIBRARY-LICENSES.txt, and every Swift package
# pinned in Package.resolved, at its version, is in THIRD-PARTY-NOTICES.txt. Their full content is
# checked against the sources by scripts/third_party_notices.py in the c2pa-lib CI job.
if ! python3 -I - <<'PY'
import json, re, sys

def read(path):
    try:
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    except OSError:
        return None

failures = []
resources = "App/NopeUIResources/"
c2pa, swift = read(resources + "C2PA-LIBRARY-LICENSES.txt"), read(resources + "THIRD-PARTY-NOTICES.txt")
crates, resolved = read("c2pa-lib/CRATES.md"), read("Package.resolved")
for path, text in [(resources + "C2PA-LIBRARY-LICENSES.txt", c2pa), (resources + "THIRD-PARTY-NOTICES.txt", swift),
                   ("c2pa-lib/CRATES.md", crates), ("Package.resolved", resolved)]:
    if not text:
        failures.append(f"missing or empty: {path}")
if c2pa and crates:
    for name, version in re.findall(r"^\| ([^|]+?) \| ([^|]+?) \|", crates, re.M):
        if name == "Crate":
            continue
        wanted = f"Rust {version}" if name.startswith("Rust standard library") else f"{name} {version}"
        if not re.search(r"(?m)^" + re.escape(wanted) + (" " if name.startswith("Rust standard library") else ":"), c2pa):
            failures.append(f"C2PA-LIBRARY-LICENSES.txt has no entry for {wanted} (c2pa-lib/CRATES.md)")
if swift and resolved:
    for pin in json.loads(resolved).get("pins", []):
        wanted = f"{pin['identity']} {pin['state'].get('version')}"
        if not re.search(r"(?m)^" + re.escape(wanted) + " ", swift):
            failures.append(f"THIRD-PARTY-NOTICES.txt has no entry for {wanted} (Package.resolved)")
for failure in failures:
    print(failure)
if failures:
    print("update them with scripts/check-c2pa-lib-licenses.sh <work-dir> --write and scripts/third_party_notices.py --write")
    sys.exit(1)
PY
then fail=1; fi

# The example app (Examples/ExampleCamera; issue #206, part 5) bundles the same two notice files
# with its own name, written at build time by scripts/third_party_notices.py --output. They must
# still be made: the app's name is in each file's opening sentence once, and nowhere else.
if [[ -d Examples/ExampleCamera ]]; then
  notices_out=$(mktemp -d)
  if ! python3 -I "$(dirname "$0")/third_party_notices.py" . --output "$notices_out" --app-name "Example Camera" >/dev/null; then
    echo "the example app's notices can't be made from App/NopeUIResources (scripts/third_party_notices.py --output)"; fail=1
  fi
  rm -rf "$notices_out"
fi

# Sign-off: every commit in the range BASE..HEAD needs a Signed-off-by trailer. A commit pushed
# without one is signed off afterwards by a later commit in the range that has its own
# Signed-off-by trailer and names it by its full SHA, on a line "Signs-off-commit: <sha>", so a
# shared branch's history isn't rewritten.
if [[ -n "${BASE_SHA:-}" && -n "${HEAD_SHA:-}" ]]; then
  signed_off() { git show -s --format=%B "$1" | grep -q "^Signed-off-by: "; }
  # The commits are listed first: a listing that fails (a missing commit in a shallow checkout) reads
  # as no commit at all in the loop's input.
  if ! range=$(git rev-list "$BASE_SHA..$HEAD_SHA" 2>&1); then
    echo "the commits from $BASE_SHA to $HEAD_SHA can't be listed, so their sign-offs can't be checked"; fail=1; range=
  fi
  while read -r sha; do
    [[ -n $sha ]] || continue
    signed_off "$sha" && continue
    remedied=0
    while read -r later; do
      if signed_off "$later"; then remedied=1; break; fi
    done < <(git rev-list --ancestry-path --grep="^Signs-off-commit: $sha\$" "$sha..$HEAD_SHA")
    if [[ $remedied == 0 ]]; then
      echo "commit $sha has no Signed-off-by trailer"; fail=1
    fi
  done <<<"$range"
fi

# Private test deployments: no host name containing "staging" in tracked files (AGENTS.md rule 6).
host_pattern='[a-z0-9-]*''staging''[a-z0-9-]*([.][a-z0-9-]+)*[.](com|dev|app|net|org|io)([^a-z0-9-]|$)'
if hits=$(git grep -n -I -i -E "$host_pattern" -- . ':!scripts/check-repo.sh' 2>/dev/null) && [[ -n "$hits" ]]; then
  echo "private test deployment host names found (AGENTS.md rule 6):"; echo "$hits"; fail=1
fi

# Burst Limit was removed in 1.1.0 (issue #180; docs/plans/1.1.0.md, 3.48): its name is left
# only in CHANGELOG.md and the plans.
if hits=$(git grep -n -I -i -F "burst limit" -- . ':!CHANGELOG.md' ':!docs/plans/' ':!scripts/check-repo.sh' 2>/dev/null) && [[ -n "$hits" ]]; then
  echo "the removed setting's name is still used outside CHANGELOG.md and docs/plans (issue #180):"; echo "$hits"; fail=1
fi

# Unit tests keep settings in memory (Tests/*/MemoryDefaults.swift and the app's unit tests'
# App/NopeAppUnitTests/MemoryDefaults.swift; docs/TESTING.md, "Settings in the unit tests"): hundreds of real suites run in parallel made the Simulator's preferences
# daemon drop writes, and a test failed by chance (item 48 of the 1.1.0 release bugs).
if hits=$(git grep -n -I -E 'UserDefaults\(suiteName|UserDefaults\.standard' -- 'Tests/' 'App/NopeAppUnitTests/' ':(glob)Examples/**/*Tests/**' \
    ':!Tests/*/MemoryDefaults.swift' ':!App/NopeAppUnitTests/MemoryDefaults.swift' 2>/dev/null) && [[ -n "$hits" ]]; then
  echo "a unit test uses a real UserDefaults store; use ScratchDefaults or MemoryDefaults:"; echo "$hits"; fail=1
fi

# UI test targets hold only tests that launch the app (issue #336): a file in App/*UITests that
# declares an XCTestCase class names XCUIApplication. A test that needs no app is a unit test
# under Tests/, where it doesn't launch on both Simulators. The one exception is a test of code
# only the UI test target can hold (an XCUIAccessibilityAuditType rule of the audit helper): its
# file says why in a comment with "Launches no app:".
while IFS= read -r file; do
  [[ -n $file ]] || continue
  if ! grep -q 'XCUIApplication' "$file" && ! grep -qE '^ *(//|///) .*Launches no app: [^ ]' "$file"; then
    echo "$file: a UI test class that never uses XCUIApplication; move it to a unit test target under Tests/, or say why it can't move with a \"Launches no app:\" comment (issue #336)"; fail=1
  fi
done < <(git grep -l -E '^(final )?class [A-Za-z0-9_]+ *: *XCTestCase' -- 'App/*UITests/*.swift' 2>/dev/null || true)

# Fixed waits in UI tests (issue #334): a sleep, a wait on an expectation nobody fulfills, or a
# run of the run loop waits its whole time on every run and is too short on a slow runner. A UI
# test waits for a condition instead (waitUntil, appears, waitUntilStill, waitForStillLayout).
# The fixed waits that remain are each explained where they are: the comment just above says
# "Fixed wait:" and why (time that has to pass, or the pause inside a wait for a condition).
if ! hits=$(python3 - <<'PY'
import glob, re
wait = re.compile(r"Thread\.sleep\(|Task\.sleep\(|\busleep\(|(?<![\w.])sleep\(|XCTWaiter\(\)\.wait\(for: \[XCTestExpectation\(|RunLoop\.(current|main)\.run\(until")
found = []
for path in sorted(glob.glob("App/*UITests/*.swift")):
    lines = open(path, encoding="utf-8").read().split("\n")
    for number, line in enumerate(lines):
        if line.lstrip().startswith("//") or not wait.search(line):
            continue
        above, explained = number - 1, False
        while above >= 0 and lines[above].lstrip().startswith("//"):
            explained = explained or "Fixed wait:" in lines[above]
            above -= 1
        if not explained:
            found.append(f"{path}:{number + 1}: {line.strip()}")
print("\n".join(found))
PY
); then echo "the fixed-wait check failed to run"; fail=1; fi
if [[ -n $hits ]]; then
  echo "a fixed wait in a UI test with no \"Fixed wait:\" comment above it saying why; wait for a condition instead (issue #334):"; echo "$hits"; fail=1
fi

# The signing tests that run the real save pipeline run one at a time (issue #379): a test that
# encodes HEIF blocks its thread of the cooperative pool, and when every thread of it is blocked
# the system's HEVC encoder never gets one for its own work, so every encode waits forever. A file
# in Tests/NopeSigningTests with tests that use the save pipeline (PhotoSaver, RAWDeveloper or
# PhotoEncoder) declares them inside `extension SavePipelineTests {`, the serialized suite.
while IFS= read -r file; do
  [[ -n $file ]] || continue
  if grep -q '@Test' "$file" && ! grep -q '^extension SavePipelineTests {' "$file"; then
    echo "$file: tests that run the save pipeline go inside \`extension SavePipelineTests {\`, so they run one at a time (issue #379)"; fail=1
  fi
done < <(git grep -l -w -E '(PhotoSaver|RAWDeveloper|PhotoEncoder)' -- 'Tests/NopeSigningTests/*.swift' 2>/dev/null || true)

if [[ $fail -ne 0 ]]; then exit 1; fi
echo "repository checks passed"
