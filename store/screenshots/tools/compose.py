#!/usr/bin/env python3
"""Composes the App Store screenshots of Photivra Nope Camera from Simulator captures (#286).

The layout is docs/design/marketing-1.1.md, section 5.1: a black ground; the caption in Inter
Semi Bold, white; an optional second line in Inter Regular at 70% white; on the first image the
wordmark lockup above the caption; and the captured screen, unedited, scaled in proportion, with
the device's own corner mask and a thin outline, no device frame. The screen fills the height
between the caption band and a bottom margin.

    python3 store/screenshots/tools/compose.py --set iphone-large --raw RAW_DIR --out OUT_DIR

RAW_DIR holds one PNG per image, named <id>.png (for example camera.png), taken with
`xcrun simctl io <device> screenshot --mask=alpha`, so the screen's corners are transparent.
The output is numbered in caption order, NN-<id>.png, RGB with no transparency, ready for
store/screenshots/<locale>/<placement group>/. A capture named <id>@<variant>.png is composed
with the same caption into OUT_DIR/alternates/. The captions are
store/screenshots/captions/<locale>.json; the fonts and the wordmark are the site's
(site/assets/fonts/, SIL Open Font License in OFL.txt beside them; site/assets/wordmark.svg).

The 1.1.0 screenshots were composed by an earlier copy of this script that was not kept. The
layout values in SETS were measured on those shipped files (store/screenshots/en-US/, 1.1.0): with
them, each caption line and the screen's box land within 7 px of the shipped pictures. Needs
Pillow, with FreeType that reads WOFF2.
"""
import argparse
import json
import pathlib
import re
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[3]

# Each set's canvas (Apple's "Screenshot specifications": iPhone 6.9-inch 1320 x 2868, iPad
# 13-inch 2064 x 2752) and its layout. `band` is the caption band's base size as a share of the
# width (docs/design/marketing-1.1.md, 5.1: 4.2% for iPhone; 3% for iPad as shipped in 1.1.0).
# The pixel values were measured on the shipped 1.1.0 files: `top`, the caption band's top; `gap`,
# from the band's last line to the screen (`first_gap` under the wordmark lockup); `bottom`, the
# margin under the screen; `wordmark_top` and `wordmark_after`, the lockup's extra space above and
# below. `outline` is the screen's outline in pixels; `caption_em_limit` limits a caption to 13.5
# em and a second line to 20 em (iPhone only).
SETS = {
    "iphone-large": dict(size=(1320, 2868), band=0.042, top=135, gap=85, first_gap=89, bottom=60,
                         wordmark_top=12, wordmark_after=11, outline=3, caption_em_limit=True, family="iphone"),
    "ipad-13": dict(size=(2064, 2752), band=0.03, top=133, gap=100, first_gap=100, bottom=76,
                    wordmark_top=9, wordmark_after=3, outline=4, caption_em_limit=False, family="ipad"),
    # iPhone Duo (#289; Apple's sizes: outer display 1398 x 2034, inner 2007 x 2853). Both displays
    # are close to the iPad's shape, so they use the iPad layout, its pixel values scaled by the
    # width ratio (the maintainer's decision of 2026-12-21). The store holds both displays in one
    # group of at most 10 pictures, so the captions' "duo" set is five: the outer display's come
    # first, and the inner display's are numbered on from them (`follows`).
    "duo-outer": dict(size=(1398, 2034), band=0.03, top=90, gap=68, first_gap=68, bottom=51,
                      wordmark_top=6, wordmark_after=2, outline=3, caption_em_limit=False, family="duo"),
    "duo-inner": dict(size=(2007, 2853), band=0.03, top=129, gap=97, first_gap=97, bottom=74,
                      wordmark_top=9, wordmark_after=3, outline=4, caption_em_limit=False, family="duo",
                      follows="duo-outer"),
}

