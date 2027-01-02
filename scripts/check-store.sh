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
# The claim "No AI image processing" always carries its scope (issue #216; plan 3.73): in every text
#   file here, "No AI" or "No AI image processing" must be "adds no AI…" ("the app adds"), or be
#   followed in its sentence by "in your RAW photos"; scripts/site_checks.py has the same rule.
# The listing's words follow AGENTS.md, "Honesty" (issue #408): no text file here says "truly", "zero"
#   or "no processing". "Unprocessed RAW" in a description or a promotional text needs "one frame" or
#   "as little processing as the camera allows" in the same text. In a name, a subtitle or keywords,
#   which are too short for that, the same locale's promotional text or description, shown on the
#   same page, must have it. "ProRAW" is refused in captions only (below): AGENTS.md doesn't refuse
#   it in a description, which may say that the app never uses it.
# Custom product pages, store/custom-pages/<page>/ (docs/design/marketing-1.1.md, section 11):
#   <locale>/promotional_text.txt at most 170 characters and not empty; <locale>/keywords.txt, the
#   keywords assigned to the page, each one in store/metadata/<locale>/keywords.txt and assigned to
#   one page only; screenshots/<locale>/<placement group>/ checked like the default page's.
# Pictures, store/screenshots/<locale>/<placement group>/ (store/screenshots/README.md):
#   each folder is a placement group listed below; a screenshot is a PNG or JPEG of a pixel size
#   that group accepts, with no transparency; at most 10 screenshots and 3 app previews (.mov,
#   .mp4 or .m4v) per group. App Store Connect checks a preview's size and length when it
#   processes it, and the tool stops if it matched another size.
# Captions, store/screenshots/captions/<locale>.json (#286; store/screenshots/README.md), the text
#   store/screenshots/tools/compose.py puts on the pictures: an "images" list, each with a unique
#   lowercase id, a caption, an optional second line, "sets" (iphone, ipad, duo) and the wordmark on the
#   first image only. The wording follows AGENTS.md, "Honesty": "Unprocessed RAW" only with "one
#   frame" in the same picture, and never "truly", "zero", "no processing" or "ProRAW" (store
#   captions never name ProRAW, PR #278); "No AI" keeps its scope as above. Each iPhone and iPad
#   group of the default page holds exactly NN-<id>.png for its set's captions, in caption order;
#   the iPhone Duo group holds them twice, the outer display's pictures and then the inner's.
#
# Pixel sizes: Apple, "Screenshot specifications", read on 2026-11-28:
# https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/
# Placement group names: Apple, "Placing assets on your App Store surfaces". Only groups whose
# name an Apple page or App Store Connect states are listed; add another with the sizes
# `store-page reference` prints from App Store Connect's reference data, and cite it here.
# IPAD_13_PROFILE and WATCH_SERIES_10_PROFILE were read from the placements of the 1.1.0 version's
# en-US localization in App Store Connect on 2026-12-15; their sizes are from "Screenshot
# specifications" above (iPad 13-inch display; Apple Watch Series 10, 46 mm).
# IPHONE_DUO_PROFILE is the name another project read from App Store Connect's reference data
# (https://github.com/tylervick/waddle/pull/403, read 2026-12-26); confirm it with `store-page reference`
# before the first publish. One group holds both displays (sizes: "Screenshot specifications").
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
    # "iPhone Duo": 1398 x 2034 (outer display), 2007 x 2853 (inner display).
    "IPHONE_DUO_PROFILE": both((1398, 2034), (2007, 2853)),
    # "iPad 13-inch display": 2064 x 2752, 2048 x 2732.
    "IPAD_13_PROFILE": both((2064, 2752), (2048, 2732)),
    # "Apple Watch Series 10" (46 mm): 416 x 496.
    "WATCH_SERIES_10_PROFILE": both((416, 496)),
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

NO_AI = re.compile(r"\bno AI(?= image processing\b|\s*[.,:;!?)]|\s*$)", re.I | re.M)

def check_no_ai(where, text):
    for match in NO_AI.finditer(text):
        sentence = re.split(r"(?<=[.!?])\s", text[match.end():], maxsplit=1)[0]
        if text[max(0, match.start() - 5):match.start()].lower().endswith("adds ") or "in your RAW photos" in sentence:
            continue
        failures.append(f"{where}: \"No AI\" without its scope (\"in your RAW photos\" or \"the app adds\"): "
                        f"{text[match.start():match.start() + 50]!r}")

