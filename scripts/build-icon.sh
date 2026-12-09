#!/usr/bin/env bash
# Writes the app icon's files from its one source, docs/design/icon.html (issue 218;
# docs/design/release-1.1-final.md, section 1):
#   App/NopeApp/AppIcon.icon/Assets/{frame,n,period}.svg   the icon's layers, 1024-unit canvas
#   App/NopeWatch/AppIcon.icon/Assets/{frame,n,period}.svg the same layers for the watch
#   site/assets/icon.svg              the three layers on the ground, with rounded corners
#   site/assets/apple-touch-icon.png  180 x 180, RGB, square (iOS rounds the corners)
#   site/assets/favicon.ico           32 x 32, one RGBA PNG in an ICO container, rounded corners
# icon.json is not written: it holds the layers' colors and the watch's scale, not their shapes.
#
# Usage: scripts/build-icon.sh [--root <dir>] [--check]
#   --root <dir>  read <dir>/docs/design/icon.html and write under <dir> (default: this repository)
#   --check       write nothing; build into a temporary folder and exit 1 when a file under the
#                 root is not what the source builds (scripts/test-build-icon.sh runs this)
#
# The shapes are read from icon.html's definitions #corners (four L-shaped strokes of M, H and V),
# #n (a stem "Mx y1Vy0" and an arch "Mx yA r r 0 0 1 x2 yVy1") and #period (a circle), and from the
# drawing #source: #ground (the ground's color and corner radius), #strokes (the stroke color and
# width) and #dot (the period's color). The script knows only these forms and fails on any other.
# Strokes have square caps; each is outlined as a filled path, as the layers have always been drawn.
#
# The PNG images are drawn here, in Python's standard library, with no browser or font: each pixel
# is the average of the colors under it, sampled 16 x 16 where an edge crosses it. The pixels are
# the same on every machine; the compressed bytes may differ between zlib versions, so --check
# compares a PNG's header and decoded pixels, not its bytes.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
check=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --root) root="${2:?usage: build-icon.sh [--root <dir>] [--check]}"; shift 2 ;;
    --check) check=1; shift ;;
    *) echo "usage: build-icon.sh [--root <dir>] [--check]" >&2; exit 2 ;;
  esac
done

python3 -I - "$root" "$check" <<'PY'
import math, os, re, struct, sys, tempfile, zlib

root, check = sys.argv[1], sys.argv[2] == "1"
SCALE = 8  # the 128-unit grid of icon.html to the 1024-unit canvas of the layers
SOURCE = "docs/design/icon.html"

def die(message):
    print(f"build-icon: {message}", file=sys.stderr)
    sys.exit(1)

try:
    with open(os.path.join(root, SOURCE), encoding="utf-8") as handle:
        html = handle.read()
except OSError as error:
    die(f"can't read {SOURCE}: {error}")

def element(tag, ident):
    found = re.findall(rf'<{tag}\b[^>]*\bid="{ident}"[^>]*>', html)
    if len(found) != 1:
        die(f'{SOURCE} must have exactly one <{tag} id="{ident}">, not {len(found)}')
    return found[0]

def attribute(tag_text, name):
    found = re.search(rf'\b{name}="([^"]*)"', tag_text)
    if not found:
        die(f"{SOURCE}: {tag_text} has no {name}")
    return found.group(1)

def number(text):
    try:
        return float(text)
    except ValueError:
        die(f"{SOURCE}: {text!r} is not a number")

def color(text):
    if not re.fullmatch(r"#[0-9A-Fa-f]{6}", text):
        die(f"{SOURCE}: {text!r} is not a color of the form #RRGGBB")
    return text.upper()

def fmt(value):
    """A coordinate as the layers write it: an integer, or up to four decimals."""
    text = f"{value:.4f}".rstrip("0").rstrip(".")
    return "0" if text == "-0" else text

# --- The source -------------------------------------------------------------------------------

ground_tag = element("rect", "ground")
strokes_tag = element("g", "strokes")
dot_tag = element("use", "dot")
period_tag = element("circle", "period")
ground_color = color(attribute(ground_tag, "fill"))
radius = number(attribute(ground_tag, "rx")) * SCALE
ink = color(attribute(strokes_tag, "stroke"))
if attribute(strokes_tag, "stroke-linecap") != "square":
    die(f"{SOURCE}: #strokes must have square caps")
