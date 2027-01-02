#!/usr/bin/env python3
"""Unit tests of the textures of Camera Body Look, scripts/build-skin-textures.py (issue #449).
Standard library only."""
import contextlib
import importlib.util
import io
import json
import pathlib
import re
import struct
import tempfile
import unittest
import zlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("build_skin_textures", ROOT / "scripts" / "build-skin-textures.py")
textures = importlib.util.module_from_spec(spec)
spec.loader.exec_module(textures)


def run(*arguments):
    """The exit code of the script and what it printed."""
    out, error = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(error):
        code = textures.main(list(arguments))
    return code, out.getvalue() + error.getvalue()


class Drawing(unittest.TestCase):
    def test_noise_is_the_same_every_time_and_differs_by_seed(self):
        self.assertEqual(textures.noise(1, 4, 3), textures.noise(1, 4, 3))
        self.assertNotEqual(textures.noise(1, 4, 3), textures.noise(2, 4, 3))
        self.assertEqual([len(row) for row in textures.noise(1, 4, 3)], [4, 4, 4])

    def test_smoothing_runs_past_the_end_of_a_row_to_its_start(self):
        smooth = textures.smooth([1, 0, 0, 0, 0, 0], [4, 2, 1])
        self.assertEqual(smooth, [4, 2, 1, 0, 1, 2])

    def test_a_streak_runs_past_the_end_of_a_row_to_its_start(self):
        row = textures.streak([1, 0, 0, 0, 0, 0, 0, 0], 2)
        self.assertEqual(sum(row), 8)
        self.assertEqual(sorted(row), [0, 0, 0, 0, 1, 1, 3, 3])
        moved = textures.streak([0, 0, 0, 0, 1, 0, 0, 0], 2)
        self.assertEqual(moved, row[4:] + row[:4])

    def test_amounts_are_whole_steps_cut_off_at_the_limit(self):
        amounts = textures.amounts([[0] * 50 + [1000], [0] * 50 + [-1000]])
        self.assertEqual((amounts[0][0], amounts[0][50], amounts[1][50]), (0, 248, -248))

    def test_metal_is_cut_off_earlier(self):
        rows = [[0, 0, 0, 3], [0, 0, 0, -3]]
        self.assertLess(textures.amounts(rows)[0][3], 248)
        self.assertEqual(textures.amounts(rows, textures.METAL_LIMIT)[0][3], 248)

    def test_each_texture_has_its_size_in_points_at_three_pixels(self):
        sizes = {"SkinBrushed": (512, 128), "SkinLeather": (256, 256), "SkinSpun": (80, 80)}
        self.assertEqual(set(sizes), set(textures.TEXTURES))
        for name, (width, height) in sizes.items():
            data = (pathlib.Path(textures.CATALOG) / f"{name}.imageset" / f"{name}.png").read_bytes()
            rows = textures.read(data)
            self.assertEqual((len(rows[0]), len(rows)), (width * textures.SCALE, height * textures.SCALE), name)

    def test_the_shorter_way_crosses_the_edge(self):
        self.assertEqual([textures.shorter(offset, 12) for offset in (1, 11, -11)], [1, -1, 1])

    def test_a_place_between_two_pebbles_is_on_the_crease(self):
        middles = [((column + 0.5) * 10, (row + 0.5) * 10) for row in range(5) for column in range(5)]
        borders = textures.pebble_borders(middles, 50, 5)
        self.assertEqual({len(around) for around in borders}, {24})
        # Found from any pebble, here the farthest one.
        pebble, middle = textures.crease_distance(5, 5, 12, middles, borders, 50)
        _, edge = textures.crease_distance(9.9, 5, 0, middles, borders, 50)
        self.assertEqual(pebble, 0)
        self.assertLess(edge, 0.5)
        self.assertGreater(middle, 3)
        self.assertLess(middle, 5)

    def test_pebbles_are_evened_out_and_stay_on_the_surface(self):
        middles = textures.pebble_middles(5, 90, 6)
        self.assertEqual(middles, textures.pebble_middles(5, 90, 6))
        self.assertEqual(len(middles), 36)
        self.assertTrue(all(0 <= x < 90 and 0 <= y < 90 for x, y in middles))
        nearest = [min(around, key=lambda each: each[3])[3] for around in textures.pebble_borders(middles, 90, 6)]
        self.assertGreater(min(nearest), 2)

    def test_leather_has_light_pebbles_and_dark_creases_and_repeats_without_a_seam(self):
        rows = textures.leather(size=120, cells=6)
        flat = [value for row in rows for value in row]
        self.assertEqual(min(flat), -248)
        self.assertGreater(max(flat), 120)
        self.assertGreater(sum(value > 0 for value in flat), len(flat) / 3)

        def change(one, other):
            return sum(abs(a - b) for a, b in zip(one, other)) / len(one)

        for lines in (rows, textures.turned(rows)):
            inside = [change(one, other) for one, other in zip(lines, lines[1:])]
            self.assertLessEqual(change(lines[-1], lines[0]), max(inside))

    def test_the_rings_are_the_same_on_both_sides(self):
        rows = textures.spun()
        self.assertEqual(rows, rows[::-1])
        self.assertEqual(rows[100], rows[100][::-1])