def read_text(path):
    with open(path, encoding="utf-8") as handle:
        return handle.read().rstrip("\r\n")

for folder, _, names in os.walk(os.path.join(root, "store")):
    for name in sorted(names):
        if name.endswith(".txt"):
            path = os.path.join(folder, name)
            check_no_ai(os.path.relpath(path, root), read_text(path))

HONESTY_WORDS = re.compile(r"\b(truly|zero|no\s+processing)\b", re.I)
UNPROCESSED_RAW = re.compile(r"\bunprocessed\s+RAW\b", re.I)
RAW_SCOPE = re.compile(r"\bone\s+frame\b|\bas\s+little\s+processing\s+as\s+the\s+camera\s+allows\b", re.I)
SHORT_FIELDS = ("name.txt", "subtitle.txt", "keywords.txt")

def check_honesty(folder, name):
    path = os.path.join(folder, name)
    where, text = os.path.relpath(path, root), read_text(path)
    for match in HONESTY_WORDS.finditer(text):
        failures.append(f"{where}: {match.group(0)!r} isn't allowed in the store listing (AGENTS.md, \"Honesty\")")
    if not UNPROCESSED_RAW.search(text):
        return
    beside = [os.path.join(folder, n) for n in ("promotional_text.txt", "description.txt")] if name in SHORT_FIELDS else []
    if any(RAW_SCOPE.search(t) for t in [text] + [read_text(p) for p in beside if os.path.isfile(p)]):
        return
    place = "this locale's promotional text or description" if beside else "the same text"
    failures.append(f"{where}: \"Unprocessed RAW\" needs \"one frame\" or \"as little processing as the camera allows\" "
                    f"in {place} (AGENTS.md, \"Honesty\")")

for folder, _, names in os.walk(os.path.join(root, "store")):
    for name in sorted(names):
        if name.endswith(".txt") and not name.endswith("_url.txt"):
            check_honesty(folder, name)

def keywords(path):
    return [k.strip() for k in read_text(path).split(",") if k.strip()] if os.path.isfile(path) else []

pages = os.path.join(root, "store", "custom-pages")
assigned = {}
picture_roots = [("store/screenshots", os.path.join(root, "store", "screenshots"))]
for page in sorted(os.listdir(pages)) if os.path.isdir(pages) else []:
    page_folder = os.path.join(pages, page)
    if not os.path.isdir(page_folder):
        continue
    for locale in sorted(os.listdir(page_folder)):
        folder = os.path.join(page_folder, locale)
        if locale == "screenshots":
            picture_roots.append((f"store/custom-pages/{page}/screenshots", folder))
            continue
        if not os.path.isdir(folder):
            continue
        where = f"store/custom-pages/{page}/{locale}"
        promo = os.path.join(folder, "promotional_text.txt")
        if not os.path.isfile(promo) or not read_text(promo):
            failures.append(f"{where}/promotional_text.txt is missing or empty")
        elif len(read_text(promo)) > 170:
            failures.append(f"{where}/promotional_text.txt has {len(read_text(promo))} characters; the limit is 170")
        listed = keywords(os.path.join(metadata, locale, "keywords.txt"))
        for keyword in keywords(os.path.join(folder, "keywords.txt")):
            if keyword not in listed:
                failures.append(f"{where}/keywords.txt: {keyword!r} isn't in store/metadata/{locale}/keywords.txt")
            other = assigned.setdefault((locale, keyword), page)
            if other != page:
                failures.append(f"{where}/keywords.txt: {keyword!r} is also assigned to {other}; a keyword belongs to one page")

for prefix, screenshots in picture_roots:
    for locale in sorted(os.listdir(screenshots)) if os.path.isdir(screenshots) else []:
        locale_folder = os.path.join(screenshots, locale)
        if not os.path.isdir(locale_folder) or locale in ("source", "captions", "tools"):
            continue
        for group in sorted(os.listdir(locale_folder)):
            folder = os.path.join(locale_folder, group)
            if not os.path.isdir(folder):
                continue
            where = f"{prefix}/{locale}/{group}"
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

import json