half = number(attribute(strokes_tag, "stroke-width")) / 2
period_color = color(attribute(dot_tag, "fill"))
if attribute(dot_tag, "href") != "#period":
    die(f"{SOURCE}: #dot must draw #period")
period = tuple(number(attribute(period_tag, name)) for name in ("cx", "cy", "r"))

NUM = r"(-?\d+(?:\.\d+)?)"

# The frame: four corners, each "Mx yHxVy" or "Mx yVyHx".
corners = []
corner_d = attribute(element("path", "corners"), "d")
for sub in re.findall(r"M[^M]+", corner_d):
    sub = sub.strip()
    h_first = re.fullmatch(rf"M{NUM} {NUM}H{NUM}V{NUM}", sub)
    v_first = re.fullmatch(rf"M{NUM} {NUM}V{NUM}H{NUM}", sub)
    if h_first:
        x0, y0, x1, y1 = map(float, h_first.groups())
        corner, h_end, v_end = (x1, y0), x0, y1
    elif v_first:
        x0, y0, y1, x1 = map(float, v_first.groups())
        corner, h_end, v_end = (x0, y1), x1, y0
    else:
        die(f"{SOURCE}: #corners piece {sub!r} is not of the form MxyHxVy or MxyVyHx")
    corners.append((corner, h_end, v_end))
if len(corners) != 4:
    die(f"{SOURCE}: #corners must have four corners, not {len(corners)}")

# The "n": a stem and an arch whose right leg comes down to the stem's foot.
n_d = attribute(element("path", "n"), "d")
shape = re.fullmatch(
    rf"M{NUM} {NUM}V{NUM} M{NUM} {NUM}A{NUM} {NUM} 0 0 1 {NUM} {NUM}V{NUM}", n_d.strip())
if not shape:
    die(f'{SOURCE}: #n must be "Mx y1Vy0 Mx yAr r 0 0 1 x2 yVy1", not {n_d!r}')
sx, s_foot, s_top, ax, ay, rx, ry, bx, by, leg_foot = map(float, shape.groups())
if not (ax == sx and by == ay and rx == ry and leg_foot == s_foot and bx - ax == 2 * rx):
    die(f"{SOURCE}: #n's arch must start on the stem, be a half circle and end at the stem's foot")
arch_cx = (ax + bx) / 2

# --- The layers, on the 1024-unit canvas ------------------------------------------------------

def corner_outline(corner, h_end, v_end):
    (cx, cy) = corner
    hx = 1 if h_end > cx else -1  # which way the horizontal arm runs from the corner
    vy = 1 if v_end > cy else -1
    outer = (cx - hx * half, cy - vy * half)
    points = [
        f"M{fmt(outer[0] * SCALE)} {fmt(outer[1] * SCALE)}",
        f"H{fmt((h_end + hx * half) * SCALE)}",
        f"V{fmt((cy + vy * half) * SCALE)}",
        f"H{fmt((cx + hx * half) * SCALE)}",
        f"V{fmt((v_end + vy * half) * SCALE)}",
        f"H{fmt(outer[0] * SCALE)}Z",
    ]
    return "".join(points)

frame_d = " ".join(corner_outline(*c) for c in corners)

outer_r, inner_r = rx + half, rx - half
left, right = sx - half, sx + half
top, foot = s_top - half, s_foot + half
# Where the stem's right edge meets the arch's outer edge, rounded on the grid.
meet = round(ay - math.sqrt(outer_r ** 2 - (right - arch_cx) ** 2), 4)
n_path = (
    f"M{fmt(left * SCALE)} {fmt(top * SCALE)}H{fmt(right * SCALE)}V{fmt(meet * SCALE)}"
    f"A{fmt(outer_r * SCALE)} {fmt(outer_r * SCALE)} 0 0 1 {fmt((arch_cx + outer_r) * SCALE)} {fmt(ay * SCALE)}"
    f"V{fmt(foot * SCALE)}H{fmt((arch_cx + inner_r) * SCALE)}V{fmt(ay * SCALE)}"
    f"A{fmt(inner_r * SCALE)} {fmt(inner_r * SCALE)} 0 0 0 {fmt((arch_cx - inner_r) * SCALE)} {fmt(ay * SCALE)}"
    f"V{fmt(foot * SCALE)}H{fmt(left * SCALE)}Z")

