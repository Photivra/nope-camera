#!/usr/bin/env bash
# Tests for scripts/check-store.sh: each case builds a small store/ tree (text files, and PNG or
# JPEG headers of a given pixel size) and checks pass or fail. Then the repository's own store/
# must pass.
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
check="$here/scripts/check-store.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
group=IPHONE_DYNAMIC_ISLAND_LARGE_PROFILE

new_tree() {
  local d="$work/$1"
  mkdir -p "$d/store/metadata/en-US" "$d/store/screenshots/en-US/$group"
  printf 'Photivra Nope Camera\n' >"$d/store/metadata/en-US/name.txt"
  printf 'RAW photos. No tracking.\n' >"$d/store/metadata/en-US/subtitle.txt"
  printf 'raw,dng\n' >"$d/store/metadata/en-US/keywords.txt"
  printf 'https://example.com/support/\n' >"$d/store/metadata/en-US/support_url.txt"
  echo "$d"
}

# picture <file> png|png-alpha|jpeg <width> <height>: a file with just enough header to be read.
picture() {
  python3 -I - "$@" <<'PY'
import struct, sys, zlib
path, kind, width, height = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
if kind.startswith("png"):
    color = 6 if kind == "png-alpha" else 2
    ihdr = struct.pack(">IIBBBBB", width, height, 8, color, 0, 0, 0)
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    data = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(b"")) + chunk(b"IEND", b"")
else:
    app0 = b"\xff\xe0" + struct.pack(">H", 16) + b"JFIF\x00\x01\x01\x00\x00\x01\x00\x01\x00\x00"
    sof = b"\xff\xc0" + struct.pack(">HBHHB", 11, 8, height, width, 1) + b"\x01\x11\x00"
    data = b"\xff\xd8" + app0 + sof + b"\xff\xd9"
with open(path, "wb") as handle:
    handle.write(data)
PY
}

expect() { # expect pass|fail "name" <root>
  local want=$1 name=$2 got
  if "$check" --root "$3" >"$work/out" 2>&1; then got=pass; else got=fail; fi
  if [[ $got == "$want" ]]; then echo "ok   $name"; else
    echo "FAIL $name (expected $want, got $got)"; sed 's/^/     /' "$work/out"; failures=$((failures + 1)); fi
}

d=$(new_tree text); expect pass "text within its limits" "$d"

d=$(new_tree name); printf '%031d\n' 0 >"$d/store/metadata/en-US/name.txt"
expect fail "a name of 31 characters" "$d"

d=$(new_tree subtitle); printf '%030d\n' 0 >"$d/store/metadata/en-US/subtitle.txt"
expect pass "a subtitle of exactly 30 characters" "$d"

d=$(new_tree keywords); python3 -I -c 'print("é" * 51)' >"$d/store/metadata/en-US/keywords.txt"
expect fail "keywords of 51 characters but 102 bytes" "$d"

d=$(new_tree promo); printf '%0171d\n' 0 >"$d/store/metadata/en-US/promotional_text.txt"
expect fail "promotional text of 171 characters" "$d"

d=$(new_tree description); python3 -I -c 'print("x" * 4001)' >"$d/store/metadata/en-US/description.txt"
expect fail "a description of 4,001 characters" "$d"

d=$(new_tree empty); : >"$d/store/metadata/en-US/subtitle.txt"
expect fail "an empty field file" "$d"

d=$(new_tree http); printf 'http://example.com/\n' >"$d/store/metadata/en-US/marketing_url.txt"
expect fail "an address that isn't https" "$d"

d=$(new_tree png); picture "$d/store/screenshots/en-US/$group/01.png" png 1320 2868
picture "$d/store/screenshots/en-US/$group/02.jpg" jpeg 1290 2796
picture "$d/store/screenshots/en-US/$group/03.png" png 2868 1320
expect pass "PNG and JPEG screenshots at accepted sizes, portrait and landscape" "$d"

d=$(new_tree wrong-size); picture "$d/store/screenshots/en-US/$group/01.png" png 1242 2688
expect fail "a screenshot at a size the group doesn't accept" "$d"

