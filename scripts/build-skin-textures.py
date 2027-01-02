#!/usr/bin/env python3
"""Draws the textures of Camera Body Look (issue #449), or checks the committed ones.

Usage: build-skin-textures.py [--check] [--folder <asset catalog>]

Three pictures in App/NopeUIResources/Skins.xcassets, each only light and shade: white pixels
lighten what is under them, black ones darken it, and their alpha says by how much. The app draws
them at a few percent over a theme's color (App/NopeUI/Configs/SkinConfig.swift).

  SkinBrushed  brushed metal: 1536 x 384 pixels, 512 x 128 points
  SkinLeather  pebbled leather: 768 x 768 pixels, 256 x 256 points
  SkinSpun     metal brushed in circles, for the shutter: 240 x 240 pixels, 80 x 80 points

The first two repeat without a seam. Everything is drawn from fixed seeds, in whole numbers,
or with arithmetic and square roots only, so every run on every computer gives the same pixels. --check draws them again and
compares the pixels, not the files, because compressed bytes may differ between versions of zlib.
Uses the standard library only and makes no network request. Run with python3 -I.
"""
import itertools
import json
import math
import os
import random
import struct
import sys
import zlib

CATALOG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "App", "NopeUIResources", "Skins.xcassets")
SCALE = 3
# Amounts are kept in steps of 8 of 255: finer ones can't be seen at a few percent, and the files
# are much smaller.
STEP = 8
# The amount is cut off at this many standard deviations, which becomes full strength.
LIMIT = 2.5
# Metal is cut off earlier: a letter on it is read against its brightest and darkest lines too.
METAL_LIMIT = 1.5


def noise(seed, width, height):
    """Rows of random whole numbers around zero: the sum of four bytes each, near a bell curve."""
    data = random.Random(seed).randbytes(width * height * 4)
    sums = [a + b + c + d - 510 for a, b, c, d in zip(data[0::4], data[1::4], data[2::4], data[3::4])]
    return [sums[start:start + width] for start in range(0, width * height, width)]


def kernel(sigma):
    """A bell curve's weights as whole numbers, from the middle outward."""
    radius = math.ceil(3.5 * sigma)
    return [round(4096 * math.exp(-(offset * offset) / (2 * sigma * sigma))) for offset in range(radius + 1)]


def smooth(row, weights):
    """A row weighted with its neighbors; the row's ends meet."""
    total = [value * weights[0] for value in row]
    size = len(row)
    for offset in range(1, len(weights)):
        weight = weights[offset]
        after, before = row[offset % size:] + row[:offset % size], row[-offset % size:] + row[:-offset % size]
        total = [sum_ + weight * (a + b) for sum_, a, b in zip(total, after, before)]
    return total


def turned(rows):
    """Rows as columns."""
    return [list(column) for column in zip(*rows)]