WHITE = (255, 255, 255)
SECOND_LINE = (179, 179, 179)  # 70% white on black (marketing-1.1.md, 5.1)
FULL_NAME = (0xAE, 0xAE, 0xB2)  # the site's `muted` token
OUTLINE = (0x3A, 0x3A, 0x3C)  # the site's `rule` token
# Inter's vertical metrics (hhea), in em: a CSS line box places its baseline from these.
ASCENDER, DESCENDER = 0.96875, 0.2412
# The wordmark's ink starts at Inter's x-height, 0.5527 em above the baseline.
X_HEIGHT = 0.5527
# Space between the caption and its second line, in second-line ems, as shipped in 1.1.0.
SECOND_LINE_GAP = 0.42
# A pixel of the capture's alpha mask above this counts as screen, below it as the corner.
MASK_THRESHOLD = 8
SUPERSAMPLING = 4


def baseline(top, font_size, line_height):
    """The baseline of a CSS line box `line_height` em tall whose top is at `top` (pixels)."""
    return top + ((line_height - (ASCENDER + DESCENDER)) / 2 + ASCENDER) * font_size


def wrap(measure, text, width):
    """Splits `text` into lines no wider than `width` pixels, as `measure(line)` measures them.

    One line if it fits. Otherwise greedy by words, and two lines are balanced so the longer of
    the two is as short as it can be ("Unprocessed / RAW. One frame."), as in 1.1.0. A single
    word wider than `width` gets a line of its own.
    """
    if measure(text) <= width:
        return [text]
    words = text.split()
    lines, line = [], ""
    for word in words:
        trial = f"{line} {word}".strip()
        if line and measure(trial) > width:
            lines.append(line)
            line = word
        else:
            line = trial
    lines.append(line)
    if len(lines) != 2:
        return lines
    split = min(range(1, len(words)),
                key=lambda k: max(measure(" ".join(words[:k])), measure(" ".join(words[k:]))))
    return [" ".join(words[:split]), " ".join(words[split:])]


def path_polygons(d, scale, offset_x, offset_y, steps=12):
    """The subpaths of an SVG path that uses only M, L, H, V, Q and Z, as lists of points,
    scaled by `scale` and moved by the offsets. Quadratic curves are cut into `steps` lines."""
    tokens = re.findall(r"[MLHVQZ]|-?\d*\.?\d+", d)
    polygons, current, x, y, index, command = [], [], 0.0, 0.0, 0, None

    def number():
        nonlocal index
        index += 1
        return float(tokens[index - 1])

    while index < len(tokens):
        if tokens[index] in "MLHVQZ":
            command = tokens[index]
            index += 1
        if command == "M":
            if current:
                polygons.append(current)
            x, y = number(), number()
            current = [(x, y)]
            command = "L"
        elif command == "L":
            x, y = number(), number()
            current.append((x, y))
        elif command == "H":
            x = number()
            current.append((x, y))
        elif command == "V":
            y = number()
            current.append((x, y))
        elif command == "Q":
            control_x, control_y, end_x, end_y = number(), number(), number(), number()
            for step in range(1, steps + 1):
                t = step / steps
                current.append(((1 - t) ** 2 * x + 2 * (1 - t) * t * control_x + t * t * end_x,
                                (1 - t) ** 2 * y + 2 * (1 - t) * t * control_y + t * t * end_y))
            x, y = end_x, end_y
        else:  # Z
            polygons.append(current)
            current = []
    if current:
        polygons.append(current)
    return [[(offset_x + px * scale, offset_y + py * scale) for px, py in polygon] for polygon in polygons]