d=$(new_tree alpha); picture "$d/store/screenshots/en-US/$group/01.png" png-alpha 1320 2868
expect fail "a screenshot with transparency" "$d"

d=$(new_tree eleven)
for i in $(seq -w 1 11); do picture "$d/store/screenshots/en-US/$group/$i.png" png 1320 2868; done
expect fail "11 screenshots in one group" "$d"

d=$(new_tree previews)
for i in 1 2 3 4; do : >"$d/store/screenshots/en-US/$group/preview-$i.mp4"; done
expect fail "4 app previews in one group" "$d"

d=$(new_tree unknown-group); mkdir -p "$d/store/screenshots/en-US/IPAD_SOMETHING"
picture "$d/store/screenshots/en-US/IPAD_SOMETHING/01.png" png 2064 2752
expect fail "a folder that isn't a known placement group" "$d"

d=$(new_tree stray); printf 'notes\n' >"$d/store/screenshots/en-US/$group/notes.txt"
expect fail "a file that isn't a picture or a preview" "$d"

d=$(new_tree unreadable); printf 'not a png' >"$d/store/screenshots/en-US/$group/01.png"
expect fail "a picture whose size can't be read" "$d"

# The copyright field (issue #209): the years and the holder, without the sign.
for value in '2026 Example Holder, LLC' '2026–2027 Example Holder, LLC' '2026–2030 Holder'; do
  d=$(new_tree "copyright-ok-${#value}"); printf '%s\n' "$value" >"$d/store/metadata/en-US/copyright.txt"
  expect pass "the copyright field '$value'" "$d"
done
n=0
for value in '© 2026 Holder' 'Copyright (C) 2026 Holder' '2026-2027 Holder' '2026 – 2027 Holder' '2026–2026 Holder' \
  '2026–2025 Holder' '2025 Holder' '2025–2026 Holder' '2026' '2026 ' '2026–27 Holder' '2026–2027–2028 Holder'; do
  n=$((n + 1)); d=$(new_tree "copyright-bad-$n"); printf '%s\n' "$value" >"$d/store/metadata/en-US/copyright.txt"
  expect fail "the copyright field '$value'" "$d"
done

# "No AI image processing" always carries its scope (issue #216).
n=0
for value in 'No AI image processing in your RAW photos.' 'Photivra Nope Camera adds no AI image processing.' \
  'It has no machine-learning models, no AI enhancement and no generated pixels.'; do
  n=$((n + 1)); d=$(new_tree "no-ai-ok-$n"); printf 'Intro.\n\n• %s\n' "$value" >"$d/store/metadata/en-US/description.txt"
  expect pass "the scoped claim '$value'" "$d"
done
n=0
for value in 'No AI image processing.' 'No AI.' 'Unprocessed RAW. No AI' 'Signed photos, no AI image processing, no tracking.'; do
  n=$((n + 1)); d=$(new_tree "no-ai-bad-$n"); printf '%s\n' "$value" >"$d/store/metadata/en-US/promotional_text.txt"
  expect fail "the claim without its scope '$value'" "$d"
done
d=$(new_tree no-ai-page); mkdir -p "$d/store/custom-pages/p/en-US"
printf 'No AI image processing.\n' >"$d/store/custom-pages/p/en-US/promotional_text.txt"
expect fail "the claim without its scope on a custom product page" "$d"

