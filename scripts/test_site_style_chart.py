#!/usr/bin/env python3
"""Unit tests of the picture styles' identity chart, scripts/site_style_chart.py (issue #362). Run by
scripts/test-check-site.sh. Standard library only."""
import importlib.util
import pathlib
import struct
import unittest
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("site_style_chart", ROOT / "scripts" / "site_style_chart.py")
chart = importlib.util.module_from_spec(spec)
spec.loader.exec_module(chart)


def chunks(data):
    """(type, data) of each chunk of a PNG file, each checksum checked."""
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    found, at = [], 8
    while at < len(data):
        length, kind = struct.unpack(">I4s", data[at:at + 8])
        body = data[at + 8:at + 8 + length]
        assert struct.unpack(">I", data[at + 8 + length:at + 12 + length])[0] == zlib.crc32(kind + body)
        found.append((kind, body))
        at += 12 + length
    return found


class Chart(unittest.TestCase):
    def setUp(self):
        self.chunks = chunks(chart.png())

    def test_the_file_holds_only_its_size_its_color_space_and_its_pixels(self):
        self.assertEqual([kind for kind, _ in self.chunks], [b"IHDR", b"sRGB", b"IDAT", b"IEND"])
        self.assertEqual(struct.unpack(">IIBBBBB", self.chunks[0][1]), (512, 512, 16, 2, 0, 0, 0))

    def test_every_pixel_is_its_own_place_in_an_identity_table(self):
        rows = zlib.decompress(self.chunks[2][1])
        stride = 512 * 6 + 1
        self.assertEqual(len(rows), 512 * stride)
        self.assertEqual({rows[y * stride] for y in range(512)}, {0})
        samples = b"".join(rows[y * stride + 1:(y + 1) * stride] for y in range(512))
        for index, color in enumerate(struct.iter_unpack(">HHH", samples)):
            steps = (index % 64, index // 64 % 64, index // 4096)
            for sample, step in zip(color, steps):
                self.assertLessEqual(abs(sample / 65535 - step / 63), 1 / 131070 + 1e-12)
        self.assertEqual(index, 64 ** 3 - 1)


if __name__ == "__main__":
    unittest.main()
