#!/usr/bin/env bash
# Checks how the app icon's mark sits, on the pixels the icon build draws (issue 218; the owner's
# report of 2026-12-09 that the mark sat high in its tile). Reads site/assets/apple-touch-icon.png,
# 180 x 180 and square with no mask (scripts/build-icon.sh), and sorts its pixels into ground,
# ink and period by color:
#   - the top and bottom margins of everything that is not ground differ by at most 1 pixel;
#   - the left and right margins differ by at most 1 pixel;
#   - on the period's middle row, the run of ground from the period to the right bracket is at
#     least 21 pixels (128 units of the 1024-unit canvas is 22.5 pixels).
# Python's standard library only; no browser, font or image tool. scripts/test-build-icon.sh runs
# it on the repository and on trees where the frame or the period is moved.
#
# Usage: scripts/check-icon-balance.sh [--root <dir>]
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
if [[ "${1:-}" == "--root" ]]; then
  root="${2:?usage: check-icon-balance.sh [--root <dir>]}"
  shift 2
fi

python3 -I - "$root" <<'PY'
import os, struct, sys, zlib

root = sys.argv[1]
PATH = "site/assets/apple-touch-icon.png"
GROUND = (0x11, 0x12, 0x14)  # icon.html's #ground
MIN_GAP = 21                 # pixels of ground between the period and the right bracket
GROUND_TOLERANCE = 48       # a pixel less than about a fifth of the way from the ground to the ink or the period is ground

def die(message):
    print(f"check-icon-balance: {message}", file=sys.stderr)
    sys.exit(1)

try:
    data = open(os.path.join(root, PATH), "rb").read()
except OSError as error:
    die(f"can't read {PATH}: {error}")
if not data.startswith(b"\x89PNG\r\n\x1a\n"):
    die(f"{PATH} is not a PNG")
position, header, idat = 8, None, b""
while position + 8 <= len(data):
    length, kind = struct.unpack(">I4s", data[position:position + 8])
    body = data[position + 8:position + 8 + length]
    if kind == b"IHDR":
        header = body
    elif kind == b"IDAT":
        idat += body
    position += 12 + length
if header is None:
    die(f"{PATH} has no header")
width, height, depth, color_type, _, _, interlace = struct.unpack(">IIBBBBB", header)
if (depth, color_type, interlace) != (8, 2, 0) or width != height:
    die(f"{PATH} must be a square 8-bit RGB PNG without interlacing (scripts/build-icon.sh writes one)")
raw = zlib.decompress(idat)
stride = width * 3

def unfilter():
    """The PNG's rows with the filters undone (build-icon.sh writes filter 0, but read any)."""
    rows, previous = [], bytearray(stride)
    for j in range(height):
        kind = raw[j * (stride + 1)]
        line = bytearray(raw[j * (stride + 1) + 1:(j + 1) * (stride + 1)])
        for i in range(stride):
            left = line[i - 3] if i >= 3 else 0
            up = previous[i]
            corner = previous[i - 3] if i >= 3 else 0
            if kind == 1:
                line[i] = (line[i] + left) & 0xFF
            elif kind == 2:
                line[i] = (line[i] + up) & 0xFF
            elif kind == 3:
                line[i] = (line[i] + (left + up) // 2) & 0xFF
            elif kind == 4:
                p = left + up - corner
                pa, pb, pc = abs(p - left), abs(p - up), abs(p - corner)
                line[i] = (line[i] + (left if pa <= pb and pa <= pc else up if pb <= pc else corner)) & 0xFF
            elif kind != 0:
                die(f"{PATH}: unknown filter {kind}")
        rows.append(line)
        previous = line
    return rows

rows = unfilter()

def kind(i, j):
    """'ground', 'period' (the teal: blue well above red) or 'ink' (anything else drawn)."""
    r, g, b = rows[j][3 * i:3 * i + 3]
    if max(abs(r - GROUND[0]), abs(g - GROUND[1]), abs(b - GROUND[2])) <= GROUND_TOLERANCE:
        return "ground"
    return "period" if b - r > 40 else "ink"

drawn = [(i, j) for j in range(height) for i in range(width) if kind(i, j) != "ground"]
if not drawn:
    die(f"{PATH} draws nothing on its ground")
left = min(i for i, _ in drawn)
right = width - 1 - max(i for i, _ in drawn)
top = min(j for _, j in drawn)
bottom = height - 1 - max(j for _, j in drawn)
period = [(i, j) for i, j in drawn if kind(i, j) == "period"]
if not period:
    die(f"{PATH} has no period")
middle = (min(j for _, j in period) + max(j for _, j in period)) // 2
end = max(i for i, j in period if j == middle)
gap = 0
for i in range(end + 1, width):
    if kind(i, middle) != "ground":
        break
    gap += 1
else:
    die(f"{PATH}: nothing to the right of the period on row {middle}")

print(f"check-icon-balance: margins top {top}, bottom {bottom}, left {left}, right {right}; "
      f"period to bracket {gap} px on row {middle}")
failures = []
if abs(top - bottom) > 1:
    failures.append(f"the mark is not centered top to bottom: top margin {top} px, bottom {bottom} px")
if abs(left - right) > 1:
    failures.append(f"the mark is not centered left to right: left margin {left} px, right {right} px")
if gap < MIN_GAP:
    failures.append(f"the period is {gap} px from the right bracket; it needs at least {MIN_GAP}")
for line in failures:
    print(f"check-icon-balance: {line}", file=sys.stderr)
sys.exit(1 if failures else 0)
PY