# Custom product pages (docs/design/marketing-1.1.md, section 11).
custom_page() { # custom_page <root> <page> <promotional text> <keywords>
  mkdir -p "$1/store/custom-pages/$2/en-US"
  printf '%s\n' "$3" >"$1/store/custom-pages/$2/en-US/promotional_text.txt"
  printf '%s\n' "$4" >"$1/store/custom-pages/$2/en-US/keywords.txt"
}
d=$(new_tree custom-ok); custom_page "$d" privacy-first "No network connections." "raw"; custom_page "$d" signing-first "Signed." "dng"
mkdir -p "$d/store/custom-pages/privacy-first/screenshots/en-US/$group"
picture "$d/store/custom-pages/privacy-first/screenshots/en-US/$group/01.png" png 1320 2868
expect pass "two custom pages, each with its own keywords from the keyword field" "$d"
d=$(new_tree custom-promo); custom_page "$d" p "$(printf '%0171d' 0)" "raw"
expect fail "a custom page's promotional text of 171 characters" "$d"
d=$(new_tree custom-empty); custom_page "$d" p "" "raw"
expect fail "a custom page without promotional text" "$d"
d=$(new_tree custom-keyword); custom_page "$d" p "Text." "raw,signed"
expect fail "a custom page's keyword that isn't in the keyword field" "$d"
d=$(new_tree custom-twice); custom_page "$d" a "Text." "raw"; custom_page "$d" b "Text." "dng,raw"
expect fail "a keyword assigned to two custom pages" "$d"
d=$(new_tree custom-size); custom_page "$d" p "Text." "raw"; mkdir -p "$d/store/custom-pages/p/screenshots/en-US/$group"
picture "$d/store/custom-pages/p/screenshots/en-US/$group/01.png" png 1242 2688
expect fail "a custom page's screenshot at a size the group doesn't accept" "$d"
d=$(new_tree custom-eleven); custom_page "$d" p "Text." "raw"; mkdir -p "$d/store/custom-pages/p/screenshots/en-US/$group"
for i in $(seq -w 1 11); do picture "$d/store/custom-pages/p/screenshots/en-US/$group/$i.png" png 1320 2868; done
expect fail "11 screenshots in one group of a custom page" "$d"

# Captions (#286): store/screenshots/captions/<locale>.json and the pictures composed from it.
captions() { # captions <root> <json>: writes the captions file
  mkdir -p "$1/store/screenshots/captions"; printf '%s\n' "$2" >"$1/store/screenshots/captions/en-US.json"
}
image() { # image <id> [extra JSON members]: one caption entry for the iPhone set
  printf '{"id": "%s", "caption": "Manual when you want it.", "sets": ["iphone"]%s}' "$1" "${2:-}"
}
d=$(new_tree captions-ok)
captions "$d" "{\"images\": [$(image camera ', "wordmark": true, "caption": "Unprocessed RAW. One frame.", "second": "Never many frames stacked into one."'), $(image honesty)]}"
picture "$d/store/screenshots/en-US/$group/01-camera.png" png 1320 2868
picture "$d/store/screenshots/en-US/$group/02-honesty.png" png 1320 2868
mkdir -p "$d/store/screenshots/en-US/IPAD_13_PROFILE"
expect pass "captions and the pictures named after them, in order" "$d"
d=$(new_tree captions-order); captions "$d" "{\"images\": [$(image camera), $(image honesty)]}"
picture "$d/store/screenshots/en-US/$group/01-honesty.png" png 1320 2868
picture "$d/store/screenshots/en-US/$group/02-camera.png" png 1320 2868
expect fail "pictures out of the captions' order" "$d"
d=$(new_tree captions-missing); captions "$d" "{\"images\": [$(image camera), $(image honesty)]}"
picture "$d/store/screenshots/en-US/$group/01-camera.png" png 1320 2868
expect fail "a caption without its picture" "$d"
duo() { # duo <name> <size of 01> <size of 02>: one "duo" caption and its two pictures
  local d; d=$(new_tree "$1"); captions "$d" "{\"images\": [$(image camera ', "sets": ["duo"]')]}"
  mkdir -p "$d/store/screenshots/en-US/IPHONE_DUO_PROFILE"
  picture "$d/store/screenshots/en-US/IPHONE_DUO_PROFILE/01-camera.png" png $2
  picture "$d/store/screenshots/en-US/IPHONE_DUO_PROFILE/02-camera.png" png $3
  echo "$d"
}
expect pass "the iPhone Duo's outer display, then its inner display" "$(duo duo-ok "1398 2034" "2007 2853")"
expect fail "the iPhone Duo's displays in the other order" "$(duo duo-order "2007 2853" "1398 2034")"
d=$(duo duo-missing "1398 2034" "2007 2853"); rm "$d/store/screenshots/en-US/IPHONE_DUO_PROFILE/02-camera.png"
expect fail "the iPhone Duo's inner display without its pictures" "$d"
n=0
for bad in 'not json' '{"pictures": []}' '{"images": {}}' '["x"]' '{"images": ["x"]}' \
  "{\"images\": [$(image Camera)]}" "{\"images\": [$(image camera), $(image camera)]}" \
  "{\"images\": [$(image camera ', "caption": ""')]}" "{\"images\": [$(image camera ', "second": " "')]}" \
  "{\"images\": [$(image camera ', "sets": ["watch"]')]}" "{\"images\": [$(image camera ', "sets": []')]}" \
  "{\"images\": [$(image camera), $(image honesty ', "wordmark": true')]}" \
  "{\"images\": [$(image camera ', "caption": "Unprocessed RAW."')]}" \
  "{\"images\": [$(image camera ', "second": "Truly unprocessed."')]}" \
  "{\"images\": [$(image camera ', "second": "Never ProRAW."')]}" \
  "{\"images\": [$(image camera ', "caption": "Zero processing."')]}" \
  "{\"images\": [$(image camera ', "caption": "No processing at all."')]}" \
  "{\"images\": [$(image camera ', "second": "No AI."')]}"; do
  # No picture folders, so the captions file is the only thing that can fail.
  n=$((n + 1)); d=$(new_tree "captions-bad-$n"); captions "$d" "$bad"; rm -rf "$d/store/screenshots/en-US"
  expect fail "the captions file $bad" "$d"