pcx, pcy, pr = (v * SCALE for v in period)
period_d = (f"M{fmt(pcx + pr)} {fmt(pcy)}A{fmt(pr)} {fmt(pr)} 0 1 1 {fmt(pcx - pr)} {fmt(pcy)}"
            f"A{fmt(pr)} {fmt(pr)} 0 1 1 {fmt(pcx + pr)} {fmt(pcy)}Z")

def layer(note, fill, d):
    return ('<?xml version="1.0" encoding="UTF-8"?>\n'
            f"<!-- {note} Written by scripts/build-icon.sh from docs/design/icon.html; edit the source and run the script, not this file. -->\n"
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">\n'
            f'<path fill="{fill}" d="{d}"/>\n'
            "</svg>\n")

n_note = (f"n d=\"{n_d.strip()}\"")
layers = {
    "frame.svg": layer("Photivra Nope Camera app icon, frame layer: the four corners of a landscape frame "
                       f"(#corners, {fmt(half * 2)}-unit square-cap strokes on the 128-unit grid) scaled by "
                       f"{SCALE} and outlined as filled paths.", ink, frame_d),
    "n.svg": layer(f"Photivra Nope Camera app icon, \"n\" layer: #n (stem and arch, {fmt(half * 2)}-unit "
                   f"square-cap stroke on the 128-unit grid: {n_d.strip()}) scaled by {SCALE} and outlined "
                   "as one filled path. No font.", ink, n_path),
    "period.svg": layer("Photivra Nope Camera app icon, period layer: #period (circle cx "
                        f"{fmt(period[0])} cy {fmt(period[1])} r {fmt(period[2])} on the 128-unit grid) scaled "
                        f"by {SCALE}. Its color in the app is set in icon.json.", period_color, period_d),
}

site_svg = ('<?xml version="1.0" encoding="UTF-8"?>\n'
            "<!-- The Photivra Nope Camera app icon, for the site: the frame, \"n\" and period of "
            "App/NopeApp/AppIcon.icon/Assets (frame.svg, n.svg, period.svg) on the icon's ground color "
            f"({ground_color.lower()}) with rounded corners. Written by scripts/build-icon.sh from "
            "docs/design/icon.html. A brand file of Shackelford Creative, LLC: not covered by the GNU "
            "General Public License; all rights reserved (TRADEMARKS.md). -->\n"
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
            f'<rect width="1024" height="1024" rx="{fmt(radius)}" fill="{ground_color.lower()}"/>'
            f'<path fill="{ink}" d="{frame_d}"/><path fill="{ink}" d="{n_path}"/>'
            f'<path fill="{period_color}" d="{period_d}"/></svg>\n')

# --- The raster images -------------------------------------------------------------------------

def rgb(hex_color):
    return tuple(int(hex_color[i:i + 2], 16) for i in (1, 3, 5))

rects = []  # (x0, y0, x1, y1) on the 1024-unit canvas: the frame's arms, the stem and the leg
for (cx, cy), h_end, v_end in corners:
    xs = sorted([cx, h_end]); ys = sorted([cy, v_end])
    rects.append(((xs[0] - half) * SCALE, (cy - half) * SCALE, (xs[1] + half) * SCALE, (cy + half) * SCALE))
    rects.append(((cx - half) * SCALE, (ys[0] - half) * SCALE, (cx + half) * SCALE, (ys[1] + half) * SCALE))
rects.append((left * SCALE, top * SCALE, right * SCALE, foot * SCALE))
rects.append(((arch_cx + inner_r) * SCALE, ay * SCALE, (arch_cx + outer_r) * SCALE, foot * SCALE))
ring = (arch_cx * SCALE, ay * SCALE, (inner_r * SCALE) ** 2, (outer_r * SCALE) ** 2)

GROUND, INK, DOT, CLEAR = 0, 1, 2, 3

def paint(x, y, rounded):
    """What is drawn at a point of the 1024-unit canvas."""
    if rounded:
        nx = min(max(x, radius), 1024 - radius); ny = min(max(y, radius), 1024 - radius)
        if (x - nx) ** 2 + (y - ny) ** 2 > radius ** 2:
            return CLEAR
    if (x - pcx) ** 2 + (y - pcy) ** 2 <= pr ** 2:
        return DOT
    for x0, y0, x1, y1 in rects:
        if x0 <= x <= x1 and y0 <= y <= y1:
            return INK
    if y <= ring[1]:
        d = (x - ring[0]) ** 2 + (y - ring[1]) ** 2
        if ring[2] <= d <= ring[3]:
            return INK
    return GROUND

