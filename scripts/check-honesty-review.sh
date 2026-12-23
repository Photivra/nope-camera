#!/usr/bin/env bash
# Which strings still wait for the maintainer's Honesty review (issue #404), read from the
# translator comments in the String Catalogs:
#
#   scripts/check-honesty-review.sh [--root <dir>]          the check
#   scripts/check-honesty-review.sh --list [--root <dir>]   each string that waits, one per line
#
# A comment that says "draft" marks a string that waits; one that says "Approved by the maintainer,
# <date>" records the review. The check fails when:
#   - a comment says both, so it doesn't tell which is true;
#   - an approval has no date (YYYY-MM-DD);
#   - this is a release and a string in a table named Honesty.xcstrings waits. A release is a pull
#     request to main from a branch named release-*, release/* or int-* (GITHUB_BASE_REF and
#     GITHUB_HEAD_REF, as GitHub Actions sets them; the names scripts/ci-scope.sh uses), or any run
#     with NOPE_RELEASE_CHECK=1, for a check before that pull request exists.
# Otherwise it prints how many strings wait, and passes.
#
# Only the maintainer approves a wording: never write an approval that they didn't give.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)" list=
while [[ $# -gt 0 ]]; do
  case $1 in
    --list) list=1; shift ;;
    --root) root="${2:?usage: check-honesty-review.sh [--list] [--root <dir>]}"; shift 2 ;;
    *) echo "usage: check-honesty-review.sh [--list] [--root <dir>]" >&2; exit 2 ;;
  esac
done

release=
if [[ ${NOPE_RELEASE_CHECK:-} == 1 ]]; then release=1; fi
if [[ ${GITHUB_BASE_REF:-} == main ]]; then
  case ${GITHUB_HEAD_REF:-} in release-* | release/* | int-*) release=1 ;; esac
fi

python3 -I - "$root" "$list" "$release" <<'PY'
import json
import pathlib
import re
import sys

root, listing, release = pathlib.Path(sys.argv[1]), sys.argv[2] == "1", sys.argv[3] == "1"
DRAFT = re.compile(r"\bdraft\b", re.I)
APPROVED = re.compile(r"\bApproved by the maintainer\b(, \d{4}-\d{2}-\d{2}\b)?")
problems, waiting = [], []

catalogs = sorted(path for folder in ("App", "Sources") for path in (root / folder).rglob("*.xcstrings"))
if not catalogs:
    problems.append("no String Catalog found in App/ or Sources/")
for path in catalogs:
    where = path.relative_to(root)
    for key, entry in sorted(json.loads(path.read_text(encoding="utf-8"))["strings"].items()):
        comment = entry.get("comment", "")
        approvals = list(APPROVED.finditer(comment))
        if DRAFT.search(comment):
            waiting.append((where, key))
            if approvals:
                problems.append(f"{where}: {key!r} is marked draft and approved")
        if any(match.group(1) is None for match in approvals):
            problems.append(f"{where}: {key!r} is approved without a date")

if listing:
    for where, key in waiting:
        print(f"{where}: {key!r}")
    sys.exit(0)
honesty = [each for each in waiting if each[0].name == "Honesty.xcstrings"]
if release and honesty:
    problems.append(f"{len(honesty)} string(s) in Honesty.xcstrings still wait for the maintainer's review, and this is a "
                    "release; list them with scripts/check-honesty-review.sh --list")
for problem in problems:
    print(f"honesty review: {problem}")
if problems:
    sys.exit(1)
print(f"honesty review: {len(waiting)} string(s) wait for the maintainer's review, {len(honesty)} of them in Honesty.xcstrings")
PY