done

# The listing's words (AGENTS.md, "Honesty"; issue #408). words <tree> <field> <text>
words() { printf '%b\n' "$3" >"$1/store/metadata/en-US/$2.txt"; }
n=0
for field in name subtitle promotional_text description keywords; do
  for bad in "Truly RAW" "Zero edits" "No processing"; do
    n=$((n + 1)); d=$(new_tree "words-bad-$n"); words "$d" "$field" "$bad"
    expect fail "$field: $bad" "$d"
  done
done
d=$(new_tree words-lines); words "$d" description 'There is no\nprocessing.'
expect fail "a refused phrase across two lines" "$d"
d=$(new_tree words-other); words "$d" description 'As little processing as the camera allows, never ProRAW. No tracking.'
expect pass "a description that follows the wording" "$d"
for field in promotional_text description; do
  d=$(new_tree "raw-alone-$field"); words "$d" "$field" 'Unprocessed RAW.'
  expect fail "$field: Unprocessed RAW alone" "$d"
  d=$(new_tree "raw-frame-$field"); words "$d" "$field" 'Unprocessed RAW: one frame per photo.'
  expect pass "$field: Unprocessed RAW with one frame" "$d"
  d=$(new_tree "raw-little-$field"); words "$d" "$field" 'Unprocessed RAW, with as little processing as the camera allows.'
  expect pass "$field: Unprocessed RAW with as little processing as the camera allows" "$d"
  d=$(new_tree "raw-subtitle-$field"); words "$d" subtitle 'Unprocessed RAW.'; words "$d" "$field" 'One frame per photo.'
  expect pass "a subtitle's Unprocessed RAW with one frame in $field" "$d"
done
d=$(new_tree raw-other-field); words "$d" description 'Unprocessed RAW.'; words "$d" promotional_text 'One frame.'
expect fail "a description's Unprocessed RAW with one frame only in the promotional text" "$d"
for field in name subtitle keywords; do
  d=$(new_tree "raw-short-$field"); words "$d" "$field" 'unprocessed raw'; words "$d" description 'A camera app.'
  expect fail "$field: Unprocessed RAW with one frame nowhere" "$d"
done
d=$(new_tree page-words); mkdir -p "$d/store/custom-pages/first/en-US"
printf 'Unprocessed RAW.\n' >"$d/store/custom-pages/first/en-US/promotional_text.txt"
expect fail "a custom page's Unprocessed RAW alone" "$d"
printf 'Unprocessed RAW, one frame.\n' >"$d/store/custom-pages/first/en-US/promotional_text.txt"
expect pass "a custom page's Unprocessed RAW with one frame" "$d"
printf 'Truly RAW.\n' >"$d/store/custom-pages/first/en-US/promotional_text.txt"
expect fail "a custom page's refused word" "$d"

expect pass "the repository's own store/" "$here"

if [[ $failures -ne 0 ]]; then echo "$failures store check test(s) failed"; exit 1; fi
echo "all store check tests passed"
