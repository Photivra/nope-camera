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

# Sign-off: every commit in the range BASE..HEAD needs a Signed-off-by trailer.
if [[ -n "${BASE_SHA:-}" && -n "${HEAD_SHA:-}" ]]; then
  while read -r sha; do
    if ! git show -s --format=%B "$sha" | grep -q "^Signed-off-by: "; then
      echo "commit $sha has no Signed-off-by trailer"; fail=1
    fi
  done < <(git rev-list "$BASE_SHA..$HEAD_SHA")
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

if [[ $fail -ne 0 ]]; then exit 1; fi
echo "repository checks passed"