def render(size, rounded):
    colors = {GROUND: rgb(ground_color), INK: rgb(ink), DOT: rgb(period_color)}
    unit = 1024 / size
    fine = 16
    rows = []
    for j in range(size):
        row = bytearray()
        for i in range(size):
            probes = {paint((i + a) * unit, (j + b) * unit, rounded)
                      for a, b in ((0, 0), (1, 0), (0, 1), (1, 1), (0.5, 0.5))}
            if len(probes) == 1:
                counts = {probes.pop(): fine * fine}
            else:
                counts = {}
                for b in range(fine):
                    for a in range(fine):
                        what = paint((i + (a + 0.5) / fine) * unit, (j + (b + 0.5) / fine) * unit, rounded)
                        counts[what] = counts.get(what, 0) + 1
            opaque = sum(n for what, n in counts.items() if what != CLEAR)
            if opaque == 0:
                pixel = (0, 0, 0)
            else:
                pixel = tuple((2 * sum(colors[w][c] * n for w, n in counts.items() if w != CLEAR) + opaque)
                              // (2 * opaque) for c in range(3))
            row += bytes(pixel)
            if rounded:
                row.append((2 * 255 * opaque + fine * fine) // (2 * fine * fine))
        rows.append(bytes(row))
    return rows

def png(size, rows, alpha):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    header = struct.pack(">IIBBBBB", size, size, 8, 6 if alpha else 2, 0, 0, 0)
    raw = b"".join(b"\x00" + row for row in rows)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")

def ico(size, image):
    # The ICONDIR header, one ICONDIRENTRY, then the PNG.
    return (struct.pack("<HHH", 0, 1, 1) + struct.pack("<BBBBHHII", size, size, 0, 0, 1, 32, len(image), 22)
            + image)

touch = png(180, render(180, rounded=False), alpha=False)
favicon = ico(32, png(32, render(32, rounded=True), alpha=True))

outputs = {}
for folder in ("App/NopeApp/AppIcon.icon/Assets", "App/NopeWatch/AppIcon.icon/Assets"):
    for name, text in layers.items():
        outputs[f"{folder}/{name}"] = text.encode()
outputs["site/assets/icon.svg"] = site_svg.encode()
outputs["site/assets/apple-touch-icon.png"] = touch
outputs["site/assets/favicon.ico"] = favicon

# --- Writing or checking -----------------------------------------------------------------------

def png_content(data):
    """A PNG's header and decoded pixels, or None when it isn't a PNG this script can read."""
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        return None
    position, header, idat = 8, None, b""
    while position + 8 <= len(data):
        length, kind = struct.unpack(">I4s", data[position:position + 8])
        body = data[position + 8:position + 8 + length]
        if kind == b"IHDR":
            header = body
        elif kind == b"IDAT":
            idat += body
        position += 12 + length
    try:
        return header, zlib.decompress(idat)
    except zlib.error:
        return None

def content(path, data):
    if path.endswith(".png"):
        return png_content(data)
    if path.endswith(".ico"):
        if len(data) < 22:
            return None
        return data[:14], data[18:22], png_content(data[22:])
    return data

if not check:
    for path, data in outputs.items():
        target = os.path.join(root, path)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "wb") as handle:
            handle.write(data)
    print(f"build-icon: wrote {len(outputs)} files from {SOURCE}")
    sys.exit(0)

stale = []
for path, data in outputs.items():
    try:
        with open(os.path.join(root, path), "rb") as handle:
            committed = handle.read()
    except OSError:
        stale.append(f"{path} is missing")
        continue
    if content(path, committed) != content(path, data):
        stale.append(f"{path} is not what {SOURCE} builds")
for line in stale:
    print(f"build-icon: {line}", file=sys.stderr)
if stale:
    print("build-icon: run scripts/build-icon.sh and commit what it writes", file=sys.stderr)
    sys.exit(1)
print(f"build-icon: the {len(outputs)} files are what {SOURCE} builds")
PY
