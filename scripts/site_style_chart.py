"""The identity chart that nope.photivra.com offers for making picture styles (issue #362, plan
docs/plans/1.2.0-picture-styles.md, 4.8, decision PS15). scripts/build-site.py writes it into the
site; the app bundles no chart (decision PS11).

The chart holds every color of an identity table once: SIZE steps of red, green and blue, one
pixel each, red changing fastest, then green, then blue, the order of a .cube file's entries (Cube
LUT Specification 1.0, 7.2). SIZE is 64 because 64 x 64 x 64 colors fill a square picture of
512 x 512 pixels exactly. It is a Hald image of level 8. The numbers are sRGB values, the color
space the app applies a style's table in (decision PS25). Samples have 16 bits, so a step is
within 1/131070 of its exact value; 8 bits would round it by up to 1/510.

The PNG is written here, with the standard library, so that the file holds nothing but its size,
its color space and its pixels (PNG Specification, third edition, 5.6 and 11.3.2.5).
"""
import struct
import zlib

SIZE = 64
SIDE = 512
NAME = "picture-style-identity-chart.png"
SAMPLE_MAX = 65535


def level(step):
    """The 16-bit sample of a step, 0 to SIZE - 1."""
    return round(step * SAMPLE_MAX / (SIZE - 1))


def pixels():
    """The chart's samples, row by row: red, green and blue of each pixel, big-endian."""
    levels = [struct.pack(">H", level(step)) for step in range(SIZE)]
    return b"".join(levels[red] + levels[green] + levels[blue]
                    for blue in range(SIZE) for green in range(SIZE) for red in range(SIZE))


def chunk(kind, data):
    """A PNG chunk: its length, type, data and checksum."""
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def png():
    """The chart as a PNG file's bytes: 16 bits a sample, RGB, marked sRGB."""
    data, stride = pixels(), SIDE * 3 * 2
    rows = b"".join(b"\0" + data[start:start + stride] for start in range(0, len(data), stride))
    header = struct.pack(">IIBBBBB", SIDE, SIDE, 16, 2, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"sRGB", b"\0")
            + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
