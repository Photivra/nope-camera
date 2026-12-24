#!/usr/bin/env bash
# No app's name or address in the libraries (issue #206, part 2; docs/plans/1.2.0-developer-base.md,
# sections 3.2, 5.2 and 7). The libraries take every name from the brand the app passes in
# (NopeBrand); this check keeps names from creeping back. Seconds, no build. Two modes:
#
#   scripts/check-brand.sh [root]
#     Reads every file under <root>/Sources (default: the repository root), and under
#     <root>/Examples when it exists (the example apps have a brand of their own; issue #206,
#     part 5), and fails on a line
#     that holds "Photivra" in any case (which covers photivra.com, com.photivra and
#     hello@photivra.com), "Nope Camera" in any case, or "nope." written as the app's short name
#     (lowercase, a whole word, followed by a space, a quote, punctuation or the end of the line).
#
#   scripts/check-brand.sh --products <dir>
#     Reads the bytes of every file under <dir>, such as a built app bundle, and fails on
#     "photivra" or "nope camera" in any case, as UTF-8 or as UTF-16 in either byte order.
#
# Files allowed to name the original in both modes, because they must keep the copyright holder's
# notices exactly (AGENTS.md, "Third-party licenses"): NOTICE.txt, THIRD-PARTY-NOTICES.txt,
# C2PA-LIBRARY-LICENSES.txt, GPL-3.0.txt and any file whose name starts with LICENSE or LICENCE.
# The DocC catalogs (*.docc) are documentation, not part of a built product, and are skipped in
# the source mode; the documentation rules (AGENTS.md, "Writing in this repository") apply to them.
set -euo pipefail

mode=source
if [[ ${1:-} == --products ]]; then
  mode=products
  root="${2:?usage: scripts/check-brand.sh --products <dir>}"
else
  root="${1:-.}"
fi
[[ -d $root ]] || { echo "check-brand: no such directory: $root" >&2; exit 2; }

python3 -I - "$mode" "$root" <<'PY'
import os, re, sys

mode, root = sys.argv[1], sys.argv[2]

def allowed(name):
    return name in {"NOTICE.txt", "THIRD-PARTY-NOTICES.txt", "C2PA-LIBRARY-LICENSES.txt", "ACES-TABLES-NOTICES.txt", "GPL-3.0.txt"} \
        or name.upper().startswith(("LICENSE", "LICENCE"))

def walk(top, skip_docc):
    for directory, dirs, files in os.walk(top):
        dirs.sort()
        if skip_docc:
            dirs[:] = [d for d in dirs if not d.endswith(".docc")]
        for name in sorted(files):
            if not allowed(name):
                yield os.path.join(directory, name)

hits = []
if mode == "source":
    top = os.path.join(root, "Sources")
    if not os.path.isdir(top):
        print(f"check-brand: no Sources folder under {root}", file=sys.stderr)
        sys.exit(2)
    examples = os.path.join(root, "Examples")
    paths = list(walk(top, skip_docc=True)) + (list(walk(examples, skip_docc=True)) if os.path.isdir(examples) else [])
    pattern = re.compile(r"photivra|nope camera|(?<![A-Za-z0-9_.])nope\.(?=[\s\"'`,;:!?)\]}<]|$)", re.IGNORECASE)
    short_name = re.compile(r"nope\.")
    for path in paths:
        with open(path, "rb") as handle:
            text = handle.read().decode("utf-8", errors="replace")
        for number, line in enumerate(text.splitlines(), 1):
            for match in pattern.finditer(line):
                # "nope." counts only in lowercase: the tagline's "Nope." is an answer, not the name.
                if match.group(0).lower() == "nope." and not short_name.fullmatch(match.group(0)):
                    continue
                hits.append(f"{os.path.relpath(path, root)}:{number}: {line.strip()[:160]}")
                break
else:
    for path in walk(root, skip_docc=False):
        if os.path.islink(path):
            continue
        with open(path, "rb") as handle:
            # bytes.lower() folds ASCII letters only, which is what the UTF-16 code units of these
            # two words are, so one search per encoding finds every case.
            folded = handle.read().lower()
        found = [w for w in ("photivra", "nope camera")
                 if w.encode("utf-8") in folded
                 or w.encode("utf-16-le") in folded
                 or w.encode("utf-16-be") in folded]
        if found:
            hits.append(f"{os.path.relpath(path, root)}: {', '.join(found)}")

if hits:
    print("check-brand: the app's name or address is in " + ("the libraries or the example apps" if mode == "source" else "the built products") + ":")
    for hit in hits:
        print("  " + hit)
    print("Take the value from NopeBrand instead (docs/plans/1.2.0-developer-base.md, section 5.2).")
    sys.exit(1)
print("check-brand: no app name or address found" + (" in Sources/ or Examples/." if mode == "source" else " in the products."))
PY