class Files(unittest.TestCase):
    rows = [[0, 8, -8], [248, -248, 0]]

    def test_a_picture_reads_back_as_written(self):
        self.assertEqual(textures.read(textures.png(self.rows)), self.rows)

    def test_other_files_are_refused(self):
        good = textures.png(self.rows)
        end = good[-12:]
        other = good[:8] + textures.chunk(b"IHDR", struct.pack(">IIBBBBB", 3, 2, 8, 6, 0, 0, 0)) + good[33:]
        filtered = good[:33] + textures.chunk(b"IDAT", zlib.compress(b"\1" + bytes(13))) + end
        text = good[:-12] + textures.chunk(b"tEXt", b"Comment\0x") + end
        for name, data in {"not a PNG": b"GIF", "another form": other, "filtered": filtered, "a comment": text, "two ends": good + end}.items():
            with self.assertRaises(ValueError, msg=name):
                textures.read(data)


class Script(unittest.TestCase):
    def setUp(self):
        place = tempfile.TemporaryDirectory()
        self.addCleanup(place.cleanup)
        self.folder = pathlib.Path(place.name) / "Skins.xcassets"
        drawn = textures.TEXTURES
        self.addCleanup(setattr, textures, "TEXTURES", drawn)
        textures.TEXTURES = {"One": lambda: [[8, -8]], "Two": lambda: [[0], [16]]}

    def test_it_writes_a_catalog_that_passes_its_check(self):
        self.assertEqual(run("--folder", str(self.folder)), (0, ""))
        images = json.loads((self.folder / "One.imageset" / "Contents.json").read_text())["images"]
        self.assertEqual(images, [{"filename": "One.png", "idiom": "universal", "scale": "3x"}])
        code, text = run("--check", "--folder", str(self.folder))
        self.assertEqual(code, 0, text)

    def test_the_check_names_a_changed_and_a_missing_texture(self):
        run("--folder", str(self.folder))
        (self.folder / "One.imageset" / "One.png").write_bytes(textures.png([[8, -16]]))
        (self.folder / "Two.imageset" / "Two.png").unlink()
        code, text = run("--check", "--folder", str(self.folder))
        self.assertEqual(code, 1)
        self.assertIn("One.png is not what", text)
        self.assertIn("Two.png can't be read", text)


class Wordmark(unittest.TestCase):
    def test_the_outlines_in_the_app_are_the_brand_files(self):
        brand = re.findall(r' d="([^"]+)"', (ROOT / "site" / "assets" / "wordmark.svg").read_text())
        code = (ROOT / "App" / "NopeUI" / "Logic" / "WordmarkOutline.swift").read_text()
        app = [text.replace("\\\n", "") for text in re.findall(r'= """\n(.*?)\n *"""', code, re.S)]
        self.assertEqual(len(brand), 2)
        # Spaces only part numbers; where a line of the app's ends, there are more.
        plain = [re.sub(r" +", " ", re.sub(r" *([A-Z]) *", r"\1", text)).strip() for text in brand + app]
        self.assertEqual(plain[:2], plain[2:])


if __name__ == "__main__":
    unittest.main()