def fill_nonzero(polygons, width, height):
    """A mask of `polygons` filled by the nonzero winding rule, as SVG fills: the wordmark's
    outlines come from a variable font, whose contours overlap and cross themselves."""
    edges = []
    for polygon in polygons:
        for (x0, y0), (x1, y1) in zip(polygon, polygon[1:] + polygon[:1]):
            if y0 != y1:
                edges.append((x0, y0, x1, y1, 1 if y1 > y0 else -1))
    mask = Image.new("L", (width, height), 0)
    pen = ImageDraw.Draw(mask)
    for row in range(height):
        centre = row + 0.5
        crossings = sorted((x0 + (centre - y0) * (x1 - x0) / (y1 - y0), direction)
                           for x0, y0, x1, y1, direction in edges if min(y0, y1) <= centre < max(y0, y1))
        winding, start = 0, 0.0
        for crossing, direction in crossings:
            if winding == 0:
                start = crossing
            winding += direction
            if winding == 0:
                pen.line([(round(start), row), (round(crossing) - 1, row)], fill=255)
    return mask


def draw_wordmark(canvas, svg_text, centre_x, ink_top, em_px):
    """Draws the wordmark (Inter Bold outlines, 2048 units an em) at `em_px` pixels an em,
    centred on `centre_x`, its ink starting at `ink_top`."""
    view_box = [float(v) for v in re.search(r'viewBox="([^"]+)"', svg_text).group(1).split()]
    scale = em_px / 2048.0
    width = view_box[2] * scale
    mask_width = int(width * SUPERSAMPLING) + 8
    mask_height = int(view_box[3] * scale * SUPERSAMPLING) + 8
    for fill, d in re.findall(r'<path fill="(#[0-9A-Fa-f]{6})" d="([^"]+)"', svg_text):
        mask = fill_nonzero(path_polygons(d, scale * SUPERSAMPLING, 4, 4), mask_width, mask_height)
        mask = mask.resize((mask_width // SUPERSAMPLING, mask_height // SUPERSAMPLING), Image.LANCZOS)
        color = Image.new("RGB", mask.size, tuple(int(fill[k:k + 2], 16) for k in (1, 3, 5)))
        canvas.paste(color, (round(centre_x - width / 2) - 1, round(ink_top) - 1), mask)


def compose(entry, layout, capture, fonts, wordmark_svg):
    """One screenshot: `entry` is a caption from the captions file, `layout` one of SETS,
    `capture` the Simulator capture (RGBA). Exits if the screen would cover the caption."""
    width, height = layout["size"]
    band = layout["band"] * width
    canvas = Image.new("RGB", (width, height), (0, 0, 0))
    draw = ImageDraw.Draw(canvas)
    semibold = lambda px: ImageFont.truetype(str(fonts / "inter-600-700.woff2"), round(px))
    regular = lambda px: ImageFont.truetype(str(fonts / "inter-400.woff2"), round(px))
    top = layout["top"]
    padding = 1.2 * band
    centre_x = width / 2
    if entry.get("wordmark"):
        top += layout["wordmark_top"]
        wordmark_em = 3.1 * band
        draw_wordmark(canvas, wordmark_svg, centre_x, baseline(top, wordmark_em, 1.0) - X_HEIGHT * wordmark_em, wordmark_em)
        top += wordmark_em
        name_px = 0.85 * band
        top += 0.3 * name_px
        draw.text((centre_x, baseline(top, name_px, 1.5)), "Photivra Nope Camera", font=semibold(name_px),
                  fill=FULL_NAME, anchor="ms")
        top += 1.5 * name_px + 0.9 * band + layout["wordmark_after"]
    caption_px = 1.65 * band
    caption_font = semibold(caption_px)
    caption_width = width - 2 * padding
    if layout["caption_em_limit"]:
        caption_width = min(caption_width, 13.5 * caption_px)
    for line in wrap(lambda text: draw.textlength(text, font=caption_font), entry["caption"], caption_width):
        draw.text((centre_x, baseline(top, caption_px, 1.14)), line, font=caption_font, fill=WHITE, anchor="ms")
        top += 1.14 * caption_px
    if entry.get("second"):
        second_px = 0.95 * band
        second_font = regular(second_px)
        second_width = width - 2 * padding
        if layout["caption_em_limit"]:
            second_width = min(second_width, 20 * second_px)
        top += SECOND_LINE_GAP * second_px
        for line in wrap(lambda text: draw.textlength(text, font=second_font), entry["second"], second_width):
            draw.text((centre_x, baseline(top, second_px, 1.25)), line, font=second_font, fill=SECOND_LINE, anchor="ms")
            top += 1.25 * second_px

    screen_top = round(top + layout["first_gap" if entry.get("wordmark") else "gap"])
    screen_height = height - layout["bottom"] - screen_top
    screen_width = round(capture.width * screen_height / capture.height)
    if screen_height <= 0 or screen_width > width:
        sys.exit(f"{entry['id']}: the capture doesn't fit under the caption")
    shot = capture.resize((screen_width, screen_height), Image.LANCZOS)
    x = (width - screen_width) // 2
    screen = shot.getchannel("A").point(lambda v: 255 if v > MASK_THRESHOLD else 0)
    outline = layout["outline"]
    padded = Image.new("L", (screen_width + 2 * outline, screen_height + 2 * outline), 0)
    padded.paste(screen, (outline, outline))
    ring = padded.filter(ImageFilter.MaxFilter(2 * outline + 1))
    canvas.paste(Image.new("RGB", ring.size, OUTLINE), (x - outline, screen_top - outline), ring)
    canvas.paste(Image.new("RGB", (screen_width, screen_height), (0, 0, 0)), (x, screen_top), screen)
    canvas.paste(shot.convert("RGB"), (x, screen_top), shot.getchannel("A"))
    return canvas


def compose_set(captions, set_name, raw, out, fonts, wordmark_svg):
    """Composes every image of `captions` that belongs to `set_name`'s family and has a
    capture in `raw`, numbered in caption order, into `out`. A set that `follows` another is
    numbered on from that set's last picture. Returns the paths written."""
    layout = SETS[set_name]
    out.mkdir(parents=True, exist_ok=True)
    written = []
    number = sum(layout["family"] in entry["sets"] for entry in captions["images"]) if "follows" in layout else 0
    for entry in captions["images"]:
        if layout["family"] not in entry["sets"]:
            continue
        if not (raw / f"{entry['id']}.png").exists():
            print(f"skip {entry['id']}: no capture")
            continue
        number += 1
        stem = f"{number:02d}-{entry['id']}"
        captures = [(out / f"{stem}.png", raw / f"{entry['id']}.png")]
        for alternate in sorted(raw.glob(f"{entry['id']}@*.png")):
            (out / "alternates").mkdir(exist_ok=True)
            captures.append((out / "alternates" / f"{stem}-{alternate.stem.split('@', 1)[1]}.png", alternate))
        for target, source in captures:
            with Image.open(source) as capture:
                image = compose(entry, layout, capture.convert("RGBA"), fonts, wordmark_svg)
            image.save(target)
            written.append(target)
            print(target)
    return written


def main(argv=None):
    parser = argparse.ArgumentParser(description="Compose the App Store screenshots from Simulator captures.")
    parser.add_argument("--set", required=True, choices=sorted(SETS))
    parser.add_argument("--raw", required=True, help="folder of <id>.png Simulator captures")
    parser.add_argument("--out", required=True, help="folder to write NN-<id>.png into")
    parser.add_argument("--captions", default=str(ROOT / "store/screenshots/captions/en-US.json"))
    parser.add_argument("--fonts", default=str(ROOT / "site/assets/fonts"))
    parser.add_argument("--wordmark", default=str(ROOT / "site/assets/wordmark.svg"))
    args = parser.parse_args(argv)
    captions = json.loads(pathlib.Path(args.captions).read_text(encoding="utf-8"))
    compose_set(captions, args.set, pathlib.Path(args.raw), pathlib.Path(args.out), pathlib.Path(args.fonts),
                pathlib.Path(args.wordmark).read_text(encoding="utf-8"))


if __name__ == "__main__":
    main()
