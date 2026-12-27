#!/usr/bin/env bash
# The package's stable tier against its recorded baseline (issue #202; docs/PACKAGE.md,
# "Versions and breaking changes"). Seconds, no build.
#
#   scripts/check-package-api.sh [root]
#     Fails when the stable tier differs from the baseline, and lists each line removed or added.
#   scripts/check-package-api.sh --write [root]
#     Records the current stable tier as the baseline. A pull request that does this on purpose
#     says so, with a line under "For developers" in CHANGELOG.md (docs/PACKAGE.md).
#
# <root> is the repository root by default. The stable tier is read from <root>/docs/api/*.md,
# which scripts/check-docs.sh generates from the code and checks against it, so this check needs
# no build and no network (spike S1's second way, docs/plans/1.2.0-developer-base.md, section 4).
# Each entry of those files whose access is public or open and is not marked "(SPI, not
# promised)" is in the tier, with its declaration and, for a type, the protocols it conforms to.
# Not-promised (`@_spi(NopeInternals)`) and internal entries, and every doc comment, are ignored.
# The package's products and platforms in <root>/Package.swift are part of the tier too.
#
# The baseline is <root>/scripts/package-api-baseline.txt: one line per item, sorted, tab-separated
# (module or Package.swift, the symbol's path or the word product or platform, then the
# declaration, ": <protocol>" for a conformance, or the product's or platform's name).
set -euo pipefail

mode=check
if [[ ${1:-} == --write ]]; then mode=write; shift; fi
root="${1:-.}"
[[ -d $root ]] || { echo "check-package-api: no such directory: $root" >&2; exit 2; }
baseline="$root/scripts/package-api-baseline.txt"

current=$(mktemp)
trap 'rm -f "$current"' EXIT

python3 -I - "$root" >"$current" <<'PY'
import glob, os, re, sys

root = sys.argv[1]
files = sorted(glob.glob(os.path.join(root, "docs", "api", "*.md")))
if not files:
    sys.exit("check-package-api: no API export in docs/api/; run scripts/check-docs.sh <derived-data> --write")
lines = set()
for path in files:
    module = os.path.basename(path)[:-3]
    text = open(path, encoding="utf-8").read()
    # Each entry: a "## `name`" heading, the access line, an optional conformance line, then the
    # declaration in a swift code block.
    pattern = re.compile(
        r"^## `(?P<name>[^`\n]+)`\n\n(?P<access>[^\n]*), declared in `[^`\n]+`\n\n"
        r"(?:Conforms to: (?P<conforms>[^\n]*)\.\n\n)?```swift\n(?P<declaration>.*?)\n```",
        re.M | re.S)
    for entry in pattern.finditer(text):
        access = entry["access"]
        if access not in ("public", "open"):
            continue  # internal, or "(SPI, not promised)"
        name = entry["name"]
        declaration = " ".join(entry["declaration"].split())
        lines.add(f"{module}\t{name}\t{declaration}")
        for protocol in re.findall(r"`([^`]+)`", entry["conforms"] or ""):
            lines.add(f"{module}\t{name}\t: {protocol}")

manifest = os.path.join(root, "Package.swift")
if os.path.exists(manifest):
    text = open(manifest, encoding="utf-8").read()
    for product in re.findall(r'\.library\(\s*name:\s*"([^"]+)"', text):
        lines.add(f"Package.swift\tproduct\t{product}")
    platforms = re.search(r"platforms:\s*\[([^\]]*)\]", text)
    for platform in re.findall(r"\.\w+\([^()]*\)", platforms[1] if platforms else ""):
        lines.add(f"Package.swift\tplatform\t{platform}")
print("\n".join(sorted(lines)))
PY

if [[ $mode == write ]]; then
  mkdir -p "$(dirname "$baseline")"
  {
    echo "# The package's stable tier, recorded by scripts/check-package-api.sh --write (docs/PACKAGE.md)."
    echo "# A change here is a change to what the package promises: review it as one."
    cat "$current"
  } >"$baseline"
  echo "package API: recorded $(grep -vc '^#' "$baseline") stable items in ${baseline#"$root"/}"
  exit 0
fi

[[ -f $baseline ]] || { echo "package API: no baseline at ${baseline#"$root"/}; run scripts/check-package-api.sh --write"; exit 1; }
recorded=$(mktemp)
trap 'rm -f "$current" "$recorded"' EXIT
grep -v '^#' "$baseline" >"$recorded" || true

removed=$(comm -23 "$recorded" "$current")
added=$(comm -13 "$recorded" "$current")
if [[ -z $removed && -z $added ]]; then
  echo "package API: the stable tier matches the baseline ($(wc -l <"$current" | tr -d ' ') items)"
  exit 0
fi
if [[ -n $removed ]]; then
  echo "package API: removed from the stable tier, or changed (a breaking change, for a major version only):"
  sed 's/^/  - /' <<<"$removed"
fi
if [[ -n $added ]]; then
  echo "package API: added to the stable tier (a minor version):"
  sed 's/^/  + /' <<<"$added"
fi
echo "package API: the stable tier differs from scripts/package-api-baseline.txt. If the change is"
echo "intended, record it with scripts/check-package-api.sh --write in the same pull request and add a"
echo "line under \"For developers\" in CHANGELOG.md (docs/PACKAGE.md, \"Versions and breaking changes\")."
exit 1