# Placement group -> its set in the captions file, and the pixel sizes its pictures come in, in
# order: the set's pictures once for each entry (None: any size the group accepts).
CAPTION_SETS = {
    "IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE": ("iphone", [None]),
    "IPHONE_DUO_PROFILE": ("duo", [(1398, 2034), (2007, 2853)]),
    "IPAD_13_PROFILE": ("ipad", [None]),
}
SET_NAMES = {family for family, _ in CAPTION_SETS.values()}
CAPTION_WORDS = re.compile(r"\b(truly|zero|no processing|ProRAW)\b", re.I)

def check_captions(locale, path):
    where = f"store/screenshots/captions/{locale}.json"
    try:
        with open(path, encoding="utf-8") as handle:
            images = json.load(handle)["images"]
        assert isinstance(images, list)
    except (ValueError, KeyError, TypeError, AssertionError):
        failures.append(f"{where}: not a JSON object with an \"images\" list")
        return None
    seen = set()
    for index, image in enumerate(images):
        if not isinstance(image, dict):
            failures.append(f"{where}: image {index + 1} isn't an object")
            continue
        name = image.get("id")
        label = f"{where}: {name or f'image {index + 1}'}"
        if not isinstance(name, str) or not re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", name):
            failures.append(f"{label}: the id must be lowercase words joined by hyphens")
        elif name in seen:
            failures.append(f"{label}: the id is used twice")
        seen.add(name)
        caption, second = image.get("caption"), image.get("second")
        if not isinstance(caption, str) or not caption.strip():
            failures.append(f"{label}: no caption")
            caption = ""
        if second is not None and (not isinstance(second, str) or not second.strip()):
            failures.append(f"{label}: the second line is empty; leave it out instead")
            second = None
        sets = image.get("sets")
        if not isinstance(sets, list) or not sets or not set(sets) <= SET_NAMES:
            failures.append(f"{label}: \"sets\" must list one or more of iphone, ipad and duo")
        if image.get("wordmark") and index != 0:
            failures.append(f"{label}: only the first image carries the wordmark")
        text = f"{caption} {second or ''}"
        for match in CAPTION_WORDS.finditer(text):
            failures.append(f"{label}: {match.group(0)!r} isn't allowed in a caption (AGENTS.md, \"Honesty\")")
        if re.search(r"unprocessed RAW", text, re.I) and not re.search(r"one frame", text, re.I):
            failures.append(f"{label}: \"Unprocessed RAW\" needs \"one frame\" in the same picture (AGENTS.md, \"Honesty\")")
        check_no_ai(label, text)
    return [image for image in images if isinstance(image, dict)]

captions_folder = os.path.join(root, "store", "screenshots", "captions")
for name in sorted(os.listdir(captions_folder)) if os.path.isdir(captions_folder) else []:
    if not name.endswith(".json"):
        continue
    locale = name[:-len(".json")]
    images = check_captions(locale, os.path.join(captions_folder, name))
    locale_folder = os.path.join(root, "store", "screenshots", locale)
    if images is None or not os.path.isdir(locale_folder):
        continue
    for group in sorted(os.listdir(locale_folder)):
        family, sizes = CAPTION_SETS.get(group, (None, []))
        folder = os.path.join(locale_folder, group)
        if family is None or not os.path.isdir(folder):
            continue
        ids = [image.get("id") for image in images if family in (image.get("sets") or [])]
        expected = [f"{number:02d}-{image_id}.png" for number, image_id in enumerate(ids * len(sizes), start=1)]
        present = sorted(n for n in os.listdir(folder) if n.lower().endswith(IMAGES))
        if present != expected:
            failures.append(f"store/screenshots/{locale}/{group}: holds {', '.join(present) or 'nothing'}; "
                            f"store/screenshots/captions/{name} gives {', '.join(expected) or 'nothing'}")
            continue
        for index, picture in enumerate(expected):
            wanted = sizes[index // len(ids)]
            size = image_size(os.path.join(folder, picture))
            if wanted and size and size[:2] != wanted:
                failures.append(f"store/screenshots/{locale}/{group}/{picture}: {size[0]}x{size[1]}; "
                                f"this place holds the {wanted[0]}x{wanted[1]} display")

for failure in failures:
    print(f"store: {failure}")
if failures:
    sys.exit(1)
print("store checks passed")
PY
