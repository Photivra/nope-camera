#!/usr/bin/env bash
# Checks the app icon as the system draws it (issue 218; the owner's report of 2026-12-09 that the
# mark sat high). Exports App/NopeApp/AppIcon.icon and App/NopeWatch/AppIcon.icon at 1024 px with
# Icon Composer's ictool (iOS design generations 26 and 27, Default and Dark; watchOS 27), counts
# a pixel as ink when it is opaque and a color channel is above 200 (which leaves out the rim
# highlight) and it lies more than 24 px inside the tile's or the circle's edge, where the rim
# highlight is drawn, and checks:
#   - iOS: the ink spans x 96 to 928 and y 224 to 800, and the period ends 128 px before the
#     right bracket's inner edge on its middle row;
#   - watchOS: the frame spans y 296 to 728, centered at 512.
# Each figure is allowed 2 px for the edges' anti-aliasing. A local check, not a CI gate: ictool
# ships with Xcode, and the check is skipped (exit 0) when it isn't there.
#
# Usage: scripts/check-icon-render.sh [--keep <dir>]
#   --keep <dir>  write the exported images to <dir> instead of a temporary folder
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
keep=""
if [[ "${1:-}" == "--keep" ]]; then
  keep="${2:?usage: check-icon-render.sh [--keep <dir>]}"
fi

ictool=""
if command -v xcode-select >/dev/null 2>&1; then
  candidate="$(xcode-select -p 2>/dev/null)/../Applications/Icon Composer.app/Contents/Executables/ictool"
  [[ -x "$candidate" ]] && ictool="$candidate"
fi
if [[ -z "$ictool" ]]; then
  echo "check-icon-render: skipped, Icon Composer's ictool is not installed"
  exit 0
fi

if [[ -n "$keep" ]]; then
  out="$keep"
  mkdir -p "$out"
else
  out=$(mktemp -d)
  trap 'rm -rf "$out"' EXIT
fi

renders=()
for generation in 26 27; do
  for rendition in Default Dark; do
    file="$out/ios$generation-$rendition-1024.png"
    "$ictool" "$root/App/NopeApp/AppIcon.icon" --export-image --output-file "$file" --platform iOS \
      --rendition "$rendition" --width 1024 --height 1024 --scale 1 --design-generation "$generation" >/dev/null
    renders+=("ios:$file")
  done
done
file="$out/watch27-Default-1024.png"
"$ictool" "$root/App/NopeWatch/AppIcon.icon" --export-image --output-file "$file" --platform watchOS \
  --rendition Default --width 1024 --height 1024 --scale 1 --design-generation 27 >/dev/null
renders+=("watch:$file")

python3 -I - "${renders[@]}" <<'PY'
import struct, sys, zlib

TOLERANCE = 2   # px, for anti-aliased edges
RIM = 24        # px inside the tile's or the circle's edge where the rim highlight is drawn
THRESHOLD = 200  # a channel above this is ink; the rim highlight stays below it

def decode(path):
    """An 8-bit RGB or RGBA PNG's pixels as rows of (r, g, b) tuples."""
    data = open(path, "rb").read()
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise SystemExit(f"check-icon-render: {path} is not a PNG")
    position, header, idat = 8, None, b""
    while position + 8 <= len(data):
        length, kind = struct.unpack(">I4s", data[position:position + 8])
        body = data[position + 8:position + 8 + length]
        if kind == b"IHDR":
            header = body
        elif kind == b"IDAT":
            idat += body
        position += 12 + length
    width, height, depth, color_type, _, _, interlace = struct.unpack(">IIBBBBB", header)
    if depth != 8 or color_type not in (2, 6) or interlace:
        raise SystemExit(f"check-icon-render: {path} is not an 8-bit RGB or RGBA PNG")
    channels = 4 if color_type == 6 else 3
    stride = width * channels
    raw = zlib.decompress(idat)
    rows, previous = [], bytearray(stride)
    for j in range(height):
        kind = raw[j * (stride + 1)]
        line = bytearray(raw[j * (stride + 1) + 1:(j + 1) * (stride + 1)])
        for i in range(stride):
            left = line[i - channels] if i >= channels else 0
            up = previous[i]
            corner = previous[i - channels] if i >= channels else 0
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
        rows.append(line)
        previous = line
    return width, height, channels, rows

failures = []

def expect(name, value, wanted):
    if abs(value - wanted) > TOLERANCE:
        failures.append(f"{name} is {value}, expected {wanted}")

for item in sys.argv[1:]:
    platform, path = item.split(":", 1)
    width, height, channels, rows = decode(path)
    def pixel(i, j):
        return rows[j][channels * i:channels * i + 3]
    def opaque(i, j):
        return channels == 3 or rows[j][channels * i + 3] > THRESHOLD
    def inside(i, j):
        if platform == "watch":
            return (i + 0.5 - width / 2) ** 2 + (j + 0.5 - height / 2) ** 2 < (width / 2 - RIM) ** 2
        return RIM <= i < width - RIM and RIM <= j < height - RIM
    def ink(i, j):
        return inside(i, j) and opaque(i, j) and max(pixel(i, j)) > THRESHOLD
    def teal(i, j):
        r, g, b = pixel(i, j)
        return opaque(i, j) and b - r > 60 and b > THRESHOLD
    drawn = [(i, j) for j in range(height) for i in range(width) if ink(i, j)]
    if not drawn:
        failures.append(f"{path} has no ink")
        continue
    min_x, max_x = min(i for i, _ in drawn), max(i for i, _ in drawn) + 1
    min_y, max_y = min(j for _, j in drawn), max(j for _, j in drawn) + 1
    name = path.rsplit("/", 1)[-1]
    print(f"check-icon-render: {name}: ink x {min_x} to {max_x}, y {min_y} to {max_y}")
    if platform == "watch":
        expect(f"{name}: top of the frame", min_y, 296)
        expect(f"{name}: bottom of the frame", max_y, 728)
        expect(f"{name}: center of the frame", (min_y + max_y) / 2, 512)
        continue
    expect(f"{name}: left edge", min_x, 96)
    expect(f"{name}: right edge", max_x, 928)
    expect(f"{name}: top edge", min_y, 224)
    expect(f"{name}: bottom edge", max_y, 800)
    period = [(i, j) for i, j in drawn if teal(i, j)]
    if not period:
        failures.append(f"{name}: no period found")
        continue
    middle = (min(j for _, j in period) + max(j for _, j in period)) // 2
    end = max(i for i, j in period if j == middle) + 1
    bracket = next((i for i in range(end, width) if ink(i, middle) and not teal(i, middle)), None)
    if bracket is None:
        failures.append(f"{name}: no bracket to the right of the period")
        continue
    print(f"check-icon-render: {name}: period to bracket {bracket - end} px on row {middle}")
    expect(f"{name}: period to bracket", bracket - end, 128)

for line in failures:
    print(f"check-icon-render: {line}", file=sys.stderr)
sys.exit(1 if failures else 0)
PY
