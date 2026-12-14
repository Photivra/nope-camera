#!/usr/bin/env bash
# Sets the last copyright year in every place the repository holds it (issue #209;
# docs/design/release-1.1.md, section 43; docs/RELEASING.md), so a release needs no hand edit:
#   NOTICE and its bundled copy Sources/NopeUI/Resources/NOTICE.txt  "Copyright (C) 2026-2027 <holder>"
#     (its copyright line, and the same years wherever else the notice writes "Copyright (C) 2026")
#   store/metadata/en-US/copyright.txt                              "2026–2027 <holder>"
#   README.md, "License"                                            "© 2026–2027 <holder>"
# With one year, "2026" alone. The first year is always 2026, and the holder is NOTICE's.
#
# Usage: scripts/set-copyright-year.sh [--root <dir>] [<year>]
#   <year>  the release's year; by default the year of the newest dated release in CHANGELOG.md,
#           which is what scripts/check-repo.sh compares the four places with.
set -euo pipefail

usage="usage: set-copyright-year.sh [--root <dir>] [<year>]"
root="$(cd "$(dirname "$0")/.." && pwd)"
if [[ "${1:-}" == "--root" ]]; then root="${2:?$usage}"; shift 2; fi
[[ $# -le 1 ]] || { echo "$usage"; exit 1; }

python3 -I - "$root" "${1:-}" <<'PY'
import re, sys

root, year = sys.argv[1], sys.argv[2]
FIRST = 2026

def read(path):
    with open(f"{root}/{path}", encoding="utf-8") as handle:
        return handle.read()

def write(path, text):
    with open(f"{root}/{path}", "w", encoding="utf-8") as handle:
        handle.write(text)

def stop(message):
    print(f"set-copyright-year: {message}")
    sys.exit(1)

if not year:
    match = re.search(r"^## \[[0-9]+\.[0-9]+\.[0-9]+\] - ([0-9]{4})-[0-9]{2}-[0-9]{2}", read("CHANGELOG.md"), re.M)
    if not match:
        stop("CHANGELOG.md has no dated release; give the year")
    year = match.group(1)
if not re.fullmatch(r"[0-9]{4}", year) or int(year) < FIRST:
    stop(f"'{year}' is not a year from {FIRST} on")
last = int(year)

notice = read("NOTICE")
line = re.compile(r"^Copyright \(C\) 2026(?:-[0-9]{4})? ([^\W\d_].*)$", re.M)
match = line.search(notice)
if not match:
    stop("NOTICE has no line \"Copyright (C) 2026 <holder>\" or \"Copyright (C) 2026-<year> <holder>\"")
holder = match.group(1)

def years(dash):
    return f"{FIRST}" if last == FIRST else f"{FIRST}{dash}{last}"

# Every "Copyright (C) 2026" of the notice gets the same years: its copyright line, and the
# sentence on the brand files further down.
notice = re.sub(r"Copyright \(C\) 2026(?:-[0-9]{4})?(?= )", lambda _: f"Copyright (C) {years('-')}", notice)
write("NOTICE", notice)
write("Sources/NopeUI/Resources/NOTICE.txt", notice)
write("store/metadata/en-US/copyright.txt", f"{years(chr(0x2013))} {holder}\n")

readme = read("README.md")
readme_line = re.compile(r"^© 2026(?:–[0-9]{4})? .*$", re.M)
if not readme_line.search(readme):
    stop("README.md has no line \"© 2026 <holder>\" under \"License\"")
write("README.md", readme_line.sub(lambda _: f"© {years(chr(0x2013))} {holder}", readme, count=1))
print(f"set-copyright-year: {years(chr(0x2013))} {holder} in NOTICE, NOTICE.txt, copyright.txt and README.md")
PY