def smoothed(rows, sigma):
    """Both ways, by the same bell curve, divided by its weight."""
    weights = kernel(sigma)
    whole = (weights[0] + 2 * sum(weights[1:])) ** 2
    both = turned([smooth(column, weights) for column in turned([smooth(row, weights) for row in rows])])
    return [[value * 65536 // whole for value in row] for row in both]


def streak(row, length):
    """A row smeared along itself: three moving sums, near a bell curve; the row's ends meet."""
    for _ in range(3):
        sums = list(itertools.accumulate(row[-length:] + row, initial=0))
        row = [after - before for after, before in zip(sums[length + 1:], sums[1:])]
    return row


def deviation(values):
    """The standard deviation, from whole numbers."""
    count = len(values)
    mean = sum(values) / count
    return math.sqrt(sum((value - mean) ** 2 for value in values) / count)


def amounts(rows, limit=LIMIT):
    """Each value as an amount from -248 to 248: shade below zero, light above it."""
    flat = [value for row in rows for value in row]
    unit = deviation(flat) * limit
    return in_steps([[value / unit for value in row] for row in rows])


def in_steps(rows):
    """Each value as an amount, where one is full light and minus one full shade."""
    top = 255 // STEP
    return [[max(-top, min(top, math.floor(value * top + 0.5))) * STEP for value in row] for row in rows]


def shorter(offset, size):
    """The shorter way from one place to another on a surface whose ends meet."""
    return (offset + size / 2) % size - size / 2


def pebble_middles(seed, size, cells):
    """One place in each square of a grid, moved twice toward the middle of what is nearest to it.

    The moves make the pebbles about the same size, without lining them up.
    """
    draw = random.Random(seed)
    step = size / cells
    middles = [((column + draw.random()) * step, (row + draw.random()) * step) for row in range(cells) for column in range(cells)]
    for _ in range(2):
        middles = evened(middles, size, cells)
    return middles


def evened(middles, size, cells):
    """Each place moved to the middle of the surface that is nearest to it."""
    sums = [[0.0, 0.0, 0] for _ in middles]
    for y in range(0, size, 3):
        for x in range(0, size, 3):
            ways = []
            for index in squares_around(y * cells // size, x * cells // size, cells):
                right, down = shorter(x - middles[index][0], size), shorter(y - middles[index][1], size)
                ways.append((right * right + down * down, index, right, down))
            _, index, right, down = min(ways)
            sums[index][0] += right
            sums[index][1] += down
            sums[index][2] += 1
    return [((x + right / max(count, 1)) % size, (y + down / max(count, 1)) % size)
            for (x, y), (right, down, count) in zip(middles, sums)]


def squares_around(row, column, cells):
    """The numbers of a square of a grid and of the two rows of squares around it; the grid's ends meet."""
    return [(row + down) % cells * cells + (column + right) % cells for down in range(-2, 3) for right in range(-2, 3)]


def pebble_borders(middles, size, cells):
    """For each pebble, its neighbors: their number, the direction to them, and half the way there."""
    found = []
    for index, (x, y) in enumerate(middles):
        around = []
        for other in squares_around(index // cells, index % cells, cells):
            if other != index:
                right, down = shorter(middles[other][0] - x, size), shorter(middles[other][1] - y, size)
                way = math.sqrt(right * right + down * down)
                around.append((other, right / way, down / way, way / 2))
        found.append(around)
    return found


def crease_distance(x, y, start, middles, borders, size):
    """The pebble a place lies on, and how far it is from the crease around it, in pixels.

    Near a corner all of its creases count, so the corners are round. Uses only arithmetic and
    square roots, which every computer rounds alike.
    """
    pebble = start
    while True:
        right, down = shorter(x - middles[pebble][0], size), shorter(y - middles[pebble][1], size)
        total, least, beyond = 0.0, 0.0, None
        for other, across, along, half in borders[pebble]:
            distance = half - right * across - down * along
            if distance < least:
                least, beyond = distance, other
            square = distance * distance if distance > 0.3 else 0.09
            total += 1 / (square * square)
        if beyond is None:
            return pebble, 1 / math.sqrt(math.sqrt(total))
        pebble = beyond


def leather(size=768, cells=28):
    """Rounded pebbles packed together, with creases between them, lit from above and a little from the left."""
    step = size / cells
    middles = pebble_middles(5, size, cells)
    borders = pebble_borders(middles, size, cells)
    draw = random.Random(6)
    heights = [0.75 + 0.5 * draw.random() for _ in middles]
    # Two slow waves bend the creases.
    bends = []
    for seed in (7, 8):
        rows = smoothed(noise(seed, size, size), 0.4 * step)
        unit = deviation([value for row in rows for value in row]) / (0.13 * step)
        bends.append([[value / unit for value in row] for row in rows])
    domes, creases, pebble = [], [], 0
    for y, (rights, downs) in enumerate(zip(*bends)):
        dome, crease = [], []
        for x, (right, down) in enumerate(zip(rights, downs)):
            pebble, distance = crease_distance(x + right, y + down, pebble, middles, borders, size)
            share = distance / step
            rise = min(1.0, share / 0.45)
            dome.append(int(65536 * heights[pebble] * math.sqrt(rise * (2 - rise))))
            near = (share / 0.085) ** 2
            crease.append(1 / (1 + near * near))
        domes.append(dome)
        creases.append(crease)
    domes = smoothed(domes, 1.2)
    lit = []
    for index, row in enumerate(domes):
        above, below = domes[index - 1], domes[(index + 1) % size]
        before, after = row[-1:] + row[:-1], row[1:] + row[:1]
        lit.append([(down - up) + 0.45 * (right - left) for up, down, left, right in zip(above, below, before, after)])
    unit = deviation([value for row in lit for value in row])
    # A pebble's top is a little lighter than the theme's color. A crease is darker, and less so on
    # the side the light falls on, which keeps it from looking like a drawn line on a light color.
    shares = [[(0.18 + 0.5 * value / unit) * (1 - crease) + (0.3 * value / unit - 0.65) * crease
               for value, crease in zip(row, other)] for row, other in zip(lit, creases)]
    return in_steps(shares)


def brushed():
    """Lines along the width, of three lengths."""
    width, height = 1536, 384
    edge = kernel(0.55)
    total = [[0.0] * width for _ in range(height)]
    for seed, share, length in ((11, 0.5, 36), (12, 0.6, 140), (13, 0.5, 520)):
        rows = [streak(row, length) for row in noise(seed, width, height)]
        rows = turned([smooth(column, edge) for column in turned(rows)])
        unit = deviation([value for row in rows for value in row])
        total = [[sum_ + share * value / unit for sum_, value in zip(one, other)] for one, other in zip(total, rows)]
    return amounts(total, METAL_LIMIT)


def spun():
    """Rings around the middle. The corners are drawn too; the app shows a circle."""
    size, steps = 240, 1.2
    ring = smooth(noise(21, 400, 1)[0], kernel(0.6))
    middle = (size - 1) / 2
    rows = []
    for y in range(size):
        row = []
        for x in range(size):
            place = math.sqrt((x - middle) ** 2 + (y - middle) ** 2) * steps
            whole = int(place)
            row.append(ring[whole] + (ring[whole + 1] - ring[whole]) * (place - whole))
        rows.append(row)
    return amounts(rows, METAL_LIMIT)


TEXTURES = {"SkinBrushed": brushed, "SkinLeather": leather, "SkinSpun": spun}


def chunk(name, data):
    """One part of a PNG file."""
    return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))


def png(rows):
    """Amounts as a PNG of gray and alpha: white or black, and how much."""
    lines = bytearray()
    for row in rows:
        lines.append(0)
        for amount in row:
            lines += bytes((255 if amount > 0 else 0, abs(amount)))
    header = struct.pack(">IIBBBBB", len(rows[0]), len(rows), 8, 4, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(bytes(lines), 9)) + chunk(b"IEND", b"")


def read(data):
    """The amounts of a PNG that png(_:) wrote.

    Raises ValueError for any other file.
    """
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG")
    parts, place = {}, 8
    while place < len(data):
        length = struct.unpack(">I", data[place:place + 4])[0]
        name = data[place + 4:place + 8]
        if name in parts:
            raise ValueError("more than one part of a kind")
        parts[name] = data[place + 8:place + 8 + length]
        place += 12 + length
    if set(parts) != {b"IHDR", b"IDAT", b"IEND"}:
        raise ValueError("holds more than a picture")
    width, height, *form = struct.unpack(">IIBBBBB", parts[b"IHDR"])
    lines = zlib.decompress(parts[b"IDAT"])
    size = 1 + 2 * width
    if form != [8, 4, 0, 0, 0] or len(lines) != size * height or any(lines[0::size]):
        raise ValueError("not written by this script")
    rows = []
    for start in range(1, len(lines), size):
        line = lines[start:start + 2 * width]
        rows.append([alpha if gray else -alpha for gray, alpha in zip(line[0::2], line[1::2])])
    return rows


def contents(name):
    """An image set's description: one picture, at three pixels a point."""
    images = [{"filename": f"{name}.png", "idiom": "universal", "scale": "3x"}]
    return json.dumps({"images": images, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n"


def write(folder):
    """Writes the asset catalog."""
    os.makedirs(folder, exist_ok=True)
    with open(os.path.join(folder, "Contents.json"), "w", encoding="utf-8") as file:
        file.write(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
    for name, draw in TEXTURES.items():
        place = os.path.join(folder, f"{name}.imageset")
        os.makedirs(place, exist_ok=True)
        with open(os.path.join(place, "Contents.json"), "w", encoding="utf-8") as file:
            file.write(contents(name))
        with open(os.path.join(place, f"{name}.png"), "wb") as file:
            file.write(png(draw()))


def problems(folder):
    """What differs between the committed textures and what this script draws."""
    found = []
    for name, draw in TEXTURES.items():
        path = os.path.join(folder, f"{name}.imageset", f"{name}.png")
        try:
            with open(path, "rb") as file:
                committed = read(file.read())
        except (OSError, ValueError, struct.error, zlib.error) as error:
            found.append(f"{name}.png can't be read: {error}")
            continue
        if committed != draw():
            found.append(f"{name}.png is not what scripts/build-skin-textures.py draws")
    return found


def main(arguments):
    """Runs the script; returns its exit code."""
    folder = CATALOG
    if "--folder" in arguments:
        folder = arguments[arguments.index("--folder") + 1]
    if "--check" not in arguments:
        write(folder)
        return 0
    found = problems(folder)
    for problem in found:
        print(f"error: {problem}", file=sys.stderr)
    if not found:
        print("The skin textures are what scripts/build-skin-textures.py draws.")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
