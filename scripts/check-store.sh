#!/usr/bin/env bash
# Store page checks, without secrets, for every pull request (issue #161).
# Usage: scripts/check-store.sh [--root <dir>]
#
# Text, store/metadata/<locale>/ (the limits of docs/store/README.md, "Field limits", from Apple's
# "Platform version information" and "App information" pages; Tools/StorePage applies the same):
#   name.txt and subtitle.txt at most 30 characters, promotional_text.txt 170, description.txt
#   4,000, keywords.txt 100 bytes; no field file empty; the *_url.txt files https:// addresses;
#   copyright.txt the years and the holder, without the sign, which the App Store adds:
#   "2026 <holder>" or "2026–2027 <holder>", with an en dash and no spaces around it (issue #209;
#   docs/design/release-1.1.md, section 43). scripts/check-repo.sh holds its last year.
# Pictures, store/screenshots/<locale>/<placement group>/ (store/screenshots/README.md):
#   each folder is a placement group listed below; a screenshot is a PNG or JPEG of a pixel size
#   that group accepts, with no transparency; at most 10 screenshots and 3 app previews (.mov,
#   .mp4 or .m4v) per group. App Store Connect checks a preview's size and length when it
#   processes it, and the tool stops if it matched another size.
#
# Pixel sizes: Apple, "Screenshot specifications", read on 2026-11-28:
# https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/
# Placement group names: Apple, "Placing assets on your App Store surfaces". Only groups whose
# name an Apple page states are listed; add another (for the iPad and Apple Watch sets) with the
# sizes `store-page reference` prints from App Store Connect's reference data, and cite it here.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
if [[ "${1:-}" == "--root" ]]; then root="${2:?usage: check-store.sh [--root <dir>]}"; fi

python3 -I - "$root" <<'PY'
import os, re, struct, sys

root = sys.argv[1]
failures = []

# Placement group -> accepted (width, height), portrait and landscape.
def both(*sizes):
    return {s for w, h in sizes for s in ((w, h), (h, w))}

GROUPS = {
    # "iPhone with Dynamic Island (large display)": 1260 x 2736, 1290 x 2796, 1320 x 2868.
    "IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE": both((1260, 2736), (1290, 2796), (1320, 2868)),
}
CHARACTER_LIMITS = {"name.txt": 30, "subtitle.txt": 30, "promotional_text.txt": 170, "description.txt": 4000}
BYTE_LIMITS = {"keywords.txt": 100}
FIELDS = ["name.txt", "subtitle.txt", "promotional_text.txt", "description.txt", "keywords.txt",
          "copyright.txt", "support_url.txt", "marketing_url.txt", "privacy_url.txt"]
IMAGES, VIDEOS = (".png", ".jpg", ".jpeg"), (".mov", ".mp4", ".m4v")
# The first year never changes; a second year is later than it, after an en dash. The holder
# starts with a letter.
COPYRIGHT = re.compile(r"2026(?:\u2013(20[0-9]{2}))? ([^\W\d_].*)")

def image_size(path):
    """(width, height, has_alpha) of a PNG or JPEG, read from its header."""
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] == b"\x89PNG\r\n\x1a\n" and data[12:16] == b"IHDR":
        width, height = struct.unpack(">II", data[16:24])
        color_type = data[25]
        has_alpha = color_type in (4, 6) or b"tRNS" in data[:data.find(b"IDAT")]
        return width, height, has_alpha
    if data[:2] == b"\xff\xd8":
        i = 2
        while i + 9 < len(data):
            if data[i] != 0xFF:
                i += 1
                continue
            marker = data[i + 1]
            if marker in (0xD8, 0x01) or 0xD0 <= marker <= 0xD7:
                i += 2
                continue
            length = struct.unpack(">H", data[i + 2:i + 4])[0]
            if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF):
                height, width = struct.unpack(">HH", data[i + 5:i + 9])
                return width, height, False
            i += 2 + length
    return None

metadata = os.path.join(root, "store", "metadata")
for locale in sorted(os.listdir(metadata)) if os.path.isdir(metadata) else []:
    folder = os.path.join(metadata, locale)
    if not os.path.isdir(folder):
        continue
    for name in FIELDS:
        path = os.path.join(folder, name)
        if not os.path.isfile(path):
            continue
        with open(path, encoding="utf-8") as handle:
            value = handle.read().rstrip("\r\n")
        where = f"store/metadata/{locale}/{name}"
        if not value:
            failures.append(f"{where} is empty")
        if name in CHARACTER_LIMITS and len(value) > CHARACTER_LIMITS[name]:
            failures.append(f"{where} has {len(value)} characters; the limit is {CHARACTER_LIMITS[name]}")
        if name in BYTE_LIMITS and len(value.encode()) > BYTE_LIMITS[name]:
            failures.append(f"{where} has {len(value.encode())} bytes; the limit is {BYTE_LIMITS[name]}")
        if name.endswith("_url.txt") and not value.startswith("https://"):
            failures.append(f"{where} must be an https:// address")
        if name == "copyright.txt" and value:
            match = COPYRIGHT.fullmatch(value)
            if not match or (match.group(1) and int(match.group(1)) <= 2026):
                failures.append(f"{where} must be \"2026 <holder>\" or \"2026\u2013<year> <holder>\" (an en dash, no sign; "
                                f"the App Store adds it), not {value!r}")

screenshots = os.path.join(root, "store", "screenshots")
for locale in sorted(os.listdir(screenshots)) if os.path.isdir(screenshots) else []:
    locale_folder = os.path.join(screenshots, locale)
    if not os.path.isdir(locale_folder) or locale == "source":
        continue
    for group in sorted(os.listdir(locale_folder)):
        folder = os.path.join(locale_folder, group)
        if not os.path.isdir(folder):
            continue
        where = f"store/screenshots/{locale}/{group}"
        if group not in GROUPS:
            failures.append(f"{where}: {group} isn't a known placement group; add it to scripts/check-store.sh with its sizes")
            continue
        files = sorted(n for n in os.listdir(folder) if not n.startswith("."))
        images = [n for n in files if n.lower().endswith(IMAGES)]
        videos = [n for n in files if n.lower().endswith(VIDEOS)]
        for name in files:
            if name not in images and name not in videos:
                failures.append(f"{where}/{name}: not a PNG, JPEG or app preview video")
        if len(images) > 10:
            failures.append(f"{where}: {len(images)} screenshots; the store allows 10")
        if len(videos) > 3:
            failures.append(f"{where}: {len(videos)} app previews; the store allows 3")
        for name in images:
            size = image_size(os.path.join(folder, name))
            if size is None:
                failures.append(f"{where}/{name}: can't read its pixel size")
                continue
            width, height, has_alpha = size
            if (width, height) not in GROUPS[group]:
                accepted = ", ".join(f"{w}x{h}" for w, h in sorted(GROUPS[group]))
                failures.append(f"{where}/{name}: {width}x{height}; {group} accepts {accepted}")
            if has_alpha:
                failures.append(f"{where}/{name}: has transparency, which the store doesn't accept")

for failure in failures:
    print(f"store: {failure}")
if failures:
    sys.exit(1)
print("store checks passed")
PY
